extends TestCase
## Animação cartum no motor (stories animacao/001–003; personagens-e-animacao §3.1, §3.2,
## §4, §8). SpriteMotion num sprite de teste, avançado à mão.

const DT: float = 1.0 / 60.0

var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	tree.root.add_child(root)


func after_each() -> void:
	root.queue_free()
	await frames(1)


func _make() -> SpriteMotion:
	var s := AnimatedSprite3D.new()
	s.sprite_frames = SpriteFrames.new()
	s.pixel_size = 1.0 / 32.0
	s.scale = Vector3(1, 1.2, 1)
	root.add_child(s)
	var m := SpriteMotion.new()
	s.add_child(m)
	return m


func _run(m: SpriteMotion, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		m.step(DT)


func test_respiracao_viva_e_fora_de_fase() -> void:
	var a: SpriteMotion = _make()
	var b: SpriteMotion = _make()
	a._phase = 0.0
	b._phase = PI * 0.5
	var scales: Dictionary = {}
	var same_phase: int = 0
	for i: int in 120:  # 2 s
		a.step(DT)
		b.step(DT)
		scales[snappedf(a._sprite.scale.y, 0.0001)] = true
		if is_equal_approx(a._sprite.scale.y, b._sprite.scale.y):
			same_phase += 1
	check(scales.size() > 3, "parado não fica com o mesmo quadro por 2 s")
	check(same_phase < 10, "dois aldeões não respiram em fase")
	check(a.max_squash_seen <= 0.0301 and a.max_stretch_seen <= 0.0301, "respiração na faixa sustentada")


func test_ritmo_do_passo_pela_velocidade() -> void:
	var m: SpriteMotion = _make()
	m._speed_jitter = 1.0
	m.walk_factor = 0.7  # Lento ou carga: 70% da velocidade
	m.step(DT)
	check(absf(m._sprite.speed_scale - 0.7) <= 0.07, "passos por metro constantes ±10%%: %.2f" % m._sprite.speed_scale)
	m.walk_factor = 3.0
	m.step(DT)
	check(is_equal_approx(m._sprite.speed_scale, 1.6), "teto")


func test_golpe_um_rebote_e_grade_de_px() -> void:
	var m: SpriteMotion = _make()
	m.profile.breath_px = 0.0
	m.strike(Vector3(1, 0, 0))
	var ps: float = m._sprite.pixel_size
	var ks: Array[float] = []
	for i: int in 90:
		m.step(DT)
		ks.append(m._k)
		var p: Vector3 = m._sprite.position
		for c: float in [p.x, p.y, p.z]:
			check(absf(c / ps - roundf(c / ps)) < 0.001, "px inteiro: %f" % c)
	# Rebotes visíveis: extremos depois do pico que passam de meio px de corpo.
	var visible_px: float = 0.5 / (m.profile.body_px * m.profile.stretch_max.y)
	var rebounds: int = 0
	for i: int in range(1, ks.size() - 1):
		var is_extreme: bool = (ks[i] < ks[i - 1] and ks[i] <= ks[i + 1]) or (ks[i] > ks[i - 1] and ks[i] >= ks[i + 1])
		if is_extreme and ks[i] < 0.0 and absf(ks[i]) >= visible_px:
			rebounds += 1
		elif is_extreme and ks[i] > 0.0 and i > 6 and absf(ks[i]) >= visible_px:
			rebounds += 1
	check(rebounds <= 1, "mola com um rebote visível só (%d)" % rebounds)
	check(m.max_stretch_seen <= 0.0801, "golpe na faixa de ação")


func test_preparo_segurado_cresce_ate_o_golpe() -> void:
	var m: SpriteMotion = _make()
	m.profile.breath_px = 0.0
	m.windup(0.45)
	_run(m, 0.2)
	var mid: float = m._sprite.scale.y
	_run(m, 0.25)
	check(m._sprite.scale.y < mid, "o agacha cresce até o bote")
	check(m._sprite.scale.y <= 1.2 * (1.0 - 0.079), "chega a ~8%% de squash: %.3f" % (m._sprite.scale.y / 1.2))
	_run(m, 0.3)
	check(m._sprite.scale.y < 1.2, "segura até o golpe (quem chama dispara strike)")
	m.strike(Vector3.ZERO)
	_run(m, 0.05)
	check(m._sprite.scale.y > 1.2, "stretch no golpe")
	m.cancel()
	m.step(DT)
	check(absf(m._sprite.scale.y - 1.2) < 0.01, "cancelar corta a pose na hora")


func test_hitstop_vibra_clareia_e_recua() -> void:
	var m: SpriteMotion = _make()
	m.profile.breath_px = 0.0
	m.hit_as_target(0.1, 2, Vector3(1, 0, 0), "1|5")
	m.step(DT)
	check(m.in_hitstop(), "congelado")
	eq(m._sprite.speed_scale, 0.0)
	check(m._sprite.modulate.r > 1.0, "clareia (não escurece)")
	var xs: Dictionary = {}
	for i: int in 4:
		m.step(DT)
		xs[snappedf(m._sprite.position.x, 0.001)] = true
	check(xs.size() >= 2, "vibra ±2 px no pesado")
	m.hit_as_target(0.05, 0, Vector3(1, 0, 0), "1|5")
	_run(m, 0.1)
	check(not m.in_hitstop(), "acabou")
	check(m._sprite.position.x > 0.0, "recuou para longe do golpe")
	_run(m, 1.0)
	check(absf(m._sprite.position.x) < 0.04, "voltou pela mola")
	check(m.max_squash_seen <= 0.1501 and m.max_stretch_seen <= 0.1001, "limites do cartum")


func test_rolamento_encerra_o_hitstop() -> void:
	var m: SpriteMotion = _make()
	m.hit_as_attacker(0.14, "a|1")
	m.step(DT)
	check(m.in_hitstop())
	m.end_hitstop()
	check(not m.in_hitstop(), "Rolamento corta na hora")


func test_morte_dura_mais_de_1_s_sem_girar() -> void:
	var m: SpriteMotion = _make()
	var done: Array[bool] = [false]
	m.death_finished.connect(func() -> void: done[0] = true)
	m.hit_as_target(0.1, 2, Vector3.RIGHT, "x|1")
	m.die()
	_run(m, 1.0)
	check(m.dying() and not done[0], "ainda morrendo depois de 1 s")
	_run(m, 0.5)
	check(done[0], "terminou")
	eq(m._sprite.rotation, Vector3.ZERO, "sem rotação do sprite")
	check(m.max_squash_seen <= 0.1501, "queda no limite de pico")


func test_pico_de_delta_sem_foco_nao_explode_posicao() -> void:
	var m: SpriteMotion = _make()
	m.profile.breath_px = 0.0
	m.strike(Vector3(1, 0, 0))
	m.step(DT)
	# Simula janela perdendo foco com picos altos de delta (0,3 s .. 2,5 s)
	for big_dt: float in [0.3, 0.5, 1.0, 2.5, 0.8]:
		m.step(big_dt)
		check(m._sprite.position.is_finite(), "posição finita após delta=%.1f" % big_dt)
		check(m._sprite.position.length() <= 1.0, "sprite não foge para o limite do mapa (%.3f)" % m._sprite.position.length())
	_run(m, 0.8)
	check(m._sprite.position.length() < 0.04, "volta suavemente para a origem (%.3f)" % m._sprite.position.length())


func test_cast_pulse_alonga_e_volta() -> void:
	var m: SpriteMotion = _make()
	m.profile.breath_px = 0.0
	m.cast_pulse()
	_run(m, 0.08)
	check(m._sprite.scale.y > 1.2, "pulso de conjuração alonga o sprite")
	_run(m, 0.8)
	check(absf(m._sprite.scale.y - 1.2) < 0.02, "volta ao normal após conjuração")


func test_servidor_sem_sprite_motion() -> void:
	Session.start_server(":memory:")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	eq(tree.root.find_children("*", "SpriteMotion", true, false).size(), 0, "headless: nenhum SpriteMotion")
	world.queue_free()
	await frames(1)
	Session.stop_server()
