extends TestCase
## Recolher loot reservado ao dono (story pets/005; pets §3.7, F7, §5, §8 #4, #5).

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
	player._last_combat = -1000.0
	player.stats.pet = Pets.sanitize({"species": "lobo", "level": 5, "bond": 40})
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


func _drop(def: String, offset: Vector3, owners: PackedInt32Array) -> GroundItem:
	var g: GroundItem = world.drop_item(Items.new_instance(def, 1), player.position + offset, owners)
	g.position = player.position + offset
	return g


func test_tres_itens_do_dono_chegam_e_o_do_outro_fica() -> void:
	var mine := PackedInt32Array([player.peer_id])
	for o: Vector3 in [Vector3(3, 0, 0), Vector3(-3, 0, 1), Vector3(0, 0, 4)]:
		_drop("couro", o, mine)
	var other: GroundItem = _drop("pena", Vector3(2, 0, 2), PackedInt32Array([99]))
	var free: GroundItem = _drop("erva", Vector3(-2, 0, -2), PackedInt32Array())
	var before: int = player.inventory.count("couro")
	_tick(20.0)
	await frames(1)
	eq(player.inventory.count("couro"), before + 3, "os 3 chegaram")
	check(is_instance_valid(other) and not other.taken, "o de outro jogador fica no chão")
	check(is_instance_valid(free) and not free.taken, "item livre: o pet não pega")


func test_um_item_por_viagem_e_icone_na_boca() -> void:
	_drop("couro", Vector3(4, 0, 0), PackedInt32Array([player.peer_id]))
	_drop("couro", Vector3(4.5, 0, 0), PackedInt32Array([player.peer_id]))
	var carried: bool = false
	for i: int in 60:
		pet._server_tick(0.1)
		if pet.carry_def == "couro":
			carried = true
			break
	check(carried, "item na boca, replicado")
	var still: int = 0
	for n: Node in tree.get_nodes_in_group("ground_items"):
		if (n as GroundItem).def == "couro" and not (n as GroundItem).taken:
			still += 1
	eq(still, 1, "um por viagem")


func test_mochila_cheia_larga_aos_pes_e_para() -> void:
	for i: int in player.inventory.slots.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = {"def": "vara_pesca", "qty": 1, "data": {}}
	_drop("couro", Vector3(3, 0, 0), PackedInt32Array([player.peer_id]))
	_tick(8.0)
	await frames(1)
	check(pet.bag_full, "ícone de mochila cheia")
	var at_feet: GroundItem = world.nearest_ground_item(player.position, 2.0, player.peer_id)
	check(at_feet != null and at_feet.def == "couro", "o item ficou aos pés do dono")
	check(at_feet != null and at_feet.reserved, "com a reserva")
	_tick(3.0)
	check(pet._carrying.is_empty(), "parou de recolher")


func test_em_combate_ou_arisco_nao_recolhe() -> void:
	_drop("couro", Vector3(3, 0, 0), PackedInt32Array([player.peer_id]))
	player._last_combat = player._now()
	_tick(2.0)
	eq(pet.carry_def, "", "combate há menos de 3 s")
	player._last_combat = -1000.0
	player.stats.pet["bond"] = 10
	_tick(5.0)
	eq(pet.carry_def, "", "Arisco não recolhe")
	player.stats.pet["bond"] = 40
	player.stats.pet["loot_on"] = false
	_tick(5.0)
	eq(pet.carry_def, "", "Recolhe desligado")


func test_desmaiar_com_item_larga_com_a_reserva() -> void:
	_drop("couro", Vector3(3, 0, 0), PackedInt32Array([player.peer_id]))
	for i: int in 60:
		pet._server_tick(0.1)
		if pet.carry_def != "":
			break
	eq(pet.carry_def, "couro")
	pet.server_take_damage(9999.0)
	await frames(1)
	var g: GroundItem = world.nearest_ground_item(pet.position, 2.0, player.peer_id)
	check(g != null and g.def == "couro" and g.reserved, "caiu no chão, ainda reservado")
	check(g != null and not g.can_take(99), "não virou de todos")


func test_dois_pets_no_mesmo_item_um_ganha() -> void:
	var g: GroundItem = _drop("couro", Vector3(1, 0, 0), PackedInt32Array([player.peer_id]))
	pet._bite_loot(g)
	eq(pet.carry_def, "couro")
	var other := Pet.new()
	other.owner_peer = player.peer_id
	other._bite_loot(g)
	eq(other.carry_def, "", "o segundo volta sem nada")
	other.free()
