extends TestCase
## Exposição (a Queima) de quem nasceu sem Graça: ganho na morte, queda com o tempo,
## efeitos nos máximos, Queimado com histerese, tratamento por ouro e gravação.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func test_morte_sem_graca_soma_exposicao() -> void:
	var s := CharacterStats.new()
	eq(s.on_death(), Exposure.DEATH_GAIN)
	eq(s.exposure, Exposure.DEATH_GAIN)
	for i: int in 20:
		s.on_death()
	eq(s.exposure, Exposure.MAX, "não passa do máximo")


func test_com_graca_nao_acumula() -> void:
	var s := CharacterStats.new()
	s.choose_birth(true)
	eq(s.on_death(), 0.0)
	eq(s.exposure, 0.0)
	eq(s.to_dict()["graca"], true)


func test_exposicao_cai_com_o_tempo_vivo() -> void:
	var s := CharacterStats.new()
	s.on_death()
	s.tick(60.0)
	check(absf(s.exposure - (Exposure.DEATH_GAIN - 1.0)) < 0.001, "1 ponto por minuto")
	s.take_damage(9999)
	var before: float = s.exposure
	s.tick(60.0)
	eq(s.exposure, before, "caído não se recupera")


func test_exposto_perde_estamina_maxima() -> void:
	var s := CharacterStats.new()
	var full: int = s.max_stamina()
	s.exposure = Exposure.WEAKENED_AT - 0.5
	eq(s.max_stamina(), full, "abaixo do limite")
	s.on_death()
	eq(s.max_stamina(), floori(full * Exposure.WEAKENED_STAMINA))
	check(s.stamina <= s.max_stamina(), "estamina cortada ao novo máximo")


func test_queimado_entra_no_maximo_e_sai_abaixo_de_75() -> void:
	var s := CharacterStats.new()
	var full_hp: int = s.max_hp()
	s.exposure = Exposure.MAX - Exposure.DEATH_GAIN
	s.on_death()
	check(s.burned, "queimado ao chegar no máximo")
	eq(s.max_hp(), floori(full_hp * Exposure.BURNED_HP))
	eq(s.to_dict()["queimado"], true)
	s.tick(60.0 * 20)  # 100 -> 80: continua queimado
	check(s.burned, "ainda queimado acima de 75")
	s.tick(60.0 * 6)  # 80 -> 74
	check(not s.burned, "sarou abaixo de 75")
	eq(s.max_hp(), full_hp)


func test_tratar_com_ouro() -> void:
	var s := CharacterStats.new()
	s.on_death()
	s.on_death()  # 20 pontos
	eq(s.treat_exposure(), 0, "sem ouro")
	s.gold = 7 * Exposure.TREAT_PRICE_PER_POINT + 3
	eq(s.treat_exposure(), 7, "trata o que o ouro paga")
	eq(s.gold, 3)
	eq(s.exposure, 13.0)
	s.gold = 1000
	eq(s.treat_exposure(), 13)
	eq(s.exposure, 0.0)
	eq(s.gold, 1000 - 13 * Exposure.TREAT_PRICE_PER_POINT)
	eq(s.treat_exposure(), 0, "nada a tratar")


func test_grava_e_restaura() -> void:
	var s := CharacterStats.new()
	s.exposure = Exposure.MAX - Exposure.DEATH_GAIN
	s.on_death()
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.exposure, Exposure.MAX)
	check(t.burned)
	eq(t.hp, float(t.max_hp()), "vida dentro do máximo de queimado")
	var bad: Dictionary = s.to_save()
	bad["exposure"] = 500.0
	bad["burned"] = 1
	bad["class_id"] = GameClasses.Id.MAGO
	var u := CharacterStats.new()
	u.apply_save(bad)
	eq(u.exposure, 0.0, "com Graça não guarda Exposição")
	check(not u.burned)


func test_pedravale_tem_curandeira() -> void:
	var map: MapData = load(WorldLayout.DEFAULT_MAP)
	check(map.villagers.any(func(v: Array) -> bool: return v[0] == "curandeira"), "curandeira na vila")


func test_morte_no_mundo_e_curandeira() -> void:
	Session.start_server(":memory:")
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	player.server_take_damage(9999)
	eq(player.stats.exposure, Exposure.DEATH_GAIN, "morreu e ganhou Exposição")
	eq(player.server_treat_exposure(), "Procure a curandeira da vila.")
	# o mapa de teste (antigo) não tem a curandeira: põe uma ao lado do jogador
	var healer: Villager = preload("res://scenes/entities/villager.tscn").instantiate()
	healer.kind = "curandeira"
	healer.position = WorldLayout.spawn_point() + Vector3(0.5, 0, 0)
	healer.home = healer.position
	world.villagers.add_child(healer, true)
	player.stats.refill()
	player.position = WorldLayout.spawn_point()
	eq(player.server_treat_exposure(), "sem ouro")
	player.stats.gold = 100
	eq(player.server_treat_exposure(), "")
	eq(player.stats.exposure, 0.0)
	eq(player.stats.gold, 100 - 10 * Exposure.TREAT_PRICE_PER_POINT)
	eq(player.server_treat_exposure(), "Curandeira: Não há Queima em você. Volte se a mata te ferir.")
	world.queue_free()
	await frames(1)
	Session.stop_server()
