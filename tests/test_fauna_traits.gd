extends TestCase
## Traços de comportamento (story fauna/005; bestiário §3.1, §4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Weather.forced = &"limpo"  # clima fixo: a percepção muda com o tempo real (teste instável)
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player.position = Vector3(-200, 0, -200)
	for n: Node in tree.get_nodes_in_group("animals") + tree.get_nodes_in_group("wolves"):
		n.set_physics_process(false)
		(n as Node3D).position = Vector3(-300, 0, -300)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _sp(sp: String, i: int = 0) -> Node3D:
	var found: Array = tree.get_nodes_in_group("animals").filter(func(a: Node) -> bool: return a.species == sp)
	return found[i] if i < found.size() else null


func _put(n: Node3D, at: Vector3) -> void:
	n.position = at
	n.set("home", at)
	n.set("_target", null)


func test_alarme_e_manada() -> void:
	var base: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	var a: Node3D = _sp("coelho", 0)
	var b: Node3D = _sp("coelho", 1)
	var e: Node3D = _sp("esquilo", 0)
	_put(a, base)
	_put(b, base + Vector3(5, 0, 0))  # mesma manada (8 tiles), fora do alarme (6)
	_put(e, base + Vector3(0, 0, 4))  # presa com alarme a 4 tiles
	var n: int = FaunaTraits.alarm(a, player, 1.0, tree)
	check(n >= 2, "avisou %d" % n)
	eq(b.get("_target"), player, "manada foge junto")
	eq(e.get("_target"), player, "alarme pega a presa perto")


func test_presa_foge_de_predador() -> void:
	var c: Node3D = _sp("coelho", 0)
	var w: Wolf = tree.get_nodes_in_group("wolves")[0]
	var base: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	_put(c, base)
	w.position = base + Vector3(1.5, 0, 0)
	WorldClock._fixed = 0.52  # coelho acordado
	var start: Vector3 = c.position
	for i: int in 30:
		c._server_tick(1.0 / 60.0)
	WorldClock._fixed = 0.3
	check(c.position.distance_to(w.position) > start.distance_to(w.position), "fugiu do lobo")


func test_territorial_avisa_antes() -> void:
	var cobra: Node3D = _sp("cobra", 0)
	var base: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	_put(cobra, base)
	player.position = base + Vector3(1.5, 0, 0)
	cobra._server_tick(1.0 / 60.0)
	check(cobra.warning, "avisa")
	eq(cobra.get("_target"), null, "ainda não ataca")
	for i: int in 95:
		cobra._server_tick(1.0 / 60.0)
	eq(cobra.get("_target"), player, "quem ficou vira alvo depois de 1,5 s")


func test_matilha_divide_alvo_cerca_e_moral() -> void:
	var wolves: Array = tree.get_nodes_in_group("wolves")
	if wolves.size() < 2:
		return
	var a: Wolf = wolves[0]
	var b: Wolf = wolves[1]
	var base: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	for w: Wolf in [a, b]:
		w.set_meta("pack", 7)
		w.set_meta("pack_size", 4)
		w.position = base
		w.home = base
	a.set_meta("alfa", true)
	a._target = player
	player.position = base + Vector3(3, 0, 0)
	b._pick_target()
	eq(b._target, player, "matilha divide o alvo")
	var pa: Vector3 = FaunaTraits.encircle_point(a, player, Wolf.ATTACK_RANGE, tree)
	var pb: Vector3 = FaunaTraits.encircle_point(b, player, Wolf.ATTACK_RANGE, tree)
	check(pa.distance_to(pb) > 0.5, "cercam por ângulos diferentes")
	a.hp = 0  # alfa morre; restam 1 de 4
	check(FaunaTraits.pack_breaks(b, 1.0, tree), "vivos < 50% e sem alfa: recua")
	a.hp = 30
	b.position = base + Vector3(20, 0, 0)
	check(FaunaTraits.pack_breaks(b, 0.2, tree), "sozinho com < 25%: recua")


func test_predador_com_fome_caca_presa() -> void:
	var w: Wolf = tree.get_nodes_in_group("wolves")[0]
	var c: Node3D = _sp("coelho", 0)
	var base: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	w.position = base
	w.home = base
	_put(c, base + Vector3(0.8, 0, 0))
	c.set_physics_process(false)
	w._hunger_left = 0.0
	for i: int in 400:
		w._server_tick(1.0 / 60.0)
		if c.is_dead():
			break
	check(c.is_dead(), "caçou o coelho")
	check(w._eating_left > 0.0, "fica comendo")
