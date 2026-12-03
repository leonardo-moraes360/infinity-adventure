extends TestCase
## Inventário de slots com peso (D4, D9) e itens no servidor.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_inventario"
const DB: String = DIR + "/world.db"

var world: World
var player: Player


func before_each() -> void:
	_wipe()


func after_each() -> void:
	if world:
		world.queue_free()
		world = null
		await frames(1)
	Session.stop_server()
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func _start_world(db: String = ":memory:") -> void:
	Session.start_server(db)
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)


# --- Lógica pura ----------------------------------------------------------------

func test_empilha_e_usa_slots_vazios() -> void:
	var inv := Inventory.new()
	var r: Dictionary = inv.add("carne", 25)
	eq(r["added"], 25)
	eq(Array(r["changed"]), [0, 1, 2], "10 + 10 + 5")
	eq(inv.slots[2]["qty"], 5)
	r = inv.add("carne", 7)
	eq(Array(r["changed"]), [2, 3], "completa a pilha incompleta antes")
	eq(inv.count("carne"), 32)


func test_nao_passa_do_numero_de_slots() -> void:
	var inv := Inventory.new(2)
	var r: Dictionary = inv.add("pele_urso", 12)  # pilha de 5
	eq(r["added"], 10, "só cabem 2 pilhas")
	eq(inv.room_for("pele_urso"), 0)


func test_item_rolado_nao_empilha() -> void:
	var inv := Inventory.new()
	inv.add("couro", 1, {"durabilidade": 50})
	inv.add("couro", 1)
	eq(inv.slots[0]["qty"], 1)
	eq(inv.slots[1]["qty"], 1, "foi para outro slot")


func test_remove_das_ultimas_pilhas_e_e_tudo_ou_nada() -> void:
	var inv := Inventory.new()
	inv.add("carne", 15)
	eq(Array(inv.remove("carne", 99)), [], "não tem o bastante: nada muda")
	eq(inv.count("carne"), 15)
	eq(Array(inv.remove("carne", 6)), [1, 0])
	eq(inv.slots[1], null, "pilha de 5 acabou")
	eq(inv.slots[0]["qty"], 9)


func test_mover_junta_troca_e_divide() -> void:
	var inv := Inventory.new()
	inv.add("carne", 8)        # slot 0
	inv.add("couro", 3)        # slot 1
	inv.slots[2] = Items.new_instance("carne", 5)
	eq(Array(inv.move(2, 0)), [2, 0], "junta até o limite da pilha")
	eq(inv.slots[0]["qty"], 10)
	eq(inv.slots[2]["qty"], 3, "sobra fica")
	eq(Array(inv.move(0, 1)), [0, 1], "troca itens diferentes")
	eq(inv.slots[0]["def"], "couro")
	eq(Array(inv.move(1, 5, 4)), [1, 5], "divide em slot vazio")
	eq(inv.slots[5]["qty"], 4)
	eq(inv.slots[1]["qty"], 6)
	eq(Array(inv.move(1, 0, 2)), [], "não divide em cima de outro item")
	eq(Array(inv.move(0, 99)), [], "slot inválido")


func test_peso_e_carga_maxima() -> void:
	var inv := Inventory.new()
	inv.add("pele_lobo", 4)
	inv.add("pocao_vida", 10)
	check(is_equal_approx(inv.weight(), 4 * 2.5 + 10 * 0.3), "peso somado")
	eq(Inventory.max_weight(1), 31.0)


func test_to_view_nao_expoe_uid() -> void:
	var inv := Inventory.new()
	inv.add("couro", 1)
	inv.add("couro", 1, {"dur": 5})
	inv.slots[0]["uid"] = 77
	eq(inv.to_view()[0], ["couro", 1])
	eq(inv.to_view()[1], ["couro", 1, {"dur": 5}], "dados do próprio item vão para o dono")


# --- No servidor ------------------------------------------------------------------

func test_novo_personagem_comeca_com_pocoes() -> void:
	await _start_world()
	for kind: int in Items.POTIONS:
		eq(player.inventory.count(Items.potion_def(kind)), Items.STARTING_POTIONS, Items.potion_name(kind))
	check(not player.inventory_view.is_empty(), "dono recebeu o inventário")


func test_mover_e_largar_pelo_rpc_vai_para_o_chao() -> void:
	await _start_world()
	player.rpc_discard_item.rpc_id(1, 1)  # poções de mana
	var g: GroundItem = world.nearest_ground_item(player.position, 2.0, 0)
	check(g != null, "caiu no chão")
	if g:
		eq([g.def, g.qty, g.reserved], ["pocao_mana", Items.STARTING_POTIONS, false], "livre para todos")


