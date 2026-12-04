extends TestCase
## Balão, caixa e serviço (story npcs/003; npcs §3.3).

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


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _v(kind: String) -> Villager:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			v.set_physics_process(false)
			player.position = v.position + Vector3(0.5, 0, 0)
			return v
	return null


func test_lia_so_conversa_e_bruno_oferece_conserto() -> void:
	player.state["missao_npc"] = []  # sem missão para este jogador
	eq(player.npc_offers(_v("crianca")), [], "Lia: balão")
	eq(player.npc_offers(_v("ferreiro")), ["conserto"], "Bruno: caixa com conserto")


func test_missao_pendente_no_bruno_mostra_missao_e_conserto() -> void:
	var bruno: Villager = _v("ferreiro")
	player.state["missao_npc"] = ["ferreiro"]
	eq(player.npc_offers(bruno), ["conserto", "missao"])


func test_ilsa_nao_oferece_tratamento_a_quem_tem_graca() -> void:
	var ilsa: Villager = Villager.new()
	ilsa.kind = "curandeira"
	player.state["missao_npc"] = []
	player.stats.class_id = GameClasses.Id.VAGANTE
	eq(player.npc_offers(ilsa), ["tratamento"])
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	eq(player.npc_offers(ilsa), [], "com Graça a opção não aparece")
	ilsa.free()


func test_g_responde_ao_dono_e_segura_o_npc() -> void:
	var lia: Villager = _v("crianca")
	var got: Array = []
	player.npc_talked.connect(func(n: String, line: String, offers: Array) -> void: got.append([n, line, offers]))
	player.server_talk_villager(String(lia.name))
	eq(got.size(), 1, "o dono recebe a resposta")
	eq(got[0][2], [], "sem opções: balão")
	check(String(got[0][1]) != "", "com fala")
	check(lia._hold_left > 5.0, "o NPC para 6 s")


func test_conversa_nao_repete_em_3_seguidas() -> void:
	var lia: Villager = _v("crianca")
	var heard: Array = []
	for i: int in 9:
		var t: String = lia.talk_line(player)
		check(not t in heard.slice(maxi(0, heard.size() - 2)), "não repete '%s'" % t)
		heard.append(t)


func test_silhueta_de_fallback() -> void:
	check(NpcDialog.portrait("ninguem") != null, "sem retrato usa a silhueta")
