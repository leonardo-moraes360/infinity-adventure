extends TestCase
## Vida, dano, desmaio, socorro e luto do pet (story pets/002; pets §3.5, F2–F6, §8 #1, #2, #3, #10).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var pet: Pet


func before_each() -> void:
	Weather.forced = &"limpo"  # chuva ou cinza do tempo real fazem o pet sacudir ou espirrar (teste instável)
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player.stats.pet = Pets.sanitize({"species": "lobo", "level": 10})
	player.server_spawn_pet()
	pet = player.pet_node
	pet.set_physics_process(false)
	for m: Node in world.monsters.get_children():
		if m != pet:
			m.set_physics_process(false)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 10.0):
		pet._server_tick(0.1)


func _wolf_at(offset: Vector3) -> Wolf:
	var w: Wolf = World.WolfScene.instantiate()
	w.position = player.position + offset
	w.respawns = false
	world.monsters.add_child(w)
	w.set_physics_process(false)
	return w


func test_vida_e_dano_recebido() -> void:
	eq(int(player.stats.pet["hp"]), 76, "lobo nível 10: 76 (F2)")
	eq(Pets.damage_taken("javali", 10.0), 8, "javali: ×0,8 (F3)")
	eq(Pets.damage_taken("lobo", 10.0), 10)


func test_lobo_mordido_pelo_pet_morde_o_pet_e_ele_desmaia_em_8() -> void:
	var w: Wolf = _wolf_at(Vector3(1.6, 0, 0))
	pet.position = player.position + Vector3(0.8, 0, 0)  # mais perto do lobo que o dono
	var hp: float = player.stats.hp
	player.dodge = DodgeHistory.new()
	pet._bit[w] = Pet._now()
	var hits: int = 0
	while not pet.is_down() and hits < 20:
		check(player.server_incoming_bite(w, 10.0, 1.1), "a mordida vai para o pet")
		hits += 1
	eq(hits, 8, "76 de vida, golpes de 10")
	eq(player.stats.hp, hp, "o dono não levou")


func test_desmaio_levanta_em_6_s_com_25_e_convalesce() -> void:
	player.stats.pet["hunger"] = 50.0
	pet.server_take_damage(999.0)
	eq(pet.mood, "caido")
	eq(float(player.stats.pet["hunger"]), 40.0, "fome −10")
	eq(pet.server_take_damage(10.0), 0, "caído não leva dano")
	_tick(5.9)
	check(pet.is_down(), "ainda caído")
	_tick(0.2)
	check(not pet.is_down(), "levantou")
	eq(int(player.stats.pet["hp"]), 19, "25% de 76")
	var w: Wolf = _wolf_at(Vector3(2, 0, 0))
	player.last_hit_target = w
	_tick(1.0)
	eq(pet.attack_seq, 0, "convalescendo não ataca")
	eq(Pets.max_hp("lobo", 10), 76, "nunca perde nível")


func test_regenera_depois_de_8_s() -> void:
	pet.server_take_damage(30.0)
	_tick(7.0)
	eq(int(player.stats.pet["hp"]), 46, "antes de 8 s, nada")
	_tick(3.0)
	check(int(player.stats.pet["hp"]) >= 46 + 2, "2%%/s depois (%d)" % int(player.stats.pet["hp"]))


func test_socorro_com_carne_levanta_com_50() -> void:
	pet.server_take_damage(999.0)
	pet.position = player.position + Vector3(0.5, 0, 0)
	eq(player.server_rescue_pet(), "Precisa de comida (dieta: carnívoro).", "sem comida da dieta: nada")
	player.inventory.add("carne", 2)
	eq(player.server_rescue_pet(), "")
	for i: int in 16:
		player._tick_gather(0.1)
	check(not pet.is_down(), "levantou na hora")
	eq(int(player.stats.pet["hp"]), 38, "50%")
	eq(player.inventory.count("carne"), 1, "gastou 1 carne")
	eq(int(player.stats.pet["bond"]), 1, "+1 de vínculo")
	eq(pet._conv_left, 0.0, "sem convalescença")


func test_companheiro_levanta_com_75() -> void:
	player.stats.pet["bond"] = 80
	pet.server_take_damage(999.0)
	pet.rescue()
	eq(int(player.stats.pet["hp"]), 57, "75% de 76")


func test_dono_caido_pet_vai_ao_corpo_e_levanta_com_saudacao() -> void:
	pet.position = player.position + Vector3(5, 0, 0)
	player.stats.hp = 0.0
	_tick(3.0)
	eq(pet.mood, "luto")
	check(pet.position.distance_to(player.position) < 1.0, "deitou ao lado do corpo")
	player.stats.hp = 50.0
	pet._greet_cd = 0.0  # a saudação de entrar no jogo já passou
	var seq: int = pet.react_seq
	_tick(0.1)
	eq(pet.mood, "alegre", "levantou: alegre")
	eq(pet.react_seq, seq + 1, "saudação")
