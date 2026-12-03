extends TestCase
## Marcador de área (story combate/005; habilidades §3.4, §8 Chuva de flechas): existe do
## lançamento até o tick do dano (±1 tick), some 0,15 s depois com clarão.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func test_chuva_de_flechas_marcador_ate_o_dano() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	world.shots.set_physics_process(false)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	var wolves: Array = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	var w: Wolf = wolves[0]
	w.position = player.position + Vector3(3, 0, 0)
	player.stats.class_id = GameClasses.Id.ARQUEIRO
	player.server_give_class_kit()
	player.stats.level = 26
	player.stats.refill()
	player.stats.rank_up("chuva_de_flechas")
	var slot: int = player.stats.skill_bar.find("chuva_de_flechas")
	eq(player.server_cast(slot, Vector2(3, 0)), "")
	var fx: Array = player._fx_state
	var delay: float = float(Skills.DEFS["chuva_de_flechas"]["delay"])
	eq(fx[1], "chuva_de_flechas")
	eq(float(fx[6]), delay, "marcador dura o delay")
	var expected: int = Ticks.from_s(delay)
	var hit_tick: int = -1
	for t: int in range(1, expected + 5):
		world.shots.step(1.0 / NetConfig.TICK_HZ)
		if w.hp < Wolf.MAX_HP:
			hit_tick = t
			break
	check(absi(hit_tick - expected) <= 1, "dano no tick %d (marcador até %d)" % [hit_tick, expected])
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_marcador_some_0_15_s_depois() -> void:
	check(is_equal_approx(SkillFx.marker_life(0.6), 0.75))
	var parent := Node3D.new()
	tree.root.add_child(parent)
	SkillFx.spawn(parent, "chuva_de_flechas", Vector3.ZERO, 2.0, 0.6)
	eq(parent.get_child_count(), 1, "marcador criado")
	var m: Node = parent.get_child(0)
	eq(float(m.get_meta("life")), 0.75)
	eq(((m as MeshInstance3D).mesh as CylinderMesh).top_radius, 2.0, "raio exato")
	parent.queue_free()
	await frames(1)
