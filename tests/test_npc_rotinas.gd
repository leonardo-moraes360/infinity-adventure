extends TestCase
## NPC em dados e rotinas (story npcs/001; npcs §3.1, §3.2).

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
	WorldClock._fixed = 0.3
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _villager(kind: String) -> Villager:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			v.set_physics_process(false)
			return v
	return null


func _tick(v: Villager, seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		v._server_tick(0.05)


func test_perfis_vem_dos_dados() -> void:
	for k: String in Villager.KIND_IDS:
		var d: Dictionary = Villager.profile(k)
		check(not d.is_empty(), "%s tem arquivo" % k)
		eq(d.get("voz", []).size(), 3, "%s: ficha de voz de 3 linhas" % k)
		for col: String in ["manha", "tarde", "noite", "madrugada"]:
			check(d.get("ancoras", {}).has(col), "%s: âncora de %s" % [k, col])
	eq(Villager.KINDS["ferreiro"][1], "Ferreiro Bruno")


func test_colunas_da_rotina() -> void:
	eq([Villager.routine_column(0.1), Villager.routine_column(0.3), Villager.routine_column(0.52),
		Villager.routine_column(0.6), Villager.routine_column(0.8), Villager.routine_column(0.97)],
		["manha", "tarde", "noite", "noite", "madrugada", "manha"])


func test_bruno_vai_da_forja_para_a_taverna_e_conserta_nos_dois() -> void:
	var bruno: Villager = _villager("ferreiro")
	if bruno == null:
		return
	WorldClock._fixed = 0.1
	_tick(bruno, 0.1)
	var forja: Vector3 = bruno.anchor_point("manha")
	_tick(bruno, 40.0)
	check(bruno.position.distance_to(forja) < 2.5, "de manhã na forja")
	WorldClock._fixed = 0.6
	var taverna: Vector3 = bruno.anchor_point("noite")
	_tick(bruno, 60.0)
	check(bruno.position.distance_to(taverna) < 2.5, "à noite na taverna (%.1f m)" % bruno.position.distance_to(taverna))
	player.position = bruno.position + Vector3(0.5, 0, 0)
	check(player.near_blacksmith(), "conserto atende na taverna")


func test_jogadores_parados_nao_congelam_a_vila() -> void:
	var lia: Villager = _villager("crianca")
	if lia == null:
		return
	for w: Node in tree.get_nodes_in_group("wolves") + tree.get_nodes_in_group("animals"):
		w.set_physics_process(false)  # os figurantes não são Player
	var crowd: Array[Node3D] = []
	for i: int in 10:
		var n := Node3D.new()
		n.add_to_group("players")
		n.position = lia.position + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		tree.root.add_child(n)
		crowd.append(n)
	var start: Vector3 = lia.position
	var moved: bool = false
	for i: int in 400:
		lia._server_tick(0.05)
		if lia.position.distance_to(start) > 0.3:
			moved = true
			break
	check(moved, "a Lia seguiu andando com 10 jogadores perto")
	for n: Node3D in crowd:
		n.free()


func test_g_segura_o_npc_seis_segundos() -> void:
	var lia: Villager = _villager("crianca")
	if lia == null:
		return
	lia.hold()
	var start: Vector3 = lia.position
	_tick(lia, 5.5)
	eq(lia.position, start, "parado enquanto o jogador conversa")
	check(not lia.moving)


## NPCs que faltam (story npcs/005; npcs §3.1).
func test_npcs_novos_tem_perfil_e_rodizio_de_passante() -> void:
	for k: String in ["herbolaria", "pescador", "carpinteiro", "viuva", "coveiro", "passante"]:
		check(Villager.KINDS.has(k), "%s em dados" % k)
	var v := Villager.new()
	v.kind = "passante"
	var a: String = v.passerby(0.0)["nome"]
	var b: String = v.passerby(2.0 * 86400.0)["nome"]
	var c: String = v.passerby(4.0 * 86400.0)["nome"]
	check(a != b and b != c and a != c, "troca a cada 2 dias: %s, %s, %s" % [a, b, c])
	eq(v.passerby(86400.0)["nome"], a, "no mesmo par de dias é o mesmo")
	v.free()
