extends TestCase
## Movimento e animação dos bichos (lobo e animais): problemas vistos no jogo em
## 2026-12-02 (bicho andando no lugar no paredão, virado para o lado errado ao
## deslizar na parede, coelho tremendo na borda do medo).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

## Na mata (nível 1), logo acima do paredão que dá para a praça (nível 0).
const PLATEAU := Vector3(25.5, 1.0, 7.5)
## Na trilha da vila (nível 0), a 2 tiles do PLATEAU em linha reta.
const BELOW := Vector3(23.5, 0.0, 7.5)

var world: World
var player: Player


func before_each() -> void:
	Weather.forced = &"limpo"  # clima fixo: a percepção muda com o tempo real (teste instável)
	Session.start_server(":memory:")
	World.force_visuals = true
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)


func after_each() -> void:
	Weather.forced = &""
	WorldClock._fixed = 0.3
	world.queue_free()
	World.force_visuals = false
	await frames(1)
	Session.stop_server()


## Deixa só `keep` no mapa (os outros bichos longe e fora dos alvos).
func _only(keep: Node3D) -> void:
	for t: Node3D in tree.get_nodes_in_group("targets"):
		if t != keep:
			t.remove_from_group("targets")
			t.process_mode = Node.PROCESS_MODE_DISABLED


func _place(mob: Node3D, at: Vector3) -> void:
	mob.position = at
	mob.home = at
	mob.set("_wander_target", at)
	mob.set("_wander_wait", 100.0)


func _animal(sp: String) -> Animal:
	for a: Animal in tree.get_nodes_in_group("animals"):
		if a.species == sp:
			return a
	return null


## Conta quadros em que o bicho diz que anda mas não sai do lugar.
func _frames_walking_in_place(mob: Node3D, n: int, hold: Vector3) -> int:
	var stuck: int = 0
	var last: Vector3 = mob.position
	for _i: int in n:
		player.position = hold
		await frames(1)
		if mob.moving and mob.position.distance_to(last) < 0.0005:
			stuck += 1
		last = mob.position
	return stuck


func test_caminho_desce_pela_escada() -> void:
	var path: Array[Vector2i] = WorldLayout.find_path(PLATEAU, BELOW, 24)
	check(not path.is_empty(), "há caminho")
	check(path.has(Vector2i(25, 10)), "passa pela escada: %s" % [path])
	check(path.size() - 1 > 8, "o desvio é longo (%d passos)" % (path.size() - 1))
	check(WorldLayout.find_path(PLATEAU, BELOW, 6).is_empty(), "limite de passos")
	check(WorldLayout.find_path(BELOW, WorldLayout.cell_center(0, 0), 60).is_empty(), "tile bloqueado")
	check(not WorldLayout.clear_line(PLATEAU, BELOW), "paredão barra a linha reta")
	eq(WorldLayout.next_waypoint(BELOW, BELOW + Vector3(1, 0, 0)), BELOW + Vector3(1, 0, 0), "linha livre vai direto")
	var wp: Vector3 = WorldLayout.next_waypoint(PLATEAU, BELOW, 24)
	check(wp.z > PLATEAU.z, "primeiro passo vai para a escada (sul): %s" % wp)


func test_lobo_nao_anda_no_lugar_no_paredao() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	_only(wolf)
	_place(wolf, PLATEAU)
	var stuck: int = await _frames_walking_in_place(wolf, 120, BELOW)
	check(wolf._target == null, "não persegue quem está embaixo do paredão")
	eq(stuck, 0, "quadros andando no lugar")


func test_lobo_atacado_de_baixo_contorna_pela_escada() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	_only(wolf)
	_place(wolf, PLATEAU)
	player.position = BELOW
	wolf.server_take_damage(1, player)  # flecha vinda da vila
	var stuck: int = await _frames_walking_in_place(wolf, 60, BELOW)
	eq(stuck, 0, "quadros andando no lugar")
	check(wolf._target == player, "segue o atacante")
	check(wolf.position.z > PLATEAU.z + 1.0, "foi para o sul, rumo à escada: %s" % wolf.position)


func test_lobo_sem_caminho_desiste() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	_only(wolf)
	# no alto da mata, perto em linha reta mas longe andando (o desvio pela escada
	# passa do limite da perseguição)
	var top: Vector3 = WorldLayout.cell_center(29, 1)
	_place(wolf, top)
	check(top.distance_to(BELOW) < Wolf.LEASH_RADIUS, "dentro da coleira")
	check(WorldLayout.find_path(top, BELOW, Wolf.CHASE_PATH).is_empty(), "caminho longo demais")
	player.position = BELOW
	wolf.server_take_damage(1, player)
	var stuck: int = await _frames_walking_in_place(wolf, 90, BELOW)
	check(wolf._target == null, "desistiu do alvo")
	eq(stuck, 0, "quadros andando no lugar")


