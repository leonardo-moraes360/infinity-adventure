extends TestCase
## Flora regional e nós novos (story bestiario/006; bestiário §3.10, §3.11, §8 #10).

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
	player._gather_rng.seed = 4


func after_each() -> void:
	WorldClock._fixed = 0.3
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _flower_tile() -> Vector2i:
	for t: Vector2i in Gathering.nodes():
		if String(Gathering.nodes()[t]["item"]) == "flor_da_lua":
			return t
	return Vector2i(-1, -1)


func test_nos_do_slice_em_dados_com_itens_no_catalogo() -> void:
	var items: Dictionary = {}
	for t: Vector2i in Gathering.nodes():
		items[String(Gathering.nodes()[t]["item"])] = true
	for it: String in ["raiz_de_bruxa", "flor_da_lua", "musgo_de_veio"]:
		check(items.has(it), "nó de %s" % it)
		check(Items.exists(it), "%s no catálogo" % it)
		check(not Recipes.plant(it).is_empty(), "%s tem qualidade na alquimia" % it)
	for cut: String in ["cardo_cinza", "mel", "junco", "cogumelo_trincheira"]:
		check(not items.has(cut), "%s não nasce no slice" % cut)


func test_flor_da_lua_so_a_noite() -> void:
	var t: Vector2i = _flower_tile()
	check(t.x >= 0)
	eq(Gathering.item_at(t), "flor_da_lua")
	player.position = WorldLayout.cell_center(t.x, t.y) + Vector3(0.9, 0, 0)
	player.server_give_item("foice", 1)
	WorldClock._fixed = 0.3
	eq(player.server_start_gather(), "A flor-da-lua só abre à noite.")
	WorldClock._fixed = 0.7
	eq(player.server_start_gather(), "")
	player._tick_gather(2.5)
	check(player.inventory.count("flor_da_lua") >= 1, "colheu à noite")


func test_bolota_cai_do_carvalho_e_alimenta_o_javali() -> void:
	eq(String(Catalog.load_json(Gathering.DATA)["secundarios"]["carvalho"]["item"]), "bolota")
	check(Pets.eats("javali", "bolota"), "javali (onívoro) come bolota")
	check(not Pets.eats("veado", "bolota"), "veado não")
	check(not Pets.eats("lobo", "bolota"), "lobo não")
	player.stats.pet = Pets.new_pet("javali")
	player.stats.pet["hunger"] = 50.0
	player.inventory.add("bolota", 1)
	for i: int in player.inventory.slots.size():
		var it: Variant = player.inventory.slots[i]
		if it != null and it["def"] == "bolota":
			eq(player.server_use_item(i), "")
	eq(float(player.stats.pet["hunger"]), 65.0, "+15")


func test_receitas_de_estamina_e_mana_abertas() -> void:
	check(Recipes.get_def("pocao_estamina").has("nucleo"), "estamina: núcleo de Fluidez")
	check(Recipes.get_def("pocao_mana").has("nucleo"), "mana: núcleo de Fluidez")
	eq(String(Recipes.plant("raiz_de_bruxa")["qualidade"]), "fluidez")
	eq(String(Recipes.plant("flor_da_lua")["qualidade"]), "fluidez")
