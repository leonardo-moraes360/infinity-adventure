extends TestCase
## Ouro (drop de moedas) e conserto no ferreiro (D16).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_ouro"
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


func _go_to_blacksmith() -> Villager:
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == "ferreiro":
			player.position = v.position + Vector3(0.5, 0, 0)
			return v
	return null


func test_lobo_solta_moedas_que_viram_ouro() -> void:
	await _start_world()
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.potion_drop_chance = 0.0
	var coins: GroundItem = null
	for attempt: int in 40:  # com k_ouro_abate o lobo paga 0 ou 1 (economia §4.1)
		player.server_on_kill(wolf)
		for g: GroundItem in world.loot.get_children():
			if g.def == Items.GOLD:
				coins = g
		if coins:
			break
	check(coins != null, "moedas no chão")
	if coins == null:
		return
	eq(coins.qty, 1, "lobo paga 1 moeda quando paga")
	for g: GroundItem in world.loot.get_children():
		if g != coins:
			g.queue_free()
	await frames(1)
	player.position = coins.position
	var inv_before: Array = player.inventory.to_view()
	eq(player.server_pick_up(), "")
	eq(player.stats.gold, coins.qty, "virou ouro")
	eq(player.inventory.to_view(), inv_before, "não ocupa o inventário")
	eq(player.gold, coins.qty, "dono viu o ouro")


func test_custo_do_conserto() -> void:
	var it: Dictionary = Items.new_gear("espada_aco")
	eq(Items.repair_cost(it), 0, "inteira")
	it["data"]["dur"] = 0
	eq(Items.repair_cost(it), ceili(200 * 2 * Items.REPAIR_GOLD_PER_POINT), "tier 2 quebrada")
	eq(Items.repair_cost(Items.new_instance("carne", 1)), 0, "não é equipamento")


func test_conserto_exige_ferreiro_e_ouro() -> void:
	await _start_world()
	player.wear(Items.Slot.ARMA, 50)
	eq(player.server_repair(1, Items.Slot.ARMA), "longe", "longe do ferreiro")
	check(_go_to_blacksmith() != null, "ferreiro existe")
	eq(player.server_repair(1, Items.Slot.ARMA), "sem ouro")
	player.stats.gold = 100
	eq(player.server_repair(1, Items.Slot.ARMA), "")
	eq(int(player.equipment.slots[Items.Slot.ARMA]["data"]["dur"]), Items.max_durability("porrete"))
	eq(player.stats.gold, 100 - 10, "50 pontos × tier 1 × 0,2")
	eq(player.server_repair(0, -1), "nada", "nada mais a consertar")


func test_consertar_tudo_e_quebrado_volta_a_ter_atributos() -> void:
	await _start_world()
	_go_to_blacksmith()
	var base: int = player.attack_power()
	player.wear(Items.Slot.ARMA, 10_000)
	var spare: Dictionary = Items.new_gear("gibao_couro")
	spare["data"]["dur"] = 100
	player.server_give_item("gibao_couro", 1, spare["data"])
	eq(player.attack_power(), base - 2, "quebrado")
	player.stats.gold = 1000
	eq(player.server_repair(0, -1), "", "tudo")
	eq(player.attack_power(), base, "atributos de volta")
	eq(player.stats.gold, 1000 - 40 - 10)


func test_ouro_e_conserto_gravados_juntos() -> void:
	await _start_world(DB)
	_go_to_blacksmith()
	player.wear(Items.Slot.ARMA, 100)
	player.stats.add_gold(77)
	await frames(1)  # add_gold grava no fim do frame
	eq(player.server_repair(1, Items.Slot.ARMA), "")
	var s := Store.new()
	s.open(DB)
	var acc: int = int(s.find_account("solo")["id"])
	var ch: Dictionary = s.load_character(acc)
	eq(int(ch["gold"]), 77 - 20, "ouro gasto no disco")
	var eq_rows: Array = s.load_items(int(ch["id"]), Store.EQUIPMENT)
	eq(int(eq_rows[0]["data"]["dur"]), Items.max_durability("porrete"), "durabilidade no disco")
	s.close()
