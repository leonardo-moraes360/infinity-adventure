extends TestCase
## Loja do Otávio (story economia/003; economia §3.3, §4.5; itens §3.12).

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
	player.set_physics_process(false)
	for v: Villager in world.villagers.get_children():
		if v.kind == "mercador":
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.set_physics_process(false)


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_precos_nas_4_faixas_de_reputacao() -> void:
	var cases: Dictionary = {"pocao_vida": [15, 15, 14, 14], "gibao_couro": [35, 35, 33, 32], "porrete": [40, 40, 38, 36], "elmo_ferro": [25, 25, 24, 23]}
	var reps: Array = [0, 150, 350, 700]
	for def: String in cases:
		for i: int in 4:
			eq(Economy.shop_price(def, reps[i], ["foice", "vara_pesca", "machado_lenhador"]), cases[def][i], "%s com rep %d" % [def, reps[i]])


func test_o_que_nao_esta_a_venda() -> void:
	var list: Array = Economy.shop_list()
	for def: String in list:
		check(Economy.shop_value(def) > 0, "%s tem preço" % def)
		if Items.is_gear(def):
			eq(int(Items.gear(def)["tier"]), 1, "%s é tier 1" % def)
	for def: String in ["espada_aco", "circuito_lamina", "pele_lobo", "unguento_resina", "cota_malha"]:
		check(not def in list, "%s fora da loja" % def)
		eq(Economy.shop_value(def), 0)


func test_primeira_ferramenta_gratis_e_a_segunda_paga() -> void:
	player.stats.gold = 100
	eq(player.server_buy("foice"), "")
	eq(player.stats.gold, 100, "1ª foice grátis")
	eq(player.server_buy("foice"), "")
	eq(player.stats.gold, 90, "2ª custa 10")
	var back: Dictionary = Quests.sanitize_state(Quests.pack_state({}, player.stats.story))
	check("foice" in back["story"]["ferramentas"], "registro fica salvo")


func test_compra_entrega_item_simples_comum() -> void:
	player.stats.gold = 50
	eq(player.server_buy("porrete"), "")
	eq(player.stats.gold, 10)
	for it: Variant in player.inventory.slots:
		if it != null and it["def"] == "porrete":
			check(not it["data"].has("feitios") and not it["data"].has("q"), "Simples, grau Comum, sem feitio")


func test_sem_ouro_ou_sem_espaco_recusa_inteira() -> void:
	player.stats.gold = 10
	check(player.server_buy("porrete").begins_with("Otávio: Custa"), "sem ouro")
	eq(player.stats.gold, 10)
	player.stats.gold = 1000
	for i: int in player.inventory.slots.size():
		if player.inventory.slots[i] == null:
			player.inventory.slots[i] = Items.new_instance("pena", 1)
	eq(player.server_buy("elmo_ferro"), "Sem espaço no inventário.")
	eq(player.stats.gold, 1000, "nenhum ouro sai")
