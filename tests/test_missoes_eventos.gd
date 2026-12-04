extends TestCase
## Eventos de área, alvo de passo e o Cinzento (story missoes/006; missoes §3.6, §4).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var ev: AreaEvents
var _fakes: Array[String] = []


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	ev = world.area_events
	ev.set_physics_process(false)  # o teste dita o relógio
	ev.rng.seed = 7
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func after_each() -> void:
	for id: String in _fakes:
		Quests.DEFS.erase(id)
	_fakes.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _tile() -> Array:
	return [floori(player.position.x), floori(player.position.z)]


func _freeze_monsters() -> void:
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func test_proximo_evento_em_2_a_3_ciclos_no_comeco_da_noite() -> void:
	var t: float = AreaEvents.next_start_after(0.0, 2)
	check(absf(t - (2.0 + 0.55) * WorldClock.DAY_LENGTH) <= 1.0, "dois dias e puxa para a noite")
	check(WorldClock.is_rule_night(WorldClock.day_phase(t)))
	var late: float = 0.97 * WorldClock.DAY_LENGTH  # já passou da noite: vai para a próxima
	check(absf(WorldClock.day_phase(AreaEvents.next_start_after(late, 3)) - 0.55) < 0.001, "da madrugada, pula para a noite seguinte")
	ev.next_start = -1.0
	ev.tick(0.1, 100.0)
	check(ev.next_start >= 100.0 + 2 * WorldClock.DAY_LENGTH and ev.next_start <= 100.0 + 4 * WorldClock.DAY_LENGTH,
		"o agendador marca entre 2 e 3 ciclos")


func test_recompensa_pela_contribuicao() -> void:
	var r: Dictionary = AreaEvents.rewards({1: 60.0, 2: 30.0, 3: 5.0}, 2)
	eq(r[1], {"xp": 30, "gold": 8}, "quem mais contribuiu: f 0,15 × 200 e g 4 × 2")
	eq(r[2], {"xp": 15, "gold": 4}, "metade")
	eq(r[3], {"xp": 8, "gold": 2}, "piso de 25%")


func test_evento_de_segundos_paga_quem_esteve_na_area() -> void:
	var far: Player = world.spawn_player(2)
	far.set_physics_process(false)
	far.position = player.position + Vector3(30, 0, 0)
	var gold: int = player.stats.gold
	var far_gold: int = far.stats.gold
	ev.start_event({"id": "t", "nome": "Teste", "pontos": _tile(), "nivel": 3, "raio": 5, "objetivo": "defender", "segundos": 10})
	for i: int in 19:
		ev.tick(0.5, 0.0)
	check(not ev.active.is_empty(), "ainda em andamento")
	ev.tick(0.5, 0.0)
	check(ev.active.is_empty(), "terminou em 10 s")
	eq(player.stats.gold, gold + 12, "g 4 × nível 3")
	check(not ev.next_start < 0.0, "o próximo já está marcado")
	eq(far.stats.gold, far_gold, "quem estava longe não ganha")


func test_evento_de_ondas_espera_alguem_e_conta_abates() -> void:
	player.position += Vector3(40, 0, 0)
	var def: Dictionary = {"id": "o", "nome": "Ondas", "pontos": [floori(player.position.x) - 40, floori(player.position.z)],
		"nivel": 2, "raio": 6, "objetivo": "defender", "ondas": 2, "alvo": "coelho", "por_onda": 1}
	ev.start_event(def)
	ev.tick(0.5, 0.0)
	eq(ev.active["mobs"].size(), 0, "ninguém na área: a onda espera")
	player.position -= Vector3(40, 0, 0)
	ev.tick(0.5, 0.0)
	eq(ev.active["mobs"].size(), 1, "chegou alguém: primeira onda")
	for wave: int in 2:
		_freeze_monsters()
		var mob: Node3D = ev.active["mobs"][0]
		mob.server_take_damage(9999, player)
		ev.tick(0.5, 0.0)
	check(ev.active.is_empty(), "duas ondas vencidas")


