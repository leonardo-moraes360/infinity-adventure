extends TestCase
## Ofícios de coleta e pesca (D10, D11, D23): XP de ofício, cargas compartilhadas,
## ferramenta, alcance, canalização interrompida e entrega do item.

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
	player._gather_rng.seed = 4  # sem rendimento extra nem achado nas contagens exatas


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_xp_de_oficio_sobe_de_nivel() -> void:
	var c: Dictionary = Crafts.fresh()
	eq(Crafts.level_of(c, Crafts.COLETA), 1)
	eq(Crafts.add_xp(c, Crafts.COLETA, 49), 0)
	eq(Crafts.add_xp(c, Crafts.COLETA, 1), 1, "50 XP no nível 1")
	eq(Crafts.add_xp(c, Crafts.COLETA, 100 + 150), 2, "sobe dois de uma vez")
	eq(c[Crafts.COLETA], [4, 0])
	eq(Crafts.level_of(c, Crafts.PESCA), 1, "ofícios separados")
	var fixed: Dictionary = Crafts.sanitize({"coleta": [500, 9999], "forja": [3, 0]})
	eq(fixed["coleta"], [100, 0], "corrige o banco")
	eq(fixed["pesca"], [1, 0])
	eq(fixed["forja"], [3, 0], "forja agora é gravada")


func test_cargas_compartilhadas_e_recarga() -> void:
	var g := Gathering.new()
	var t := Vector2i(3, 4)
	for i: int in Gathering.CHARGES:
		check(g.take(t, 10.0), "carga %d" % i)
	check(not g.take(t, 11.0), "esgotado")
	eq(g.charges(t, 10.0 + Gathering.RESPAWN - 1.0), 0)
	eq(g.charges(t, 10.0 + Gathering.RESPAWN), Gathering.CHARGES, "encheu de novo")


func test_oficios_gravam_e_voltam() -> void:
	var s := CharacterStats.new()
	s.add_craft_xp(Crafts.PESCA, 120)
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.crafts[Crafts.PESCA], [2, 70])
	eq(t.to_dict()["oficios"][Crafts.PESCA], [2, 70])


func test_cortar_madeira_com_machado() -> void:
	var tree_tile: Vector2i = _stand_next_to("O")
	check(tree_tile.x >= 0, "achou carvalho no mapa de teste")
	eq(player.server_start_gather(), "Precisa de machado de lenhador. O mercador Otávio, na praça, empresta.")
	player.server_give_item("machado_lenhador", 1)
	eq(player.server_start_gather(), "")
	eq(player.server_start_gather(), "Você já está coletando.")
	player._tick_gather(1.0)
	eq(player.inventory.count("madeira"), 0, "ainda canalizando")
	eq(player.state["canal"][0], "Coletando: Madeira")
	player._tick_gather(1.1)
	eq(player.inventory.count("madeira"), 1)
	eq(player.stats.crafts[Crafts.COLETA], [1, 10])
	for i: int in Gathering.CHARGES - 1:
		player.server_start_gather()
		player._tick_gather(2.1)
	eq(player.inventory.count("madeira"), Gathering.CHARGES)
	check(player.server_start_gather().begins_with("Esgotado"), "ponto esgotado para todos")


## Bug do GDD de ofícios §8 #6: inventário cheio não gasta carga, item nem XP.
func test_inventario_cheio_nao_gasta_carga() -> void:
	var tree_tile: Vector2i = _stand_next_to("O")
	player.server_give_item("machado_lenhador", 1)
	_fill_inventory()
	var g: Gathering = World.find(player).gathering
	var before: int = g.charges(tree_tile, player._now())
	eq(player.server_start_gather(), "Sem espaço.", "recusa antes de começar")
	eq(g.charges(tree_tile, player._now()), before, "carga intacta")
	# Enche durante a ação: a entrega recusa sem gastar a carga.
	player.inventory.slots[player.inventory.slots.size() - 1] = null
	eq(player.server_start_gather(), "")
	_fill_inventory()
	player._tick_gather(2.1)
	eq(g.charges(tree_tile, player._now()), before, "carga intacta ao fim")
	eq(player.stats.crafts[Crafts.COLETA], [1, 0], "sem XP")
	eq(player.state.get("canal", []), [], "ação encerrada")


