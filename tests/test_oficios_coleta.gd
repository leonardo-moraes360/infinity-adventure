extends TestCase
## Coleta e pesca vivas (story oficios/001; oficios-e-producao §3.2, §4.2–4.5, §8 #4–8).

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
	player._gather_rng.seed = 4  # sem rendimento extra nem achado nas primeiras ações


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


## Põe o jogador num tile andável vizinho de um tile `ch` e devolve o tile da fonte.
func _stand_next_to(ch: String) -> Vector2i:
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			if WorldLayout.cell(x, z) != ch:
				continue
			for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var at := Vector3(x + n.x + 0.5, 0, z + n.y + 0.5)
				if WorldLayout.is_walkable(at) and Gathering.find_target(at) == Vector2i(x, z):
					at.y = WorldLayout.height_at(at)
					player.position = at
					return Vector2i(x, z)
	return Vector2i(-1, -1)


func test_tempo_por_nivel_e_ferramenta() -> void:
	check(absf(Gathering.duration(2.0, 1) - 2.0) < 0.01, "coleta 1: 2,0 s")
	check(absf(Gathering.duration(4.0, 1) - 4.0) < 0.02, "pesca 1: 4,0 s")
	check(absf(Gathering.duration(2.0, 100, "Obra-prima") - 1.19) <= 0.05, "coleta 100 com Obra-prima: 1,19 s")
	check(absf(Gathering.duration(4.0, 40, "Bom") - 3.34) < 0.01, "pesca 40, vara Boa: 3,34 s")


func test_ferramenta_feita_encurta_a_acao() -> void:
	_stand_next_to("O")
	player.inventory.add("machado_lenhador", 1, {"q": 99})
	eq(player.tool_grade("machado_lenhador"), "Obra-prima")
	eq(player.server_start_gather(), "")
	check(absf(float(player._gather["total"]) - 2.0 * 0.997 * 0.85) < 0.01, "−15% com Obra-prima")


func test_rendimento_medio_no_nivel_60() -> void:
	var rng: RandomNumberGenerator = _rng(60)
	var sum: int = 0
	for i: int in 10000:
		sum += Gathering.roll_yield(60, rng)
	check(absf(sum / 10000.0 - 1.30) <= 0.02, "média %.3f" % (sum / 10000.0))


func test_secundarios_do_carvalho_e_do_pinheiro() -> void:
	var rng: RandomNumberGenerator = _rng(3)
	var oak: Dictionary = Gathering.SOURCES["O"]
	var pine: Dictionary = Gathering.SOURCES["T"]
	var n: int = 0
	for i: int in 10000:
		n += int(Gathering.roll_secondary(oak, 2, rng) == "bolota")
	check(absf(n / 10000.0 - 0.3) < 0.02, "bolota ≈ 30%")
	for i: int in 200:
		eq(Gathering.roll_secondary(pine, 3, rng), "", "resina só na zona 4")
	var r: int = 0
	for i: int in 1000:
		r += int(Gathering.roll_secondary(pine, 4, rng) == "resina_pinheiro")
	check(r > 200 and r < 400, "resina na zona 4")


func test_achado_por_fonte_e_fisgada_triplica_o_graudo() -> void:
	check(is_equal_approx(Gathering.find_chance(50), 0.035))
	var rng: RandomNumberGenerator = _rng(9)
	var bush: Dictionary = Gathering.SOURCES["b"]
	var pine: Dictionary = Gathering.SOURCES["T"]
	var water: Dictionary = Gathering.SOURCES["~"]
	var f: Dictionary = {}
	while f.is_empty():
		f = Gathering.roll_find(bush, 2, 50, false, rng)
	eq(f["item"], "pena", "arbusto: ninho caído")
	f = {}
	while f.is_empty():
		f = Gathering.roll_find(pine, 4, 50, false, rng)
	eq(f["item"], "sucata_trincheira", "árvore da zona 4: estilhaço")
	var plain: int = 0
	var hooked: int = 0
	for i: int in 20000:
		plain += int(not Gathering.roll_find(water, 2, 50, false, rng).is_empty())
		hooked += int(not Gathering.roll_find(water, 2, 50, true, rng).is_empty())
	check(absf(plain / 20000.0 - 0.035) < 0.005, "graúdo ≈ 3,5%")
	check(absf(hooked / 20000.0 - 0.105) < 0.01, "com fisgada ≈ 10,5%")


func test_janela_da_fisgada_com_latencia() -> void:
	check(Gathering.hook_ok(2.0, 2.5, 0.0), "0,5 s depois, RTT 0: conta")
	check(not Gathering.hook_ok(2.0, 2.7, 0.0), "0,7 s, RTT 0: não conta")
	check(Gathering.hook_ok(2.0, 2.7, 200.0), "0,7 s, RTT 200 ms: conta")
	check(not Gathering.hook_ok(2.0, 1.9, 0.0), "antes da boia: não")
	check(not Gathering.hook_ok(2.0, 2.86, 2000.0), "tolerância trava em 0,25 s")


func test_fisgada_certa_da_mais_xp_e_errar_entrega_o_peixe() -> void:
	var water: Vector2i = _stand_next_to("~")
	player.server_give_item("vara_pesca", 1)
	player.rtt_override_ms = 0.0
	eq(player.server_start_gather(), "")
	player._gather["bite"] = 1.0
	player._tick_gather(0.5)
	check(not player.server_hook(), "G antes da boia não conta")
	eq(player.state.get("canal", []).size(), 2, "e não cancela")
	player._tick_gather(0.7)
	player._publish_state()
	check(player.state["fisgada"], "a boia afundou")
	check(player.server_hook(), "fisgou na janela")
	player._tick_gather(3.0)
	var fish: String = Gathering.item_at(water)
	check(player.inventory.count(fish) >= 1, "peixe entregue")
	eq(player.stats.crafts[Crafts.PESCA][1], 18, "XP +50%")
	# Errar: G fora da janela também entrega o peixe.
	eq(player.server_start_gather(), "")
	player._gather["bite"] = 1.0
	player._tick_gather(2.0)
	check(not player.server_hook(), "fora da janela")
	var before: int = player.inventory.count(fish)
	player._tick_gather(2.5)
	check(player.inventory.count(fish) > before, "errar não perde o peixe")


func test_peso_no_limite_nao_gasta_carga() -> void:
	var tree_tile: Vector2i = _stand_next_to("O")
	player.server_give_item("machado_lenhador", 1)
	player.inventory.add("pele_urso", 5)
	player.inventory.add("pele_urso", 5)
	while (player.inventory.weight() + player.equipment.weight() + 1.0) / player.max_carry() <= Inventory.LOAD_STUCK:
		if player.inventory.add("pele_urso", 1)["added"] == 0:
			break
	var g: Gathering = World.find(player).gathering
	var before: int = g.charges(tree_tile, player._now())
	if (player.inventory.weight() + player.equipment.weight() + 1.0) / player.max_carry() > Inventory.LOAD_STUCK:
		eq(player.server_start_gather(), "Sem espaço.", "peso no limite: recusa")
		eq(g.charges(tree_tile, player._now()), before, "carga intacta")
