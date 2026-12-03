extends TestCase
## Skills das classes e especial (D5): efeitos no servidor.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var wolves: Array = []


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	wolves = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	world.shots.set_physics_process(false)
	player.position = WorldLayout.spawn_point()


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


## Vira a classe, sobe ao nível 26 e aprende a skill (rank 1). Retorna o slot.
func _learn(class_id: int, id: String) -> int:
	player.stats.class_id = class_id
	player.server_give_class_kit()
	player.stats.level = 26
	player.stats.refill()
	eq(player.stats.rank_up(id), "", "aprende %s" % id)
	return player.stats.skill_bar.find(id)


func _wolf_at(i: int, offset: Vector3) -> Wolf:
	var w: Wolf = wolves[i]
	w.position = player.position + offset
	w.hp = Wolf.MAX_HP
	w.status = StatusEffects.new()
	return w


func _fly(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		world.shots.step(0.05)
		t += 0.05


func test_todas_as_skills_tem_efeito_e_classe_valida() -> void:
	for id: String in Skills.DEFS:
		var d: Dictionary = Skills.DEFS[id]
		check(d["effect"] in ["golpe", "esquiva", "recupera", "investida", "buff", "projetil", "area",
			"armadilha", "recuo", "teleporte", "cura", "purificar", "pacto", "invocar"], "efeito de %s" % id)
	for from: int in GameClasses.EVOLUTIONS:
		var basics: int = 5 if GameClasses.has_grace(from) else 3  # + Centelha e Alento com Graça
		eq(Skills.for_class(from).size(), basics, "classe de partida só tem as básicas")
		for c: int in GameClasses.evolutions_of(from):
			eq(Skills.for_class(c).size(), basics + 4, "básicas + 4 de %s" % GameClasses.display_name(c))
			for id: String in Skills.for_class(c):
				if int(Skills.DEFS[id]["class"]) == c:
					check(int(Skills.DEFS[id]["level"]) >= Progression.EVOLUTION_LEVEL, "%s libera depois da evolução" % id)


func test_investida_avanca_e_atordoa() -> void:
	var slot: int = _learn(GameClasses.Id.GUERREIRO, "investida")
	var w: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	var start: Vector3 = player.position
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	eq(w.hp, Wolf.MAX_HP, "ainda no ativo: não acertou")
	_ticks(Ticks.from_s(Combat.DASH_ACTIVE_S))
	check(player.position.distance_to(start) > 1.5, "avançou")
	check(w.hp < Wolf.MAX_HP, "acertou ao chegar (fim do ativo)")
	check(w.status.has(StatusEffects.Kind.ATORDOADO), "atordoou")


func test_giro_acerta_em_volta() -> void:
	var slot: int = _learn(GameClasses.Id.GUERREIRO, "giro")
	var a: Wolf = _wolf_at(0, Vector3(1, 0, 0))
	var b: Wolf = _wolf_at(1, Vector3(-1, 0, 0))
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	check(a.hp < Wolf.MAX_HP and b.hp < Wolf.MAX_HP, "frente e trás (%d, %d)" % [a.hp, b.hp])


func test_grito_de_guerra_aumenta_a_defesa() -> void:
	var slot: int = _learn(GameClasses.Id.GUERREIRO, "grito_de_guerra")
	var before: int = player.defense()
	eq(player.server_cast(slot, Vector2.ZERO), "")
	act(player)
	eq(player.defense(), before + 5)


func test_tiro_perfurante_atravessa() -> void:
	var slot: int = _learn(GameClasses.Id.ARQUEIRO, "tiro_perfurante")
	var a: Wolf = _wolf_at(0, Vector3(2, 0, 0))
	var b: Wolf = _wolf_at(1, Vector3(4, 0, 0))
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_fly(1.0)
	check(a.hp < Wolf.MAX_HP and b.hp < Wolf.MAX_HP, "os dois na linha")


func test_chuva_de_flechas_cai_no_ponto_do_cursor() -> void:
	var slot: int = _learn(GameClasses.Id.ARQUEIRO, "chuva_de_flechas")
	var a: Wolf = _wolf_at(0, Vector3(5, 0, 0))
	var b: Wolf = _wolf_at(1, Vector3(5, 0, 1.2))
	eq(player.server_cast(slot, Vector2(5, 0)), "")
	act(player)
	_fly(0.3)
	eq(a.hp, Wolf.MAX_HP, "ainda caindo")
	_fly(0.5)
	check(a.hp < Wolf.MAX_HP and b.hp < Wolf.MAX_HP, "área acertou os dois")


func test_armadilha_prende_quem_pisa() -> void:
	var slot: int = _learn(GameClasses.Id.ARQUEIRO, "armadilha")
	eq(player.server_cast(slot, Vector2(2, 0)), "")
	act(player)
	var traps: Array = tree.get_nodes_in_group("traps")
	eq(traps.size(), 1, "armadilha no chão")
	var w: Wolf = _wolf_at(0, Vector3(2, 0, 0))
	await frames(2)
	check(w.status.has(StatusEffects.Kind.PRESO), "preso")
	check(w.hp < Wolf.MAX_HP, "ferido")


func test_recuo_salta_para_tras() -> void:
	var slot: int = _learn(GameClasses.Id.ARQUEIRO, "recuo")
	var start: Vector3 = player.position
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_ticks(Ticks.from_s(Combat.DASH_ACTIVE_S))
	check(player.position.x < start.x - 1.0, "foi para trás (x %.2f -> %.2f)" % [start.x, player.position.x])
	eq(world.shots.active(), 1, "disparou para a frente")


func test_magias_basicas_do_vagante_com_graca() -> void:
	var slot: int = _learn(GameClasses.Id.VAGANTE_GRACA, "centelha")
	var a: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_fly(1.0)
	check(a.hp < Wolf.MAX_HP, "centelha acertou")
	player.stats.rank_up("alento")
	player.stats.hp = 10
	eq(player.server_cast(player.stats.skill_bar.find("alento"), Vector2.ZERO), "")
	act(player)
	eq(player.stats.hp, 30.0, "alento curou 20")


func test_bola_de_fogo_explode_em_area() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "bola_de_fogo")
	var a: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	var b: Wolf = _wolf_at(1, Vector3(3, 0, 1.2))
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_fly(1.0)
	check(a.hp < Wolf.MAX_HP and b.hp < Wolf.MAX_HP, "explosão pegou o vizinho")


