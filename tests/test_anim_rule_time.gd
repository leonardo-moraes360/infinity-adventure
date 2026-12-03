extends TestCase
## A animação nunca muda tempo de regra (personagens §8.5, §8.6; habilidades §3.1 r5):
## com SpriteMotion ligado (visuais forçados), a mordida do lobo sai no mesmo tick.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func _bite_tick(visuals: bool) -> int:
	World.force_visuals = visuals
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.set_physics_process(false)
	for w: Wolf in tree.get_nodes_in_group("wolves"):
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.set_physics_process(false)
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(0.9, 0, 0)
	wolf.home = wolf.position
	var hp0: float = player.stats.hp
	var hit: int = -1
	for t: int in 60:
		wolf._server_tick(1.0 / NetConfig.TICK_HZ)
		player._server_tick(1.0 / NetConfig.TICK_HZ)
		if visuals and wolf.anim:
			wolf.anim.step(1.0 / NetConfig.TICK_HZ)
		if player.stats.hp < hp0:
			hit = t
			break
	var had_anim: bool = wolf.anim != null
	world.queue_free()
	await frames(1)
	Session.stop_server()
	World.force_visuals = false
	check(had_anim == visuals, "SpriteMotion %s" % ("ligado" if visuals else "desligado"))
	return hit


func test_mesmo_tick_com_e_sem_animacao() -> void:
	var without: int = await _bite_tick(false)
	var with: int = await _bite_tick(true)
	check(without > 0, "mordeu")
	eq(with, without, "mesmo tick de dano com e sem os efeitos")
