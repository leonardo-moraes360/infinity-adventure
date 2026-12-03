extends TestCase
## Campo `action` e leitura no cliente (story combate/005; ADR-0004 decisões 3 e 5).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func _packed(seq: int, windup: int, client_seq: int = 0, flags: int = 0) -> PackedInt32Array:
	return PackedInt32Array([seq, Skills.CODE_BASIC, 1000, windup, 1, 13, 100, 0, client_seq, flags])


func test_cliente_le_inicio_e_cancelamento() -> void:
	var v := ActionView.new()
	eq(v.on_action(_packed(4, 7))["event"], "none", "primeira vez (entrou no meio): nada")
	var r: Dictionary = v.on_action(_packed(5, 7, 0, ActionRunner.FLAG_CLOSER))
	eq(r["event"], "start")
	check(is_equal_approx(r["fire_in"], 7.0 / NetConfig.TICK_HZ), "segura o preparo inteiro a partir de quando recebeu")
	eq(r["aim"], Vector2(1, 0))
	eq(v.on_action(_packed(5, 7, 0, ActionRunner.FLAG_CLOSER))["event"], "none", "sem mudança")
	eq(v.on_action(_packed(5, 7, 0, ActionRunner.FLAG_CLOSER | ActionRunner.FLAG_CANCELLED))["event"], "cancel")


func test_predicao_do_dono() -> void:
	var v := ActionView.new()
	v.on_action(_packed(1, 0))
	var cs: int = v.predict(10.0, 0.08)
	var r: Dictionary = v.on_action(_packed(2, 0, cs))
	eq(r["event"], "start")
	eq(r["predicted"], true, "mesmo client_seq: não reinicia")
	check(not v.prediction_failed(99.0), "confirmada: não corta")
	cs = v.predict(20.0, 0.08)
	check(not v.prediction_failed(20.17), "dentro de RTT + 100 ms")
	check(v.prediction_failed(20.19), "sem `action` em RTT + 100 ms: corta")
	v.predict(30.0, 0.1)
	check(v.refuse(), "cue de recusa corta")
	check(not v.refuse(), "uma vez só")


func test_fases_derivadas() -> void:
	var a: PackedInt32Array = _packed(1, 7)
	eq(ActionView.phase_at(a, 0), "windup")
	eq(ActionView.phase_at(a, 7), "active")
	eq(ActionView.phase_at(a, 8), "recover")
	eq(ActionView.phase_at(a, 21), "done")
	eq(ActionView.phase_at(_packed(1, 7, 0, ActionRunner.FLAG_CANCELLED), 0), "done")


func test_codigos_de_skill() -> void:
	for id: String in Skills.DEFS:
		eq(Skills.id_of(Skills.code(id)), id)
	eq(Skills.id_of(Skills.CODE_BASIC), "")


func test_servidor_publica_so_no_inicio_e_no_cancelamento() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	var w: Wolf = tree.get_first_node_in_group("wolves")
	w.set_physics_process(false)
	w.position = player.position + Vector3(1, 0, 0)
	eq(player.server_attack(Vector2(1, 0), 77), "")
	var a: PackedInt32Array = player.action
	eq(a[ActionView.CODE], Skills.CODE_BASIC)
	eq(a[ActionView.CLIENT_SEQ], 77, "client_seq volta no campo")
	eq(a[ActionView.START], player.actions.tick)
	for i: int in 30:
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	eq(player.action, a, "fases não mudam o campo")
	world.queue_free()
	await frames(1)
	Session.stop_server()
