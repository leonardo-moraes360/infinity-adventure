extends TestCase
## Estado do pet: nome, vida, vínculo e modo (story pets/001; pets §3.1, §3.8, F2, F5, §5, §8 #14).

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
	world.queue_free()
	await frames(1)
	Session.stop_server()


func test_sanitizacao_com_padroes_e_limites() -> void:
	var p: Dictionary = Pets.sanitize({"species": "lobo", "level": 10, "hunger": 50, "bond": 400, "hp": 9999, "mode": "dança"})
	eq(p["name"], "Lobo", "sem nome: o da espécie")
	eq(p["hp"], 76, "vida acima do máximo vira o máximo (F2: lobo 10 = 76)")
	eq(p["bond"], 100, "vínculo limitado a 100")
	eq(p["mode"], "segue")
	eq(p["loot_on"], true)
	eq(Pets.sanitize({"species": "lobo", "bond": -5})["bond"], 0)
	eq(Pets.max_hp("javali", 20), 162, "javali 20 com Couro grosso: 40 × 1,4 × 2,9 (o GDD diz 154 na faixa; a fórmula dá 162)")


func test_vinculo_pela_f5_e_faixas() -> void:
	var p: Dictionary = Pets.new_pet("lobo")
	var acc: Dictionary = {}
	eq(Pets.tick_bond(p, acc, 599.0), 0, "antes de 10 min, nada")
	eq(Pets.tick_bond(p, acc, 1.0), 1, "10 min online com fome ≥ 30: +1")
	p["hunger"] = 10.0
	eq(Pets.tick_bond(p, acc, 600.0), 0, "com fome entre 0 e 30: nada")
	p["hunger"] = 0.0
	eq(Pets.tick_bond(p, acc, 600.0), -1, "faminto: −1")
	for b: Array in [[0, "Arisco"], [24, "Arisco"], [25, "Manso"], [50, "Leal"], [75, "Companheiro"], [100, "Companheiro"]]:
		eq(Pets.bond_band(b[0]), b[1], "vínculo %d" % b[0])


func test_comida_com_fome_abaixo_de_50_da_vinculo() -> void:
	player.stats.pet = Pets.new_pet("lobo")
	player.stats.pet["hunger"] = 40.0
	player.inventory.add("carne", 2)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "carne":
			eq(player.server_use_food(i), "")
			break
	eq(int(player.stats.pet["bond"]), 2, "+2 por comida com fome < 50")


func test_nome_sugerido_rotulo_e_renomear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var n: String = Pets.pick_name("javali", rng)
	check(n in Catalog.load_json(Pets.NAMES_DATA)["javali"], "da lista da espécie")
	check(Pets.valid_name(n), "passa no filtro")
	eq(Pets.label("Cinza", 7), "Cinza · Nv 7")
	eq(player.server_rename_pet("Cinza"), "Você não tem pet.")
	player.stats.pet = Pets.new_pet("lobo")
	check(player.server_rename_pet("um nome longo demais aqui") != "", "recusa nome inválido")
	eq(player.server_rename_pet("Trinca"), "")
	eq(Pets.display_name(player.stats.pet), "Trinca")
	var back: Dictionary = Pets.sanitize(JSON.parse_string(JSON.stringify(player.stats.pet)))
	eq(back["name"], "Trinca", "o nome grava")


func test_numeros_iguais_com_e_sem_graca() -> void:
	var a: Dictionary = Pets.sanitize({"species": "lobo", "level": 10, "hunger": 20})
	player.stats.class_id = GameClasses.Id.VAGANTE
	var sem: Array = [Pets.damage(a), Pets.max_hp("lobo", 10)]
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	eq([Pets.damage(a), Pets.max_hp("lobo", 10)], sem, "o nascimento não muda dano nem vida")
