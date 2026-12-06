extends TestCase
## Fases do jogador e cadeia do básico (story combate/004; habilidades §3.1, §3.2, §5, §8).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)  # o relógio de ações anda só à mão
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _lone_wolf() -> Wolf:
	var wolves: Array = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	var w: Wolf = wolves[0]
	w.position = player.position + Vector3(1, 0, 0)
	w.hp = 9999
	return w


## Ataca já com recarga e fôlego prontos; devolve o dano causado neste comando.
func _attack(w: Wolf) -> int:
	player.stats.attack_cooldown = 0
	player.stats.stamina = player.stats.max_stamina()
	var hp0: int = w.hp
	eq(player.server_attack(Vector2(1, 0)), "")
	return hp0 - w.hp


func _ticks(n: int) -> void:
	for i: int in n:
		player.actions.advance()


func test_tres_basicos_ate_0_8_s_fecham() -> void:
	var w: Wolf = _lone_wolf()
	var a: int = player.attack_power()
	var fecho_cd_mult: float = float(Combat.BASIC_FECHO["cooldown_mult"])
	var fecho_windup: float = float(Combat.BASIC_FECHO["windup"])
	eq(_attack(w), a, "1º elo na hora")
	_ticks(Ticks.from_s(0.3))
	eq(_attack(w), a, "2º elo na hora")
	_ticks(Ticks.from_s(0.3))
	var hp0: int = w.hp
	eq(_attack(w), 0, "fecho tem preparo: nada no tick do comando")
	_ticks(Ticks.from_s(fecho_windup))
	eq(hp0 - w.hp, roundi(a * 1.4), "fecho ×1,4")
	check(w.status.has(StatusEffects.Kind.DESEQUILIBRADO), "aplica Desequilibrado")
	check(is_equal_approx(player.stats.attack_cooldown, GameClasses.get_def(player.stats.class_id)["cooldown"] * fecho_cd_mult * Combat.cadence(player._look["arma"])), "recarga ×fecho × cadência")


func test_intervalo_de_1_s_zera_a_cadeia() -> void:
	var w: Wolf = _lone_wolf()
	var a: int = player.attack_power()
	_attack(w)
	_ticks(Ticks.from_s(0.3))
	_attack(w)
	_ticks(Ticks.from_s(Combat.CHAIN_WINDOW_S + 0.2))
	eq(_attack(w), a, "3º fora da janela é ×1,0 e sai na hora")
	check(not w.status.has(StatusEffects.Kind.DESEQUILIBRADO))


func test_rolamento_no_preparo_do_fecho_nao_paga_e_zera_a_cadeia() -> void:
	var w: Wolf = _lone_wolf()
	player.stats.level = 3
	player.server_skill_up("rolamento")
	_attack(w)
	_ticks(Ticks.from_s(0.3))
	_attack(w)
	_ticks(Ticks.from_s(0.3))
	player.stats.attack_cooldown = 0
	player.stats.stamina = player.stats.max_stamina()
	var hp0: int = w.hp
	player.server_attack(Vector2(1, 0))  # fecho em preparo
	var st0: float = player.stats.stamina
	eq(player.server_cast(player.stats.skill_bar.find("rolamento"), Vector2(-1, 0)), "", "Rolamento sai")
	eq(player.stats.stamina, st0 - float(Skills.DEFS["rolamento"]["cost"]), "só o Rolamento custou")
	eq(player.stats.attack_cooldown, 0.0, "fecho não iniciou recarga")
	_ticks(Ticks.from_s(0.5))
	eq(w.hp, hp0, "fecho cancelado não acertou")
	eq(player.actions.chain_elo, 0, "cadeia zerada")
	eq(player.actions.next_elo(true), 1, "o próximo é o 1º")


