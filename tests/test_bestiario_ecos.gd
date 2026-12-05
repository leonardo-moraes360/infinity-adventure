extends TestCase
## Ecos do Estilhaço e bichos Estilhaçados (story bestiario/004; bestiário §3.4, §3.7, §4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const AutomatonScene: PackedScene = preload("res://scenes/entities/automaton.tscn")

var world: World
var player: Player
var _n: int = 0


func before_each() -> void:
	Session.start_server(":memory:")
	Weather.forced = &"limpo"
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player.stats.class_id = GameClasses.Id.VAGANTE
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func after_each() -> void:
	Weather.forced = &""
	WorldClock._fixed = 0.3
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _wolf(variant_id: String, offset: Vector3) -> Wolf:
	var w: Wolf = World.WolfScene.instantiate()
	_n += 1
	w.name = "LoboEco%d" % _n
	w.position = player.position + offset
	w.home = w.position
	w.respawns = false
	world.monsters.add_child(w, true)
	w.set_physics_process(false)
	w.set_variant(variant_id)
	w.set_level(15)
	return w


func _auto(kind: String, offset: Vector3) -> Automaton:
	var a: Automaton = AutomatonScene.instantiate()
	_n += 1
	a.name = "Eco%d" % _n
	a.kind = kind
	a.position = player.position + offset
	world.monsters.add_child(a, true)
	a.set_physics_process(false)
	return a


func test_estilhacado_estoura_com_aviso_em_1_5_tiles() -> void:
	var w: Wolf = _wolf("lobo_estilhacado", Vector3(1.0, 0, 0))
	var far: Player = world.spawn_player(2)
	far.set_physics_process(false)
	far.position = w.position + Vector3(3, 0, 0)
	var hp_near: float = player.stats.hp
	var hp_far: float = far.stats.hp
	check(w.server_take_damage(99999, player), "caiu")
	check(w.bursting, "aviso do estouro")
	w._server_tick(0.5)
	eq(player.stats.hp, hp_near, "antes de 0,8 s, nada")
	w._server_tick(0.4)
	check(player.stats.hp < hp_near, "estourou em quem estava a 1 tile")
	eq(far.stats.hp, hp_far, "a 3 tiles, nada")


func test_eco_repete_o_padrao_e_volta_em_60_s() -> void:
	var a: Automaton = _auto("eco", Vector3(10, 0, 0))
	var home: Vector3 = a.home
	var xs: Array = []
	for i: int in 48:
		a.server_tick(0.1)
		xs.append(a.position.x - home.x)
	check(xs.max() > 2.5 and xs[-1] < xs.max(), "vai 3 m e volta")
	a.server_take_damage(9999, player)
	check(a.is_dead(), "dispersou")
	for i: int in 595:
		a.server_tick(0.1)
	check(a.is_dead(), "antes de 60 s, nada")
	for i: int in 10:
		a.server_tick(0.1)
	check(not a.is_dead(), "voltou")
	eq(a.hp, a.max_hp)


func test_enxame_atraido_forte_pela_carga() -> void:
	var a: Automaton = _auto("enxame", Vector3(9, 0, 0))
	player.stats.charge = 100.0
	eq(a._choose(), player, "sem Graça com Carga 100 a 9: puxado (5 + 8)")
	player.stats.charge = 0.0
	eq(a._choose(), null, "sem Carga a 9: não vê")
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	player.stats.charge = 100.0
	eq(a._choose(), null, "com Graça: Carga não conta")


func test_marcados_em_fila_para_leste_a_noite() -> void:
	WorldClock._fixed = 0.7
	var w: Wolf = _wolf("lobo_marcado", Vector3(-6, 0, 3))
	w.pilgrim = true
	var x0: float = w.position.x
	for i: int in 20:
		w._server_tick(0.1)
	check(w.position.x > x0 + 1.0, "andou para leste")
	eq(w._target, null, "sem atacar quem não bloqueia")
	player.position = w.position + Vector3(1.0, 0, 0)  # no caminho
	check(not w._tick_marked(0.1), "quem bloqueia: volta a ser lobo")
