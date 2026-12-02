extends TestCase
## Fluxo completo no servidor, sem rede (peer offline = servidor local):
## nascer na vila, ir à floresta, matar lobo, ganhar XP, usar poção, evoluir.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	World.force_visuals = true  # exercita também o código de desenho
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)


func after_each() -> void:
	world.queue_free()
	World.force_visuals = false
	await frames(1)


func test_mundo_cria_jogador_e_lobos() -> void:
	check(player != null, "jogador local criado")
	eq(tree.get_nodes_in_group("wolves").size(), WorldLayout.wolf_dens().size(), "lobos")
	eq(player.state["class_id"], GameClasses.Id.VAGANTE)
	check(player.position.distance_to(WorldLayout.spawn_point()) < 1.5, "nasce na praça")


func test_movimento_respeita_colisao() -> void:
	player.position = WorldLayout.spawn_point()
	var start: Vector3 = player.position
	player.rpc_input.rpc_id(1, Vector2.RIGHT)
	await frames(30)
	player.rpc_input.rpc_id(1, Vector2.ZERO)
	check(player.position.distance_to(start) > 1.0, "andou")
	check(WorldLayout.is_walkable(player.position), "posição válida")
	eq(player.facing, Player.Facing.RIGHT)


func test_matar_lobo_da_xp() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(0.8, 0, 0)
	var hits: int = 0
	while not wolf.is_dead() and hits < 20:
		player.stats.attack_cooldown = 0
		player.stats.stamina = player.stats.max_stamina()
		eq(player.server_attack(), "", "ataque %d" % hits)
		hits += 1
	check(wolf.is_dead(), "lobo morreu")
	eq(hits, ceili(float(Wolf.MAX_HP) / GameClasses.attack(GameClasses.Id.VAGANTE, 1)), "golpes")
	eq(player.stats.xp, wolf.xp_reward, "xp")
	await frames(1)
	eq(player.state["xp"], wolf.xp_reward, "estado replicável atualizado")
	player.stats.attack_cooldown = 0
	eq(player.server_attack(), "Nenhum alvo ao alcance.", "lobo morto não é alvo")


func test_lobo_ataca_quem_chega_perto() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(0.6, 0, 0)
	var hp: float = player.stats.hp
	await frames(10)
	check(player.stats.hp < hp, "levou dano do lobo")


func test_morte_volta_para_vila() -> void:
	player.position = WorldLayout.wolf_dens()[0]
	player.server_take_damage(9999)
	check(player.is_dead() or player.stats.is_dead(), "caiu")
	for i: int in ceili(Player.RESPAWN_TIME * 60) + 10:
		await tree.physics_frame
	check(not player.stats.is_dead(), "renasceu")
	check(player.position.distance_to(WorldLayout.spawn_point()) < 0.1, "na vila")


func test_pocao_pelo_rpc() -> void:
	player.server_take_damage(60)
	var before: float = player.stats.hp
	player.rpc_use_potion.rpc_id(1, Items.Potion.VIDA)
	check(player.stats.hp >= before + 49, "curou")
	await frames(1)
	eq(player.state["potions"][Items.Potion.VIDA], Items.STARTING_POTIONS - 1)


func test_evolucao_com_o_mestre() -> void:
	var messages: Array[String] = []
	player.notified.connect(func(t: String) -> void: messages.append(t))
	player.position = WorldLayout.wolf_dens()[0]
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "longe", "longe do mestre")
	player.position = WorldLayout.mestre_position() + Vector3(0, 0, 1)
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "Volte quando chegar ao nível 10.")
	player.server_grant_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	eq(player.stats.level, Progression.EVOLUTION_LEVEL)
	check(messages.any(func(m: String) -> bool: return m.contains("Mestre de Classes")), "avisou da evolução")
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "")
	eq(player.state["class_id"], GameClasses.Id.ARQUEIRO)
	eq(player.state["max_mana"], 0, "arqueiro sem mana")


func test_curador_cura_ao_atacar_e_gasta_mana() -> void:
	player.stats.class_id = GameClasses.Id.CURADOR
	player.stats.refill()
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(3, 0, 0)
	player.stats.take_damage(20)
	var hp: float = player.stats.hp
	var mana: float = player.stats.mana
	eq(player.server_attack(), "")
	check(player.stats.hp > hp, "curou")
	eq(player.stats.mana, mana - 8.0, "gastou mana")
