extends TestCase
## Venda de materiais por lote com saturação (story economia/002; economia §3.6, §4.2, §5).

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
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == "mercador":
			player.position = v.position + Vector3(0.5, 0, 0)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_tabela_do_gdd() -> void:
	eq(Economy.sale({"pele_lobo": 22, "couro": 16, "madeira": 10}, {})["gold"], 62, "na cota: 62")
	eq(Economy.sale({"madeira": 100}, {})["gold"], 26, "100 madeiras, cota zerada: 26")
	eq(Economy.sale({"madeira": 1}, {})["gold"], 0, "1 madeira: 0")


func test_quadragesima_primeira_paga_s_sat() -> void:
	var d: Dictionary = Economy.sale({"pele_lobo": 2}, {"pele_lobo": 39})
	eq(d["within"]["pele_lobo"], 1)
	eq(d["over"]["pele_lobo"], 1, "a 41ª passa da cota")
	eq(d["gold"], floori(6 * 0.25 + 6 * 0.05))


func test_cota_zera_no_dia_seguinte() -> void:
	var story: Dictionary = {}
	Economy.register_sale(story, "2026-12-04", {"madeira": 40})
	eq(Economy.sold_today(story, "2026-12-04"), {"madeira": 40})
	eq(Economy.sold_today(story, "2026-12-05"), {}, "meia-noite zera")
	var back: Dictionary = Quests.sanitize_state(Quests.pack_state({}, story))
	eq(back["story"]["venda"]["n"]["madeira"], 40, "contador fica salvo")


func test_so_material_se_vende() -> void:
	check(Economy.sellable("pele_lobo") and Economy.sellable("cristal_corrente"), "material de §3.8")
	for def: String in ["porrete", "pocao_vida", "circuito_lamina", "unguento_resina"]:
		check(not Economy.sellable(def), "%s não se vende" % def)
	player.server_give_item("porrete", 1)
	eq(player.server_sell("porrete", 1), "Otávio: Isso eu não compro. Só material.")


func test_venda_no_servidor_e_confirmacao_de_zero() -> void:
	player.server_give_item("pele_lobo", 4)
	player.server_give_item("madeira", 1)
	var gold: int = player.stats.gold
	eq(player.server_sell("pele_lobo", 4), "")
	eq(player.stats.gold, gold + 6, "4 × 6 × 0,25")
	eq(player.inventory.count("pele_lobo"), 0)
	eq(player.server_sell("madeira", 1), "zero", "pede confirmação")
	eq(player.inventory.count("madeira"), 1, "não vendeu sem confirmar")
	eq(player.server_sell("madeira", 1, true), "")
	eq(player.inventory.count("madeira"), 0, "confirmada, sai e não entra ouro")


func test_material_de_missao_fica() -> void:
	var id: String = ""
	for q: String in Quests.DEFS:
		if Quests.DEFS[q]["goal"]["type"] == "entregar" and Quests.DEFS[q]["goal"]["what"] == "madeira":
			id = q
	player.stats.quests[id] = {"state": Quests.ACTIVE, "count": 0}
	player.server_give_item("madeira", 6)
	var keep: int = Quests.reserved(player.stats.quests, "madeira")
	check(keep > 0, "missão reserva madeira")
	check(player.server_sell("madeira", 6, true) != "", "não vende o reservado")
	eq(player.server_sell("madeira", 6 - keep, true), "", "vende o resto")
