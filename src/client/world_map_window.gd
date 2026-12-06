class_name WorldMapWindow
extends PanelContainer
## Mapa completo da região (tecla M): terreno inteiro via MinimapData, fronteiras sutis de
## zona, nomes das faixas de nível, marcos nomeados, aldeões com !/?, marcas/destinos de
## missão e posição do jogador em tempo real.

const CANVAS_SIZE := Vector2(640, 480)

## Faixas de nível exibidas junto ao nome de cada zona (docs/design/regiao-inicial.md §0.2).
const ZONE_LEVELS: Dictionary = {
	1: "Segura",
	2: "Nv 1–4",
	3: "Nv 4–10",
	4: "Nv 10–15",
	5: "Nv 1–5",
	6: "Nv 3–12",
}

## Marcos principais destacados no mapa (chave de data/npcs/lugares.json -> rótulo curto).
const LANDMARKS: Array = [
	["praca", "Praça"],
	["portao", "Portão Leste"],
	["galinheiro", "Campos / Galinheiro"],
	["posto_abandonado", "Posto Abandonado"],
	["clareira", "Clareira da Lua"],
	["mirante", "Mirante"],
	["pedra_do_uivo", "Pedra do Uivo"],
]

var data: MinimapData = MinimapData.new()
var focus: Node3D
var quest_badges: Dictionary = {}
var quest_marks: Array = []
var quest_targets: Array = []
var objective_hint: String = ""

var _title: Label
var _where_label: Label
var _hint_label: Label
var _canvas: Control
var _map_tex: ImageTexture
var _tex_map_size: Vector2i = Vector2i.ZERO
var _zone_centers: Dictionary = {}  ## zone_id -> Vector2 (em tiles)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 12)
	var title_box: PanelContainer = UiKit.title_label("Mapa da Região · Pedravale")
	_title = title_box.find_children("*", "Label", true, false)[0] as Label
	head.add_child(title_box)
	_where_label = Label.new()
	_where_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_where_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_where_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_where_label.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_where_label.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	head.add_child(_where_label)
	box.add_child(head)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_500, 2, 2.0, 4))
	_canvas = Control.new()
	_canvas.custom_minimum_size = CANVAS_SIZE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_region)
	frame.add_child(_canvas)
	box.add_child(frame)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_hint_label.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(CANVAS_SIZE.x, 0)
	_hint_label.visible = false
	box.add_child(_hint_label)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 12)
	var legend := Label.new()
	legend.text = "● Você   ◆ Objetivo   ! / ? Missão   ▪ Marco"
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	legend.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	foot.add_child(legend)

	var close := Button.new()
	close.text = "Fechar (M / Esc)"
	UiKit.style_button(close, &"normal")
	close.pressed.connect(close_window)
	foot.add_child(close)
	box.add_child(foot)


func toggle() -> void:
	if visible:
		close_window()
	else:
		open_window()


func open_window() -> void:
	_ensure_texture()
	_refresh_header()
	if not visible:
		Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)
	if _canvas:
		_canvas.queue_redraw()


func close_window() -> void:
	if visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)


## Limpa a textura em cache (ex.: se o mapa mudar).
func clear_cache() -> void:
	_map_tex = null
	_tex_map_size = Vector2i.ZERO
	_zone_centers.clear()


## Atualiza os dados de missões vindos de player.state.
func update_quests(state: Dictionary) -> void:
	quest_badges = state.get("missao_badges", {})
	quest_marks = state.get("marcas", [])
	var details: Array = state.get("missoes_detalhe", [])
	var next_story: Dictionary = state.get("proxima_historia", {})
	var targets: Array = []
	var hint_parts: Array[String] = []
	for item: Dictionary in details:
		var dest: Array = item.get("destino", [])
		if dest.size() >= 2:
			targets.append({"p": dest, "historia": String(item.get("tipo", "")) == "historia", "nome": String(item.get("nome", ""))})
		if hint_parts.is_empty():
			var prefix: String = "[História]" if String(item.get("tipo", "")) == "historia" else "[Sec.]"
			hint_parts.append("%s %s — %s" % [prefix, String(item.get("nome", "")), String(item.get("passo", ""))])
	if targets.is_empty() and not next_story.is_empty():
		var ndest: Array = next_story.get("destino", [])
		if ndest.size() >= 2:
			targets.append({"p": ndest, "historia": true, "nome": String(next_story.get("titulo", ""))})
	if not next_story.is_empty() and String(next_story.get("texto", "")) != "":
		hint_parts.append("▸ %s: %s" % [String(next_story.get("titulo", "História")), String(next_story.get("texto", ""))])
	quest_targets = targets
	objective_hint = "   |   ".join(hint_parts)
	if visible:
		_refresh_header()
		if _canvas:
			_canvas.queue_redraw()


