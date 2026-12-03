extends TestCase
## Brecha, skill como elo, áreas com efeito e cores (story combate/008; habilidades §3.2,
## §3.3, §3.4, §3.7, §8).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var wolves: Array


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	world.shots.set_physics_process(false)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	wolves = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	player.position = WorldLayout.spawn_point()


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _wolf(offset: Vector3) -> Wolf:
	var w: Wolf = wolves[0]
	w.position = player.position + offset
	w.hp = 999
	w.status = StatusEffects.new()
	return w


func test_brecha_em_alvo_controlado() -> void:
	var w: Wolf = _wolf(Vector3(1, 0, 0))
	var events: Array[Dictionary] = []
	world.combat_feed.hit_confirmed.connect(func(e: Dictionary) -> void: events.append(e))
	player.server_apply_hit(w, 10, {})
	eq(999 - w.hp, 10, "livre: dano normal")
	w.status.apply(StatusEffects.Kind.DESEQUILIBRADO, 1.0)
	var hp0: int = w.hp
	player.server_apply_hit(w, 10, {})
	eq(hp0 - w.hp, 12, "Desequilibrado: +20%")
	await frames(1)
	eq(events.size(), 2)
	if events.size() == 2:
		eq(int(events[0]["flags"]) & HitEvent.FLAG_BRECHA, 0)
		check(int(events[1]["flags"]) & HitEvent.FLAG_BRECHA != 0, "evento marca Brecha")
	w.status = StatusEffects.new()
	hp0 = w.hp
	player.server_apply_hit(w, 10, {"stun": 1.0})
	eq(hp0 - w.hp, 10, "o atordoar deste golpe não dá Brecha nele mesmo")


func test_golpe_firme_como_terceiro_elo_vira_fecho() -> void:
	var w: Wolf = _wolf(Vector3(1, 0, 0))
	player.server_skill_up("golpe_firme")
	var a: int = player.attack_power()
	for i: int in 2:
		player.stats.attack_cooldown = 0
		player.stats.stamina = player.stats.max_stamina()
		player.server_attack(Vector2(1, 0))
		act(player, 0.3)
	w.status = StatusEffects.new()
	var hp0: int = w.hp
	player.stats.stamina = player.stats.max_stamina()
	eq(player.server_cast(player.stats.skill_bar.find("golpe_firme"), Vector2(1, 0)), "")
	act(player, 0.3)
	eq(hp0 - w.hp, roundi(roundi(a * Skills.value("golpe_firme", "mult", 1) * 1.4)), "Golpe firme ×1,4 como fecho")
	check(w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "Desequilibrado do fecho")
	eq(player.actions.next_elo(true), 1, "depois do fecho a cadeia volta ao 1º")


func test_areas_aplicam_efeito() -> void:
	var w: Wolf = _wolf(Vector3(0.5, 0, 0))
	player.stats.class_id = GameClasses.Id.ARQUEIRO
	player.server_give_class_kit()
	player.stats.level = 26
	player.stats.refill()
	player.stats.rank_up("chuva_de_flechas")
	eq(player.server_cast(player.stats.skill_bar.find("chuva_de_flechas"), Vector2(0.5, 0)), "")
	act(player)
	for i: int in 60:
		world.shots.step(1.0 / 60.0)
	check(w.status.has(StatusEffects.Kind.LENTO), "Chuva de flechas: Lento")
	eq(w.status.power(StatusEffects.Kind.LENTO), 0.3)
	eq(float(Skills.DEFS["circuito_descarga"]["area_fx"]["stun"]), 0.6, "Descarga atordoa 0,6 s")
	eq(float(Skills.DEFS["luz_sagrada"]["delay"]), 0.35, "Luz sagrada: marcador de 0,35 s")


func test_descarga_atordoa_todos_no_raio_e_empurra() -> void:
	var a: Wolf = wolves[0]
	var b: Wolf = wolves[1] if wolves.size() > 1 else null
	a.position = player.position + Vector3(1.5, 0, 0)
	a.status = StatusEffects.new()
	if b:
		b.position = player.position + Vector3(-1.5, 0, 0)
		b.status = StatusEffects.new()
	var fx: Dictionary = (Skills.DEFS["circuito_descarga"]["area_fx"] as Dictionary).duplicate()
	fx["from"] = player.position
	world.shots.drop_area(player, player.position, 2.5, 0.0, 5, fx)
	world.shots.step(0.02)
	check(a.status.has(StatusEffects.Kind.ATORDOADO), "atordoa quem está no raio")
	check(a.motion.active(), "e empurra para longe do ponto")
	if b:
		check(b.status.has(StatusEffects.Kind.ATORDOADO), "todos no raio")


func test_cores_de_toda_skill_com_area_ou_marcador() -> void:
	for id: String in Skills.DEFS:
		var d: Dictionary = Skills.DEFS[id]
		if d["effect"] == "area" or Skills.action(id)["telegraph"] == "ground":
			check(SkillFx.COLORS.has(id), "%s tem cor" % id)