func test_lobo_persegue_pelo_mesmo_nivel() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	_only(wolf)
	_place(wolf, PLATEAU)
	var near: Vector3 = PLATEAU + Vector3(3, 0, 0)
	player.position = near
	for _i: int in 90:
		player.position = near
		await frames(1)
	check(wolf._target == player, "persegue")
	check(wolf.position.distance_to(near) <= Wolf.ATTACK_RANGE + 0.1, "alcançou")


func test_lobo_olha_para_onde_desliza() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	_only(wolf)
	_place(wolf, PLATEAU)
	# empurra na diagonal sudoeste contra o paredão (oeste): desliza só para o sul
	wolf.position = Vector3(25.31, 1.0, 7.5)
	check(wolf._move(Vector3(-0.05, 0, 0.02)) == false, "quase tudo barrado conta como parado")
	check(not wolf.moving, "parado não anima passo")
	check(wolf._move(Vector3(-0.02, 0, 0.05)), "desliza")
	eq(wolf.facing, Dir8.S, "olha para o sul (para onde andou), não sudoeste")


func test_javali_atacado_de_baixo_contorna() -> void:
	var boar: Animal = _animal("javali")
	_only(boar)
	_place(boar, PLATEAU)
	player.position = BELOW
	boar.server_take_damage(1, player)
	var stuck: int = await _frames_walking_in_place(boar, 60, BELOW)
	eq(stuck, 0, "quadros andando no lugar")
	check(boar.position.z > PLATEAU.z + 1.0, "contorna pela escada: %s" % boar.position)


func test_coelho_nao_treme_na_borda_do_medo() -> void:
	WorldClock._fixed = 0.52  # coelho é crepuscular: acordado no entardecer (bestiário §3.2)
	var c: Animal = _animal("coelho")
	_only(c)
	var at: Vector3 = WorldLayout.spawn_point() + Vector3(4, 0, 0)
	_place(c, at)
	var hold: Vector3 = at + Vector3(-Fauna.get_def("coelho")["fear_radius"] + 0.2, 0, 0)
	var turns: int = 0
	var last_face: int = c.facing
	for _i: int in 180:
		player.position = hold
		await frames(1)
		if c.facing != last_face:
			turns += 1
		last_face = c.facing
	check(c.position.distance_to(hold) > Fauna.get_def("coelho")["fear_radius"], "fugiu")
	check(turns <= 6, "virou %d vezes em 3 s" % turns)


func test_animal_barrado_fica_parado() -> void:
	var c: Animal = _animal("coelho")
	_only(c)
	_place(c, BELOW)
	c.position = Vector3(24.72, 0.0, 7.5)  # encostado no paredão a leste
	var before: Vector3 = c.position
	check(not c._move(Vector3(0.05, 0, 0.005)), "barrado")
	check(not c.moving, "não anima passo")
	eq(c.position, before, "não se arrasta")


func test_virar_mantem_o_quadro_do_passo() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	var spr: AnimatedSprite3D = wolf._sprite
	check(spr != null, "sprite")
	spr.play(&"andar_l")
	spr.set_frame_and_progress(2, 0.5)
	DirAnim.switch(spr, &"andar_nl")
	eq(spr.animation, &"andar_nl")
	eq(spr.frame, 2, "mesmo quadro ao virar")
	DirAnim.switch(spr, &"atacar_nl")
	eq(spr.frame, 0, "ação nova começa do início")


func test_lobo_para_e_vira_no_preparo() -> void:
	var w: Wolf = tree.get_nodes_in_group("wolves")[0]
	for o: Wolf in tree.get_nodes_in_group("wolves"):
		o.set_physics_process(false)
	player.set_physics_process(false)
	w.position = player.position + Vector3(-0.9, 0, 0)
	w.home = w.position
	w.facing = Dir8.S
	w._server_tick(1.0 / NetConfig.TICK_HZ)
	check(w.attack.busy(), "preparando")
	eq(w.facing, Dir8.from_world(Vector3(0.9, 0, 0)), "virou para o alvo")
	var at: Vector3 = w.position
	player.position += Vector3(3, 0, 0)  # foge: o lobo não persegue no meio do preparo
	w._server_tick(1.0 / NetConfig.TICK_HZ)
	eq(w.position, at, "parado no preparo")
	eq(w.moving, false)
