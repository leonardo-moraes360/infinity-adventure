extends TestCase
## Fluxo completo no servidor, sem rede (peer offline = servidor local):
## nascer na vila, ir à floresta, matar lobo, ganhar XP, usar poção, evoluir.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Weather.forced = &"limpo"  # clima fixo: a percepção muda com o tempo real (teste instável)
	Session.start_server(":memory:")  # banco descartável; o jogador local entra como "solo"
	World.force_visuals = true  # exercita também o código de desenho
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	World.force_visuals = false
	await frames(1)
	Session.stop_server()


func test_mundo_cria_jogador_e_lobos() -> void:
	check(player != null, "jogador local criado")
	eq(tree.get_nodes_in_group("wolves").size(), WorldLayout.wolf_dens().size(), "lobos")
	eq(player.state["class_id"], GameClasses.Id.VAGANTE)
	check(player.position.distance_to(WorldLayout.spawn_point()) < 1.5, "nasce na praça")


func test_aldeoes_povoam_a_vila_e_andam() -> void:
	var all: Array[Node] = tree.get_nodes_in_group("villagers")
	var extra: int = Villager.KIND_IDS.filter(func(k: String) -> bool: return Villager.profile(k).has("nasce_em")).size()
	eq(all.size(), WorldLayout.villagers().size() + extra, "aldeões do mapa e os de lugar nomeado (bruxa)")
	player.position = WorldLayout.spawn_point() + Vector3(0, 0, 1)  # longe: aldeão não para
	var guard: Villager = null
	for v: Villager in all:
		if v.kind == "guarda":
			guard = v
	var start: Vector3 = guard.position
	guard._wait = 0.0
	guard._pick_target()
	await frames(60)
	check(guard.position.distance_to(start) > 0.3, "guarda patrulha")
	check(not guard.next_line().is_empty(), "fala")
	player.position = guard.position + Vector3(0.8, 0, 0)
	guard.hold()  # só o G para o NPC (npcs §3.2: quem passa perto não congela a vila)
	await frames(2)
	check(not guard.moving, "para quando o jogador aperta G")
	eq(world.nearest_villager(player.position, WorldLayout.VILLAGER_TALK_RADIUS), guard, "mais próximo")


## Tira os animais da lista de alvos (testes que medem só o lobo).
func _sem_animais() -> void:
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")


func _animal(sp: String) -> Animal:
	for a: Animal in tree.get_nodes_in_group("animals"):
		if a.species == sp:
			return a
	return null


func test_animais_nascem_na_floresta() -> void:
	eq(tree.get_nodes_in_group("animals").size(), WorldLayout.animals().size(), "animais")
	eq(tree.get_nodes_in_group("wolves").size(), WorldLayout.wolf_dens().size(), "lobos à parte")


func test_coelho_foge_e_da_xp() -> void:
	var c: Animal = _animal("coelho")
	player.position = c.position + Vector3(1.0, 0, 0)
	var d0: float = player.position.distance_to(c.position)
	await frames(30)
	check(player.position.distance_to(c.position) > d0 + 0.5, "fugiu")
	var xp0: int = player.stats.xp
	var golpes: int = 0
	while not c.is_dead() and golpes < 10:
		player.position = c.position + Vector3(0.5, 0, 0)
		player.stats.attack_cooldown = 0.0
		player.stats.stamina = player.stats.max_stamina()
		eq(player.server_attack(), "", "golpe")
		act(player)
		golpes += 1
	check(c.is_dead(), "coelho abatido")
	eq(player.stats.xp, xp0 + c.xp_reward, "xp do coelho (escalada no nível; bestiário §4)")


func test_javali_so_ataca_se_atacado() -> void:
	var j: Animal = _animal("javali")
	j.home = WorldLayout.cell_center(4, 10)  # longe dos lobos, para só o javali agir
	j.position = j.home
	player.position = j.position + Vector3(0.9, 0, 0)
	var hp0: int = player.stats.hp
	await frames(90)
	eq(player.stats.hp, hp0, "neutro não ataca")
	player.position = j.position + Vector3(0.9, 0, 0)
	player.stats.attack_cooldown = 0.0
	eq(player.server_attack(), "", "ataca o javali")
	act(player)
	check(j.hp < j.max_hp(), "javali levou dano")
	await frames(120)
	check(player.stats.hp < hp0, "javali revidou")


