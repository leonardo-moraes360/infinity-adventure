extends TestCase
## Motion (ADR-0004 decisão 8; habilidades §3.1 regra 4, §3.3, §5, §8): passos por tick,
## para na parede devolvendo o restante, empurrão pela metade em controlado.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func before_each() -> void:
	# 64 × 64 de grama com uma parede de pinheiros em x = 10.
	var m := MapData.new()
	m.size = Vector2i(64, 64)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(64 * 64)
	m.cells.fill(".".unicode_at(0))
	for z: int in 64:
		m.cells[z * 64 + 10] = "T".unicode_at(0)
	WorldLayout.use(m)


func after_each() -> void:
	WorldLayout.use(null)


func test_passos_por_tick_e_metade_no_meio() -> void:
	var mo := Motion.new()
	var from := Vector3(2.5, 0, 5.5)
	mo.start(from, Vector3.RIGHT, 3.0, 11)
	var p: Vector3 = from
	for i: int in 5:
		p = mo.step(p)
	check(absf(p.x - from.x - 3.0 * 5.0 / 11.0) < 0.01, "5 de 11 passos: %.3f" % (p.x - from.x))
	for i: int in 6:
		p = mo.step(p)
	check(absf(p.x - from.x - 3.0) < 0.01, "chegou")
	check(not mo.active() and not mo.hit_wall)


func test_para_na_parede_e_devolve_o_restante() -> void:
	var mo := Motion.new()
	var from := Vector3(8.0, 0, 5.5)
	mo.start(from, Vector3.RIGHT, 3.0, 11)
	check(mo.hit_wall, "plano já sabe que bate")
	check(mo.remaining > 1.0, "sobrou %.2f m" % mo.remaining)
	var p: Vector3 = from
	while mo.active():
		p = mo.step(p)
		check(WorldLayout.is_walkable(p), "nunca em célula não andável (%.2f)" % p.x)
	check(p.x < 10.0, "não atravessou a parede")


func test_on_done_no_ultimo_passo() -> void:
	var mo := Motion.new()
	var done: Array[int] = [0]
	mo.start(Vector3(2.5, 0, 5.5), Vector3.BACK, 1.0, 3, func() -> void: done[0] += 1)
	var p := Vector3(2.5, 0, 5.5)
	p = mo.step(p)
	p = mo.step(p)
	eq(done[0], 0)
	p = mo.step(p)
	eq(done[0], 1, "chamou no 3º tick")


func test_teleporte_percorrido_sem_colisao_no_meio() -> void:
	var mo := Motion.new()
	mo.start_free(Vector3(8.5, 0, 5.5), Vector3(12.5, 0, 5.5), 11)
	var p := Vector3(8.5, 0, 5.5)
	var crossed: bool = false
	while mo.active():
		p = mo.step(p)
		crossed = crossed or (p.x > 9.9 and p.x < 11.0)
	check(crossed, "passou pela parede (o destino já era válido)")
	check(absf(p.x - 12.5) < 0.01)


func test_empurrao_no_lobo_metade_se_atordoado_e_parede() -> void:
	var world: World = WorldScene.instantiate()
	world.name = "World"
	tree.root.add_child(world)
	await frames(1)
	var w: Wolf = World.WolfScene.instantiate()
	w.name = "LoboTeste"
	w.position = Vector3(4.5, 0, 20.5)
	w.respawns = false
	world.monsters.add_child(w)
	await frames(1)
	var push: Dictionary = CombatResolver.push(w, Vector3.RIGHT, 1.12)
	eq(w.motion.active(), true)
	for i: int in Ticks.from_s(Combat.KNOCKBACK_S):
		w._server_tick(1.0 / NetConfig.TICK_HZ)
	check(absf(w.position.x - 4.5 - 1.12) < 0.02, "1,12 m em 0,12 s (%.3f)" % (w.position.x - 4.5))
	eq(push["wall"], false)
	w.position = Vector3(4.5, 0, 20.5)
	w.status.apply(StatusEffects.Kind.ATORDOADO, 2.0)
	CombatResolver.push(w, Vector3.RIGHT, 1.12)
	for i: int in Ticks.from_s(Combat.KNOCKBACK_S):
		w._server_tick(1.0 / NetConfig.TICK_HZ)
	check(absf(w.position.x - 4.5 - 0.56) < 0.02, "atordoado: metade (%.3f)" % (w.position.x - 4.5))
	w.status.remove(StatusEffects.Kind.ATORDOADO)
	w.position = Vector3(9.0, 0, 20.5)
	push = CombatResolver.push(w, Vector3.RIGHT, 1.12)
	eq(push["wall"], true, "bateu na parede")
	check(w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "vira Desequilibrado")
	for i: int in 10:
		w._server_tick(1.0 / NetConfig.TICK_HZ)
	check(WorldLayout.is_walkable(w.position) and w.position.x < 10.0, "parou na parede")
	world.queue_free()
	await frames(1)
