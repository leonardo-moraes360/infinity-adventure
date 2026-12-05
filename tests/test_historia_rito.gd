extends TestCase
## Rota B: o rito da Pedra do Uivo (story arco/006; historia-e-progressao §3.5; critérios 8, 9).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var ev: AreaEvents
var _saved_fixed: float


func before_each() -> void:
	_saved_fixed = WorldClock._fixed
	WorldClock._fixed = 0.7  # noite de regra
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	ev = world.area_events
	ev.set_physics_process(false)
	player = world.get_player(1)
	_ready_for_rite(player)


func after_each() -> void:
	WorldClock._fixed = _saved_fixed
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _ready_for_rite(p: Player) -> void:
	p.set_physics_process(false)
	p.stats.level = 13
	p.stats.story["chapter"] = 4
	Story.add_flag(p.stats.story, "rito_preparado")
	Story.add_flag(p.stats.story, "sonho_emprestado")
	Story.add_flag(p.stats.story, "amuleto_bruxa")
	p.inventory.add("amuleto_seiva", 1)
	p.position = Rite.pedra_point()


func _calm(r: Rite) -> void:
	r._charge_in = 9999.0  # sem investidas: o teste de pedra fica determinístico
	for w: Wolf in [r.boss] + r.wolves:
		w.set_physics_process(false)


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 10.0):
		ev._tick_rites(0.1, WorldClock.now())


func _light_all(p: Player, r: Rite) -> void:
	for i: int in r.stones.size():
		p.position = r.stones[r.lit.find(false)]
		eq(r.start_stone(p), "", "acende a pedra")
		_tick(4.2)


func test_requisitos_faltando_aparecem_no_usar_em() -> void:
	player.stats.story["flags"].erase("amuleto_bruxa")
	player.stats.story["rep"]["raizes"] = 99
	var why: String = ev.rite_g(player, WorldClock.now())
	check(why.contains("raízes") or why.contains("Raízes"), "critério 8: mostra o requisito que falta (%s)" % why)
	check(ev.rites.is_empty(), "não abriu")
	player.stats.story["rep"]["raizes"] = 100
	eq(Rite.missing(player), "", "Raízes 100 também serve")
	WorldClock._fixed = 0.3
	eq(Rite.missing(player), "O rito só se abre de noite.")


func test_solo_completa_sem_dano_e_recebe_acalmado() -> void:
	eq(ev.rite_g(player, WorldClock.now()), "", "abre o rito")
	var r: Rite = ev.rite_of(1)
	check(r != null and r.boss != null, "o Cinzento do rito nasce")
	eq(r.boss.only_peers, PackedInt32Array([1]), "instância leve: só o grupo vê")
	eq(r.wolves.size(), 2, "dois lobos rondam")
	_calm(r)
	_light_all(player, r)
	check(ev.rites.is_empty(), "o rito acabou")
	eq(Story.ending(player.stats.story), "cinzento_acalmado", "critério 8")
	check("Quem fez o Cinzento dormir" in Story.titles(player.stats.story))
	eq(int(player.stats.story["rep"]["raizes"]), 150)
	eq(player.inventory.count("coracao_cinza"), 0, "sem troféu")


func test_atingido_reinicia_a_pedra() -> void:
	ev.rite_g(player, WorldClock.now())
	var r: Rite = ev.rite_of(1)
	_calm(r)
	player.position = r.stones[0]
	r.start_stone(player)
	_tick(2.0)
	player.stats.hp -= 5.0
	_tick(2.5)
	check(not r.lit[0], "os 4 s recomeçaram")
	_tick(1.6)
	check(r.lit[0], "4 s parado depois do golpe")


func test_ferir_quebra_sem_custo_e_espera_3_min() -> void:
	ev.rite_g(player, WorldClock.now())
	var r: Rite = ev.rite_of(1)
	_calm(r)
	r.wolves[0].server_take_damage(1, player)
	_tick(0.1)
	check(ev.rites.is_empty(), "quebrou")
	eq(Story.ending(player.stats.story), "", "sem desfecho")
	eq(player.inventory.count("amuleto_seiva"), 1, "sem custo")
	check(ev.rite_g(player, WorldClock.now()).begins_with("O rito foi quebrado"), "espera para recomeçar")
	ev.rite_wait[1] = 0.0
	eq(ev.rite_g(player, WorldClock.now()), "", "depois da espera, abre")


func test_acabar_os_90_s_encerra_sem_custo() -> void:
	ev.rite_g(player, WorldClock.now())
	_calm(ev.rite_of(1))
	_tick(91.0)
	check(ev.rites.is_empty())
	eq(Story.ending(player.stats.story), "")
	eq(ev.rite_g(player, WorldClock.now()), "", "sem espera depois do tempo")


func test_cinzento_de_mundo_nao_ve_quem_esta_no_rito() -> void:
	var outsider: Player = world.spawn_player(2)
	outsider.set_physics_process(false)
	outsider.position = Rite.pedra_point() + Vector3(30, 0, 0)  # o outro grupo, longe do dono
	var w: Wolf = World.WolfScene.instantiate()
	w.name = "CinzentoMundo"
	w.respawns = false
	world.monsters.add_child(w, true)
	w.set_variant("cinzento")
	w.set_physics_process(false)
	ev.boss = w
	ev.rite_g(player, WorldClock.now())
	var r: Rite = ev.rite_of(1)
	check(not 2 in r.group, "o outro grupo fica fora do rito")
	check(not w.can_be_seen_by(1), "critério 9: quem está no rito não vê nem acerta o Cinzento de mundo")
	check(w.can_be_seen_by(2), "o outro grupo segue lutando")
	check(not r.boss.can_be_seen_by(2), "e não vê o Cinzento do rito")
	_calm(r)
	_light_all(player, r)
	check(w.can_be_seen_by(1), "acabou: volta a ver")


func test_grupo_misto_so_quem_cumpre_recebe() -> void:
	var friend: Player = world.spawn_player(2)
	friend.set_physics_process(false)
	friend.position = Rite.pedra_point() + Vector3(2, 0, 0)
	ev.rite_g(player, WorldClock.now())
	var r: Rite = ev.rite_of(1)
	check(2 in r.group, "quem estava perto entra no grupo")
	_calm(r)
	_light_all(player, r)
	eq(Story.ending(player.stats.story), "cinzento_acalmado")
	eq(Story.ending(friend.stats.story), "", "ajudou sem cumprir: nada")