func test_urso_ataca_quem_chega_perto() -> void:
	var u: Animal = _animal("urso")
	u.home = WorldLayout.cell_center(4, 10)
	u.position = u.home
	player.position = u.position + Vector3(2.5, 0, 0)
	var hp0: int = player.stats.hp
	await frames(30)
	check(u.warning, "territorial: avisa antes (bestiário §3.1)")
	eq(player.stats.hp, hp0, "ainda não atacou no aviso")
	await frames(240)
	check(player.stats.hp < hp0, "urso atacou")


func test_movimento_respeita_colisao() -> void:
	player.position = WorldLayout.spawn_point()
	var start: Vector3 = player.position
	player.rpc_input.rpc_id(1, Vector2.RIGHT)
	await frames(30)
	player.rpc_input.rpc_id(1, Vector2.ZERO)
	check(player.position.distance_to(start) > 1.0, "andou")
	check(WorldLayout.is_walkable(player.position), "posição válida")
	eq(player.facing, Dir8.L)


func test_matar_lobo_da_xp() -> void:
	_sem_animais()  # só o lobo como alvo
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(0.8, 0, 0)
	var hits: int = 0
	while not wolf.is_dead() and hits < 20:
		player.stats.attack_cooldown = 0
		player.stats.stamina = player.stats.max_stamina()
		eq(player.server_attack(), "", "ataque %d" % hits)
		act(player)
		hits += 1
	check(wolf.is_dead(), "lobo morreu")
	var dmg: int = GameClasses.attack(GameClasses.Id.VAGANTE, 1) + Items.gear("porrete")["attack"]
	eq(hits, ceili(float(Wolf.MAX_HP) / dmg), "golpes com o porrete inicial")
	eq(player.stats.xp, wolf.xp_reward, "xp")
	await frames(1)
	eq(player.state["xp"], wolf.xp_reward, "estado replicável atualizado")
	player.stats.attack_cooldown = 0
	eq(player.server_attack(), "Nenhum alvo ao alcance.", "lobo morto não é alvo")


func test_lobo_ataca_quem_chega_perto() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(0.6, 0, 0)
	var hp: float = player.stats.hp
	await frames(Ticks.from_s(Wolf.WINDUP) + 10)  # a mordida tem preparo (bestiário §4)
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
	eq(player.inventory.count("pocao_vida"), Items.STARTING_POTIONS - 1, "gastou do inventário")
	var view_count: int = 0
	for it: Variant in player.inventory_view:
		if it != null and it[0] == "pocao_vida":
			view_count += int(it[1])
	eq(view_count, Items.STARTING_POTIONS - 1, "dono viu o inventário novo")


func test_evolucao_com_o_mestre() -> void:
	var messages: Array[String] = []
	player.notified.connect(func(t: String) -> void: messages.append(t))
	player.position = WorldLayout.wolf_dens()[0]
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "longe", "longe do mestre")
	player.position = WorldLayout.mestre_position() + Vector3(0, 0, 1)
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "Volte quando chegar ao nível 15.")
	player.server_grant_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	eq(player.stats.level, Progression.EVOLUTION_LEVEL)
	check(messages.any(func(m: String) -> bool: return m.contains("Mestre de Classes")), "avisou da evolução")
	player.stats.add_gold(Progression.EVOLUTION_PRICE)
	eq(player.server_evolve(GameClasses.Id.ARQUEIRO), "")
	eq(player.state["class_id"], GameClasses.Id.ARQUEIRO)
	eq(player.state["max_mana"], 0, "arqueiro sem mana")


func test_curador_guarda_graca_ao_atacar_e_gasta_mana() -> void:
	# Graça guardada (classes §3.3) substitui a cura no ataque.
	player.stats.class_id = GameClasses.Id.CURADOR
	player.stats.refill()
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	player.position = wolf.position + Vector3(3, 0, 0)
	player.stats.take_damage(20)
	var hp: float = player.stats.hp
	var mana: float = player.stats.mana
	eq(player.server_attack(), "")
	act(player)
	for i: int in 30:
		world.shots.step(1.0 / 60.0)
	eq(player.stats.mana, mana - float(GameClasses.get_def(GameClasses.Id.CURADOR)["cost"]), "gastou mana")
	check(player.stats.hp <= hp + 1.0, "não cura no ataque")
	eq(player.signature.graca, 1, "guardou 1 carga")