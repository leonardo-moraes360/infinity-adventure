extends TestCase
## Pets (D17, D25): doma com carne em lobo enfraquecido, pet em campo segue e ataca,
## cresce com os abates, sente fome, come carne ou peixe e dá carga extra.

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


func test_regras_puras() -> void:
	var p: Dictionary = Pets.new_pet("lobo")
	eq(Pets.damage(p), 5)
	eq(Pets.add_xp(p, 60), 1)
	eq(Pets.damage(p), 6, "nível 2 bate mais")
	p["hunger"] = Pets.HUNGRY_BELOW - 1.0
	eq(Pets.damage(p), 3, "com fome bate a metade")
	eq(Pets.sanitize({"species": "dragao"}), {}, "espécie inválida")
	eq(Pets.sanitize({"species": "javali", "level": 99, "xp": 5, "hunger": 500})["level"], Pets.MAX_LEVEL)


func test_fome_cai_com_o_tempo_e_grava() -> void:
	var s := CharacterStats.new()
	s.pet = Pets.new_pet("javali")
	s.tick(900.0)
	check(absf(float(s.pet["hunger"]) - Pets.HUNGER_MAX / 2.0) < 0.01, "metade em 15 min")
	var t := CharacterStats.new()
	t.apply_save(s.to_save())
	eq(t.pet["species"], "javali")
	eq(t.to_dict()["pet"]["fome"], 50)


func test_domar_lobo_enfraquecido() -> void:
	var meat: int = _give("carne")
	check(player.server_use_item(meat).begins_with("Para domar"), "sem animal fraco por perto")
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(1.0, 0, 0)
	wolf.hp = 5
	var result: String = "falhou"
	seed(7)
	for i: int in 10:  # 60% de chance: alguma tentativa pega
		if player.inventory.count("carne") == 0:
			_give("carne")
		result = player.server_use_item(_slot_of("carne"))
		if result == "":
			break
	eq(result, "")
	eq(player.stats.pet["species"], "lobo")
	check(wolf.is_dead(), "o lobo saiu do mundo")
	check(player.pet_node != null and is_instance_valid(player.pet_node), "pet em campo")
	eq(player.max_carry(), Inventory.max_weight(player.stats.level) + Pets.CARRY_BONUS)


func test_pet_ataca_o_alvo_do_dono_e_cresce() -> void:
	player.stats.pet = Pets.new_pet("lobo")
	player.server_spawn_pet()
	var pet: Pet = player.pet_node
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(2.0, 0, 0)
	pet.position = wolf.position + Vector3(-0.8, 0, 0)
	player.last_hit_target = wolf
	var before: int = wolf.hp
	pet._server_tick(0.05)
	check(wolf.hp < before, "pet mordeu o alvo do dono")
	player.server_on_kill(wolf)
	eq(player.stats.pet["xp"], wolf.xp_reward / 2, "metade da XP do abate vai para o pet")


func test_dietas() -> void:
	check(Pets.eats("lobo", "carne") and Pets.eats("lobo", "peixe_truta"), "lobo carnívoro")
	check(not Pets.eats("lobo", "maca"), "lobo não come maçã")
	check(Pets.eats("veado", "erva") and not Pets.eats("veado", "carne"), "veado herbívoro")
	check(Pets.eats("javali", "carne") and Pets.eats("javali", "maca"), "javali onívoro")


func test_alimentar_pet_conforme_a_dieta() -> void:
	player.stats.pet = Pets.new_pet("lobo")
	eq(player.server_use_item(_give("peixe_truta")), "Seu lobo não está com fome.")
	player.stats.pet["hunger"] = 10.0
	eq(player.server_use_item(_give("maca")), "Seu lobo não come maçã (é carnívoro).")
	eq(player.inventory.count("maca"), 1, "não gastou a maçã")
	eq(player.server_use_item(_slot_of("peixe_truta")), "")
	eq(player.stats.pet["hunger"], 45.0)


func test_isca_segue_a_dieta() -> void:
	var wolf: Wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(1.0, 0, 0)
	wolf.hp = 5
	check(player.server_use_item(_give("maca")).begins_with("Para domar"), "lobo não aceita maçã de isca")
	eq(player.stats.pet, {}, "não domou")


func test_pet_some_com_o_dono() -> void:
	player.stats.pet = Pets.new_pet("javali")
	player.server_spawn_pet()
	var pet: Pet = player.pet_node
	world.despawn_player(1)
	await frames(2)
	check(not is_instance_valid(pet), "pet saiu junto")


func _give(def: String) -> int:
	player.server_give_item(def, 1)
	return _slot_of(def)


func _slot_of(def: String) -> int:
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == def:
			return i
	return -1


## Estado gravado v2 (story estado-persistente-v2/001; pets §3.1, §3.8, F2).
func test_estado_v2_padroes_e_limites() -> void:
	var old: Dictionary = Pets.sanitize({"species": "lobo", "level": 10, "xp": 3, "hunger": 50})
	eq(old["name"], "Lobo", "nome padrão = espécie")
	eq(old["hp"], 76, "vida cheia no nível (F2: lobo 10 = 76)")
	eq(old["bond"], 0)
	eq(old["mode"], "segue")
	eq(old["loot_on"], true)
	var bad: Dictionary = Pets.sanitize({"species": "javali", "level": 1, "name": "Nome comprido demais aqui",
		"hp": 9999, "bond": 250, "mode": "voa", "loot_on": false})
	eq(bad["name"], "Javali", "nome inválido volta ao padrão")
	eq(bad["hp"], Pets.max_hp("javali", 1), "vida cortada no máximo")
	eq(bad["bond"], 100, "vínculo em [0, 100]")
	eq(bad["mode"], "segue", "modo inválido")
	eq(bad["loot_on"], false)
	eq(Pets.sanitize({"species": "veado", "name": "Pe_Leve", "bond": -3})["name"], "Pe_Leve")
	# A faixa do GDD diz 154 para o javali 20, mas a própria F2 dá 40 × 1,4 × 2,9 = 162 (vale a fórmula).
	eq(Pets.max_hp("javali", 20), 162, "javali nível 20 pela F2")


func test_estado_v2_ida_e_volta_no_banco() -> void:
	var s := CharacterStats.new()
	s.pet = Pets.sanitize({"species": "lobo", "level": 4, "name": "Fumaca", "hp": 20, "bond": 37, "mode": "fica", "loot_on": false})
	var back := CharacterStats.new()
	back.apply_save(s.to_save())
	eq(back.pet, s.pet, "todos os campos voltam")
