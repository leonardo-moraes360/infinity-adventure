extends TestCase
## Barks e seleção de fala (story npcs/002; npcs §3.3, §3.4, §4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_prioridade_maior_ganha() -> void:
	var lines: Array = [{"texto": "a", "cond": {}, "prio": 0}, {"texto": "b", "cond": {"nascimento": "graca"}, "prio": 2}]
	eq(NpcLines.pick(lines, {"nascimento": "graca"}, [], _rng(1)), "b")
	eq(NpcLines.pick(lines, {"nascimento": "sem_graca"}, [], _rng(1)), "a")
	eq(NpcLines.pick([{"texto": "x", "cond": {"capitulo": 3}}], {"capitulo": 0}, [], _rng(1), "genérica"), "genérica")


func test_nao_repete_nas_3_ultimas() -> void:
	var lines: Array = []
	for t: String in ["a", "b", "c", "d", "e"]:
		lines.append({"texto": t, "cond": {}, "peso": 1})
	var heard: Array = []
	var rng := _rng(4)
	for i: int in 30:
		var t: String = NpcLines.pick(lines, {}, heard, rng)
		check(not t in heard.slice(maxi(0, heard.size() - 3)), "não repete '%s' nas 3 últimas" % t)
		heard.append(t)


func test_fala_nova_por_flag_so_por_dados() -> void:
	var lines: Array = [{"texto": "comum", "cond": {}, "prio": 0},
		{"texto": "Você ouviu o coração do Mestre.", "cond": {"flags": ["coracao_mestre"]}, "prio": 3}]
	eq(NpcLines.pick(lines, {"flags": ["coracao_mestre"]}, [], _rng(2)), "Você ouviu o coração do Mestre.")
	eq(NpcLines.pick(lines, {"flags": []}, [], _rng(2)), "comum")


func test_nenhuma_fala_com_palavra_proibida() -> void:
	for k: String in Villager.KIND_IDS:
		var d: Dictionary = Villager.profile(k)
		var texts: Array = (d.get("falas", []) as Array).duplicate()
		for b: Dictionary in d.get("barks", []):
			texts.append(b["texto"])
		for t: Variant in texts:
			check(String(t).length() <= 120, "%s: fala curta" % k)
			var words: PackedStringArray = String(t).to_lower().replace(".", " ").replace(",", " ").replace("!", " ").replace("?", " ").split(" ", false)
			for bad: String in ["engenharia", "física", "ciência"]:
				check(not bad in words, "%s: sem a palavra '%s'" % [k, bad])  # "paciência" não conta
		for b: Dictionary in d.get("barks", []):
			check(String(b["texto"]).length() <= NpcLines.BARK_MAX, "%s: bark até 70 caracteres" % k)


func test_marta_fala_diferente_para_exposto_e_com_graca() -> void:
	var lines: Array = Villager.profile("camponesa")["barks"]
	var exposto: String = NpcLines.pick(lines, {"nascimento": "sem_graca", "exposicao": "exposto", "rep_faixa": {"vila": "conhecido"}}, [], _rng(3))
	var graca: String = NpcLines.pick(lines, {"nascimento": "graca", "exposicao": "estavel", "rep_faixa": {"vila": "estranho"}}, [], _rng(3))
	check(exposto != graca, "barks diferentes: '%s' × '%s'" % [exposto, graca])


func test_quatro_npcs_em_20_s_no_maximo_2_barks() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	var vs: Array = []
	for v: Villager in world.villagers.get_children():
		v.set_physics_process(false)
		if vs.size() < 4 and not Villager.profile(v.kind).get("barks", []).is_empty():
			v.position = player.position + Vector3(vs.size() * 0.8, 0, 1.0)
			v._bark_cd = 0.0
			vs.append(v)
	var barks: int = 0
	var now: float = 1000.0
	for i: int in 400:  # 20 s a 20 Hz
		now += 0.05
		for v: Villager in vs:
			barks += v.tick_barks(0.05, now)
	check(barks >= 1 and barks <= 2, "barks de proximidade em 20 s: %d" % barks)
	world.queue_free()
	await frames(1)
	Session.stop_server()
