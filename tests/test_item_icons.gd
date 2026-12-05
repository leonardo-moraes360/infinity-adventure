extends TestCase
## Ícones definitivos 40×40 de itens, Relíquias, fallback no chão e exibição 1:1 no inventário.

const GroundItemScene: PackedScene = preload("res://scenes/entities/ground_item.tscn")
const EXPECTED_SIZE: Vector2i = Vector2i(40, 40)


func test_todo_item_em_defs_tem_icone_40x40() -> void:
	check(Items.DEFS.size() >= 60, "catálogo Items.DEFS carregado (%d)" % Items.DEFS.size())
	for id: String in Items.DEFS:
		var tex: Texture2D = Items.icon(id)
		check(tex != null, "ícone de %s existe" % id)
		if tex != null:
			eq(Vector2i(tex.get_size()), EXPECTED_SIZE, "tamanho de %s" % id)


func test_reliquias_usam_icone_proprio_40x40() -> void:
	var rels: Dictionary = Catalog.load_json(Items.RELICS_DATA).get("reliquias", {})
	check(rels.size() >= 3, "relíquias carregadas (%d)" % rels.size())
	for id: String in rels:
		var it: Dictionary = Items.new_relic(id)
		var base_def: String = String(it["def"])
		var base_path: String = Items.icon_path(base_def)
		var relic_path: String = Items.icon_path(base_def, it["data"])
		check(relic_path != base_path, "%s usa caminho distinto do item base" % id)
		check(relic_path.ends_with("/%s.png" % id), "%s aponta para %s.png" % [id, id])
		var tex: Texture2D = Items.icon(base_def, it["data"])
		check(tex != null, "textura da relíquia %s carregada" % id)
		if tex != null:
			eq(Vector2i(tex.get_size()), EXPECTED_SIZE, "tamanho da relíquia %s" % id)


func test_catalogo_completo_100_itens_em_assets() -> void:
	var raw: String = FileAccess.get_file_as_string("res://tools/art/itens_catalogo.json")
	var parsed: Variant = JSON.parse_string(raw)
	check(parsed is Dictionary, "itens_catalogo.json válido")
	if not (parsed is Dictionary):
		return
	var itens: Array = parsed.get("itens", [])
	check(itens.size() >= 100, "pelo menos os 100 itens do catálogo v2 (cresce com a produção)")
	for entry: Variant in itens:
		var id: String = String(entry["id"])
		var path: String = "res://assets/art/itens/%s.png" % id
		check(ResourceLoader.exists(path), "asset existe: %s" % path)
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path) as Texture2D
			check(tex != null, "asset carregável: %s" % path)
			if tex != null:
				eq(Vector2i(tex.get_size()), EXPECTED_SIZE, "asset 40×40: %s" % id)


func test_fallback_item_chao_e_escala_no_mundo() -> void:
	check(ResourceLoader.exists(Items.GROUND_FALLBACK_ICON), "item_chao.png existe")
	var fallback: Texture2D = load(Items.GROUND_FALLBACK_ICON) as Texture2D
	check(fallback != null, "item_chao.png carregável")
	if fallback != null:
		eq(Vector2i(fallback.get_size()), EXPECTED_SIZE, "item_chao.png é 40×40")
	var g: GroundItem = GroundItemScene.instantiate()
	var relic: Dictionary = Items.new_relic("baioneta_3o_batalhao")
	g.setup(relic, PackedInt32Array([1]))
	eq(g.relic_id, "baioneta_3o_batalhao", "GroundItem extrai relic_id no setup")
	tree.root.add_child(g)
	if g._icon == null:
		g._build_visuals()
	check(g._icon != null and g._icon.texture != null, "GroundItem criou Sprite3D com textura")
	if g._icon != null and g._icon.texture != null:
		check(g._icon.texture.resource_path.ends_with("/baioneta_3o_batalhao.png"),
			"GroundItem usa ícone da Relíquia")
		var world_h: float = g._icon.pixel_size * float(g._icon.texture.get_width())
		check(absf(world_h - Iso.PIXEL_SIZE * 24.0) < 0.0001,
			"altura no mundo mantida em 24*PIXEL_SIZE (obtido %.6f)" % world_h)
	eq(g._label.text, Items.relic_def("baioneta_3o_batalhao")["nome"],
		"GroundItem mostra nome próprio da Relíquia")
	g.queue_free()
	await frames(1)


func test_slot_inventario_exibe_40x40_e_icone_reliquia() -> void:
	var slot := InventoryWindow.SlotView.new()
	tree.root.add_child(slot)
	await frames(1)
	eq(slot._icon.custom_minimum_size, Vector2(40, 40), "SlotView usa ícone 40×40 (1:1)")
	var relic: Dictionary = Items.new_relic("lanterna_patrulha")
	slot.show_item([relic["def"], 1, relic["data"]])
	check(slot._icon.texture != null, "SlotView carregou textura da Relíquia")
	if slot._icon.texture != null:
		check(slot._icon.texture.resource_path.ends_with("/lanterna_patrulha.png"),
			"SlotView usa ícone dedicado da Lanterna da Patrulha")
	slot.queue_free()
	await frames(1)