func _process(_delta: float) -> void:
	if visible and _canvas and is_instance_valid(focus):
		_refresh_header()
		_canvas.queue_redraw()


func _refresh_header() -> void:
	if _where_label != null and is_instance_valid(focus):
		var z: int = WorldLayout.zone(floori(focus.position.x), floori(focus.position.z))
		var zname: String = String(MapPalette.ZONE_NAMES.get(z, ""))
		var zlvl: String = String(ZONE_LEVELS.get(z, ""))
		if zname != "":
			_where_label.text = "%s (%s) · [%d, %d]" % [zname, zlvl, floori(focus.position.x), floori(focus.position.z)]
		else:
			_where_label.text = "[%d, %d]" % [floori(focus.position.x), floori(focus.position.z)]
	if _hint_label != null:
		_hint_label.text = objective_hint
		_hint_label.visible = objective_hint != ""


## Retângulo dentro do canvas onde a textura do mapa é encaixada preservando proporção.
func map_rect() -> Rect2:
	var ms: Vector2i = data.size()
	var cs: Vector2 = _canvas.size if _canvas and _canvas.size.x > 0.0 else CANVAS_SIZE
	if ms.x <= 0 or ms.y <= 0:
		return Rect2(Vector2.ZERO, cs)
	var scale_f: float = minf(cs.x / float(ms.x), cs.y / float(ms.y))
	var draw_size := Vector2(ms.x * scale_f, ms.y * scale_f)
	return Rect2(((cs - draw_size) * 0.5).floor(), draw_size.floor())


## Converte posição de mundo (x, z) para pixels no canvas do mapa da região.
func world_to_canvas(pos: Vector3) -> Vector2:
	var ms: Vector2i = data.size()
	var rect: Rect2 = map_rect()
	if ms.x <= 0 or ms.y <= 0:
		return rect.position
	return rect.position + Vector2((pos.x / float(ms.x)) * rect.size.x, (pos.z / float(ms.y)) * rect.size.y)


func _ensure_texture() -> void:
	var ms: Vector2i = data.size()
	if _map_tex != null and _tex_map_size == ms:
		return
	_tex_map_size = ms
	_zone_centers.clear()
	if ms.x <= 0 or ms.y <= 0:
		_map_tex = null
		return
	var img := Image.create(ms.x, ms.y, false, Image.FORMAT_RGBA8)
	var sums: Dictionary = {}  ## zone_id -> [sum_x, sum_z, count]
	for z: int in ms.y:
		for x: int in ms.x:
			var col: Color = data.color_at(x, z)
			var zid: int = WorldLayout.zone(x, z)
			if zid > 0:
				var acc: Array = sums.get(zid, [0.0, 0.0, 0])
				acc[0] = float(acc[0]) + float(x)
				acc[1] = float(acc[1]) + float(z)
				acc[2] = int(acc[2]) + 1
				sums[zid] = acc
				# Borda suave entre zonas diferentes para leitura imediata das regiões
				if (x + 1 < ms.x and WorldLayout.zone(x + 1, z) != zid) or (z + 1 < ms.y and WorldLayout.zone(x, z + 1) != zid):
					col = col.darkened(0.22)
			img.set_pixel(x, z, col)
	for zid: int in sums:
		var acc: Array = sums[zid]
		var cnt: int = maxi(1, int(acc[2]))
		_zone_centers[zid] = Vector2(float(acc[0]) / float(cnt), float(acc[1]) / float(cnt))
	_map_tex = ImageTexture.create_from_image(img)


func _draw_region() -> void:
	_ensure_texture()
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), data.void_color())
	if _map_tex == null:
		return
	var rect: Rect2 = map_rect()
	_canvas.draw_texture_rect(_map_tex, rect, false)
	var font: Font = UiKit.font_body()
	if font == null:
		font = ThemeDB.fallback_font
	_draw_zones(font)
	_draw_landmarks(font)
	_draw_quest_overlays(font)
	_draw_players(font)