func test_golpe_esmagador_cancelado_no_preparo_nao_gasta() -> void:
	player.stats.level = 26
	player.stats.class_id = GameClasses.Id.GUERREIRO
	player.stats.level = 26
	for id: String in ["rolamento", "golpe_esmagador"]:
		player.stats.rank_up(id)
	var bar: int = player.stats.skill_bar.find("golpe_esmagador")
	var roll: int = player.stats.skill_bar.find("rolamento")
	check(bar >= 0 and roll >= 0, "skills na barra")
	var w: Wolf = _lone_wolf()
	player.stats.stamina = player.stats.max_stamina()
	var st0: float = player.stats.stamina
	eq(player.server_cast(bar, Vector2(1, 0)), "", "entra no preparo")
	eq(player.stats.stamina, st0, "custo só no fim do preparo")
	_ticks(5)
	eq(player.server_cast(roll, Vector2(-1, 0)), "")
	eq(player.stats.stamina, st0 - float(Skills.DEFS["rolamento"]["cost"]), "Golpe esmagador não gastou")
	check(not player.stats.skill_cooldowns.has("golpe_esmagador"), "nem iniciou recarga")
	_ticks(Ticks.from_s(0.5))
	eq(w.hp, 9999, "não saiu")


func test_rolamento_durante_recuperacao_sai_no_mesmo_tick() -> void:
	# O servidor nunca pausa (hit-stop é do cliente): Rolamento corta a recuperação e entra já.
	var w: Wolf = _lone_wolf()
	player.stats.level = 3
	player.server_skill_up("rolamento")
	_attack(w)
	var roll: int = player.stats.skill_bar.find("rolamento")
	eq(player.actions.runner.phase(player.actions.tick), ActionRunner.Phase.ACTIVE, "tick do golpe")
	eq(player.server_cast(roll, Vector2(-1, 0)), "")
	eq(player.actions.runner.id, "basico", "no tick ativo vai para o buffer")
	_ticks(1)
	eq(player.actions.runner.id, "rolamento", "sai no tick seguinte")
	# Na recuperação: corta e entra no mesmo tick.
	player.actions.runner.abort()
	player.motion.stop()
	player.stats.skill_cooldowns.clear()
	player.stats.stamina = player.stats.max_stamina()
	_ticks(Ticks.from_s(1.0))
	_attack(w)
	_ticks(1)
	eq(player.actions.runner.phase(player.actions.tick), ActionRunner.Phase.RECOVER, "na recuperação do 1º elo")
	eq(player.server_cast(roll, Vector2(-1, 0)), "")
	eq(player.actions.runner.id, "rolamento", "entrou sem esperar")
	check(player.motion.active(), "deslocamento em andamento")


func test_varredura_de_tempos() -> void:
	var limit: int = Ticks.from_s(0.15)
	var actions: Array[Dictionary] = []
	for id: String in Skills.DEFS:
		actions.append(Skills.action(id))
	for b: Dictionary in [Combat.BASIC_ELO, Combat.BASIC_FECHO, Combat.BASIC_RANGED, Combat.BASIC_GRACE]:
		actions.append(b)
	for a: Dictionary in actions:
		var name: String = String(a.get("id", "básico"))
		var windup: int = Ticks.from_s(float(a.get("windup", 0.0)))
		var cancel: String = String(a.get("cancel", "none"))
		if float(a.get("windup", 0.0)) > 0.15:
			check(cancel == "windup" or cancel == "any", "%s: preparo > 0,15 s precisa ser cancelável" % name)
		var locked: int = 0
		if cancel != "windup" and cancel != "any":
			locked += windup
		if bool(a.get("recover_locked", false)):
			locked += Ticks.from_s(float(a.get("recover", 0.0)))
		check(locked <= limit, "%s: trecho não cancelável %d ticks" % [name, locked])
		if bool(a.get("recover_locked", false)):
			eq(name, "rolamento", "só o Rolamento trava a própria recuperação")
	eq(Skills.action("rolamento")["recover"], 0.08)
