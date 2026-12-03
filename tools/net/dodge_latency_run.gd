extends RefCounted
## Corpo de tools/net/dodge_latency.gd (carrega depois dos autoloads).

const TRIALS: int = 400
const ONE_WAY_MS: float = 100.0
const REACTION_MEAN: float = 0.24
const REACTION_SD: float = 0.05
const LOCK_MAX_S: float = 0.15

var tree: SceneTree


func run(t: SceneTree) -> void:
	tree = t
	Session.start_server(":memory:")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	t.root.add_child(world)
	for i: int in 3:
		await t.physics_frame
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	for w: Wolf in t.get_nodes_in_group("wolves"):
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	for a: Node in t.get_nodes_in_group("animals"):
		a.set_physics_process(false)
		a.position = Vector3(-120, 0, -120)
	var spot: Vector3 = player.position + Vector3(0.9, 0, 0)
	var wolf: Wolf = world.spawn_director._spawn_default("lobo", spot, spot)
	await t.physics_frame
	wolf.set_physics_process(false)
	player.stats.level = 3
	player.server_skill_up("rolamento")
	player.rtt_override_ms = ONE_WAY_MS * 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203
	var results: Dictionary = {}
	for locked: bool in [false, true]:
		var dodged: int = 0
		for trial: int in TRIALS:
			if _trial(player, wolf, rng, locked):
				dodged += 1
		results[locked] = 100.0 * dodged / TRIALS
	print("=== Esquiva × mordida do lobo (preparo %.2f s), %d ms de ida, %d tentativas ===" % [Wolf.WINDUP, int(ONE_WAY_MS), TRIALS])
	print("livre: %.1f%% · com trava até %.2f s: %.1f%% · média: %.1f%%" % [results[false], LOCK_MAX_S, results[true],
		(results[false] + results[true]) / 2.0])
	tree.quit(0)


func _tick(player: Player, wolf: Wolf) -> void:
	wolf._server_tick(1.0 / NetConfig.TICK_HZ)
	player._server_tick(1.0 / NetConfig.TICK_HZ)


## Uma mordida: devolve true se o Rolamento anulou.
func _trial(player: Player, wolf: Wolf, rng: RandomNumberGenerator, locked: bool) -> bool:
	player.motion.stop()
	player._invuln_left = 0.0
	player.position = WorldLayout.spawn_point()
	player.stats.refill()
	player.stats.skill_cooldowns.clear()
	player.dodge = DodgeHistory.new()
	wolf.attack.abort()
	wolf._attack_cd = 0.0
	wolf.position = player.position + Vector3(0.9, 0, 0)
	wolf.home = wolf.position
	wolf._target = player
	for i: int in 30:  # assenta o relógio e o histórico
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	var guard: int = 0
	while not wolf.attack.busy() and guard < 60:
		_tick(player, wolf)
		guard += 1
	var t0: int = player.actions.tick  # o servidor começou o preparo
	var one_way: int = Ticks.from_s(ONE_WAY_MS / 1000.0)
	var react: int = Ticks.from_s(maxf(0.05, rng.randfn(REACTION_MEAN, REACTION_SD)))
	var lock: int = Ticks.from_s(rng.randf() * LOCK_MAX_S) if locked else 0
	var view: int = t0 + react + lock  # tick do servidor que o cliente via ao apertar
	var arrive: int = t0 + one_way + react + lock + one_way
	var hp0: float = player.stats.hp
	var end: int = t0 + Ticks.from_s(Wolf.WINDUP) + Ticks.from_s(0.15) + 4
	while player.actions.tick < end:
		if player.actions.tick == arrive:
			player.last_view_tick = view
			player.server_cast(player.stats.skill_bar.find("rolamento"), Vector2(-1, 0))
		_tick(player, wolf)
	return player.stats.hp >= hp0 - 0.5
