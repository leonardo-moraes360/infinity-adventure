extends TestCase
## Criação de personagem e aparência por paleta (D2, D18).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_aparencia"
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


func _look(changes: Dictionary) -> Dictionary:
	var l: Dictionary = Appearance.default_look()
	l.merge(changes, true)
	return l


func test_rampa_expandida_igual_a_da_arte() -> void:
	# paleta.rampas_hd()["pele"] em tools/art/paleta.py
	var hd: Array = Appearance.expand_ramp(Appearance.SKIN["clara"]).map(func(c: Color) -> String: return "#" + c.to_html(false))
	eq(hd, ["#f2c9a0", "#e5b48d", "#d9a07a", "#c08362", "#a8664a", "#915341", "#7a4038"])


func test_validacao_e_preco() -> void:
	eq(Appearance.validate(Appearance.default_look()), "")
	eq(Appearance.validate(_look({"cor_pele": "verde"})), "Opção inválida.")
	eq(Appearance.validate({"sexo": "f"}), "Aparência incompleta.")
	var base: Dictionary = Appearance.default_look()
	eq(Appearance.price(base, base), 0)
	eq(Appearance.price(base, _look({"cor_cabelo": "ruivo"})), Appearance.PRICE_LOOK)
	eq(Appearance.price(base, _look({"sexo": "f", "cor_cabelo": "ruivo"})), Appearance.PRICE_SEX)


func test_troca_de_cor_do_cabelo_na_composicao() -> void:
	eq(Appearance.recolor_map(Appearance.default_look()), {}, "padrão não troca nada")
	var path: String = Player.LAYER_DIR + "cabeca/cabelo_curto_m.png"
	var look: Dictionary = _look({"cor_cabelo": "loiro"})
	var c: Dictionary = SpriteSheet.compose_layers([path], Appearance.recolor_map(look), Appearance.key(look))
	var img: Image = c["texture"].get_image()
	var brown: int = 0
	var blond: int = 0
	var src: Array = Appearance.expand_ramp(Appearance.HAIR["castanho"]).map(func(x: Color) -> String: return x.to_html(false))
	var dst: Array = Appearance.expand_ramp(Appearance.HAIR["loiro"]).map(func(x: Color) -> String: return x.to_html(false))
	for y: int in range(0, img.get_height(), 2):
		for x: int in range(0, img.get_width(), 2):
			var px: Color = img.get_pixel(x, y)
			if px.a < 0.5:
				continue  # pixels invisíveis (borda de alpha do import)
			var h: String = px.to_html(false)
			if h in src:
				brown += 1
			elif h in dst:
				blond += 1
	eq(brown, 0, "nenhum tom castanho sobrou")
	check(blond > 100, "cabelo loiro (%d px amostrados)" % blond)


func test_criacao_gratis_uma_vez_depois_so_na_barbeira() -> void:
	await _start_world()
	eq(player.state["criado"], false, "personagem novo ainda não criado")
	eq(player.server_customize(_look({"sexo": "f", "cabelo": "cabelo_longo"})), "", "criação grátis")
	eq(player.state["sexo"], "f")
	eq(player.state["criado"], true)
	eq(player.server_customize(_look({"sexo": "m"})), "longe", "depois, só com a barbeira")
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == "barbeira":
			player.position = v.position + Vector3(0.5, 0, 0)
	eq(player.server_customize(_look({"sexo": "m"})), "sem ouro")
	player.stats.gold = 60
	eq(player.server_customize(_look({"sexo": "m", "cor_pele": "morena"})), "")
	eq(player.stats.gold, 10, "troca de sexo custa 50")
	eq(player.server_customize(_look({"sexo": "m", "cor_pele": "morena", "cor_olhos": "azul"})), "sem ouro", "olhos custam 20")
	eq(player.stats.appearance["cor_olhos"], "escuro", "não mudou")


func test_criacao_com_graca_nasce_vagante_de_mana_com_cajado() -> void:
	await _start_world()
	eq(player.server_customize(_look({"sexo": "f"}), true), "", "criação com Graça")
	eq(player.state["class_id"], GameClasses.Id.VAGANTE_GRACA)
	eq(player.state["max_stamina"], 0, "vagante com Graça usa mana")
	var weapon: Variant = player.equipment.slots[Items.Slot.ARMA]
	eq(weapon["def"] if weapon != null else "", "cajado_carvalho", "trocou o porrete pelo cajado")
	check(player.inventory.count("porrete") == 1, "porrete foi para o inventário")
	for v: Villager in tree.get_nodes_in_group("villagers"):
		if v.kind == "barbeira":
			player.position = v.position + Vector3(0.5, 0, 0)
	player.stats.gold = 100
	eq(player.server_customize(_look({"sexo": "m"}), false), "")
	eq(player.state["class_id"], GameClasses.Id.VAGANTE_GRACA, "a barbeira não muda a Graça")


func test_aparencia_e_ouro_sobrevivem_a_reiniciar() -> void:
	await _start_world(DB)
	player.server_customize(_look({"sexo": "f", "cor_cabelo": "ruivo"}))
	await frames(1)
	world.queue_free()
	world = null
	await frames(1)
	Session.stop_server()
	await _start_world(DB)
	eq(player.stats.appearance, _look({"sexo": "f", "cor_cabelo": "ruivo"}))
	check(player.stats.customized, "não pede a criação de novo")