func _fill_inventory() -> void:
	for i: int in player.inventory.slots.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = {"def": "vara_pesca", "qty": 1, "data": {}}


func test_andar_ou_apanhar_interrompe() -> void:
	_stand_next_to("O")
	player.server_give_item("machado_lenhador", 1)
	eq(player.server_start_gather(), "")
	player.moving = true
	player._tick_gather(0.1)
	eq(player.state.get("canal", []), [], "andou: cancelou")
	player.moving = false
	eq(player.server_start_gather(), "")
	player.server_take_damage(1)
	player._tick_gather(2.5)
	eq(player.inventory.count("madeira"), 0, "apanhou: não coletou")


func test_pescar_na_beira_da_agua() -> void:
	var water: Vector2i = _stand_next_to("~")
	check(water.x >= 0, "achou água andável ao lado")
	player.server_give_item("vara_pesca", 1)
	eq(player.server_start_gather(), "")
	player._tick_gather(4.1)
	var fish: String = Gathering.item_at(water)
	check(fish.begins_with("peixe_"), "peixe: %s" % fish)
	eq(player.inventory.count(fish), 1)
	eq(player.stats.crafts[Crafts.PESCA], [1, 12])


func test_mercador_empresta_ferramentas() -> void:
	eq(player.server_give_tools(), "longe")
	var seller: Villager = null
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == "mercador":
			seller = v
	check(seller != null, "mercador na vila")
	player.position = seller.position + Vector3(0.5, 0, 0)
	eq(player.server_give_tools(), "")
	for tool: String in Gathering.TOOLS:
		eq(player.inventory.count(tool), 1, tool)
	eq(player.server_give_tools(), "tem tudo", "não dá duas vezes")


## Põe o jogador num tile andável vizinho de um tile `ch` e devolve o tile da fonte.
func _stand_next_to(ch: String) -> Vector2i:
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			if WorldLayout.cell(x, z) != ch:
				continue
			for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var at := Vector3(x + n.x + 0.5, 0, z + n.y + 0.5)
				if WorldLayout.is_walkable(at) and Gathering.find_target(at) == Vector2i(x, z):
					at.y = WorldLayout.height_at(at)
					player.position = at
					return Vector2i(x, z)
	return Vector2i(-1, -1)


## Ofícios de produção e ramo (story estado-persistente-v2/003; oficios §3.1, V37).
func test_oficios_de_producao_e_ramo() -> void:
	var old: Dictionary = Crafts.sanitize({"coleta": [4, 10], "pesca": [2, 0]})
	for id: String in Crafts.PRODUCTION:
		eq(old[id], [1, 0], "%s novo no nível 1" % id)
		eq(Crafts.branch_of(old, id), "", "sem ramo")
	eq(old["coleta"], [4, 10], "coleta mantida")
	eq(Crafts.choose_branch(old, "forja", "dragao"), "Ramo inválido.")
	eq(Crafts.choose_branch(old, "forja", "armeiro"), "")
	check(Crafts.choose_branch(old, "forja", "ferreiro_de_armas") != "", "ramo é definitivo")
	eq(Crafts.branch_of(old, "forja"), "armeiro")
	var bad: Dictionary = Crafts.sanitize({"ramo": {"alquimia": "vinho", "construcao": "acampamento"}, "forja": [70, 999999]})
	eq(Crafts.branch_of(bad, "alquimia"), "", "ramo inválido vira vazio")
	eq(Crafts.branch_of(bad, "construcao"), "acampamento")
	eq(bad["forja"], [70, Crafts.xp_to_next(70) - 1], "xp abaixo do próximo nível")
	var s := CharacterStats.new()
	s.crafts = old
	var back := CharacterStats.new()
	back.apply_save(s.to_save())
	eq(back.crafts, old, "ida e volta pelo save")