func _draw_zones(font: Font) -> void:
	for zid: int in _zone_centers:
		var zname: String = String(MapPalette.ZONE_NAMES.get(zid, ""))
		if zname == "":
			continue
		var center_tile: Vector2 = _zone_centers[zid]
		# Empurra o rótulo de Campos para a faixa sul (perto do rio) para não ficar sobre a vila
		if zid == 5 and data.size().y >= 200:
			center_tile = Vector2(float(data.size().x) * 0.48, float(data.size().y) * 0.80)
		var pt: Vector2 = world_to_canvas(Vector3(center_tile.x, 0.0, center_tile.y))
		var lvl: String = String(ZONE_LEVELS.get(zid, ""))
		var label_txt: String = "%s (%s)" % [zname, lvl] if lvl != "" else zname
		_draw_outlined_text(font, label_txt, pt, 13, Color(0.96, 0.92, 0.82, 0.88))


func _draw_landmarks(font: Font) -> void:
	var places: Dictionary = Catalog.load_json(Villager.PLACES).get("lugares", {})
	var ms: Vector2i = data.size()
	for pair: Array in LANDMARKS:
		var key: String = String(pair[0])
		if not places.has(key):
			continue
		var t: Array = places[key]
		if int(t[0]) >= ms.x or int(t[1]) >= ms.y:
			continue
		var p: Vector2 = world_to_canvas(Vector3(float(t[0]) + 0.5, 0.0, float(t[1]) + 0.5))
		_canvas.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(0.10, 0.08, 0.06, 0.95))
		_canvas.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), UiKit.PAPEL_100)
		_draw_outlined_text(font, String(pair[1]), p + Vector2(0, -8), 11, Color(0.95, 0.91, 0.78, 0.95))


func _draw_quest_overlays(font: Font) -> void:
	var ms: Vector2i = data.size()
	# Aldeões com ! ou ? (usa a posição estática de casa/lugar para aparecer mesmo fora do chunk ativo)
	for kind: String in quest_badges:
		var badge: String = String(quest_badges[kind])
		if badge == "":
			continue
		var pt_arr: Array = Quests._npc_hint_point(kind)
		if pt_arr.size() < 2 or float(pt_arr[0]) >= ms.x or float(pt_arr[1]) >= ms.y:
			continue
		var p: Vector2 = world_to_canvas(Vector3(float(pt_arr[0]), 0.0, float(pt_arr[1])))
		var col: Color = Color("#f7d560") if badge != "secundaria" else Color("#8fd3ff")
		var sym: String = "?" if badge == "entrega" else "!"
		_canvas.draw_circle(p, 7.0, Color(0.10, 0.07, 0.05, 0.92))
		_canvas.draw_circle(p, 5.5, col)
		_draw_outlined_text(font, sym, p + Vector2(0, 4), 12, Color(0.10, 0.07, 0.05))
	# Marcas de missão no chão
	for m: Dictionary in quest_marks:
		var mp: Array = m.get("p", [])
		if mp.size() >= 2 and float(mp[0]) < ms.x and float(mp[1]) < ms.y:
			_draw_diamond(world_to_canvas(Vector3(float(mp[0]), 0.0, float(mp[1]))), 5.5, Color("#f7d560"))
	# Destinos prioritários das missões ativas / próxima história
	for tgt: Dictionary in quest_targets:
		var tp: Array = tgt.get("p", [])
		if tp.size() >= 2 and float(tp[0]) < ms.x and float(tp[1]) < ms.y:
			var p: Vector2 = world_to_canvas(Vector3(float(tp[0]), 0.0, float(tp[1])))
			var col: Color = Color("#f7d560") if bool(tgt.get("historia", true)) else Color("#8fd3ff")
			_draw_diamond(p, 7.0, col)


func _draw_players(font: Font) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		for pl: Node3D in tree.get_nodes_in_group("players"):
			if pl != focus:
				var op: Vector2 = world_to_canvas(pl.position)
				_canvas.draw_circle(op, 5.0, Color(0.08, 0.08, 0.12, 0.95))
				_canvas.draw_circle(op, 3.5, Color("#68b8ff"))
	if is_instance_valid(focus):
		var me: Vector2 = world_to_canvas(focus.position)
		_canvas.draw_circle(me, 7.5, Color(0.08, 0.06, 0.05, 0.95))
		_canvas.draw_circle(me, 5.5, Color("#ffffff"))
		_canvas.draw_circle(me, 3.5, Color("#d94b38"))
		_draw_outlined_text(font, "Você", me + Vector2(0, 15), 12, Color.WHITE)


func _draw_diamond(p: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
	_canvas.draw_colored_polygon(pts, col)
	_canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.08, 0.06, 0.04), 1.6)


func _draw_outlined_text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := Vector2(center.x - sz.x * 0.5, center.y)
	_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.08, 0.06, 0.04, 0.92))
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
