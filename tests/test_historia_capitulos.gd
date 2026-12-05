extends TestCase
## Capítulos, códex, desfechos exclusivos e migração (story arco/001; historia-e-progressao
## §3.3, §3.4, §3.9, §5).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func test_capitulo_so_avanca() -> void:
	var st: Dictionary = Quests.fresh_story()
	check(Story.enter_chapter(st, 2), "0 -> 2")
	check(not Story.enter_chapter(st, 1), "não volta")
	eq(int(st["chapter"]), 2)
	Story.enter_chapter(st, 9)
	eq(int(st["chapter"]), Quests.CHAPTER_MAX, "teto")


func test_codex_grava_uma_vez_e_da_o_titulo_com_todos() -> void:
	var st: Dictionary = Quests.fresh_story()
	eq(Story.codex_keys().size(), 5, "os cinco nomes de §3.3")
	check(Story.hear(st, "vila"))
	check(not Story.hear(st, "vila"), "uma vez")
	check(not Story.hear(st, "inventado"), "só nomes dos dados")
	eq(Story.titles(st), [], "sem título ainda")
	for k: Variant in Story.codex_keys():
		Story.hear(st, String(k))
	eq((st["codex"] as Array).size(), 5)
	eq(Story.titles(st), ["Quem ouviu todos os nomes"])


func test_desfechos_sao_exclusivos() -> void:
	var st: Dictionary = Quests.fresh_story()
	check(Story.add_flag(st, "coracao_raizes"))
	check(not Story.add_flag(st, "coracao_mestre"), "já tem desfecho")
	check(not Story.add_flag(st, "cinzento_acalmado"))
	check(Story.add_flag(st, "amuleto_bruxa"), "flag comum passa")
	eq(Story.ending(st), "coracao_raizes")


func test_escolha_de_dialogo_respeita_a_exclusividade() -> void:
	Quests.DEFS["t_fim"] = Quests.parse_def({"id": "t_fim", "nome": "T", "doador": "ferreiro", "nivel": 1,
		"passos": [{"objetivo": "falar", "alvo": "ferreiro"}], "textos": {"oferta": "o", "entrega": "e"},
		"escolhas": {"0": [{"texto": "a", "define_flags": ["coracao_mestre"], "ouve_nome": "mestre"}]}})
	var qs: Dictionary = {"t_fim": {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}}
	var st: Dictionary = Quests.fresh_story()
	Story.add_flag(st, "cinzento_acalmado")
	Quests.choose(qs, st, "t_fim", 0)
	Quests.DEFS.erase("t_fim")
	eq(Story.ending(st), "cinzento_acalmado", "o primeiro desfecho fica")
	check(not "coracao_mestre" in st["flags"])
	check("mestre" in st["codex"], "o nome ouvido na escolha entra no códex")


func test_personagem_antigo_com_rastros_entra_no_cap_2() -> void:
	var raw: Dictionary = {"quests": {"rastros_cinzento": {"state": Quests.DONE, "passo": 0, "count": 0}}}
	var st: Dictionary = Quests.sanitize_state(raw)["story"]
	eq(int(st["chapter"]), 2)
	check("pelo_entregue" in st["flags"], "Pelo chamuscado dado como entregue")
	var legacy: Dictionary = Quests.sanitize_state({"rastros_cinzento": {"state": Quests.DONE}})["story"]
	eq(int(legacy["chapter"]), 2, "formato antigo também")
	eq(int(Quests.sanitize_state({"quests": {}})["story"]["chapter"]), 0, "novo começa no 0")


func test_estado_sobrevive_a_gravar_e_carregar() -> void:
	var st: Dictionary = Quests.fresh_story()
	Story.enter_chapter(st, 3)
	for k: Variant in Story.codex_keys():
		Story.hear(st, String(k))
	Story.add_flag(st, "coracao_mestre")
	var back: Dictionary = Quests.sanitize_state(JSON.parse_string(JSON.stringify(Quests.pack_state({}, st))))["story"]
	eq(int(back["chapter"]), 3)
	eq(back["codex"], st["codex"])
	eq(Story.ending(back), "coracao_mestre")
	eq(Story.titles(back), ["Quem ouviu todos os nomes"])


func test_aceitar_abre_o_capitulo_e_entregar_ouve_o_nome() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	player._accept_quest("rastros_cinzento")
	eq(int(player.stats.story["chapter"]), 2, "aceitar abre o cap. 2")
	player.stats.quests["rastros_cinzento"]["count"] = 8
	player._finish_quest("rastros_cinzento")
	check("vila" in player.stats.story["codex"], "o guarda diz 'o Cinzento'")
	world.queue_free()
	await frames(1)
	Session.stop_server()