func test_alvo_de_passo_nasce_perto_e_so_o_dono_ve_e_acerta() -> void:
	Quests.DEFS["t_alvo"] = Quests.parse_def({"id": "t_alvo", "nome": "Teste", "doador": "guarda", "nivel": 11,
		"passos": [{"objetivo": "matar_alvo_de_passo", "alvo": "lobo_chamuscado", "texto_rastreador": "Lobo chamuscado"},
			{"objetivo": "falar", "alvo": "guarda"}], "textos": {"oferta": "o", "entrega": "e"}})
	_fakes.append("t_alvo")
	player.stats.quests["t_alvo"] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	ev.tick(0.1, 0.0)
	var w: Wolf = ev.step_target_of(1, "t_alvo")
	check(w != null, "nasceu")
	w.set_physics_process(false)
	eq(w.display_name(), "Lobo chamuscado")
	var d: float = w.position.distance_to(player.position)
	check(d >= 5.9 and d <= 9.1 or d < 0.01, "perto de quem tem o passo (%.1f)" % d)
	check(w.can_be_seen_by(1) and not w.can_be_seen_by(2), "só o dono vê")
	var hp: int = w.hp
	other.server_apply_hit(w, 10, {})
	eq(w.hp, hp, "o outro não acerta")
	w.server_take_damage(99999, player)
	player.server_on_kill(w)
	eq(int(player.stats.quests["t_alvo"]["passo"]), 1, "o abate cumpre o passo")


func test_alvo_de_passo_some_sem_combate_e_volta_em_30_s() -> void:
	Quests.DEFS["t_some"] = Quests.parse_def({"id": "t_some", "nome": "Teste", "doador": "guarda", "nivel": 11,
		"passos": [{"objetivo": "matar_alvo_de_passo", "alvo": "lobo_chamuscado"}, {"objetivo": "falar", "alvo": "guarda"}],
		"textos": {"oferta": "o", "entrega": "e"}})
	_fakes.append("t_some")
	player.stats.quests["t_some"] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}
	ev.tick(0.1, 0.0)
	check(ev.step_target_of(1, "t_some") != null)
	ev._step_targets["1:t_some"]["born_at"] = -1000.0  # 3 min sem combate
	ev.step_target_of(1, "t_some").last_hit_at = -1000.0
	ev.tick(0.1, 0.0)
	await frames(1)
	check(ev.step_target_of(1, "t_some") == null, "sumiu")
	ev.tick(0.1, 20.0)
	check(ev.step_target_of(1, "t_some") == null, "ainda não voltou")
	ev.tick(0.1, 31.0)
	check(ev.step_target_of(1, "t_some") != null, "voltou em 30 s")


func test_cinzento_nasce_na_pedra_e_renasce_em_30_min() -> void:
	var t: Array = AreaEvents.data()["cinzento"]["pontos"]
	ev.tick(0.1, 0.0)
	check(ev.boss == null, "ninguém perto da Pedra: não nasce")
	player.position = WorldLayout.cell_center(int(t[0]) - 10, int(t[1]))
	ev.tick(0.1, 0.0)
	check(ev.boss != null, "nasceu")
	ev.boss.set_physics_process(false)
	eq(ev.boss.variant, "cinzento")
	eq(ev.boss.level, 15)
	eq(Vector2i(floori(ev.boss.position.x), floori(ev.boss.position.z)), Vector2i(int(t[0]), int(t[1])), "na Pedra do Uivo")
	ev.boss.server_take_damage(999999, player)
	ev.tick(0.1, 10.0)
	check(ev.boss == null, "caiu")
	ev.tick(0.1, 10.0 + 1799.0)
	check(ev.boss == null, "antes de 30 min, nada")
	ev.tick(0.1, 10.0 + 1800.0)
	check(ev.boss != null, "renasce em 30 min")
