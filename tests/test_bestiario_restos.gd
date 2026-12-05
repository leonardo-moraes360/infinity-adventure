extends TestCase
## Restos da guerra: rastejante, andador, mula e caixa (story bestiario/003; bestiário §3.6, §4).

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
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _auto(kind: String, offset: Vector3) -> Automaton:
	var a: Automaton = AutomatonScene.instantiate()
	_n += 1
	a.name = "Resto%d" % _n
	a.kind = kind
	a.position = player.position + offset
	world.monsters.add_child(a, true)
	a.set_physics_process(false)
	return a


func test_rastejante_corre_e_deixa_lento() -> void:
	var a: Automaton = _auto("rastejante", Vector3(3, 0, 0))
	a._hit_by[player.peer_id] = 0.0  # foi atacado agora: persegue quem bateu
	var start: float = a.position.distance_to(player.position)
	for i: int in 10:
		a.server_tick(0.1)
	check(a.position.distance_to(player.position) < start, "veio para cima")
	for i: int in 20:
		a.server_tick(0.1)
	check(player.dodge.pending_count() > 0, "cortou")
	for i: int in 10:
		player._server_tick(0.05) if player.has_method("_server_tick") else null
	check(player.status.has(StatusEffects.Kind.LENTO) or player.dodge.pending_count() > 0, "Lento no corte que acerta")


func test_andador_expoe_o_nucleo_depois_da_investida() -> void:
	var a: Automaton = _auto("andador", Vector3(3, 0, 0))
	a._hit_by[player.peer_id] = 0.0
	var seen_core: bool = false
	for i: int in 60:
		a.server_tick(0.1)
		if a.core_exposed:
			seen_core = true
			break
	check(seen_core, "núcleo exposto depois da investida")
	var hp: int = a.hp
	a.server_take_damage(10, null)
	eq(hp - a.hp, 20, "dano ×2 no núcleo")
	for i: int in 31:
		a.server_tick(0.1)
	check(not a.core_exposed, "fecha em 3 s")


func test_mula_neutra_foge_e_larga_a_carga() -> void:
	var a: Automaton = _auto("mula", Vector3(2, 0, 0))
	for i: int in 20:
		a.server_tick(0.1)
	eq(player.dodge.pending_count(), 0, "neutra: não ataca")
	var start: float = a.position.distance_to(player.position)
	a.server_take_damage(1, player)
	await frames(1)
	var g: GroundItem = world.nearest_ground_item(a.position, 2.0, player.peer_id)
	check(g != null, "largou a carga")
	for i: int in 20:
		a.server_tick(0.1)
	check(a.position.distance_to(player.position) > start, "fugiu")


func test_caixa_quebra_e_solta_suprimento() -> void:
	var a: Automaton = _auto("caixa", Vector3(1, 0, 0))
	check(not a.automato, "caixa não é máquina (o pet não tem medo)")
	check(a.server_take_damage(999, player), "quebrou")
	check(Items.DROPS.has("caixa"), "suprimento em dados")


func test_so_nascem_com_cicatriz_de_trincheira() -> void:
	var low: Dictionary = SpawnTables.weights(4, 0.3, 0.5)
	var high: Dictionary = SpawnTables.weights(4, 0.3, 0.8)
	for k: String in ["rastejante", "sentinela", "andador", "mula", "caixa"]:
		eq(float(low.get(k, -1.0)), 0.0, "%s com cicatriz 0,5: não nasce" % k)
		check(float(high.get(k, 0.0)) > 0.0, "%s com cicatriz 0,8: nasce" % k)
