extends TestCase
## Desgaste no clima, fogueira, lona e bancada (story acampamento/003; construcoes §3.6, §4.1,
## §4.2; critério 6).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	var m: MapData = WorldLayout.data().duplicate(true)  # campo aberto fora da vila
	var spawn: Vector3 = WorldLayout.spawn_point()
	m.zones.fill(3)
	m.cells.fill(".".unicode_at(0))
	m.heights.fill(0)
	m.stairs = {}
	m.ramps = {}
	m.cells[m.index(floori(spawn.x), floori(spawn.z))] = "@".unicode_at(0)
	WorldLayout.use(m)
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	world.camp_keeper.set_physics_process(false)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()
	WorldLayout.use(null)


func _place(kind: String, at: Vector2i) -> Placed:
	var p: Placed = World.PlacedScene.instantiate()
	p.name = "T_%s_%d_%d" % [kind, at.x, at.y]
	p.setup(kind, at, "J1", player.owner_key())
	world.placed.add_child(p, true)
	return p


func _run(seconds: int) -> void:
	for i: int in seconds:
		world.camp_keeper.tick(1.0, WorldClock.now())


func test_criterio_6_chuva_dura_metade_e_com_lona_a_base() -> void:
	Weather.forced = &"chuva"
	var open_fire: Placed = _place("fogueira", Vector2i(5, 5))
	var lona: Placed = _place("lona", Vector2i(20, 5))
	var covered: Placed = _place("fogueira", Vector2i(20, 5))  # debaixo da lona (centro livre)
	var base: float = float(PlacedRules.def_of("fogueira")["duracao_s"])
	_run(100)
	eq(open_fire.left_s, base - 200.0, "chuva: k 2")
	eq(covered.left_s, base - 100.0, "sob lona: k 1")
	eq(lona.left_s, float(PlacedRules.def_of("lona")["duracao_s"]) - 200.0, "a lona sofre a chuva")
	Weather.forced = &"garoa"
	var before: float = open_fire.left_s
	_run(10)
	eq(open_fire.left_s, before - 15.0, "garoa: k 1,5")


func test_desgaste_aos_25_porcento_e_some_ao_zerar() -> void:
	Weather.forced = &"limpo"
	var f: Placed = _place("fogueira", Vector2i(5, 5))
	f.left_s = float(PlacedRules.def_of("fogueira")["duracao_s"]) * 0.25 + 1.5
	_run(1)
	check(not f.worn)
	_run(1)
	check(f.worn, "25%: desgaste visível")
	f.left_s = 1.0
	_run(1)
	await frames(1)
	check(not is_instance_valid(f), "zerou: some")
	eq(world.placed.get_child_count(), 0)


func test_fogueira_dobra_a_regeneracao_fora_de_combate() -> void:
	Weather.forced = &"limpo"
	_place("fogueira", Vector2i(5, 5))
	player.position = Vector3(7.5, 0, 5.5)
	player.stats.hp = 10.0
	player._tick_campfire(1.0)
	eq(player.stats.hp, 10.0 + GameClasses.HP_REGEN, "a fogueira soma mais uma regeneração base (×2 no total)")
	player._last_combat = player._now()
	player._tick_campfire(1.0)
	eq(player.stats.hp, 10.0 + GameClasses.HP_REGEN, "com dano há menos de 5 s, não")
	player._last_combat = -1000.0
	player.position = Vector3(15.5, 0, 5.5)
	player._tick_campfire(1.0)
	eq(player.stats.hp, 10.0 + GameClasses.HP_REGEN, "longe, não")
	_place("fogueira", Vector2i(9, 5))
	player.position = Vector3(7.5, 0, 5.5)
	player._tick_campfire(1.0)
	eq(player.stats.hp, 10.0 + 2.0 * GameClasses.HP_REGEN, "duas fogueiras não acumulam")


func test_lona_abriga_da_chuva_no_combate_e_no_recurso() -> void:
	Weather.forced = &"chuva"
	_place("lona", Vector2i(20, 5))
	var under := Vector3(20.5, 0, 5.5)
	var out := Vector3(30.5, 0, 5.5)
	check(Weather.sheltered(under) and not Weather.sheltered(out))
	eq(Weather.felt_state(under, WorldClock.now()), &"limpo", "debaixo da lona a chuva não pega")
	eq(Weather.felt_state(out, WorldClock.now()), &"chuva")
	eq(Weather.resource_factors(under), Weather.data().get("recurso", {}).get("limpo", {}))


func test_bancada_conserta_ate_75_porcento() -> void:
	_place("bancada", Vector2i(5, 5))
	player.position = Vector3(6.0, 0, 6.5)
	var gear: Dictionary = Items.new_gear("porrete")
	var full: int = Items.max_durability_of(gear)
	gear["data"]["dur"] = 10
	player.inventory.slots[player.inventory.first_empty()] = gear
	player.stats.gold = 10000
	eq(player.server_field_repair(), "")
	eq(int(gear["data"]["dur"]), floori(full * 0.75), "até 75%")
	eq(player.server_field_repair(), "nada", "acima disso só no ferreiro")
