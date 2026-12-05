extends TestCase
## Baú de acampamento e guarda-volumes (story acampamento/004; construcoes §3.6, §5;
## critério 7; ADR 0007 decisão 5). Banco SQLite real.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DB: String = "user://test_bau.db"

var world: World
var player: Player
var char_id: int


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func before_each() -> void:
	_wipe()
	var m: MapData = WorldLayout.data().duplicate(true)
	var spawn: Vector3 = WorldLayout.spawn_point()
	m.zones.fill(3)
	m.cells.fill(".".unicode_at(0))
	m.heights.fill(0)
	m.stairs = {}
	m.ramps = {}
	m.cells[m.index(floori(spawn.x), floori(spawn.z))] = "@".unicode_at(0)
	WorldLayout.use(m)
	Session.start_server(DB)
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	world.camp_keeper.set_physics_process(false)
	player = world.get_player(1)
	player.set_physics_process(false)
	var acc: int = Session.store.create_account("Baú", PackedByteArray([1]), PackedByteArray([2]), 1)
	char_id = Session.store.create_character(acc, "Baú", Session._character_data(player))
	Session._sessions[1] = {"account_id": acc, "account": "Baú", "character_id": char_id, "character": {}, "items": [], "equip": []}


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session._sessions.erase(1)
	Session.stop_server()
	WorldLayout.use(null)
	_wipe()


func _chest() -> Placed:
	var p: Placed = World.PlacedScene.instantiate()
	p.name = "Bau_teste"
	p.setup("bau", Vector2i(5, 5), player.owner_key(), player.owner_key())
	p.owner_char_id = char_id
	world.placed.add_child(p, true)
	player.position = Vector3(5.5, 0, 6.6)
	return p


func _db(container: String) -> int:
	var n: int = 0
	for row: Dictionary in Session.store.load_items(char_id, container):
		n += int(row["qty"])
	return n


func _slot(def: String) -> int:
	for i: int in player.inventory.slots.size():
		if player.inventory.slots[i] != null and player.inventory.slots[i]["def"] == def:
			return i
	return -1


func test_guardar_e_pegar_gravam_os_dois_lados() -> void:
	var p: Placed = _chest()
	eq(p.chest.size(), 12, "12 slots")
	player.server_give_item("pele_lobo", 4)
	eq(player.server_chest("guardar", _slot("pele_lobo")), "")
	eq(p.chest.count("pele_lobo"), 4)
	eq(_db(Store.CHEST), 4, "gravado no baú")
	eq(player.inventory.count("pele_lobo"), 0)
	eq(player.server_chest("pegar", 0), "")
	eq(player.inventory.count("pele_lobo"), 4)
	eq(_db(Store.CHEST), 0)


func test_so_o_dono_abre_e_nao_desmonta_cheio() -> void:
	var p: Placed = _chest()
	player.server_give_item("madeira", 2)
	player.server_chest("guardar", _slot("madeira"))
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	other.position = player.position
	eq(other.server_chest("ver"), "dono")
	eq(player.server_take_down(), "cheio", "esvazie antes")


func test_criterio_7_dono_offline_alem_da_carencia_vai_ao_guarda_volumes() -> void:
	var p: Placed = _chest()
	player.server_give_item("pele_lobo", 3)
	player.server_chest("guardar", _slot("pele_lobo"))
	p.owner_key = "alguem_offline"  # o dono saiu do jogo
	world.camp_keeper.tick(1.0, 1000.0)
	check(is_instance_valid(p) and not p.is_queued_for_deletion(), "dentro da carência fica")
	world.camp_keeper.tick(1.0, 1000.0 + float(PlacedRules.cfg()["bau"]["carencia_s"]))
	await frames(1)
	check(not is_instance_valid(p), "passou da carência: some")
	eq(_db(Store.CHEST), 0, "nada no baú")
	eq(_db(Store.STASH), 3, "tudo no guarda-volumes, sem sumir nem duplicar")


func test_com_itens_e_dono_online_nao_expira() -> void:
	var p: Placed = _chest()
	player.server_give_item("madeira", 1)
	player.server_chest("guardar", _slot("madeira"))
	p.left_s = 2.0
	for i: int in 5:
		world.camp_keeper.tick(1.0, 10.0 + i)
	check(is_instance_valid(p) and not p.is_queued_for_deletion(), "não some com o dono online")
	eq(p.left_s, 1.0)


func test_no_boot_bau_sem_acampamento_vai_ao_guarda_volumes() -> void:
	var p: Placed = _chest()
	player.server_give_item("madeira", 5)
	player.server_chest("guardar", _slot("madeira"))
	eq(_db(Store.CHEST), 5)
	world.queue_free()
	await frames(1)
	Session._sessions.erase(1)
	Session.stop_server()
	Session.start_server(DB)  # reinício: nenhum baú vivo
	eq(_db(Store.CHEST), 0)
	eq(_db(Store.STASH), 5, "reinício não perde o baú")
	world = WorldScene.instantiate()  # after_each libera
	world.name = "World"
	tree.root.add_child(world)
	await frames(1)
