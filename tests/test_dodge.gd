extends TestCase
## Esquiva compensada (story combate/006; ADR-0004 decisão 6; habilidades §3.1 regra 5d).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var wolf: Wolf


func _setup_world() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	for w: Wolf in tree.get_nodes_in_group("wolves"):
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.set_physics_process(false)
	wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(0.9, 0, 0)
	wolf.home = wolf.position
	player.stats.level = 3
	player.server_skill_up("rolamento")


func after_each() -> void:
	if world:
		world.queue_free()
		world = null
		await frames(1)
		Session.stop_server()


func _tick(n: int) -> void:
	for i: int in n:
		wolf._server_tick(1.0 / NetConfig.TICK_HZ)
		player._server_tick(1.0 / NetConfig.TICK_HZ)


func _roll_with_view(view_tick: int) -> void:
	player.last_view_tick = view_tick
	eq(player.server_cast(player.stats.skill_bar.find("rolamento"), Vector2(-1, 0)), "")


func test_limites_do_view_tick_e_de_w() -> void:
	eq(DodgeHistory.clamp_view(100, 1000), 1000 - Ticks.from_s(0.15), "mais velho que 150 ms: limitado")
	eq(DodgeHistory.clamp_view(2000, 1000), 1000, "do futuro: agora")
	eq(DodgeHistory.clamp_view(995, 1000), 995)
	eq(DodgeHistory.wait_ticks(40.0), Ticks.from_s(0.02) + 1, "RTT 40: ida 20 ms + 1 tick")
	eq(DodgeHistory.wait_ticks(400.0), Ticks.from_s(0.15), "RTT 400: teto de 150 ms")
	var h := DodgeHistory.new()
	for t: int in 20:
		h.record(t, Vector3(t, 0, 0), false)
	eq(h.pos_at(15), Vector3(15, 0, 0), "posição do histórico")
	eq(h.pos_at(2), Vector3(8, 0, 0), "mais velho que o histórico: o mais antigo guardado")


func test_rolamento_com_view_antes_de_e_anula() -> void:
	await _setup_world()
	player.rtt_override_ms = 200.0  # w = 6 ticks
	var hp0: float = player.stats.hp
	var events: Array[Dictionary] = []
	world.combat_feed.hit_confirmed.connect(func(e: Dictionary) -> void: events.append(e))
	_tick(1)  # lobo começa a preparar
	_tick(Ticks.from_s(Wolf.WINDUP))  # fim do preparo: E
	eq(player.dodge.pending_count(), 1, "mordida pendente")
	var e: int = player.actions.tick - 1
	_tick(3)  # o comando chega 3 ticks depois de E, mas o cliente via antes de E
	_roll_with_view(e - 2)
	_tick(Ticks.from_s(0.15))
	check(player.stats.hp >= hp0, "esquiva compensada: sem dano (%.1f)" % player.stats.hp)
	await frames(1)
	var dodged: Array = events.filter(func(x: Dictionary) -> bool: return int(x["flags"]) & HitEvent.FLAG_ESQUIVOU)
	eq(dodged.size(), 1, "evento com flags = esquivou")


func test_rolamento_com_view_depois_de_e_nao_anula() -> void:
	await _setup_world()
	player.rtt_override_ms = 200.0
	var hp0: float = player.stats.hp
	_tick(1 + Ticks.from_s(Wolf.WINDUP))
	var e: int = player.actions.tick - 1
	_tick(2)
	_roll_with_view(e + 1)
	_tick(Ticks.from_s(0.15))
	check(player.stats.hp < hp0, "viu depois do fim do preparo: leva")


func test_dano_aplicado_nao_volta() -> void:
	await _setup_world()
	player.rtt_override_ms = 40.0
	var hp0: float = player.stats.hp
	_tick(1 + Ticks.from_s(Wolf.WINDUP) + DodgeHistory.wait_ticks(40.0))
	var hp1: float = player.stats.hp
	check(hp1 < hp0, "aplicou depois de w")
	_roll_with_view(player.actions.tick - 10)
	_tick(5)
	check(player.stats.hp < hp1 + 1.0, "Rolamento atrasado não devolve vida (só a regeneração)")


func test_alcance_testado_com_a_posicao_em_e() -> void:
	await _setup_world()
	player.rtt_override_ms = 200.0
	var hp0: float = player.stats.hp
	_tick(Ticks.from_s(Wolf.WINDUP))  # um tick antes de E
	player.position = wolf.position + Vector3(Wolf.ATTACK_RANGE * 1.15 + 0.2, 0, 0)  # saiu antes de E
	_tick(1)
	eq(player.dodge.pending_count(), 0, "fora em E: nem fica pendente")
	_tick(Ticks.from_s(0.15))
	check(player.stats.hp >= hp0, "sem dano")


func test_golpe_do_jogador_no_lobo_nao_e_compensado() -> void:
	await _setup_world()
	var hp0: int = wolf.hp
	player.last_view_tick = player.actions.tick - 9
	player.stats.attack_cooldown = 0
	eq(player.server_attack(Vector2(1, 0)), "")
	check(wolf.hp < hp0, "aplica na hora, sem rebobinar o lobo")
