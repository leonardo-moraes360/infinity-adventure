extends TestCase
## Capítulos 3 e 4 (story arco/003; historia-e-progressao §3.2, §3.4, §3.6; criterios 1, 2, 4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var _saved_fixed: float


func before_each() -> void:
	_saved_fixed = WorldClock._fixed
	WorldClock._fixed = 0.7  # noite: a bruxa está na Clareira
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0
	for v: Villager in world.villagers.get_children():
		v._column = ""
		v._server_tick(0.1)


func after_each() -> void:
	WorldClock._fixed = _saved_fixed
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _near(kind: String) -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind and not v.absent:
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.hold(60.0)
			return


func _done(id: String) -> void:
	player.stats.quests[id] = {"state": Quests.DONE, "passo": 0, "count": 0, "escolhas": {}}


func test_o_despacho_abre_o_cap_3_com_a_camada_falsa() -> void:
	player.stats.level = 9
	_done("clareira_da_lua")
	_near("guarda")
	eq(player.server_quest_talk("guarda"), "")
	eq(Quests.state_of(player.stats.quests, "o_despacho"), Quests.ACTIVE)
	eq(int(player.stats.story["chapter"]), 3)
	var mir: Vector2 = Quests._place_points("mirante")[0]
	var mark: Dictionary = Quests.mark_at(player.stats.quests, Vector3(mir.x, 0, mir.y), 2.0, player.inventory.count)
	check(not mark.is_empty(), "o despacho no Mirante")
	Quests.apply_mark(player.stats.quests, mark)
	_near("guarda")
	eq(player.server_quest_talk("guarda"), "")
	check("imperio" in player.stats.story["codex"], "a fera da Confederação")


func _cinza_ready() -> void:
	player.stats.level = 11
	_done("o_despacho")
	_near("bruxa")
	eq(player.server_quest_talk("bruxa"), "", "a bruxa oferece o cap. 3")
	var steps: Array = Quests.DEFS["cinza_nos_pinheiros"]["steps"]
	eq(steps.map(func(s: Dictionary) -> String: return s["type"]), ["coletar_pista", "escoltar", "matar_alvo_de_passo", "escolher"])
	eq(steps[2]["what"], "lobo_chamuscado")
	player.stats.quests["cinza_nos_pinheiros"]["passo"] = 3
	_near("bruxa")


func test_sem_sonhos_proprios_recebe_o_emprestado() -> void:  # com Graça nunca sonha: mesmo caminho
	_cinza_ready()
	player.server_quest_answer("bruxa", "escolha:0")
	eq(Quests.state_of(player.stats.quests, "cinza_nos_pinheiros"), Quests.DONE)
	check("sonho_emprestado" in player.stats.story["flags"])
	check("sonho" in player.stats.story["codex"], "a camada 4 chega pela bruxa")
	check(Story.has_layer_4(player.stats.story))
	check(Quests.DEFS["cinza_nos_pinheiros"]["done_text"].contains("Pedra do Uivo"), "fecha com a Pedra")


func test_quem_ja_sonhou_3_vezes_nao_precisa_emprestar() -> void:
	player.stats.story["dreams"] = ["1", "2", "3"]
	_cinza_ready()
	player.server_quest_answer("bruxa", "escolha:0")
	check(not "sonho_emprestado" in player.stats.story["flags"])
	check(Story.has_layer_4(player.stats.story))


func test_preparar_o_rito_da_o_amuleto_de_seiva() -> void:
	player.stats.level = 13
	_done("cinza_nos_pinheiros")
	_near("bruxa")
	eq(player.server_quest_talk("bruxa"), "")
	eq(int(player.stats.story["chapter"]), 4)
	player.inventory.add("raiz_de_bruxa", 3)
	_near("bruxa")
	eq(player.server_quest_talk("bruxa"), "")
	eq(player.inventory.count("amuleto_seiva"), 1)
	eq(player.inventory.count("raiz_de_bruxa"), 0)
	check("rito_preparado" in player.stats.story["flags"])
	check(not Economy.sellable("amuleto_seiva"), "item de missão não se vende")


func test_ha_passo_do_arco_em_cada_faixa() -> void:
	var bands: Dictionary = {1: false, 2: false, 3: false, 4: false}
	var ranges: Dictionary = {1: [1, 4], 2: [4, 8], 3: [8, 12], 4: [12, 15]}
	for id: String in Quests.DEFS:
		var d: Dictionary = Quests.DEFS[id]
		if d["tipo"] != "historia":
			continue
		for b: int in ranges:
			if int(d["level"]) >= ranges[b][0] and int(d["level"]) <= ranges[b][1]:
				bands[b] = true
	eq(bands, {1: true, 2: true, 3: true, 4: true}, "critério 1")
