extends TestCase
## Comandos do pet: Segue, Ataca, Fica e Recolhe (story pets/003; pets §3.3, §5, §8 #6, #7, #8).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var pet: Pet


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player.stats.pet = Pets.sanitize({"species": "lobo", "level": 5, "bond": 30})
	player.server_spawn_pet()
	pet = player.pet_node
	pet.set_physics_process(false)
	for m: Node in world.monsters.get_children():
		if m != pet:
			m.set_physics_process(false)


func after_each() -> void:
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


func test_ataca_ate_12_m_do_dono() -> void:
	var near: Wolf = _wolf_at(Vector3(11, 0, 0))
	var far: Wolf = _wolf_at(Vector3(13, 0, 0))
	eq(player.server_pet_command("ataca", world.entity_id(far)), "Longe demais (até 12 m).")
	eq(player.server_pet_command("ataca", world.entity_id(near)), "")
	eq(player.stats.pet["mode"], "ataca")
	_tick(1.0)
	check(pet.position.distance_to(near.position) < pet.position.distance_to(player.position + Vector3(11, 0, 0)) + 11.0, "foi atrás")
	near.hp = 0
	_tick(0.2)
	eq(player.stats.pet["mode"], "segue", "alvo caiu: volta a Segue")


func test_ataca_sem_alvo_usa_o_ultimo_que_o_dono_acertou() -> void:
	var w: Wolf = _wolf_at(Vector3(3, 0, 0))
	eq(player.server_pet_command("ataca"), "Sem alvo.")
	player.last_hit_target = w
	pet._cmd_cd = 0.0
	eq(player.server_pet_command("ataca"), "")
	eq(pet._attack_target, w)


func test_arisco_hesita_1_s() -> void:
	player.stats.pet["bond"] = 10
	eq(player.server_pet_command("fica"), "")
	_tick(0.9)
	eq(player.stats.pet["mode"], "segue", "ainda hesitando")
	_tick(0.2)
	eq(player.stats.pet["mode"], "fica", "1,0 s depois")


func test_um_comando_por_meio_segundo() -> void:
	eq(player.server_pet_command("fica"), "")
	eq(player.server_pet_command("segue"), "Calma: um comando por vez.")
	_tick(0.6)
	eq(player.server_pet_command("segue"), "")


func test_fica_nao_sai_a_25_m_e_volta_a_segue_a_31() -> void:
	eq(player.server_pet_command("fica"), "")
	var spot: Vector3 = pet.position
	var start: Vector3 = player.position
	for dx: float in [5.0, 10.0, 15.0, 20.0, 25.0]:
		player.position = start + Vector3(dx, 0, 0)
		_tick(0.3)
	eq(player.stats.pet["mode"], "fica", "a 25 m ainda fica")
	check(pet.position.distance_to(spot) < 0.3, "não saiu do lugar nem teleportou")
	player.position = start + Vector3(31, 0, 0)
	_tick(0.2)
	eq(player.stats.pet["mode"], "segue", "a 31 m volta a seguir")


func test_recolhe_liga_e_desliga() -> void:
	check(bool(player.stats.pet["loot_on"]))
	eq(player.server_pet_command("recolhe"), "")
	check(not bool(player.stats.pet["loot_on"]), "desligou")


func test_automato_pede_vinculo_leal() -> void:
	var a := AutomatonStub.new()
	world.add_child(a)
	a.position = player.position + Vector3(5, 0, 0)
	player.stats.pet["bond"] = 40
	eq(pet.command("ataca", a), "com medo", "vínculo 40: recusa")
	player.stats.pet["bond"] = 60
	eq(pet.command("ataca", a), "", "vínculo 60: aceita")


class AutomatonStub extends Node3D:
	var automato: bool = true

	func is_dead() -> bool:
		return false
