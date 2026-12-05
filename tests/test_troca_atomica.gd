extends TestCase
## Troca atômica no servidor (story troca/002; economia §3.8, §5; critério 13).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DB: String = "user://test_troca.db"

var world: World
var a: Player
var b: Player
var desk: TradeDesk


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func before_each() -> void:
	_wipe()
	Session.start_server(DB)
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	desk = world.trade_desk
	desk.set_physics_process(false)
	a = world.get_player(1)
	b = world.spawn_player(2)
	for p: Player in [a, b]:
		p.set_physics_process(false)
		p._last_combat = -1000.0
		p.position = WorldLayout.spawn_point()
		_login(p)
	b.position += Vector3(1, 0, 0)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	for peer: int in [1, 2]:
		Session._sessions.erase(peer)
	Session.stop_server()
	_wipe()


## Sessão de mentira com personagem real no banco (sem passar pelo login com senha).
func _login(p: Player) -> void:
	var name: String = "Troca%d" % p.peer_id
	var acc: int = Session.store.create_account(name, PackedByteArray([1]), PackedByteArray([2]), 1)
	var id: int = Session.store.create_character(acc, name, Session._character_data(p))
	Session._sessions[p.peer_id] = {"account_id": acc, "account": name, "character_id": id, "character": {}, "items": [], "equip": []}
	Session.commit_inventory(p, PackedInt32Array(range(p.inventory.size())), p.inventory.snapshot())


func _slot_of(p: Player, def: String) -> int:
	for i: int in p.inventory.slots.size():
		if p.inventory.slots[i] != null and p.inventory.slots[i]["def"] == def:
			return i
	return -1


func _open() -> Trade:
	eq(a.server_trade("pedir", 2), "", "pede")
	eq(b.server_trade("aceitar"), "", "aceita")
	return desk.session_of(1)


func _confirm_both() -> void:
	a.server_trade("travar")
	b.server_trade("travar")
	a.server_trade("confirmar")
	b.server_trade("confirmar")


func _db_count(p: Player, def: String) -> int:
	var n: int = 0
	for row: Dictionary in Session.store.load_items(int(Session._sessions[p.peer_id]["character_id"])):
		if row["def"] == def:
			n += int(row["qty"])
	return n


func test_troca_move_itens_e_ouro_e_grava_os_dois() -> void:
	check(WorldLayout.zone(floori(a.position.x), floori(a.position.z)) == 1, "nascimento na Vila")
	a.server_give_item("madeira", 5)
	var sword: Dictionary = Items.new_gear("porrete")
	sword["data"]["dur"] = 37
	a.inventory.slots[a.inventory.first_empty()] = sword
	Session.commit_inventory(a, PackedInt32Array(range(a.inventory.size())), a.inventory.snapshot())
	a.stats.gold = 0
	b.stats.gold = 120
	var total: int = a.stats.gold + b.stats.gold
	_open()
	eq(a.server_trade("oferta", 0, [[_slot_of(a, "madeira"), "madeira", 5], [_slot_of(a, "porrete"), "porrete", 1]], 0), "")
	eq(b.server_trade("oferta", 0, [], 100), "")
	_confirm_both()
	eq(desk.session_of(1), null, "sessão fechou")
	eq(b.inventory.count("madeira"), 5)
	eq(a.inventory.count("madeira"), 0)
	var got: Dictionary = b.inventory.slots[_slot_of(b, "porrete")]
	eq(int(got["data"]["dur"]), 37, "equipamento com a durabilidade atual")
	eq([a.stats.gold, b.stats.gold], [100, 20])
	eq(a.stats.gold + b.stats.gold, total, "ouro somado igual (critério 13)")
	eq(_db_count(b, "madeira"), 5, "gravado no banco do receptor")
	eq(_db_count(a, "madeira"), 0, "e saiu do banco de quem deu")
	eq(_db_count(b, "porrete"), 1)
	var ev: Array = Telemetry.events().filter(func(e: Dictionary) -> bool: return e.get("evento") == "troca")
	check(not ev.is_empty(), "telemetria registra")


func test_receptor_cheio_nao_move_nada() -> void:
	a.server_give_item("madeira", 3)
	for i: int in b.inventory.slots.size():
		if b.inventory.slots[i] == null:
			b.inventory.slots[i] = Items.new_instance("vara_pesca", 1, {})
	var before_a: Array = a.inventory.snapshot()
	var before_b: Array = b.inventory.snapshot()
	_open()
	a.server_trade("oferta", 0, [[_slot_of(a, "madeira"), "madeira", 3]], 0)
	_confirm_both()
	eq(a.inventory.snapshot(), before_a, "nada saiu de quem deu (critério 13)")
	eq(b.inventory.snapshot(), before_b)


func test_falha_de_gravacao_desfaz_os_dois_lados() -> void:
	a.server_give_item("madeira", 2)
	b.stats.gold = 50
	_open()
	a.server_trade("oferta", 0, [[_slot_of(a, "madeira"), "madeira", 2]], 0)
	b.server_trade("oferta", 0, [], 50)
	Session.fail_next_commit = true
	_confirm_both()
	eq(a.inventory.count("madeira"), 2, "voltou")
	eq(b.inventory.count("madeira"), 0)
	eq([a.stats.gold, b.stats.gold], [0, 50], "ouro voltou")


func test_ouro_gasto_depois_de_travar_cancela() -> void:
	b.stats.gold = 30
	_open()
	b.server_trade("oferta", 0, [], 30)
	a.server_trade("travar")
	b.server_trade("travar")
	b.stats.gold = 10  # gastou no meio
	a.server_trade("confirmar")
	b.server_trade("confirmar")
	eq([a.stats.gold, b.stats.gold], [0, 10], "nada mudou")


func test_afastar_cancela_sem_perda() -> void:
	a.server_give_item("madeira", 2)
	_open()
	a.server_trade("oferta", 0, [[_slot_of(a, "madeira"), "madeira", 2]], 0)
	b.position += Vector3(10, 0, 0)
	desk.tick(Time.get_ticks_msec() / 1000.0)
	eq(desk.session_of(1), null, "> 8 m cancela")
	eq(a.inventory.count("madeira"), 2)


func test_vigia_marca_ouro_num_sentido() -> void:
	Telemetry.clear()
	a.stats.gold = 400
	_open()
	a.server_trade("oferta", 0, [], 350)
	_confirm_both()
	var ev: Array = Telemetry.events().filter(func(e: Dictionary) -> bool: return e.get("evento") == "troca")
	eq(ev.size(), 1)
	check(bool(ev[0]["marcada"]), "350 de ouro e nada de volta")
