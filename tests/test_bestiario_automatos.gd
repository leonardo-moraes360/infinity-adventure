extends TestCase
## Autômatos: regra de alvo por Graça e Sentinela de trincheira (story bestiario/002; bestiário
## §3.6 V6, §4, §8 #11).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const AutomatonScene: PackedScene = preload("res://scenes/entities/automaton.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	Weather.forced = &"limpo"
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	for m: Node in world.monsters.get_children():
		m.set_physics_process(false)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _c(id: int, dist: float, grace: bool, hot: bool = false, hit_ago: float = INF) -> Dictionary:
	return {"id": id, "dist": dist, "grace": grace, "hot": hot, "hit_ago": hit_ago}


func test_percepcao_por_graca_e_sem_termo_de_carga() -> void:
	eq(Automata.perception("sentinela", true, false), 7.0)
	eq(Automata.perception("sentinela", true, true), 10.0, "núcleo quente: +3")
	check(is_equal_approx(Automata.perception("sentinela", false, false), 4.9), "sem Graça: ×0,7")
	check(is_equal_approx(Automata.perception("sentinela", false, false, 0.75), 4.9 * 0.75), "neblina ×0,75")


func test_criterio_11_alvo_com_graca_primeiro() -> void:
	eq(Automata.pick_target("sentinela", [_c(1, 6.0, true), _c(2, 3.0, false)], {}, true), 1, "com Graça a 6 antes do sem Graça a 3")
	eq(Automata.pick_target("sentinela", [_c(2, 6.0, false)], {}, true), -1, "sem Graça a 6 (Carga não conta): não acorda")
	eq(Automata.pick_target("sentinela", [_c(2, 4.0, false)], {}, true), 2, "sem Graça a 4: acorda")
	eq(Automata.pick_target("sentinela", [_c(1, 9.0, true)], {}, true), -1, "com Graça a 9 sem núcleo quente: não vê")
	eq(Automata.pick_target("sentinela", [_c(1, 9.0, true, true)], {}, true), 1, "núcleo quente: vê a 10")


func test_quem_feriu_ha_4_s_vem_antes_do_sem_graca_proximo() -> void:
	eq(Automata.pick_target("sentinela", [_c(2, 3.0, false), _c(3, 6.5, false, false, 2.0)], {}, true), 3)
	eq(Automata.pick_target("sentinela", [_c(3, 6.5, false, false, 5.0)], {}, true), -1, "depois de 4 s, esquece")


func test_teto_de_2_de_controle_por_alvo() -> void:
	eq(Automata.pick_target("sentinela", [_c(1, 5.0, true)], {1: 2}, true), -1, "o 3º espera (patrulha)")
	eq(Automata.pick_target("sentinela", [_c(1, 5.0, true), _c(2, 3.0, false)], {1: 2}, true), 2, "ou passa ao próximo da lista")
	eq(Automata.pick_target("sentinela", [_c(1, 5.0, true)], {1: 2}, false), 1, "teto só vale para controle")


func _sentinel(offset: Vector3) -> Automaton:
	var a: Automaton = AutomatonScene.instantiate()
	a.name = "Sentinela%d" % world.monsters.get_child_count()
	a.position = player.position + offset
	world.monsters.add_child(a, true)
	a.set_physics_process(false)
	return a


func test_sentinela_acende_runas_e_atira_com_aviso() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	var a: Automaton = _sentinel(Vector3(6, 0, 0))
	a.server_tick(0.1)
	check(a.awake, "acordou")
	check(a.rune_on, "runas voltadas para quem tem Graça")
	check(a.windup_left >= 0.8, "aviso de pelo menos 0,8 s antes do arpão")
	eq(a._target, player)
	var before: int = player.dodge.pending_count()
	for i: int in 12:
		a.server_tick(0.1)
	check(not a.rune_on, "disparou")
	check(player.dodge.pending_count() > before, "o arpão chegou ao jogador")


func test_sem_graca_longe_nao_acorda_e_fraca_pelas_costas() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE
	player.stats.charge = 100.0
	var a: Automaton = _sentinel(Vector3(6, 0, 0))
	a.server_tick(0.1)
	check(not a.awake, "Carga 100 a 6 tiles: dormindo")
	a.aim_dir = Vector2(1, 0)  # olhando para longe do jogador
	var hp: int = a.hp
	a.server_take_damage(10, player)
	eq(hp - a.hp, 15, "pelas costas: ×1,5")
	check(a.automato, "marca de autômato (o pet tem medo)")


func test_tres_sentinelas_no_maximo_duas_no_mesmo_alvo() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	var all: Array = [_sentinel(Vector3(5, 0, 0)), _sentinel(Vector3(-5, 0, 0)), _sentinel(Vector3(0, 0, 5))]
	for a: Automaton in all:
		a.server_tick(0.1)
	var on_me: int = 0
	for a: Automaton in all:
		on_me += int(a.target() == player)
	eq(on_me, 2, "a 3ª espera")
