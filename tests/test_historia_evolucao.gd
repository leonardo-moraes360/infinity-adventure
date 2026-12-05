extends TestCase
## Rito de evolução no 15 e XP das missões (story arco/007; historia-e-progressao §3.7, §4;
## critérios 5 e 6).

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
	player.position = WorldLayout.mestre_position()


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_fala_do_rito_muda_por_desfecho_e_nascimento() -> void:
	player.stats.level = 15
	var seen: Dictionary = {}
	for ending: String in ["", "coracao_mestre", "coracao_raizes", "cinzento_acalmado"]:
		for cls: int in [GameClasses.Id.VAGANTE, GameClasses.Id.VAGANTE_GRACA]:
			player.stats.story = Quests.fresh_story()
			if ending != "":
				Story.add_flag(player.stats.story, ending)
			player.stats.class_id = cls
			var line: String = player.master_line()
			check(line.begins_with("Mestre:"), "%s/%d tem fala" % [ending, cls])
			seen[line] = true
	check(seen.size() >= 4, "critério 5: pelo menos 4 falas diferentes (%d)" % seen.size())


func test_g_no_mestre_no_15_fala_e_abre_a_janela() -> void:
	player.stats.level = 15
	Story.add_flag(player.stats.story, "cinzento_acalmado")
	var lines: Array = []
	var opened: Array = []
	player.notified.connect(func(t: String) -> void: lines.append(t))
	player.master_dialog_opened.connect(func(c: int) -> void: opened.append(c))
	eq(player.server_master_talk(), "evoluir")
	check(lines.any(func(t: String) -> bool: return t.contains("Cantar para fera")), "fala do acalmado")
	eq(opened.size(), 1, "janela de evolução")


func test_evoluir_sem_o_cinzento_e_recebe_a_missao_ponte() -> void:
	player.stats.level = 15
	player.stats.gold = 10000
	eq(player.server_evolve(GameClasses.Id.GUERREIRO), "", "não exige o Cinzento")
	check("evoluiu" in player.stats.story["flags"])
	eq(Quests.available(player.stats.quests, "guarda", 15, player.stats.story, false), ["o_eco_do_campo"], "missão-ponte do segundo arco")


func test_xp_do_arco_bate_a_meta() -> void:
	var meta: Dictionary = Catalog.load_json(Quests.RULES)["meta_xp"]
	var by_type: Dictionary = {"historia": 0, "secundaria": 0}
	for id: String in Quests.DEFS:
		var d: Dictionary = Quests.DEFS[id]
		if by_type.has(d["tipo"]) and int(d["level"]) < Progression.EVOLUTION_LEVEL:
			by_type[d["tipo"]] += int(Quests.reward_for(id, int(d["level"]))["xp"])
	var tol: float = float(meta["tolerancia"])
	var arc: int = by_type["historia"]
	check(absf(arc - float(meta["historia"])) <= float(meta["historia"]) * tol,
		"arco principal perto de %d (tem %d)" % [int(meta["historia"]), arc])
	var goal: float = float(meta["f_missoes"]) * Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL)
	eq(int(goal), 5250, "meta de §4")
