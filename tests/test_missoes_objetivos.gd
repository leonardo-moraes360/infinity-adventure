extends TestCase
## Objetivos de pista, rastro, uso, ofício, noite e escolha (story missoes/002; missoes §3.3).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var _fakes: Array[String] = []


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
	for id: String in _fakes:
		Quests.DEFS.erase(id)
	_fakes.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


## Missão de teste só em memória (o mesmo formato de data/missoes/*.json).
func _fake(id: String, passos: Array, escolhas: Dictionary = {}) -> void:
	Quests.DEFS[id] = Quests.parse_def({"id": id, "nome": "Teste", "doador": "ferreiro", "nivel": 1,
		"passos": passos, "escolhas": escolhas, "textos": {"oferta": "o", "entrega": "e"}})
	_fakes.append(id)
	player.stats.quests[id] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}


func _tile() -> Array:
	return [floori(player.position.x), floori(player.position.z)]


func _go(tile: Array) -> void:
	player.position = Vector3(float(tile[0]) + 0.5, 0.0, float(tile[1]) + 0.5)
	player._quest_reach_left = 0.0
	player._server_tick(0.05)


func _near(kind: String) -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			v.set_physics_process(false)
			v.position = player.position + Vector3(0.5, 0, 0)
			return
	var nv: Villager = World.VillagerScene.instantiate()  # o mapa de teste não tem todos
	nv.kind = kind
	world.villagers.add_child(nv)
	nv.set_physics_process(false)
	nv.position = player.position + Vector3(0.5, 0, 0)


func test_missao_de_tres_passos_so_em_dados_conclui() -> void:
	check("manivela_portao" in Quests.IDS, "lida da pasta, sem lista no código")
	var steps: Array = Quests.DEFS["manivela_portao"]["steps"]
	eq(steps.map(func(s: Dictionary) -> String: return s["type"]), ["seguir_rastro", "usar_em", "escolher"])
	player.stats.level = 2
	player.stats.quests["lenha_forja"] = {"state": Quests.DONE, "passo": 0, "count": 0, "escolhas": {}}
	player.stats.story["rep"]["vila"] = 0
	_near("ferreiro")
	var view: Dictionary = player.server_quest_view("ferreiro")
	player.server_quest_answer("ferreiro", view["opcoes"][0][0])
	eq(Quests.state_of(player.stats.quests, "manivela_portao"), Quests.ACTIVE, "aceitou")
	var pts: Array = steps[0]["pontos"]
	for p: Array in pts:
		_go(p)
	eq(int(player.stats.quests["manivela_portao"]["passo"]), 1, "rastro seguido até o fim")
	var gate: Array = steps[1]["pontos"][0]
	_go(gate)
	eq(player.server_quest_mark(), "sem item", "sem couro não prende")
	player.inventory.add("couro", 2)
	eq(player.server_quest_mark(), "", "prendeu a corrente")
	eq(player.inventory.count("couro"), 0, "gastou os 2 couros")
	eq(int(player.stats.quests["manivela_portao"]["passo"]), 2)
	_go([floori(WorldLayout.spawn_point().x), floori(WorldLayout.spawn_point().z)])
	_near("ferreiro")
	var opts: Array = player.server_quest_view("ferreiro")["opcoes"]
	eq(opts.size(), 3, "duas escolhas e uma de sabor")
	player.server_quest_answer("ferreiro", opts[0][0])
	eq(Quests.state_of(player.stats.quests, "manivela_portao"), Quests.DONE, "concluída")
	check("manivela_goblins" in player.stats.story["flags"], "a escolha gravou a flag")
	eq(int(player.stats.story["rep"]["vila"]), 20)


func test_rastro_revela_uma_marca_por_vez_e_refaz_de_onde_parou() -> void:
	var t: Array = _tile()
	var pts: Array = [[t[0] + 4, t[1]], [t[0] + 8, t[1]], [t[0] + 12, t[1]]]
	_fake("t_rastro", [{"objetivo": "seguir_rastro", "pontos": pts, "texto_rastreador": "Siga"}])
	var marks: Array = Quests.visible_marks(player.stats.quests)
	eq(marks.size(), 1, "só a próxima marca aparece")
	eq(marks[0]["p"], [pts[0][0] + 0.5, pts[0][1] + 0.5])
	_go(pts[1])
	eq(int(player.stats.quests["t_rastro"]["count"]), 0, "pular a ordem não conta")
	_go(pts[0])
	_go(pts[1])
	eq(int(player.stats.quests["t_rastro"]["count"]), 2)
	var saved: Dictionary = Quests.sanitize_state(JSON.parse_string(JSON.stringify(
		Quests.pack_state(player.stats.quests, player.stats.story))))
	eq(int(saved["quests"]["t_rastro"]["count"]), 2, "relogar mantém onde parou")
	eq(Quests.visible_marks(saved["quests"])[0]["p"], [pts[2][0] + 0.5, pts[2][1] + 0.5], "a próxima é a 3ª")


