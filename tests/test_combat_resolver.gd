extends TestCase
## CombatResolver em jogo (story combate/002): todo dano aplicado gera exatamente um
## HitEvent; o host do listen server recebe pelo hit_confirmed local.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_um_evento_por_dano_em_jogo() -> void:
	var player: Player = world.get_player(1)
	var got: Array[Dictionary] = []
	world.combat_feed.hit_confirmed.connect(func(e: Dictionary) -> void: got.append(e))
	var wolf: Wolf = tree.get_first_node_in_group("wolves")
	check(wolf != null, "há lobo no mapa de teste")
	var hp0: int = wolf.hp
	player.server_apply_hit(wolf, 5, {})
	eq(CombatResolver.mob_hits_player(wolf, player, 12) > 0, true, "mordida aplica")
	player._invuln_left = 1.0
	eq(CombatResolver.mob_hits_player(wolf, player, 12), 0, "invulnerável: sem dano")
	await frames(2)
	eq(got.size(), 2, "um evento por dano aplicado (invulnerável não gera)")
	if got.size() == 2:
		eq(got[0]["damage"], hp0 - wolf.hp, "dano do golpe")
		eq(got[0]["target_node"], wolf, "cliente resolve o alvo")
		eq(got[0]["kind"], HitEvent.Kind.BASICO)
		eq(got[1]["kind"], HitEvent.Kind.INIMIGO)
		eq(got[1]["target_node"], player)
		check(got[1].has("server_tick"), "lote leva o tick do servidor")
