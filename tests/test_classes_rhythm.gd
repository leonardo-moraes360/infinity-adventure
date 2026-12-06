extends TestCase
## Ritmo por nascimento e cadência da arma (stories classes/001–002; classes §3.1, §3.4,
## §4 F1–F3, F9, §8).

const DT: float = 0.05


func _stats(class_id: int) -> CharacterStats:
	var s := CharacterStats.new()
	s.class_id = class_id
	s.level = 1
	s.refill()
	s.tick(0.0)  # fixa o valor de partida
	return s


func _run(s: CharacterStats, seconds: float, climate: Dictionary = {}) -> void:
	for i: int in roundi(seconds / DT):
		s.tick(DT, true, climate)


func test_rajada_de_10_golpes_e_respiro() -> void:
	var s: CharacterStats = _stats(GameClasses.Id.VAGANTE)
	eq(s.stamina, 60.0)
	for i: int in 7:  # 7 básicos a cada 0,45 s: a estamina não volta no meio
		check(s.attack_block_reason() in ["", "cooldown"], "golpe %d" % i)
		s.spend_attack()
		s.attack_cooldown = 0.0
		_run(s, 0.45 - DT)
		s.tick(DT * 0.0)
	check(s.stamina < 8.0, "esvaziou em 7 golpes (%.1f)" % s.stamina)
	s.stamina = 0.0
	s.tick(0.0)
	_run(s, 6.9)
	eq(s.stamina, 60.0, "volta a 60 em ≤ 7,0 s (0,85 + 60/10)")


func test_exausto_ao_zerar() -> void:
	var s: CharacterStats = _stats(GameClasses.Id.VAGANTE)
	s.stamina = 3.0
	s.tick(0.0)
	s.stamina = 0.0
	s.tick(DT)
	check(s.is_exhausted(), "Exausto")
	check(s.free_basic, "próximo básico sem custo")
	eq(s.attack_block_reason(), "", "pode atacar mesmo sem estamina")
	s.spend_attack()
	check(not s.free_basic, "gastou o grátis")
	_run(s, 1.5)
	check(not s.is_exhausted(), "dura 1,5 s")


func test_fluxo_da_mana_com_calma() -> void:
	var s: CharacterStats = _stats(GameClasses.Id.VAGANTE_GRACA)
	s.mana = 10.0
	s.tick(0.0)
	s.mana = 5.0  # gastou
	s.tick(0.0)
	var m0: float = s.mana
	_run(s, 1.0)
	check(absf(s.mana - (m0 + 2.0)) < 0.2, "2/s antes da Calma (%.2f)" % (s.mana - m0))
	_run(s, 1.5)
	var m1: float = s.mana
	_run(s, 1.0)
	check(absf(s.mana - m1 - 6.5) < 0.2, "6,5/s em Calma (%.2f)" % (s.mana - m1))
	check(s.in_calm())


func test_basico_com_graca_custa_metade_com_mana_baixa() -> void:
	var s: CharacterStats = _stats(GameClasses.Id.VAGANTE_GRACA)
	eq(s.basic_cost(), 8.0)
	s.mana = s.max_mana() * 0.1
	eq(s.basic_cost(), 4.0)


func test_clima_no_recurso() -> void:
	var s: CharacterStats = _stats(GameClasses.Id.VAGANTE)
	s.stamina = 0.0
	s.tick(0.0)
	_run(s, 0.9)
	var a: float = s.stamina
	_run(s, 1.0, {"estamina": 0.9})
	check(absf(s.stamina - a - 9.0) < 0.2, "garoa: 9,0/s (%.2f)" % (s.stamina - a))
	var b: float = s.stamina
	_run(s, 1.0, {"estamina": 0.5})
	check(absf(s.stamina - b - 8.0) < 0.2, "nunca abaixo de ×0,8 (%.2f)" % (s.stamina - b))


func test_cadencia_da_arma() -> void:
	eq(Combat.cadence("machado"), 1.2)
	check(is_equal_approx(Combat.weapon_factor(Combat.cadence("machado")), 1.08), "machado: dano ×1,08")
	check(is_equal_approx(Combat.weapon_factor(Combat.cadence("adagas")), 0.9), "adagas: ×0,9")
	var s: CharacterStats = _stats(GameClasses.Id.GUERREIRO)
	s.spend_attack(Combat.cadence("machado"))
	check(is_equal_approx(s.attack_cooldown, 0.52 * 1.2), "recarga = classe × 1,2")


func test_ataque_por_classe_f9() -> void:
	var want: Dictionary = {GameClasses.Id.VAGANTE: 22, GameClasses.Id.GUERREIRO: 33, GameClasses.Id.ARQUEIRO: 29,
		GameClasses.Id.MAGO: 44, GameClasses.Id.CURADOR: 37, GameClasses.Id.INVOCADOR: 40}
	for id: int in want:
		eq(GameClasses.attack(id, 15), want[id], "ataque no 15 de %s" % GameClasses.display_name(id))
	eq(GameClasses.get_def(GameClasses.Id.VAGANTE_GRACA)["cooldown"], 0.55)


func test_rolamento_em_exausto_sai_sem_custo_com_recarga_cheia() -> void:
	Session.start_server(":memory:")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	player.stats.level = 3
	player.server_skill_up("rolamento")
	player.server_skill_up("rolamento")  # rank 2: recarga reduzida normalmente
	player.stats.stamina = 1.0
	player.stats.tick(0.0)
	player.stats.stamina = 0.0
	player.stats.tick(0.01)
	check(player.stats.is_exhausted(), "Exausto")
	player.server_skill_up("golpe_firme")
	eq(player.server_cast(player.stats.skill_bar.find("golpe_firme"), Vector2(1, 0)), "Exausto.", "skill de estamina travada")
	eq(player.server_cast(player.stats.skill_bar.find("rolamento"), Vector2(-1, 0)), "", "Rolamento sai")
	eq(player.stats.stamina, 0.0, "sem custo")
	eq(player.stats.skill_cooldowns["rolamento"], float(Skills.DEFS["rolamento"]["cooldown"]), "recarga cheia (sem o desconto do rank)")
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_transbordar_com_carga_cheia() -> void:
	# Lâmina carregada (circuito de golpe) com a Carga cheia: +25% no dano.
	Session.start_server(":memory:")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	var w: Wolf = tree.get_nodes_in_group("wolves")[0]
	w.set_physics_process(false)
	w.position = player.position + Vector3(1, 0, 0)
	player.server_give_item("circuito_lamina", 1)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "circuito_lamina":
			player.server_use_item(i)
	var bar: int = player.stats.skill_bar.find("circuito_lamina")
	check(bar >= 0, "circuito encaixado")
	var dmg: Array[int] = []
	for full: bool in [false, true]:
		w.hp = 999
		w.status = StatusEffects.new()
		player.stats.skill_cooldowns.clear()
		player.stats.charge = float(player.stats.max_charge()) if full else 60.0
		player.server_cast(bar, Vector2(1, 0))
		act(player)
		dmg.append(999 - w.hp)
	check(dmg[1] > dmg[0], "com a Carga cheia bate mais (%d × %d)" % dmg)
	world.queue_free()
	await frames(1)
	Session.stop_server()