func test_raio_gelido_deixa_lento() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "raio_gelido")
	var w: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	player.server_cast(slot, Vector2(1, 0))
	act(player)
	_fly(0.5)
	eq(w.status.speed_factor(), 0.5)


func test_teleporte_move_na_mira() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "teleporte")
	var start: Vector3 = player.position
	eq(player.server_cast(slot, Vector2(0, 1)), "")
	act(player)
	_ticks(Ticks.from_s(Combat.DASH_ACTIVE_S))
	check(player.position.distance_to(start) > 2.0, "teleportou %.2f m" % player.position.distance_to(start))


func test_escudo_arcano_absorve() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "escudo_arcano")
	player.server_cast(slot, Vector2.ZERO)
	act(player)
	var hp: float = player.stats.hp
	player.server_take_damage(30)
	eq(player.stats.hp, hp, "escudo segurou")


func test_cura_e_bencao() -> void:
	var slot: int = _learn(GameClasses.Id.CURADOR, "cura")
	player.stats.hp = 10
	eq(player.server_cast(slot, Vector2.ZERO), "")
	act(player)
	eq(player.stats.hp, 50.0, "curou 40")
	player.stats.level = 26
	var b: int = player.stats.skill_bar.find("bencao")
	player.stats.rank_up("bencao")
	b = player.stats.skill_bar.find("bencao")
	eq(player.server_cast(b, Vector2.ZERO), "")
	act(player)
	check(player.status.has(StatusEffects.Kind.REGENERA), "regenerando")


func test_luz_sagrada_e_purificar() -> void:
	var slot: int = _learn(GameClasses.Id.CURADOR, "luz_sagrada")
	var w: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	eq(player.server_cast(slot, Vector2(3, 0)), "")
	act(player)
	_fly(float(Skills.DEFS["luz_sagrada"]["delay"]) + 0.05)
	check(w.hp < Wolf.MAX_HP, "luz acertou")
	player.stats.rank_up("purificar")
	player.status.apply(StatusEffects.Kind.LENTO, 5.0, 0.5)
	eq(player.server_cast(player.stats.skill_bar.find("purificar"), Vector2.ZERO), "")
	act(player)
	check(not player.status.has(StatusEffects.Kind.LENTO), "purificado")


func test_espirito_lobo_morde() -> void:
	var slot: int = _learn(GameClasses.Id.INVOCADOR, "espirito_lobo")
	var w: Wolf = _wolf_at(0, Vector3(2, 0, 0))
	eq(player.server_cast(slot, Vector2.ZERO), "")
	act(player)
	eq(tree.get_nodes_in_group("spirits").size(), 1, "espírito chamado")
	for i: int in 90:
		await tree.physics_frame
	check(w.hp < Wolf.MAX_HP, "espírito mordeu")


func test_correntes_drenar_e_pacto() -> void:
	var slot: int = _learn(GameClasses.Id.INVOCADOR, "correntes_sombrias")
	var w: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	player.server_cast(slot, Vector2(1, 0))
	act(player)
	_fly(0.5)
	check(w.status.has(StatusEffects.Kind.PRESO), "preso")
	player.stats.rank_up("drenar_vida")
	player.stats.hp = 20
	w.hp = Wolf.MAX_HP
	player.server_cast(player.stats.skill_bar.find("drenar_vida"), Vector2(1, 0))
	act(player)
	_fly(0.5)
	check(player.stats.hp > 20.0, "drenou vida")
	player.stats.rank_up("pacto")
	player.stats.hp = player.stats.max_hp()
	player.stats.mana = 0
	eq(player.server_cast(player.stats.skill_bar.find("pacto"), Vector2.ZERO), "")
	act(player)
	check(player.stats.mana > 0 and player.stats.hp < player.stats.max_hp(), "trocou vida por mana")


func test_livro_ensina_furia_do_urso() -> void:
	eq(player.stats.rank_up("furia_do_urso"), "Fúria do Urso se aprende com um livro, treinador ou missão.")
	player.server_give_item("livro_furia_do_urso", 1)
	var slot: int = player.inventory.slots.find_custom(func(it: Variant) -> bool:
		return it != null and it["def"] == "livro_furia_do_urso")
	eq(player.server_use_item(slot), "")
	eq(player.inventory.count("livro_furia_do_urso"), 0, "livro consumido")
	eq(int(player.stats.skills["furia_do_urso"]), 1)
	var base: int = player.attack_power()
	eq(player.server_cast(player.stats.skill_bar.find("furia_do_urso"), Vector2.ZERO), "")
	act(player)
	eq(player.attack_power(), roundi(base * 1.3), "+30% de ataque")


## Avança n ticks do servidor do jogador (deslocamentos por tick, ADR-0004).
func _ticks(n: int) -> void:
	for i: int in n:
		player._server_tick(1.0 / NetConfig.TICK_HZ)