func test_carga_pesada_deixa_lento_e_acima_de_120_trava() -> void:
	await _start_world()
	var start: Vector3 = player.position
	player.rpc_input.rpc_id(1, Vector2(1, 0))  # vem do próprio dono (host)
	await frames(10)
	var normal: float = player.position.distance_to(start)
	player.position = start
	player.server_give_item("pele_urso", 5)  # 30 kg + poções: entre 100% e 120% de 31 kg
	check(player.load_ratio() > 1.0 and player.load_ratio() <= 1.2, "carga pesada: %.2f" % player.load_ratio())
	await frames(10)
	var heavy: float = player.position.distance_to(start)
	check(heavy < normal * 0.75, "mais lento (%.2f < %.2f)" % [heavy, normal])
	player.server_give_item("pele_lobo", 3)
	check(player.load_ratio() > 1.2, "passou de 120%")
	player.position = start
	await frames(10)
	check(player.position.distance_to(start) < 0.001, "travado")
	player.rpc_input.rpc_id(1, Vector2.ZERO)


func test_mover_e_descartar_pelo_rpc() -> void:
	await _start_world()
	player.rpc_move_item.rpc_id(1, 0, 10, -1)
	eq(player.inventory.slots[10]["def"], "pocao_vida", "moveu")
	eq(player.inventory_view[10], ["pocao_vida", Items.STARTING_POTIONS], "dono viu")
	player.rpc_discard_item.rpc_id(1, 10)
	eq(player.inventory.count("pocao_vida"), 0, "descartou")
	player.rpc_move_item.rpc_id(1, 50, 0, -1)  # inválido: ignorado sem erro
	player.rpc_use_item.rpc_id(1, 20)  # slot vazio


func test_itens_sobrevivem_a_reiniciar_o_servidor() -> void:
	await _start_world(DB)
	player.server_give_item("couro", 3)
	player.server_move_item(0, 12, -1)  # poções de vida para o slot 12
	player.server_move_item(1, 13, 2)   # divide as de mana
	var expected: Array = player.inventory.to_view()
	world.queue_free()
	world = null
	await frames(1)
	Session.stop_server()
	await _start_world(DB)
	eq(player.inventory.to_view(), expected, "mesmos itens nos mesmos slots")
	var uids: Dictionary = {}
	for it: Variant in player.inventory.slots:
		if it != null:
			check(int(it["uid"]) > 0, "todo item tem uid")
			check(not uids.has(it["uid"]), "uid único")
			uids[it["uid"]] = true


func test_migracao_converte_pocoes_antigas_em_itens() -> void:
	# Banco no formato da versão 1 (antes dos itens).
	var s := Store.new()
	s.open(DB)
	s.close()
	var db := SQLite.new()
	db.path = ProjectSettings.globalize_path(DB)
	db.verbosity_level = SQLite.QUIET
	db.open_db()
	db.query("DROP TABLE item")
	db.query("""CREATE TABLE character_v1 (id INTEGER PRIMARY KEY, account_id INTEGER NOT NULL,
		name TEXT NOT NULL, class_id INTEGER NOT NULL, level INTEGER NOT NULL, xp INTEGER NOT NULL,
		hp REAL NOT NULL, mana REAL NOT NULL, stamina REAL NOT NULL, pos_x REAL NOT NULL,
		pos_z REAL NOT NULL, potions_json TEXT NOT NULL, updated_at INTEGER NOT NULL)""")
	db.query("DROP TABLE character")
	db.query("ALTER TABLE character_v1 RENAME TO character")
	db.query("INSERT INTO account (id, name, pass_hash, pass_salt, pass_iter, created_at) VALUES (1, 'velho', x'00', x'00', 1, 0)")
	db.query("""INSERT INTO character VALUES (1, 1, 'velho', 0, 4, 0, 50, 0, 40, 10, 10,
		'{"0": 5, "1": 0, "2": 2}', 0)""")
	db.query("UPDATE schema_version SET version = 1")
	db.close_db()

	s = Store.new()
	eq(s.open(DB), OK, "migra para a versão 2")
	eq(s.schema_version(), Store.MIGRATIONS.size())
	var items: Array = s.load_items(1)
	eq(items.size(), 2, "poção de mana com 0 não vira item")
	eq([items[0]["def"], items[0]["qty"], items[0]["slot"]], ["pocao_vida", 5, 0])
	eq([items[1]["def"], items[1]["qty"], items[1]["slot"]], ["pocao_estamina", 2, 2])
	eq(int(s.load_character(1)["level"]), 4, "personagem intacto")
	s.close()
