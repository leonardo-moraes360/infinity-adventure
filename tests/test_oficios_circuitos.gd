extends TestCase
## Circuitos na forja: desencaixar, estudar e montar (story oficios/006; oficios §3.6, §4.7, §5,
## §8 #12; D24).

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
	player._last_combat = -1000.0
	player.stats.gold = 100
	var p: Vector2 = Recipes.station_point("oficina")
	player.position = Vector3(p.x, 0.0, p.y)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		player._tick_gather(0.05)


func _smith(level: int = 100) -> void:
	player.stats.crafts["forja"] = [50, 0]
	Crafts.choose_branch(player.stats.crafts, "forja", "ferreiro_de_armas")
	player.stats.crafts["forja"] = [level, 0]


func _fit(id: String, q: int = -1) -> void:
	player.stats.skills[id] = 1
	player.stats.skill_bar[0] = id
	player.stats.circuit_quality[id] = {"q": q, "iso": false}


func _slot_of(def: String) -> int:
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == def:
			return i
	return -1


func test_chance_de_partir_no_servico_e_no_ferreiro() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var c: Dictionary = Crafts.fresh()
	var p: float = Recipes.p_break(c)
	var n: int = 0
	for i: int in 10000:
		n += int(rng.randf() < p)
	check(absf(n / 10000.0 - 0.10) <= 0.01, "serviço: 10%% ± 1 (%.3f)" % (n / 10000.0))
	_smith(100)
	p = Recipes.p_break(player.stats.crafts)
	n = 0
	for i: int in 10000:
		n += int(rng.randf() < p)
	check(absf(n / 10000.0 - 0.05) <= 0.01, "ferreiro 100: 5%% ± 1 (%.3f)" % (n / 10000.0))
	_smith(80)
	check(is_equal_approx(Recipes.p_break(player.stats.crafts), 0.07), "ferreiro 80: 7%")


func test_desencaixar_avisa_cobra_e_devolve_com_o_grau() -> void:
	_fit("circuito_lamina", 90)
	player._craft_rng.seed = 3  # sem quebra no primeiro sorteio
	eq(player.server_unfit_circuit("circuito_lamina"), "Desencaixar Lâmina carregada: 10% de partir, 30 de ouro. Confirme.")
	eq(int(player.stats.skills.get("circuito_lamina", 0)), 1, "o aviso não desencaixa")
	eq(player.server_unfit_circuit("circuito_lamina", true), "")
	check(not player.stats.skills.has("circuito_lamina"), "saiu do corpo")
	eq(player.stats.skill_bar[0], "", "a barra esvaziou")
	eq(player.stats.gold, 70, "taxa do serviço")
	var slot: int = _slot_of("circuito_lamina")
	if slot >= 0:
		eq(int(player.inventory.slots[slot]["data"]["q"]), 90, "volta com o grau")
	else:
		eq(player.inventory.count("sucata_trincheira"), 1, "ou partiu em sucata")


func test_circuito_partido_vira_sucata() -> void:
	_fit("circuito_vaso")
	var rng_seed: int = 0
	while true:  # acha uma semente em que o primeiro sorteio parte
		var r := RandomNumberGenerator.new()
		r.seed = rng_seed
		if r.randf() < 0.10:
			break
		rng_seed += 1
	player._craft_rng.seed = rng_seed
	eq(player.server_unfit_circuit("circuito_vaso", true), "")
	eq(player.inventory.count("circuito_vaso"), 0)
	eq(player.inventory.count("sucata_trincheira"), 1, "partiu: 1 sucata")


func test_ferreiro_de_armas_desencaixa_de_graca() -> void:
	_smith(60)
	_fit("circuito_descarga")
	eq(player.server_unfit_circuit("circuito_descarga", true), "")
	eq(player.stats.gold, 100)


func test_so_na_oficina() -> void:
	_fit("circuito_lamina")
	player.position += Vector3(40, 0, 0)
	eq(player.server_unfit_circuit("circuito_lamina", true), "Desencaixe na Oficina de circuitos.")


func test_estudar_aprende_o_molde_e_consome() -> void:
	player.inventory.add("circuito_vaso", 1)
	eq(player.server_study_circuit(_slot_of("circuito_vaso")), "Só o ferreiro de armas estuda circuitos.")
	_smith(55)
	eq(player.server_study_circuit(_slot_of("circuito_vaso")), "")
	eq(player.inventory.count("circuito_vaso"), 0, "consumido")
	check("circuito_vaso" in Crafts.molds(player.stats.crafts))
	var back: Dictionary = Crafts.sanitize(JSON.parse_string(JSON.stringify(player.stats.crafts)))
	check("circuito_vaso" in Crafts.molds(back), "o molde fica para sempre (grava)")


func test_montar_pede_molde_ramo_e_nivel() -> void:
	for pair: Array in [["cristal_corrente", 2], ["sucata_trincheira", 4], ["resina_pinheiro", 2]]:
		player.inventory.add(pair[0], pair[1])
	player.stats.crafts["forja"] = [50, 0]
	Crafts.choose_branch(player.stats.crafts, "forja", "armeiro")
	player.stats.crafts["forja"] = [60, 0]
	eq(player.server_craft("circuito_vaso"), "Só o ferreiro de armas faz isso.")
	player.stats.crafts = Crafts.fresh()
	_smith(53)
	eq(player.server_craft("circuito_vaso"), "Falta o molde: estude um circuito desse tipo.")
	player.stats.crafts[Crafts.MOLDS_KEY] = ["circuito_vaso", "circuito_lamina"]
	eq(player.server_craft("circuito_lamina"), "Precisa de Forja 55.")
	eq(player.server_craft("circuito_vaso"), "")
	_tick(8.1)
	var slot: int = _slot_of("circuito_vaso")
	check(slot >= 0, "circuito montado")
	check(player.inventory.slots[slot]["data"].has("q"), "rolou qualidade")
	eq(player.inventory.count("cristal_corrente"), 1, "acumulador gasto")
