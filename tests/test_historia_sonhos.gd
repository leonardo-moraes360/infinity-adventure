extends TestCase
## Sonhos vazados (story arco/004; historia-e-progressao §3.6, §4; critério 3).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const FLORESTA: int = 3
const VILA: int = 1


func _story(chapter: int) -> Dictionary:
	var st: Dictionary = Quests.fresh_story()
	st["chapter"] = chapter
	return st


func test_limiar_segue_a_formula() -> void:
	eq([Dreams.threshold(1), Dreams.threshold(4), Dreams.threshold(6)], [25, 55, 75], "L1 + passo × (i − 1)")


func test_criterio_3_exposicao_40_na_floresta_a_noite_no_cap_2() -> void:
	var st: Dictionary = _story(2)
	var d: Dictionary = Dreams.next_dream(st, 40.0, FLORESTA, true, false)
	eq(d.get("id"), "1", "aparece o fragmento 1")
	Dreams.mark_seen(st, "1")
	var again: Dictionary = Dreams.next_dream(st, 40.0, FLORESTA, true, false)
	check(again.get("id") != "1", "o 1 não volta")
	check("sonho" in st["codex"], "o nome do sonho no códex")


func test_condicoes_que_barram() -> void:
	var st: Dictionary = _story(2)
	check(Dreams.next_dream(st, 40.0, FLORESTA, true, true).is_empty(), "com Graça não sonha")
	check(Dreams.next_dream(st, 40.0, FLORESTA, false, false).is_empty(), "de dia não")
	check(Dreams.next_dream(st, 40.0, VILA, true, false).is_empty(), "fora das zonas do arco não")
	check(Dreams.next_dream(st, 24.0, FLORESTA, true, false).is_empty(), "abaixo do limiar não")
	check(Dreams.next_dream(_story(1), 40.0, FLORESTA, true, false).is_empty(), "capítulo ainda não iniciado")


func test_morrer_de_proposito_da_no_maximo_6() -> void:
	var st: Dictionary = _story(4)
	var n: int = 0
	for i: int in 20:
		for zone: int in [2, 3, 4, 6]:
			var d: Dictionary = Dreams.next_dream(st, 100.0, zone, true, false)
			if not d.is_empty():
				Dreams.mark_seen(st, String(d["id"]))
				n += 1
	eq(n, 6, "cada fragmento uma vez")


func test_servidor_manda_o_sonho_ao_dono_uma_vez() -> void:
	var saved: float = WorldClock._fixed
	WorldClock._fixed = 0.7
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	var got: Array = []
	player.dreamed.connect(func(t: String, _s: float) -> void: got.append(t))
	player.stats.story["chapter"] = 2
	player.stats.exposure = 40.0
	var zone_tile: Vector2i = Vector2i(-1, -1)
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			if WorldLayout.zone(x, z) == FLORESTA:
				zone_tile = Vector2i(x, z)
				break
		if zone_tile.x >= 0:
			break
	if zone_tile.x < 0:
		check(false, "mapa de teste sem Floresta")
	else:
		player.position = WorldLayout.cell_center(zone_tile.x, zone_tile.y)
		check(not player.stats.has_grace(), "personagem de teste sem Graça")
		player._tick_dreams(5.0)
		eq(got.size(), 1, "um sonho")
		player._last_dream_at = -100000.0
		player._tick_dreams(5.0)
		check(got.size() == 1 or got[1] != got[0], "não repete o mesmo")
	WorldClock._fixed = saved
	world.queue_free()
	await frames(1)
	Session.stop_server()
