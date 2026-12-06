extends TestCase
## Missões (D26): aceitar com G no aldeão, contar abates, entregar itens, recompensa,
## cadeia (missão anterior) e gravação.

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


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_disponiveis_respeitam_nivel_e_cadeia() -> void:
	var q: Dictionary = {}
	eq(Quests.available(q, "ferreiro", 1), ["lenha_forja"])
	eq(Quests.available(q, "camponesa", 1), [], "galinheiro pede nível 2")
	eq(Quests.available(q, "guarda", 9), [], "Cinzento pede o galinheiro antes")
	q["galinheiro_marta"] = {"state": Quests.DONE, "count": 3}
	eq(Quests.available(q, "guarda", 5), ["pelo_chamuscado"], "o pelo fecha o cap. 1 (historia §3.4)")
	q["pelo_chamuscado"] = {"state": Quests.DONE, "count": 1}
	eq(Quests.available(q, "guarda", 5), ["rastros_cinzento"])


func test_textos_sem_termos_modernos() -> void:
	for id: String in Quests.DEFS:
		var t: String = (Quests.DEFS[id]["text"] + Quests.DEFS[id]["done_text"]).to_lower()
		for bad: String in ["engenharia", "física", "ciência"]:
			check(not t.contains(bad), "%s sem '%s'" % [id, bad])


func test_entregar_madeira_ao_ferreiro() -> void:
	_near("ferreiro")
	eq(player.server_quest_talk("ferreiro"), "", "aceitou")
	eq(Quests.state_of(player.stats.quests, "lenha_forja"), Quests.ACTIVE)
	player._publish_state()
	eq(player.state["missoes"], ["Lenha para a forja: Madeira 0/5"])
	player.server_give_item("madeira", 5)
	player._publish_state()
	check("ferreiro" in player.state["missao_npc"], "pronta para entregar")
	var gold: int = player.stats.gold
	eq(player.server_quest_talk("ferreiro"), "")
	eq(Quests.state_of(player.stats.quests, "lenha_forja"), Quests.DONE)
	eq(player.inventory.count("madeira"), 0, "entregou a madeira")
	eq(player.stats.gold, gold + 20)
	eq(player.server_quest_talk("ferreiro"), "nada", "não repete")


func test_matar_lobos_para_a_marta() -> void:
	player.stats.level = 2
	_near("camponesa")
	eq(player.server_quest_talk("camponesa"), "")
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	for i: int in 3:
		player.server_on_kill(wolf)
	eq(player.stats.quests["galinheiro_marta"]["count"], 3)
	player.server_on_kill(wolf)
	eq(player.stats.quests["galinheiro_marta"]["count"], 3, "não passa do pedido")
	var potions: int = player.inventory.count("pocao_vida")
	eq(player.server_quest_talk("camponesa"), "")
	eq(player.inventory.count("pocao_vida"), potions + 2)


func test_missoes_gravam() -> void:
	var s := CharacterStats.new()
	s.quests = {"lenha_forja": {"state": Quests.ACTIVE, "count": 0}, "inventada": {"state": Quests.DONE}}
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.quests, {"lenha_forja": {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}})


func _near(kind: String) -> void:
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == kind:
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)


## Estado v2 (story estado-persistente-v2/002; missoes §3.2, história §3.9, npcs §3.5).
func test_estado_v2_migra_o_formato_antigo() -> void:
	var id: String = Quests.DEFS.keys()[0]
	var st: Dictionary = Quests.sanitize_state({id: {"state": Quests.ACTIVE, "count": 2}})
	eq(st["quests"][id], {"state": Quests.ACTIVE, "passo": 0, "count": 2, "escolhas": {}}, "passo 0, progresso mantido")
	eq(st["story"], Quests.fresh_story(), "estado narrativo vazio")


func test_estado_v2_limites_e_exclusivas() -> void:
	var st: Dictionary = Quests.sanitize_state({"quests": {}, "chapter": 9, "rep": {"vila": 120, "dragoes": 5},
		"flags": ["amuleto_bruxa", "coracao_raizes", "amuleto_bruxa", "cinzento_acalmado"], "codex": ["Cinzento", "Cinzento"], "dreams": 3})
	eq(st["story"]["chapter"], 4)
	eq(st["story"]["rep"]["vila"], 120)
	check(not st["story"]["rep"].has("dragoes"), "povo desconhecido sai")
	eq(st["story"]["rep"]["orcs"], 0)
	eq(st["story"]["flags"], ["amuleto_bruxa", "coracao_raizes"], "sem repetição; só o primeiro desfecho")
	eq(st["story"]["codex"], ["Cinzento"])
	eq(st["story"]["dreams"], [])


func test_estado_v2_ida_e_volta() -> void:
	var id: String = Quests.DEFS.keys()[0]
	var s := CharacterStats.new()
	s.quests = {id: {"state": Quests.DONE, "passo": 2, "count": 0, "escolhas": {"1": 0}}}
	s.story = Quests.fresh_story()
	s.story["chapter"] = 2
	s.story["flags"] = ["sonho_emprestado"]
	s.story["rep"]["raizes"] = -15
	var back := CharacterStats.new()
	back.apply_save(s.to_save())
	eq(back.quests, s.quests)
	eq(back.story, s.story)


func test_badges_marcas_ir_e_proximo_passo() -> void:
	var q: Dictionary = {"carta_filho_marta": {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}}
	var have: Callable = func(_d: String) -> int: return 0
	var badges: Dictionary = Quests.npc_quest_badges(q, 3, Quests.fresh_story(), false, have)
	eq(badges.get("coveiro"), "entrega", "passo intermediário 'falar' acende o NPC")
	q["carta_filho_marta"]["passo"] = 1  # objetivo 'ir' ao portao
	var marks: Array = Quests.visible_marks(q)
	check(marks.size() == 1 and marks[0]["t"] == "ir", "passo 'ir' gera marca visível no chão")
	var hint_lv1: Dictionary = Quests.next_story_hint({}, 1, Quests.fresh_story(), false)
	check(not hint_lv1.is_empty(), "nível 1 orienta primeiros passos na vila")
	var q_done_cap1: Dictionary = {
		"galinheiro_marta": {"state": Quests.DONE, "passo": 0, "count": 3, "escolhas": {}},
		"pelo_chamuscado": {"state": Quests.DONE, "passo": 1, "count": 1, "escolhas": {}},
	}
	var hint_lv4: Dictionary = Quests.next_story_hint(q_done_cap1, 4, Quests.fresh_story(), false)
	check(String(hint_lv4.get("texto", "")).contains("nível 5"), "nível 4 explica que o próximo capítulo abre no 5")
	eq(Quests.DEFS["galinheiro_marta"]["tipo"], "historia", "galinheiro da Marta é missão de história")
