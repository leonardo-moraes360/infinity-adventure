extends TestCase
## Skills (D5, D6) e barra de atalhos (D8).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_skills"
const DB: String = DIR + "/world.db"

var world: World
var player: Player


func before_each() -> void:
	_wipe()


func after_each() -> void:
	if world:
		world.queue_free()
		world = null
		await frames(1)
	Session.stop_server()
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func _start_world(db: String = ":memory:") -> void:
	Session.start_server(db)
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")


func _lone_wolf(offset: Vector3) -> Wolf:
	var wolves: Array = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	var w: Wolf = wolves[0]
	w.position = player.position + offset
	w.hp = Wolf.MAX_HP
	return w


func test_regras_de_rank() -> void:
	var s := CharacterStats.new()
	eq(Skills.for_class(GameClasses.Id.VAGANTE), ["golpe_firme", "rolamento", "folego"])
	eq(Skills.for_class(GameClasses.Id.VAGANTE_GRACA), ["centelha", "golpe_firme", "rolamento", "alento", "folego"],
		"com Graça: magias básicas Centelha e Alento")
	eq(s.rank_up("centelha"), "Sua classe não aprende Centelha.", "sem Graça não usa magia")
	eq(s.rank_up("rolamento"), "Rolamento libera no nível 3.")
	eq(s.rank_up("golpe_firme"), "", "nível 1 dá 1 ponto")
	eq(s.skill_bar[0], "golpe_firme", "foi para o primeiro slot vazio")
	eq(s.rank_up("golpe_firme"), "Sem pontos de skill. Ganhe um nível.")
	s.level = 10
	for i: int in 4:
		s.rank_up("golpe_firme")
	eq(s.skills["golpe_firme"], 5)
	eq(s.rank_up("golpe_firme"), "Golpe firme já está no rank máximo.")
	eq(s.rank_up("nao_existe"), "Skill desconhecida.")


func test_barra_troca_de_lugar() -> void:
	var s := CharacterStats.new()
	s.level = 6
	s.rank_up("golpe_firme")
	s.rank_up("folego")
	eq(s.skill_bar.slice(0, 2), ["golpe_firme", "folego"])
	eq(s.bind_skill(0, "folego"), "")
	eq(s.skill_bar.slice(0, 2), ["folego", "golpe_firme"], "trocaram")
	eq(s.bind_skill(5, "rolamento"), "Aprenda a skill antes de colocar na barra.")
	eq(s.bind_skill(9, "folego"), "Slot inválido.")


func test_golpe_firme_da_mais_dano_e_tem_recarga() -> void:
	await _start_world()
	player.server_skill_up("golpe_firme")
	var w: Wolf = _lone_wolf(Vector3(1, 0, 0))
	eq(player.server_cast(0, Vector2(1, 0)), "")
	act(player)
	eq(w.hp, Wolf.MAX_HP - roundi(player.attack_power() * 1.5), "150% do dano")
	eq(player.server_cast(0, Vector2(1, 0)), "cooldown", "recarga")
	check(player.state["skill_cd"].has("golpe_firme"), "recarga aparece no estado")
	player.stats.tick(Skills.cooldown("golpe_firme", 1))
	eq(player.server_cast(0, Vector2(1, 0)), "", "voltou")
	act(player)


func test_rolamento_anda_e_protege() -> void:
	await _start_world()
	player.stats.level = 3
	player.server_skill_up("rolamento")
	player.position = WorldLayout.spawn_point()
	var start: Vector3 = player.position
	var slot: int = player.stats.skill_bar.find("rolamento")
	eq(player.server_cast(slot, Vector2(0, 1)), "")
	act(player)
	eq(player.position, start, "o deslocamento anda por tick, não teleporta")
	var active: int = Ticks.from_s(Combat.DASH_ACTIVE_S)
	for i: int in active / 2:
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	var dist: float = Skills.value("rolamento", "distance", 1)
	check(absf(player.position.distance_to(start) - dist * float(active / 2) / active) < 0.3,
		"no meio do ativo ≈ metade (%.2f de %.2f m)" % [player.position.distance_to(start), dist])
	for i: int in active - active / 2:
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	check(player.position.distance_to(start) > 1.0, "rolou (%.2f m)" % player.position.distance_to(start))
	var hp: float = player.stats.hp
	player.server_take_damage(50)
	eq(player.stats.hp, hp, "sem dano durante o rolamento")
	# i-frame = ativo + 0,1 s: some depois disso
	for i: int in Ticks.from_s(Combat.ROLL_INVULN_EXTRA_S) + 1:
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	player.server_take_damage(50)
	check(player.stats.hp < hp, "depois de ativo + 0,1 s volta a levar dano")


func test_folego_recupera_estamina() -> void:
	await _start_world()
	player.stats.level = 6
	player.server_skill_up("folego")
	player.stats.stamina = 0
	eq(player.server_cast(player.stats.skill_bar.find("folego"), Vector2.ZERO), "")
	act(player)
	eq(player.stats.stamina, 20.0)


func test_refazer_pontos_no_mestre_por_ouro() -> void:
	await _start_world()
	player.server_skill_up("golpe_firme")
	player.position = WorldLayout.mestre_position() + Vector3(5, 0, 0)
	eq(player.server_respec(), "longe")
	player.position = WorldLayout.mestre_position()
	eq(player.server_respec(), "sem ouro")
	player.stats.gold = Skills.RESPEC_PRICE
	eq(player.server_respec(), "")
	eq(player.stats.skills, {})
	eq(player.stats.gold, 0)
	eq(player.stats.skill_bar, Skills.empty_bar())


func test_skills_e_barra_sobrevivem_a_reiniciar() -> void:
	await _start_world(DB)
	player.stats.level = 6
	player.server_skill_up("golpe_firme")
	player.server_skill_up("folego")
	player.server_bind_skill(3, "folego")
	await frames(1)
	world.queue_free()
	world = null
	await frames(1)
	Session.stop_server()
	await _start_world(DB)
	eq(player.stats.skills, {"golpe_firme": 1, "folego": 1})
	eq(player.stats.skill_bar[3], "folego")
	eq(player.state["bar"][3], "folego", "estado replicado tem a barra")
