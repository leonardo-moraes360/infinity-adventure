extends TestCase
## Drop no chão com reserva (D3).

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


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _loot_count() -> int:
	var n: int = 0
	for g: GroundItem in world.loot.get_children():
		if not g.taken:
			n += 1
	return n


func _drop_here(def: String, qty: int, owners: PackedInt32Array = []) -> GroundItem:
	return world.drop_item(Items.new_instance(def, qty), player.position, owners)


func test_abate_deixa_loot_no_chao_reservado_para_quem_matou() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.potion_drop_chance = 1.0
	var before: int = player.inventory.count("pele_lobo")
	player.server_on_kill(wolf)
	check(_loot_count() >= 1, "algo caiu")
	eq(player.inventory.count("pele_lobo"), before, "não vai direto ao inventário")
	for g: GroundItem in world.loot.get_children():
		check(g.reserved and Array(g.owners) == [1], "%s reservado para o jogador 1" % g.def)
		check(g.position.distance_to(wolf.position) < 1.0, "perto do lobo")


func test_pegar_poe_no_inventario_e_tira_do_chao() -> void:
	_drop_here("couro", 3, PackedInt32Array([1]))
	eq(player.server_pick_up(), "")
	eq(player.inventory.count("couro"), 3)
	await frames(1)
	eq(_loot_count(), 0, "sumiu do chão")


func test_dois_pedidos_no_mesmo_frame_nao_duplicam() -> void:
	_drop_here("pele_lobo", 2)
	var other: Player = world.spawn_player(2)
	other.position = player.position
	eq(player.server_pick_up(), "")
	check(other.server_pick_up() != "", "segundo pedido recusado")
	eq(player.inventory.count("pele_lobo") + other.inventory.count("pele_lobo"), 2, "nada duplicado")


func test_reserva_bloqueia_outros_ate_expirar() -> void:
	var g: GroundItem = _drop_here("carne", 1, PackedInt32Array([1]))
	var other: Player = world.spawn_player(2)
	other.position = player.position
	eq(other.server_pick_up(), "Reservado para quem abateu (por mais alguns segundos).")
	g._age = GroundItem.RESERVE_TIME
	await tree.process_frame
	await tree.process_frame
	check(not g.reserved, "reserva acabou")
	eq(other.server_pick_up(), "", "agora qualquer um pega")
	eq(other.inventory.count("carne"), 1)


func test_longe_nao_pega() -> void:
	var g: GroundItem = _drop_here("couro", 1)
	g.position += Vector3(GroundItem.PICKUP_RADIUS + 1.0, 0, 0)
	eq(player.server_pick_up(), "Nada para pegar aqui.")


func test_inventario_cheio_pega_so_o_que_cabe() -> void:
	for i: int in player.inventory.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = Items.new_instance("pele_urso", 5)
	player.inventory.slots[29] = Items.new_instance("carne", 8)
	var g: GroundItem = _drop_here("carne", 5)
	eq(player.server_pick_up(), "")
	eq(player.inventory.count("carne"), 10, "completou a pilha")
	eq(g.qty, 3, "resto ficou no chão")
	check(not g.taken)


func test_some_depois_do_tempo_de_vida() -> void:
	var g: GroundItem = _drop_here("pena", 4)
	g._age = GroundItem.LIFETIME
	await tree.process_frame
	await tree.process_frame
	check(not is_instance_valid(g), "item expirou")
