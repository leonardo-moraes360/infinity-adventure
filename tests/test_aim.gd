extends TestCase
## Mira livre (D7): golpe em arco na direção da mira e projéteis simulados no servidor.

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
	# Só os lobos como alvo, parados (sem IA) e longe de tudo.
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	wolves = tree.get_nodes_in_group("wolves")
	for w: Wolf in wolves:
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	player.position = Vector3(40, 0, 10)
	player.stats.stamina = player.stats.max_stamina()


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _place(w: Wolf, offset: Vector3) -> void:
	w.position = player.position + offset
	w.hp = Wolf.MAX_HP


func _swing(dir: Vector2) -> String:
	player.stats.attack_cooldown = 0.0
	player.stats.stamina = player.stats.max_stamina()
	return player.server_attack(dir)


func test_arco_acerta_na_frente_e_nao_atras() -> void:
	_place(wolves[0], Vector3(1.0, 0, 0))
	_place(wolves[1], Vector3(-1.0, 0, 0))
	eq(_swing(Vector2(1, 0)), "")
	check(wolves[0].hp < Wolf.MAX_HP, "lobo da frente levou o golpe")
	eq(wolves[1].hp, Wolf.MAX_HP, "lobo de trás não")


func test_arco_acerta_varios_dentro_do_angulo() -> void:
	_place(wolves[0], Vector3(1.2, 0, 0.4))
	_place(wolves[1], Vector3(1.2, 0, -0.4))
	_swing(Vector2(1, 0))
	check(wolves[0].hp < Wolf.MAX_HP and wolves[1].hp < Wolf.MAX_HP, "golpe em arco pega os dois")


func test_golpe_no_vazio_gasta_recurso() -> void:
	_place(wolves[0], Vector3(0, 0, 1.0))
	player.stats.attack_cooldown = 0.0
	var before: float = player.stats.stamina
	eq(player.server_attack(Vector2(-1, 0)), "", "golpe sai mesmo sem alvo")
	check(player.stats.stamina < before, "gastou estamina")
	eq(wolves[0].hp, Wolf.MAX_HP, "errou")


func test_tecla_mira_no_mais_proximo() -> void:
	_place(wolves[0], Vector3(0, 0, -1.0))
	eq(_swing(Vector2.ZERO), "")
	check(wolves[0].hp < Wolf.MAX_HP, "assistida acertou")
	eq(Dir8.from_world(Vector3(0, 0, -1)), player.facing, "virou para o alvo")


func test_direcao_invalida_vira_mira_assistida() -> void:
	eq(_swing(Vector2(NAN, 1)), "Nenhum alvo ao alcance.", "sem alvo e sem direção: não gasta")


func test_projetil_voa_e_para_no_primeiro_alvo() -> void:
	player.stats.class_id = GameClasses.Id.ARQUEIRO
	player.server_give_class_kit()
	eq(player.state["arma"], "arco")
	_place(wolves[0], Vector3(3.0, 0, 0))
	_place(wolves[1], Vector3(5.0, 0, 0))
	world.shots.set_physics_process(false)  # controla o tempo à mão
	eq(_swing(Vector2(1, 0)), "")
	eq(wolves[0].hp, Wolf.MAX_HP, "ainda no ar")
	eq(world.shots.active(), 1)
	world.shots.step(0.1)  # 1,4 m
	eq(wolves[0].hp, Wolf.MAX_HP, "ainda não chegou")
	world.shots.step(0.15)  # passa dos 2,6 m (3 m - raio)
	check(wolves[0].hp < Wolf.MAX_HP, "acertou o primeiro")
	eq(wolves[1].hp, Wolf.MAX_HP, "o de trás não")
	eq(world.shots.active(), 0, "projétil acabou")


func test_projetil_some_no_alcance() -> void:
	player.stats.class_id = GameClasses.Id.ARQUEIRO
	player.server_give_class_kit()
	world.shots.set_physics_process(false)
	_swing(Vector2(0, 1))
	for i: int in 20:
		world.shots.step(0.1)
	eq(world.shots.active(), 0, "sumiu depois de 7 m")


func test_segmento_unitario() -> void:
	_place(wolves[0], Vector3(2, 0, 0.3))
	var from: Vector3 = player.position
	eq(Combat.first_on_segment(wolves, from, from + Vector3(4, 0, 0)), wolves[0], "raio 0,4 pega a 0,3 do caminho")
	eq(Combat.first_on_segment(wolves, from, from + Vector3(1, 0, 0)), null, "curto demais")
