extends TestCase
## Sumidouros e atomicidade (story economia/004; economia §3.3, §4.3, §4.4, §4.8, §5, §8).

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


func after_each() -> void:
	Session.fail_next_commit = false
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _near(kind: String) -> void:
	for v: Villager in world.villagers.get_children():
		if v.kind == kind:
			player.position = v.position + Vector3(0.5, 0, 0)
			v.position = player.position + Vector3(0.5, 0, 0)
			v.set_physics_process(false)


func _damaged(def: String, missing: int) -> int:
	var g: Dictionary = Items.new_gear(def)
	g["data"]["dur"] = Items.max_durability_of(g) - missing
	g["data"]["marca"] = true
	player.inventory.add(def, 1, g["data"])
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == def and it["data"].get("marca", false):
			it["data"].erase("marca")
			return i
	return -1


func test_conserto_pela_formula() -> void:
	var t1: Dictionary = Items.new_gear("porrete")
	t1["data"]["dur"] = Items.max_durability_of(t1) - 7
	eq(Items.repair_cost(t1), ceili(0.2 * 7 * 1), "tier 1: ceil")
	var t2: Dictionary = Items.new_gear("espada_aco", {}, [{"id": "duravel", "v": 50}])
	t2["data"]["dur"] = 10
	eq(Items.repair_cost(t2), ceili(0.2 * (Items.max_durability_of(t2) - 10) * 2), "tier 2 com a máxima da instância")


func test_consertar_tudo_sem_ouro_nao_cobra() -> void:
	_near("ferreiro")
	_damaged("porrete", 100)
	_damaged("gibao_couro", 100)
	player.stats.gold = 10
	eq(player.server_repair(0, -1), "sem ouro")
	eq(player.stats.gold, 10, "nada cobrado")


func test_item_a_item_conserta_o_que_der() -> void:
	_near("ferreiro")
	var slot: int = _damaged("porrete", 100)
	player.stats.gold = 7  # 7 / 0,2 = 35 pontos
	eq(player.server_repair(0, slot), "")
	eq(player.stats.gold, 0)
	eq(int(player.inventory.slots[slot]["data"]["dur"]), Items.max_durability("porrete") - 100 + 35, "35 pontos")


func test_ilsa_trata_com_o_ouro_que_houver() -> void:
	var ilsa: Villager = World.VillagerScene.instantiate()  # o mapa de teste não tem a Ilsa
	ilsa.kind = "curandeira"
	world.villagers.add_child(ilsa)
	_near("curandeira")
	player.stats.class_id = GameClasses.Id.VAGANTE
	player.stats.exposure = 40.0
	player.stats.gold = 23
	eq(player.server_treat_exposure(), "")
	eq(player.stats.gold, 3, "cobrou 20")
	eq(player.stats.exposure, 36.0, "tratou 4")
	check(player.server_treat_exposure() != "", "com 3 de ouro não trata")


func test_evolucao_custa_500() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE
	player.stats.level = 15
	player.stats.gold = 499
	var target: int = GameClasses.evolutions_of(GameClasses.Id.VAGANTE)[0]
	eq(player.stats.evolve(target), "Faltam 1 de ouro.")
	player.stats.gold = 1265
	eq(player.stats.evolve(target), "")
	eq(player.stats.gold, 765)


func test_falha_na_gravacao_nao_muda_o_ouro() -> void:
	_near("ferreiro")
	var slot: int = _damaged("porrete", 50)
	player.stats.gold = 100
	var dur: int = int(player.inventory.slots[slot]["data"]["dur"])
	Session.fail_next_commit = true
	eq(player.server_repair(0, slot), "erro")
	eq(player.stats.gold, 100, "ouro igual")
	eq(int(player.inventory.slots[slot]["data"]["dur"]), dur, "item igual")


func test_ouro_nunca_negativo() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var st := CharacterStats.new()
	for i: int in 10000:
		var amount: int = rng.randi_range(0, 60)
		if rng.randf() < 0.5:
			st.add_gold(amount)
		else:
			st.spend_gold(amount)
		if st.gold < 0:
			check(false, "ouro negativo na transação %d" % i)
			return
	check(st.gold >= 0)
