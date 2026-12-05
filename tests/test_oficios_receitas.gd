extends TestCase
## Receitas em dados, estações e ação de produção (story oficios/003; oficios §3.3, §3.4, §3.8,
## §5, §8 #9).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _at(station: String) -> void:
	var p: Vector2 = Recipes.station_point(station)
	player.position = Vector3(p.x, 0.0, p.y)


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._tick_gather(0.05)


func test_receitas_em_dados_e_itens_no_catalogo() -> void:
	for id: String in Recipes.all():
		var r: Dictionary = Recipes.all()[id]
		check(Items.exists(String(r["produto"])), "%s: produto no catálogo" % id)
		for pair: Array in r["insumos"]:
			check(Items.exists(String(pair[0])), "%s: insumo %s no catálogo" % [id, pair[0]])
		check(String(r["oficio"]) in Crafts.PRODUCTION, "%s: ofício de produção" % id)
	eq(Economy.value("barra_ferro"), 3 * Economy.value("sucata_trincheira"), "barra = 3 sucatas (sem arbitragem)")
	eq(Economy.value("tabua"), 2 * Economy.value("madeira"), "tábua = 2 madeiras")


func test_estacao_faz_so_as_suas_e_bancada_so_as_de_campo() -> void:
	check("barra_ferro" in Recipes.at_station("forja"))
	check(not "pocao_vida" in Recipes.at_station("forja"))
	check("pocao_vida" in Recipes.at_station("estufa"))
	check("vara_pesca" in Recipes.at_station(Recipes.BENCH), "de campo")
	check(not "barra_ferro" in Recipes.at_station(Recipes.BENCH), "barra só na forja")
	_at("forja")
	eq(Recipes.station_near(player.position), "forja")


func test_fazer_gasta_material_e_taxa_so_ao_concluir() -> void:
	_at("forja")
	player.inventory.add("sucata_trincheira", 6)
	player.stats.gold = 10
	eq(player.server_craft("barra_ferro", 2), "")
	_tick(2.9)
	eq(player.inventory.count("sucata_trincheira"), 6, "material só sai ao concluir")
	_tick(0.2)
	eq(player.inventory.count("barra_ferro"), 1)
	eq(player.inventory.count("sucata_trincheira"), 3)
	eq(player.stats.gold, 7, "taxa de 3 de ouro na vila")
	eq(player.stats.crafts["forja"][1], Crafts.production_xp(6, 1, 1), "XP de produção")
	_tick(3.1)
	eq(player.inventory.count("barra_ferro"), 2, "lote: a segunda unidade")
	eq(player.stats.gold, 4)
	eq(player.state.get("canal", []), [], "lote acabou")


func test_andar_ou_dano_cancela_sem_gastar() -> void:
	_at("forja")
	player.inventory.add("sucata_trincheira", 3)
	player.stats.gold = 10
	eq(player.server_craft("barra_ferro"), "")
	_tick(1.0)
	player.moving = true
	_tick(0.1)
	player.moving = false
	eq(player.inventory.count("sucata_trincheira"), 3, "andou: nada gasto")
	eq(player.stats.gold, 10)
	eq(player.server_craft("barra_ferro"), "")
	_tick(1.0)
	player.server_take_damage(1)
	_tick(3.0)
	eq(player.inventory.count("sucata_trincheira"), 3, "dano: nada gasto")
	eq(player.inventory.count("barra_ferro"), 0)


func test_recusas_no_servidor() -> void:
	player.inventory.add("sucata_trincheira", 3)
	eq(player.server_craft("barra_ferro"), "Procure uma estação de ofício.")
	_at("estufa")
	eq(player.server_craft("barra_ferro"), "Não se faz isso aqui.")
	_at("forja")
	player.stats.gold = 0
	eq(player.server_craft("barra_ferro"), "A estação cobra 3 de ouro.")
	player.stats.gold = 10
	eq(player.server_craft("elmo_ferro"), "Precisa de Forja 10.")
	player.inventory.remove("sucata_trincheira", 1)
	eq(player.server_craft("barra_ferro"), "Falta 1 × Sucata de trincheira.")


func test_sem_espaco_o_item_cai_no_chao_do_artesao() -> void:
	_at("forja")
	player.inventory.add("sucata_trincheira", 6)  # sobra sucata: o slot não se esvazia
	player.stats.gold = 10
	eq(player.server_craft("barra_ferro"), "")
	for i: int in player.inventory.slots.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = {"def": "vara_pesca", "qty": 1, "data": {}}
	_tick(3.1)
	var g: GroundItem = world.nearest_ground_item(player.position, 3.0, player.peer_id)
	check(g != null and g.def == "barra_ferro", "no chão")
	eq(g.owners, PackedInt32Array([player.peer_id]), "reservado ao artesão")


func test_equipamento_feito_nasce_inteiro() -> void:
	_at("forja")
	player.stats.crafts["forja"] = [10, 0]
	player.inventory.add("barra_ferro", 3)
	player.inventory.add("couro", 1)
	player.stats.gold = 10
	eq(player.server_craft("elmo_ferro"), "")
	_tick(6.1)
	eq(player.inventory.count("elmo_ferro"), 1)
	for it: Variant in player.inventory.slots:
		if it != null and it["def"] == "elmo_ferro":
			eq(int(it["data"].get("dur", -1)), Items.max_durability_of(it), "durabilidade cheia do grau")


func test_duas_pessoas_na_mesma_estacao() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	_at("forja")
	other.position = player.position
	for p: Player in [player, other]:
		p.inventory.add("sucata_trincheira", 3)
		p.stats.gold = 10
		eq(p.server_craft("barra_ferro"), "", "sem fila")