func test_pista_some_so_para_quem_coletou() -> void:
	var t: Array = _tile()
	_fake("t_pista", [{"objetivo": "coletar_pista", "pontos": [t, [t[0] + 6, t[1]]], "texto_rastreador": "Examinar o amuleto"}])
	var other: Dictionary = player.stats.quests.duplicate(true)  # outro personagem com o mesmo passo
	eq(Quests.visible_marks(player.stats.quests).size(), 2)
	eq(player.server_quest_mark(), "")
	eq(Quests.visible_marks(player.stats.quests).size(), 1, "a coletada some")
	eq(player.server_quest_mark(), "nada", "não coleta duas vezes")
	eq(Quests.visible_marks(other).size(), 2, "para o outro continua lá")
	_go([t[0] + 6, t[1]])
	eq(player.server_quest_mark(), "")
	eq(int(player.stats.quests["t_pista"]["count"]), 2, "duas pistas, passo cumprido")
	check(Quests.is_complete(player.stats.quests, "t_pista", player.inventory.count))


func test_marca_sem_o_passo_nao_aparece() -> void:
	var t: Array = _tile()
	_fake("t_pista2", [{"objetivo": "falar", "alvo": "guarda"},
		{"objetivo": "coletar_pista", "pontos": [t], "texto_rastreador": "Examinar"}])
	eq(Quests.visible_marks(player.stats.quests).size(), 0, "passo ainda não chegou")
	eq(player.server_quest_mark(), "nada")


func test_oficio_conta_so_o_alvo_e_so_a_noite() -> void:
	_fake("t_truta", [{"objetivo": "oficio", "alvo": "peixe_truta", "quantidade": 2, "noite": true, "texto_rastreador": "Truta à noite"}])
	Quests.on_craft(player.stats.quests, "peixe_truta", false)
	eq(int(player.stats.quests["t_truta"]["count"]), 0, "de dia não conta")
	Quests.on_craft(player.stats.quests, "peixe_lambari", true)
	eq(int(player.stats.quests["t_truta"]["count"]), 0, "outro peixe não conta")
	Quests.on_craft(player.stats.quests, "peixe_truta", true)
	Quests.on_craft(player.stats.quests, "peixe_truta", true)
	check(Quests.is_complete(player.stats.quests, "t_truta", player.inventory.count), "2 trutas à noite")
	eq(Quests.tracker_line(player.stats.quests, "t_truta", player.inventory.count), "Teste: Truta à noite 2/2")


func test_estar_a_noite_so_cumpre_na_noite() -> void:
	var t: Array = _tile()
	_fake("t_noite", [{"objetivo": "estar_a_noite", "pontos": [t], "texto_rastreador": "Vigie"},
		{"objetivo": "falar", "alvo": "ferreiro"}])
	Quests.on_reach(player.stats.quests, player.position, false)
	eq(int(player.stats.quests["t_noite"]["passo"]), 0, "de dia, nada")
	Quests.on_reach(player.stats.quests, player.position + Vector3(20, 0, 0), true)
	eq(int(player.stats.quests["t_noite"]["passo"]), 0, "longe do marco, nada")
	Quests.on_reach(player.stats.quests, player.position, true)
	eq(int(player.stats.quests["t_noite"]["passo"]), 1, "no marco, à noite")


func test_escolher_no_meio_da_cadeia_avanca_o_passo() -> void:
	_fake("t_escolha", [{"objetivo": "escolher", "alvo": "guarda", "texto_rastreador": "Responda ao guarda"},
		{"objetivo": "falar", "alvo": "ferreiro", "texto_rastreador": "Volte ao Bruno"}],
		{"0": [{"texto": "Sim", "tipo": "escolha", "define_flags": ["t_sim"]}, {"texto": "Não", "tipo": "escolha"}]})
	player._publish_state()
	check("guarda" in player.state["missao_npc"], "o guarda tem o que perguntar")
	_near("guarda")
	var opts: Array = player.server_quest_view("guarda")["opcoes"]
	eq(opts.map(func(o: Array) -> String: return o[1]), ["Sim", "Não"])
	player.server_quest_answer("guarda", opts[0][0])
	eq(int(player.stats.quests["t_escolha"]["passo"]), 1, "avançou")
	eq(Quests.state_of(player.stats.quests, "t_escolha"), Quests.ACTIVE, "não terminou a missão")
	check("t_sim" in player.stats.story["flags"])
