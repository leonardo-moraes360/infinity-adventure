extends TestCase
## Catálogo revisado das skills (story estados/002; habilidades §3.7).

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
	player.set_physics_process(false)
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


func _ticks(n: int) -> void:
	for i: int in n:
		player._server_tick(1.0 / NetConfig.TICK_HZ)


func test_varredura_preparo_longo_e_cancelavel() -> void:
	for id: String in Skills.DEFS:
		var d: Dictionary = Skills.DEFS[id]
		if float(d.get("windup", 0.0)) > 0.15:
			check(String(d.get("cancel", "")) in ["windup", "any"], "%s cancelável no preparo" % id)


func test_investida_da_impeto() -> void:
	var slot: int = _learn(GameClasses.Id.GUERREIRO, "investida")
	var w: Wolf = _wolf_at(0, Vector3(3, 0, 0))
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_ticks(Ticks.from_s(Combat.DASH_ACTIVE_S) + 2)
	check(w.status.has(StatusEffects.Kind.ATORDOADO), "atordoou")
	eq(player.signature.impeto, 1, "deu 1 Ímpeto")


func test_grito_em_aliados_e_sem_empurrao() -> void:
	var slot: int = _learn(GameClasses.Id.GUERREIRO, "grito_de_guerra")
	eq(float(Skills.DEFS["grito_de_guerra"]["radius"]), 4.0, "raio de 4 m")
	eq(player.server_cast(slot, Vector2.ZERO), "")
	act(player)
	check(player.status.has(StatusEffects.Kind.DEFESA), "defesa")
	eq(CombatResolver.push(player, Vector3(1, 0, 0), 2.0), {}, "não é empurrado")


func test_armadilha_desequilibra_ao_prender() -> void:
	var w: Wolf = _wolf_at(0, Vector3(1, 0, 0))
	var trap: Trap = load("res://scenes/entities/trap.tscn").instantiate()
	trap.owner_player = player
	trap.damage = 3
	trap.root_time = 2.0
	trap.unbalance = float(Skills.DEFS["armadilha"]["unbalance"])
	trap.position = w.position
	world.loot.add_child(trap)
	trap._physics_process(0.05)
	check(w.status.has(StatusEffects.Kind.PRESO), "preso")
	check(w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "desequilibrado")


func test_recuo_arma_pe_firme() -> void:
	var slot: int = _learn(GameClasses.Id.ARQUEIRO, "recuo")
	player.signature.pe_firme = false
	eq(player.server_cast(slot, Vector2(1, 0)), "")
	act(player)
	_ticks(Ticks.from_s(Combat.DASH_ACTIVE_S) + 2)
	check(player.signature.pe_firme, "pousou com Pé firme")


func test_teleporte_deixa_rastro_lento() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "teleporte")
	var w: Wolf = _wolf_at(0, Vector3(0, 0, 2))
	eq(player.server_cast(slot, Vector2(0, 1)), "")
	act(player)
	check(w.status.has(StatusEffects.Kind.LENTO), "quem estava no caminho fica lento")
	eq(w.status.power(StatusEffects.Kind.LENTO), 0.2, "Lento 20%")


func test_escudo_que_quebra_empurra() -> void:
	var slot: int = _learn(GameClasses.Id.MAGO, "escudo_arcano")
	player.server_cast(slot, Vector2.ZERO)
	act(player)
	var w: Wolf = _wolf_at(0, Vector3(1, 0, 0))
	player.server_take_damage(500)
	check(not player.status.has(StatusEffects.Kind.ESCUDO), "quebrou")
	check(w.motion.active(), "empurrou o lobo do lado")


func test_drenar_devolve_mais_na_presa() -> void:
	var w: Wolf = _wolf_at(0, Vector3(1, 0, 0))
	player.stats.hp = 10
	player.server_apply_hit(w, 20, {"lifesteal": 0.5, "lifesteal_presa": 0.7})
	eq(player.stats.hp, 20.0, "fora da Presa: 50%")
	player.signature.presa = w
	player.signature.presa_left = 4.0
	player.stats.hp = 10
	w.hp = Wolf.MAX_HP
	player.server_apply_hit(w, 20, {"lifesteal": 0.5, "lifesteal_presa": 0.7})
	eq(player.stats.hp, 24.0, "na Presa: 70%")


func test_espirito_morde_35_por_cento_e_empurra() -> void:
	eq(float(Skills.DEFS["espirito_lobo"]["mult"]), 0.35)
	eq(float(Skills.DEFS["espirito_lobo"]["knockback"]), 0.3)


func test_lamina_carregada_desequilibra() -> void:
	eq(float(Skills.DEFS["circuito_lamina"]["unbalance"]), 1.0)


func test_vaso_zera_atraso_da_estamina() -> void:
	player.server_give_item("circuito_vaso", 1)
	var idx: int = -1
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "circuito_vaso":
			idx = i
	eq(player.server_use_item(idx), "", "encaixou")
	player.stats.charge = 100.0
	player.stats.stamina = 0.0
	player.stats.since_stamina_spend = 0.0
	eq(player.server_cast(player.stats.skill_bar.find("circuito_vaso"), Vector2.ZERO), "")
	act(player)
	check(player.stats.since_stamina_spend >= GameClasses.STAMINA_REGEN_DELAY, "regenera na hora")


func test_furia_deixa_acerto_corpo_a_corpo_medio() -> void:
	var w: Wolf = _wolf_at(0, Vector3(1, 0, 0))
	player.status.apply(StatusEffects.Kind.ATAQUE, 10.0, 0.3)
	world.combat_feed._pending.clear()
	player.server_apply_hit(w, 5, {"melee": true})
	var evts: Array = []
	for p: int in world.combat_feed._pending:
		evts += world.combat_feed._pending[p]
	check(not evts.is_empty(), "emitiu")
	if not evts.is_empty():
		check(int(evts[-1]["hitstop_ms"]) >= 70, "hit-stop médio no mínimo (%d)" % int(evts[-1]["hitstop_ms"]))
