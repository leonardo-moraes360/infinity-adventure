extends TestCase
## Capítulos 1 e 2 (story arco/002; historia-e-progressao §3.2, §3.4; missoes §3.4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var _saved_fixed: float


func before_each() -> void:
	_saved_fixed = WorldClock._fixed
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
	WorldClock._fixed = _saved_fixed
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _witch() -> Villager:
	for v: Villager in world.villagers.get_children():
		if v.kind == "bruxa":
			return v
	return null


func _near(kind: String) -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.hold(60.0)


func test_marcos_do_arco_sao_andaveis() -> void:
	WorldLayout.use(load(WorldLayout.DEFAULT_MAP))  # a suíte roda num mapa pequeno; os marcos são do mapa da região
	for place: String in ["clareira", "posto_abandonado", "mirante", "pedra_do_uivo"]:
		var pts: Array = Quests._place_points(place)
		check(not pts.is_empty(), place)
		check(WorldLayout.is_walkable(WorldLayout.cell_center(floori(pts[0].x), floori(pts[0].y))), "%s andável" % place)
	WorldLayout.use(null)


func test_bruxa_so_de_noite_na_clareira() -> void:
	var w: Villager = _witch()
	check(w != null, "a bruxa nasce na Clareira")
	WorldClock._fixed = 0.3  # tarde
	w._column = ""
	w._server_tick(0.1)
	check(w.absent, "de dia não está")
	player.position = w.position
	check(world.nearest_villager(player.position, 3.0) == null or world.nearest_villager(player.position, 3.0).kind != "bruxa", "ausente não fala")
	WorldClock._fixed = 0.7  # noite
	w._server_tick(0.1)
	check(not w.absent, "de noite está")
	var c: Vector2 = Quests._place_points("clareira")[0]
	check(Vector2(w.home.x, w.home.z).distance_to(c) < 1.0, "na Clareira")


func test_cap_1_fecha_com_o_pelo_entregue_ao_guarda() -> void:
	player.stats.level = 3
	player.stats.quests["galinheiro_marta"] = {"state": Quests.DONE, "passo": 0, "count": 3, "escolhas": {}}
	_near("guarda")
	eq(player.server_quest_talk("guarda"), "", "o guarda oferece")
	eq(Quests.state_of(player.stats.quests, "pelo_chamuscado"), Quests.ACTIVE)
	eq(int(player.stats.story["chapter"]), 1)
	var gal: Vector2 = Quests._place_points("galinheiro")[0]
	var mark: Dictionary = Quests.mark_at(player.stats.quests, Vector3(gal.x, 0, gal.y), 2.0, player.inventory.count)
	check(not mark.is_empty(), "pista no galinheiro")
	Quests.apply_mark(player.stats.quests, mark)
	_near("guarda")
	eq(player.server_quest_talk("guarda"), "")
	eq(Quests.state_of(player.stats.quests, "pelo_chamuscado"), Quests.DONE)
	check("pelo_entregue" in player.stats.story["flags"])
	eq(Quests.available(player.stats.quests, "guarda", 5, player.stats.story, false), ["rastros_cinzento"], "abre o cap. 2")


func test_rastros_nao_revela_a_camada_3() -> void:
	var d: Dictionary = Quests.DEFS["rastros_cinzento"]
	for t: String in [d["text"], d["done_text"]]:
		check(not t.contains("Campo de Cinzas"), "a origem só vem da bruxa")
	eq(int(d["capitulo"]), 2)


func test_as_raizes_e_a_escolha_do_amuleto() -> void:
	player.stats.level = 6
	player.stats.quests["rastros_cinzento"] = {"state": Quests.DONE, "passo": 0, "count": 8, "escolhas": {}}
	_near("guarda")
	eq(player.server_quest_talk("guarda"), "")
	eq(Quests.state_of(player.stats.quests, "as_raizes"), Quests.ACTIVE)
	var q: Dictionary = player.stats.quests["as_raizes"]
	eq(Quests.DEFS["as_raizes"]["steps"][1]["count"], 3, "3 amuletos")
	q["passo"] = 3  # rastro, amuletos e posto cumpridos (cobertos pelos testes de objetivo)
	q["count"] = 0
	_near("guarda")
	var view: Dictionary = player.server_quest_view("guarda")
	eq(view["opcoes"].size(), 3, "tomar, devolver, perguntar")
	player.server_quest_answer("guarda", "escolha:1")
	check("amuleto_bruxa" in player.stats.story["flags"])
	eq(int(player.stats.story["rep"]["raizes"]), 50)
	eq(Quests.state_of(player.stats.quests, "as_raizes"), Quests.DONE)


func test_a_bruxa_conta_a_camada_3_e_o_nome() -> void:
	WorldClock._fixed = 0.7
	player.stats.level = 7
	player.stats.quests["as_raizes"] = {"state": Quests.DONE, "passo": 3, "count": 0, "escolhas": {"3": 1}}
	var w: Villager = _witch()
	w._column = ""
	w._server_tick(0.1)
	_near("bruxa")
	eq(player.server_quest_talk("bruxa"), "", "de noite ela oferece")
	check("bruxas" in player.stats.story["codex"], "o galho que secou por dentro")
	check(Quests.DEFS["clareira_da_lua"]["text"].contains("Campo de Cinzas"), "camada 3 vem dela")
	player.server_quest_answer("bruxa", "escolha:0")
	eq(Quests.state_of(player.stats.quests, "clareira_da_lua"), Quests.DONE)
	eq(int(player.stats.story["chapter"]), 2)
