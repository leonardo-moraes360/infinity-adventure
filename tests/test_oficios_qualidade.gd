extends TestCase
## Qualidade do item feito, nome do artesão e núcleo de alquimia (story oficios/004; oficios
## §3.5, §3.7, §4.6; itens 4.3; §8 #10).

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
	player.stats.gold = 100


func after_each() -> void:
	Recipes.all().erase("t_urso")
	Villager.news.clear()
	Player._masterworks.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _at(station: String) -> void:
	var p: Vector2 = Recipes.station_point(station)
	player.position = Vector3(p.x, 0.0, p.y)


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._tick_gather(0.05)


func _made(def: String) -> Dictionary:
	for it: Variant in player.inventory.slots:
		if it != null and it["def"] == def:
			return it
	return {}


func test_b_mat_pela_potencia_e_material_especial() -> void:
	eq(Recipes.b_mat("pocao_vida", [["erva", 3]]), 0, "potência 1: 0")
	eq(Recipes.b_mat("pocao_vida", [["flor_da_lua", 1], ["musgo_de_veio", 1]]), 7, "P_med 2,5: 7 (arredonda para baixo)")
	eq(Recipes.b_mat("pocao_vida", [["musgo_de_veio", 4]]), 10)
	Recipes.all()["t_urso"] = {"produto": "gibao_couro", "oficio": "forja", "nivel": 1, "estacoes": ["forja"],
		"insumos": [["pele_urso", 2]], "t": 1, "xp": 1}
	eq(Recipes.b_mat("t_urso", []), 15, "pele de urso: +15")
	eq(Recipes.b_mat("t_urso", [], true), 5, "insumo Avariado: −10")


func test_nucleo_aceita_qualquer_planta_da_qualidade_e_recusa_outra() -> void:
	_at("estufa")
	player.inventory.add("fruta_silvestre", 1)
	player.inventory.add("erva", 3)
	player.inventory.add("resina_pinheiro", 3)
	eq(Recipes.core_options("pocao_vida", player.inventory.count), ["erva"] as Array[String], "só Ardor aparece")
	eq(player.server_craft("pocao_vida", 1, ["resina_pinheiro"]), "Resina de pinheiro não serve neste núcleo.")
	eq(player.server_craft("pocao_vida", 1, ["erva"]), "")
	_tick(3.1)
	eq(player.inventory.count("erva"), 0, "3 ervas no núcleo")
	eq(player.inventory.count("resina_pinheiro"), 3, "resina intacta")
	eq(player.inventory.count("pocao_vida"), 4, "3 da partida + 1 feita")


func test_item_feito_tem_grau_e_artesao_no_tooltip() -> void:
	_at("forja")
	player.stats.crafts["forja"] = [10, 0]
	player.inventory.add("couro", 3)
	player.inventory.add("pele_lobo", 1)
	eq(player.server_craft("gibao_couro"), "")
	_tick(6.1)
	var it: Dictionary = _made("gibao_couro")
	check(it["data"].has("q"), "rolou qualidade")
	var q: int = int(it["data"]["q"])
	check(q >= 25 and q <= 100, "Q na faixa (%d)" % q)
	eq(String(it["data"]["crafter"]), Session.account_name(player.peer_id))
	eq(int(it["data"]["dur"]), Items.max_durability_of(it), "durabilidade cheia do grau")
	var lines: Array = InventoryWindow.describe_lines([it["def"], 1, it["data"]], false)
	var text: String = " | ".join(lines.map(func(l: Array) -> String: return String(l[0])))
	check(text.contains("— feito por %s" % Session.account_name(player.peer_id)), text)


func test_ferramenta_feita_tem_grau_que_encurta_a_coleta() -> void:
	_at("forja")
	player.stats.crafts["forja"] = [60, 0]
	player._craft_rng.seed = 1
	player.inventory.add("barra_ferro", 1)
	player.inventory.add("madeira", 2)
	eq(player.server_craft("foice"), "")
	_tick(4.1)
	var it: Dictionary = _made("foice")
	var grade: String = Items.grade_of(int(it["data"]["q"]))
	eq(player.tool_grade("foice"), grade, "a coleta lê o grau da ferramenta")
	check(grade != "Comum", "com 10+ níveis acima, Bom ou melhor (%s)" % grade)


func test_intermediario_nao_tem_grau() -> void:
	_at("forja")
	player.inventory.add("sucata_trincheira", 3)
	eq(player.server_craft("barra_ferro"), "")
	_tick(3.1)
	check(not _made("barra_ferro")["data"].has("q"), "barra sem grau")


func test_primeira_obra_prima_vira_bark_do_treinador_por_24h() -> void:
	player._announce_masterwork("gibao_couro", "gibao_couro")
	player._announce_masterwork("gibao_couro", "gibao_couro")
	var lines: Array = Villager.news_lines("ferreiro")
	eq(lines.size(), 1, "só a primeira")
	check(String(lines[0]["texto"]).begins_with("Vi gibão encerado que"), String(lines[0]["texto"]))
	eq(Villager.news_lines("ferreiro", WorldClock.now() + 25 * 3600.0).size(), 0, "some depois de 24 h")
