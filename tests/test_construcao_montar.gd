extends TestCase
## Montar, desmontar e bloquear o caminho (story acampamento/002; construcoes §3.6, §4.3, §5;
## critério 8; ADR 0007).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var spot: Vector2i


func before_each() -> void:
	var m: MapData = WorldLayout.data().duplicate(true)  # campo aberto fora da vila: dá para acampar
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
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0
	player.stats.crafts["construcao"] = [20, 0]
	spot = _find_spot()
	player.position = WorldLayout.cell_center(spot.x, spot.y + 1)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()
	WorldLayout.use(null)


## Um tile onde a fogueira pode ir (o mapa de teste não é o da região).
func _find_spot() -> Vector2i:
	var start: Vector3 = WorldLayout.spawn_point()
	for r: int in range(2, 40):
		for dx: int in range(-r, r + 1):
			var t := Vector2i(floori(start.x) + dx, floori(start.z) + r)
			player.position = WorldLayout.cell_center(t.x, t.y + 1)
			if WorldLayout.is_walkable(player.position) and PlacedRules.check("fogueira", t, player._build_ctx()) == "":
				return t
	check(false, "achar um lugar de teste")
	return Vector2i.ZERO


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._tick_gather(0.05)


func test_montar_gasta_so_ao_concluir_e_bloqueia_o_tile() -> void:
	player.inventory.add("madeira", 6)
	eq(player.server_build("fogueira", spot), "")
	_tick(2.9)
	eq(player.inventory.count("madeira"), 6, "material só sai ao concluir")
	_tick(0.2)
	eq(player.inventory.count("madeira"), 0)
	eq(world.placed.get_child_count(), 1, "a fogueira está no mundo")
	check(not WorldLayout.is_walkable(WorldLayout.cell_center(spot.x, spot.y)), "fogueira bloqueia o tile")
	check(Crafts.level_of(player.stats.crafts, Crafts.CONSTRUCAO) >= 20 and int(player.stats.crafts["construcao"][1]) > 0, "XP de construção")


func test_andar_ou_dano_cancela_sem_gastar() -> void:
	player.inventory.add("madeira", 6)
	player.server_build("fogueira", spot)
	_tick(1.0)
	player.moving = true
	_tick(0.1)
	player.moving = false
	eq(player.inventory.count("madeira"), 6, "andou: nada gasto (critério 8)")
	eq(world.placed.get_child_count(), 0)
	player.server_build("fogueira", spot)
	_tick(1.0)
	player.server_take_damage(1)
	_tick(3.0)
	eq(player.inventory.count("madeira"), 6, "dano: nada gasto")
	eq(world.placed.get_child_count(), 0)


func test_desmontar_so_o_dono_e_devolve_metade() -> void:
	player.inventory.add("madeira", 6)
	player.server_build("fogueira", spot)
	_tick(3.1)
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	other.position = player.position
	eq(other.server_take_down(), "dono", "só o dono desmonta")
	eq(player.server_take_down(), "")
	await frames(1)
	eq(world.placed.get_child_count(), 0)
	eq(player.inventory.count("madeira"), 3, "devolve 50%")
	check(WorldLayout.is_walkable(WorldLayout.cell_center(spot.x, spot.y)), "tile livre de novo")


func test_segundo_no_mesmo_lugar_nao_gasta() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	other._last_combat = -1000.0
	other.stats.crafts["construcao"] = [20, 0]
	other.position = player.position + Vector3(0.6, 0, 0)
	player.inventory.add("madeira", 6)
	other.inventory.add("madeira", 6)
	eq(player.server_build("fogueira", spot), "")
	eq(other.server_build("fogueira", spot), "", "os dois começam")
	_tick(3.1)
	for i: int in 62:
		other._tick_gather(0.05)
	eq(world.placed.get_child_count(), 1, "só uma estrutura")
	eq(other.inventory.count("madeira"), 6, "o segundo não gasta")


func test_repetir_no_mesmo_lugar_em_5_min_nao_da_xp() -> void:
	player.inventory.add("madeira", 12)
	player.server_build("fogueira", spot)
	_tick(3.1)
	var xp1: int = int(player.stats.crafts["construcao"][1])
	player.server_take_down()
	await frames(1)
	player.server_build("fogueira", spot)
	_tick(3.1)
	eq(int(player.stats.crafts["construcao"][1]), xp1, "sem XP na repetição (§4.3)")


func test_bichos_desviam() -> void:
	player.inventory.add("madeira", 6)
	player.server_build("fogueira", spot)
	_tick(3.1)
	var path: Array[Vector2i] = WorldLayout.find_path(WorldLayout.cell_center(spot.x - 2, spot.y), WorldLayout.cell_center(spot.x + 2, spot.y), 24)
	check(not path.is_empty(), "ainda há caminho")
	check(not spot in path, "o caminho contorna a fogueira")
