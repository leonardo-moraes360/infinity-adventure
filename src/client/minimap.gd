class_name Minimap
extends Control
## Minimapa redondo do HUD com o relógio de dia e noite dentro: na metade de cima, uma
## faixa curva mostra o céu do momento, e o sol (de dia) ou a lua (de noite) anda por
## ela do nascer (esquerda) ao pôr (direita). A hora fica escrita embaixo do círculo.
##
## O terreno vem de uma fonte de dados (MinimapData) e é desenhado em blocos de
## CHUNK × CHUNK tiles (1 pixel por tile), gerados sob demanda e guardados em cache.
## Assim o mapa escala para regiões grandes (600×480 tiles ou mais, carregadas por
## chunks): só os blocos perto do jogador são criados. Para trocar a origem dos dados,
## passe outra MinimapData em `data`.
##
## Marcadores: o próprio jogador (seta na direção para onde olha), outros jogadores,
## aldeões, o Mestre de Classes, animais (mansos e bravos) e lobos.

const ART: String = "res://assets/art/ui/"
const SCALE: int = 2  ## pixels de tela por pixel de arte (mesma densidade de UiKit.SCALE)
const W: int = 120
const H: int = 120
const CENTER := Vector2(60, 60)
const MAP_RADIUS: float = 52.5
const BODY_RADIUS: float = 47.25  ## trajeto do sol e da lua no meio da faixa
const TILE_PX: float = 2.0  ## pixels de arte por tile no minimapa (4 px de tela/tile)
const ARROW_SIZE: int = 13
const ICON_SIZE: int = 7
const CHUNK: int = 32
const ICON_ALDEAO: int = 0
const ICON_MANSO: int = 1
const ICON_BRAVO: int = 2
const ICON_LOBO: int = 3
const ICON_JOGADOR: int = 4
const MESTRE_COLOR := Color("#f0d060")
## Aro circular inferior (Clima + Status integrados, espelho do arco do céu no topo).
const ARO_OX: int = -3
const ARO_OY: int = 93
const ARO_W: int = 126
const ARO_H: int = 48
const ARO_R_MID: float = 67.05
const MEDAL_CELL: int = 19
const WEATHER_CELL: int = 13
const WEATHER_ORDER: Array[String] = ["limpo", "nublado", "garoa", "neblina", "chuva", "vento", "cinza"]
const WEATHER_ANGLE_DEG: float = 128.0
const STATUS_ANGLES_DEG: Array[float] = [96.0, 74.0, 52.0, 108.0, 62.0]
const STATUS_INFO: Dictionary = {
	StatusEffects.Kind.ATORDOADO: ["Atordoado", "Impede movimento e ações até o efeito acabar."],
	StatusEffects.Kind.PRESO: ["Preso", "Imobiliza os pés no chão; ainda permite atacar."],
	StatusEffects.Kind.LENTO: ["Lento", "Reduz a velocidade de movimento enquanto ativo."],
	StatusEffects.Kind.DESEQUILIBRADO: ["Desequilibrado", "Abre brecha para receber dano aumentado."],
	StatusEffects.Kind.EM_BRASA: ["Em brasa", "Sofre dano contínuo de fogo em pulsos."],
	StatusEffects.Kind.PRESA: ["Presa", "Marcado como alvo; recebe pressão extra em combate."],
	StatusEffects.Kind.DEFESA: ["Defesa", "Aumenta a resistência contra golpes recebidos."],
	StatusEffects.Kind.ATAQUE: ["Ataque", "Aumenta o dano causado pelos seus ataques."],
	StatusEffects.Kind.ESCUDO: ["Escudo", "Absorve dano recebido antes de atingir sua Vida."],
	StatusEffects.Kind.REGENERA: ["Regeneração", "Recupera Vida continuamente enquanto ativo."],
}

## Fonte do terreno; troque para usar outro mapa (ex.: região em chunks).
var data: MinimapData = MinimapData.new()
## Nó cuja posição centraliza o mapa (o jogador local) e a direção da seta (Dir8).
var focus: Node3D
var facing: int = Dir8.S
## Sinais de missão para o minimapa (badges por tipo de aldeão, marcas no chão e destinos).
var quest_badges: Dictionary = {}
var quest_marks: Array = []
var quest_targets: Array = []

## Medalhão circular de clima e contêiner de status integrados no aro inferior.
var weather_slot: Control
var weather_effect_marker: Control
var status_holder: Control
var hover_tip: PanelContainer

var _chunks: Dictionary = {}  ## Vector2i -> ImageTexture
var _canvas: Control
var _arrow: Texture2D
var _icons: Texture2D
var _medal_sheet: Texture2D
var _weather_sheet: Texture2D
var _sky_atlas: AtlasTexture
var _sun: TextureRect
var _moon: TextureRect
var _label: Label
var _phase: float = -1.0

var _weather_bg: AtlasTexture
var _weather_ico: AtlasTexture
var _weather_hover: TextureRect
var _weather_title: String = ""
var _weather_desc: String = ""
var _weather_footer: String = ""
var _weather_has_effect: bool = false
var _status_shown: int = -1

var _tip_title: Label
var _tip_badge: PanelContainer
var _tip_badge_label: Label
var _tip_body: Label
var _tip_footer: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(W, H) * SCALE
	var mask_tex: Texture2D = _load("minimapa_mascara.png")
	if mask_tex == null:
		visible = false
		return
	var mask := TextureRect.new()
	mask.texture = mask_tex
	mask.size = Vector2(W, H) * SCALE
	mask.stretch_mode = TextureRect.STRETCH_SCALE
	mask.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mask)
	_canvas = Control.new()
	_canvas.size = mask.size
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_map)
	mask.add_child(_canvas)
	_sky_atlas = AtlasTexture.new()
	_sky_atlas.atlas = _load("minimapa_ceu.png")
	_sky_atlas.region = Rect2(0, 0, W, H)
	_layer(_sky_atlas if _sky_atlas.atlas else null)
	_sun = _layer(_load("minimapa_sol.png"))
	_moon = _layer(_load("minimapa_lua.png"))
	var aro_tex: Texture2D = _load("minimapa_aro_inferior.png")
	if aro_tex:
		var aro: TextureRect = _layer(aro_tex)
		aro.position = Vector2(ARO_OX, ARO_OY) * SCALE
	_layer(_load("minimapa_moldura.png"))
	var rim_bottom: int = (ARO_OY + ARO_H) * SCALE if aro_tex else H * SCALE
	custom_minimum_size.y = rim_bottom + 24
	_label = Label.new()
	_label.position = Vector2(0, rim_bottom + 2)
	_label.size = Vector2(W * SCALE, 22)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cf: Font = UiKit.font_body_bold()
	if cf:
		_label.add_theme_font_override(&"font", cf)
	_label.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_label.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
	_label.add_theme_color_override(&"font_outline_color", Color("#17100f"))
	_label.add_theme_constant_override(&"outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_arrow = _load("minimapa_seta.png")
	_icons = _load("minimapa_icones.png")
	_medal_sheet = _load("minimapa_medalhao.png")
	_weather_sheet = _load("clima_icones.png")
	_build_rim_medallions()
	_build_hover_tooltip()


func _rim_pos(deg: float, cell_px: int) -> Vector2:
	var rad: float = deg_to_rad(deg)
	var p: Vector2 = CENTER + Vector2(cos(rad), sin(rad)) * ARO_R_MID
	return (p - Vector2(cell_px, cell_px) / 2.0).round() * SCALE


func _build_rim_medallions() -> void:
	var slot_size := Vector2(MEDAL_CELL, MEDAL_CELL) * SCALE
	weather_slot = Control.new()
	weather_slot.size = slot_size
	weather_slot.position = _rim_pos(WEATHER_ANGLE_DEG, MEDAL_CELL)
	weather_slot.mouse_filter = Control.MOUSE_FILTER_STOP
	weather_slot.visible = false
	add_child(weather_slot)

	_weather_bg = AtlasTexture.new()
	_weather_bg.atlas = _medal_sheet
	_weather_bg.region = Rect2(0, 0, MEDAL_CELL, MEDAL_CELL)
	var wbg := TextureRect.new()
	wbg.texture = _weather_bg if _medal_sheet else null
	wbg.size = slot_size
	wbg.stretch_mode = TextureRect.STRETCH_SCALE
	wbg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_slot.add_child(wbg)

	_weather_ico = AtlasTexture.new()
	_weather_ico.atlas = _weather_sheet
	_weather_ico.region = Rect2(0, 0, WEATHER_CELL, WEATHER_CELL)
	var wico := TextureRect.new()
	wico.texture = _weather_ico if _weather_sheet else null
	wico.size = Vector2(WEATHER_CELL, WEATHER_CELL) * SCALE
	wico.position = ((slot_size - wico.size) / 2.0).round()
	wico.stretch_mode = TextureRect.STRETCH_SCALE
	wico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_slot.add_child(wico)

	# Marcador invisível de estado de efeito (usado também por testes/HUD)
	weather_effect_marker = Control.new()
	weather_effect_marker.visible = false
	weather_effect_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_slot.add_child(weather_effect_marker)

	_weather_hover = _make_hover_ring(slot_size)
	weather_slot.add_child(_weather_hover)
	weather_slot.mouse_entered.connect(_on_weather_hover.bind(true))
	weather_slot.mouse_exited.connect(_on_weather_hover.bind(false))

	status_holder = Control.new()
	status_holder.size = custom_minimum_size
	status_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_holder)


func _make_hover_ring(slot_size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	if _medal_sheet:
		var a := AtlasTexture.new()
		a.atlas = _medal_sheet
		a.region = Rect2(MEDAL_CELL * 4, 0, MEDAL_CELL, MEDAL_CELL)
		r.texture = a
	r.size = slot_size
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	return r


func _build_hover_tooltip() -> void:
	hover_tip = PanelContainer.new()
	hover_tip.add_theme_stylebox_override(&"panel", UiKit.paper())
	hover_tip.custom_minimum_size = Vector2(248, 0)
	hover_tip.position = Vector2(-260, 178)
	hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_tip.z_index = 20
	hover_tip.visible = false
	add_child(hover_tip)

	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_tip.add_child(v)

	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)

	_tip_title = Label.new()
	var tf: Font = UiKit.font_title()
	if tf:
		_tip_title.add_theme_font_override(&"font", tf)
	_tip_title.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	_tip_title.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	_tip_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_tip_title)

	_tip_badge = UiKit.stamp("EFEITO", UiKit.CARIMBO_ESCURO, UiKit.CARIMBO, UiKit.TEXT_LIGHT)
	_tip_badge_label = _tip_badge.get_child(0) as Label
	h.add_child(_tip_badge)

	var sep := ColorRect.new()
	sep.color = Color("#cbbd9a")
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sep)

	_tip_body = Label.new()
	_tip_body.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_tip_body.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body.custom_minimum_size = Vector2(224, 0)
	v.add_child(_tip_body)

	_tip_footer = Label.new()
	_tip_footer.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_tip_footer.add_theme_color_override(&"font_color", UiKit.TINTA_SUAVE)
	_tip_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_footer.visible = false
	v.add_child(_tip_footer)


func _show_tip(title_text: String, badge_text: String, badge_bg: Color, badge_border: Color,
		body_text: String, footer_text: String = "") -> void:
	if hover_tip == null:
		return
	_tip_title.text = title_text
	if _tip_badge_label:
		_tip_badge_label.text = badge_text
	var box: StyleBoxFlat = UiKit._flat(badge_bg, badge_border, 1, 2.0, 2)
	box.content_margin_left = 6
	box.content_margin_right = 6
	_tip_badge.add_theme_stylebox_override(&"panel", box)
	_tip_body.text = body_text
	_tip_footer.text = footer_text
	_tip_footer.visible = footer_text != ""
	hover_tip.reset_size()
	hover_tip.visible = true


func _hide_tip() -> void:
	if hover_tip:
		hover_tip.visible = false


func _on_weather_hover(entered: bool) -> void:
	if _weather_hover:
		_weather_hover.visible = entered
	if entered and weather_slot.visible:
		var badge: String = "EFEITO" if _weather_has_effect else "NEUTRO"
		var bg: Color = UiKit.CARIMBO_ESCURO if _weather_has_effect else UiKit.LATAO_700
		var bd: Color = UiKit.CARIMBO if _weather_has_effect else UiKit.LATAO_500
		_show_tip(_weather_title, badge, bg, bd, _weather_desc, _weather_footer)
	else:
		_hide_tip()


## Atualiza o medalhão circular de clima no aro inferior do minimapa (V12).
func set_weather(line: Dictionary) -> void:
	if weather_slot == null:
		return
	var estado: String = String(line.get("estado", ""))
	var full_text: String = String(line.get("texto", ""))
	var proximo: String = String(line.get("proximo", ""))
	if estado == "" and full_text == "":
		weather_slot.visible = false
		weather_effect_marker.visible = false
		_hide_tip()
		return
	weather_slot.visible = true
	var has_effect: bool = estado != "" and estado != "limpo" and estado != "nublado"
	_weather_has_effect = has_effect
	weather_effect_marker.visible = has_effect
	if _weather_bg and _medal_sheet:
		_weather_bg.region = Rect2(MEDAL_CELL * (1 if has_effect else 0), 0, MEDAL_CELL, MEDAL_CELL)
	var idx: int = WEATHER_ORDER.find(estado)
	if idx < 0:
		idx = 0
	if _weather_ico and _weather_sheet:
		_weather_ico.region = Rect2(WEATHER_CELL * idx, 0, WEATHER_CELL, WEATHER_CELL)
	_weather_title = estado.capitalize() if estado != "" else full_text.split(":")[0]
	_weather_desc = full_text if full_text != "" else _weather_title
	_weather_footer = "%s chega em %d s." % [proximo.capitalize(), int(line.get("em_s", 0))] if proximo != "" else ""
	var tip: String = _weather_desc
	if _weather_footer != "":
		tip += "\n" + _weather_footer
	weather_slot.tooltip_text = tip
	if _weather_hover and _weather_hover.visible:
		_on_weather_hover(true)


## Atualiza os medalhões circulares de status ao longo da curva inferior do minimapa.
func set_status(mask: int) -> void:
	if status_holder == null or mask == _status_shown:
		return
	_status_shown = mask
	for c: Node in status_holder.get_children():
		c.queue_free()
	var list: Array = StatusView.ordered(mask)
	var slot_size := Vector2(MEDAL_CELL, MEDAL_CELL) * SCALE
	var cap: int = mini(list.size(), STATUS_ANGLES_DEG.size())
	for i: int in cap:
		var k: int = int(list[i])
		var is_buff: bool = k in StatusView.BUFFS
		var slot := Control.new()
		slot.size = slot_size
		slot.position = _rim_pos(STATUS_ANGLES_DEG[i], MEDAL_CELL)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var info: Array = STATUS_INFO.get(k, [String(StatusEffects.Kind.keys()[k]).capitalize().replace("_", " "), ""])
		var s_title: String = String(info[0])
		var s_desc: String = String(info[1])
		slot.tooltip_text = s_title + (": " + s_desc if s_desc != "" else "")

		if _medal_sheet:
			var bg := TextureRect.new()
			var at := AtlasTexture.new()
			at.atlas = _medal_sheet
			at.region = Rect2(MEDAL_CELL * (2 if is_buff else 3), 0, MEDAL_CELL, MEDAL_CELL)
			bg.texture = at
			bg.size = slot_size
			bg.stretch_mode = TextureRect.STRETCH_SCALE
			bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(bg)

		var ico := TextureRect.new()
		ico.texture = StatusView.icon(k)
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.size = Vector2(16, 16)
		ico.position = ((slot_size - ico.size) / 2.0).round()
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(ico)

		var hover_ring: TextureRect = _make_hover_ring(slot_size)
		slot.add_child(hover_ring)
		slot.mouse_entered.connect(func() -> void:
			hover_ring.visible = true
			_show_tip(s_title, "POSITIVO" if is_buff else "NEGATIVO",
				UiKit.CORRENTE_ESCURO if is_buff else UiKit.CARIMBO_ESCURO,
				UiKit.CORRENTE if is_buff else UiKit.CARIMBO,
				s_desc if s_desc != "" else s_title))
		slot.mouse_exited.connect(func() -> void:
			hover_ring.visible = false
			_hide_tip())
		status_holder.add_child(slot)


func _layer(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex:
		r.size = tex.get_size() * SCALE
	add_child(r)
	return r


## Atualiza a faixa do céu, o sol ou a lua e a hora (só quando muda 1 minuto do jogo).
func set_phase(phase: float) -> void:
	if not visible or _label == null or absf(phase - _phase) < 1.0 / 1440.0:
		return
	_phase = phase
	if _sky_atlas.atlas:
		_sky_atlas.region = Rect2(W * DayClock.nearest_sky(phase), 0, W, H)
	var day: bool = DayClock.is_day(phase)
	var a: float = DayClock.body_angle(phase)
	var body: TextureRect = _sun if day else _moon
	_sun.visible = day
	_moon.visible = not day
	if body.texture:
		var at: Vector2 = CENTER + Vector2(cos(a), -sin(a)) * BODY_RADIUS
		body.position = (at - body.texture.get_size() / 2.0).round() * SCALE
	_label.text = "%s · %s" % [DayClock.clock_text(phase), DayClock.period_name(phase)]


func _load(file: String) -> Texture2D:
	return load(ART + file) if ResourceLoader.exists(ART + file) else null


func _process(_delta: float) -> void:
	if _canvas and is_instance_valid(focus):
		_canvas.queue_redraw()


## Tile (x, z) do mundo -> posição em pixels de tela dentro do minimapa.
func world_to_map(pos: Vector3) -> Vector2:
	var c: Vector3 = focus.position if is_instance_valid(focus) else Vector3.ZERO
	var d := Vector2(pos.x - c.x, pos.z - c.z) * TILE_PX
	return (CENTER + d) * SCALE


func _draw_map() -> void:
	if not is_instance_valid(focus):
		return
	var tile_screen: float = TILE_PX * SCALE
	var half_tiles: float = (W / 2.0) / TILE_PX + 1.0
	var c := Vector2(focus.position.x, focus.position.z)
	var first := Vector2i(floori((c.x - half_tiles) / CHUNK), floori((c.y - half_tiles) / CHUNK))
	var last := Vector2i(floori((c.x + half_tiles) / CHUNK), floori((c.y + half_tiles) / CHUNK))
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), data.void_color())
	for cz: int in range(first.y, last.y + 1):
		for cx: int in range(first.x, last.x + 1):
			var key := Vector2i(cx, cz)
			var tex: ImageTexture = _chunk(key)
			if tex == null:
				continue
			var origin: Vector2 = world_to_map(Vector3(cx * CHUNK, 0, cz * CHUNK))
			_canvas.draw_texture_rect(tex, Rect2(origin.round(), Vector2(CHUNK, CHUNK) * tile_screen), false)
	_draw_markers()


func _chunk(key: Vector2i) -> ImageTexture:
	if _chunks.has(key):
		return _chunks[key]
	var size: Vector2i = data.size()
	var x0: int = key.x * CHUNK
	var z0: int = key.y * CHUNK
	if x0 >= size.x or z0 >= size.y or x0 + CHUNK <= 0 or z0 + CHUNK <= 0:
		_chunks[key] = null
		return null
	var img := Image.create(CHUNK, CHUNK, false, Image.FORMAT_RGBA8)
	for z: int in CHUNK:
		for x: int in CHUNK:
			img.set_pixel(x, z, data.color_at(x0 + x, z0 + z))
	var tex := ImageTexture.create_from_image(img)
	_chunks[key] = tex
	return tex


## Esquece os blocos gerados (ex.: depois de carregar outra região).
func clear_cache() -> void:
	_chunks.clear()


func _draw_markers() -> void:
	var tree: SceneTree = get_tree()
	for v: Node3D in tree.get_nodes_in_group("villagers"):
		if "absent" in v and bool(v.get("absent")):
			continue
		_icon(v.position, ICON_ALDEAO)
		var kind: String = String(v.get("kind")) if "kind" in v else ""
		var badge: String = String(quest_badges.get(kind, ""))
		if badge != "":
			_quest_dot(v.position, Color("#f7d560") if badge != "secundaria" else Color("#8fd3ff"), badge == "entrega")
	for a: Node3D in tree.get_nodes_in_group("animals"):
		if not a.is_dead():
			_icon(a.position, ICON_BRAVO if Fauna.is_hostile(a.species) else ICON_MANSO)
	for wolf: Node3D in tree.get_nodes_in_group("wolves"):
		if not wolf.is_dead():
			_icon(wolf.position, ICON_LOBO)
	for p: Node3D in tree.get_nodes_in_group("players"):
		if p != focus:
			_icon(p.position, ICON_JOGADOR)
	for m: Dictionary in quest_marks:
		var mp: Array = m.get("p", [])
		if mp.size() >= 2:
			_quest_waypoint(Vector3(float(mp[0]), 0.0, float(mp[1])), Color("#f7d560"), false)
	for tgt: Dictionary in quest_targets:
		var tp: Array = tgt.get("p", [])
		if tp.size() >= 2:
			var col: Color = Color("#f7d560") if bool(tgt.get("historia", true)) else Color("#8fd3ff")
			_quest_waypoint(Vector3(float(tp[0]), 0.0, float(tp[1])), col, true)
	var m_pos: Vector2 = world_to_map(WorldLayout.mestre_position())
	if m_pos.distance_to(CENTER * SCALE) <= (MAP_RADIUS - 2.0) * SCALE:
		_canvas.draw_rect(Rect2(m_pos - Vector2(SCALE, SCALE) * 1.5, Vector2(SCALE, SCALE) * 3), Color.BLACK)
		_canvas.draw_rect(Rect2(m_pos - Vector2(SCALE, SCALE) * 0.5, Vector2(SCALE, SCALE)), MESTRE_COLOR)
	if _arrow:
		var dir: int = int(focus.get("facing")) if "facing" in focus else facing
		var region := Rect2(ARROW_SIZE * dir, 0, ARROW_SIZE, ARROW_SIZE)
		var at: Vector2 = CENTER * SCALE - Vector2(ARROW_SIZE, ARROW_SIZE) * SCALE / 2.0
		_canvas.draw_texture_rect_region(_arrow, Rect2(at.round(), Vector2(ARROW_SIZE, ARROW_SIZE) * SCALE), region)


func _quest_dot(pos: Vector3, color: Color, ring: bool) -> void:
	var p: Vector2 = world_to_map(pos)
	if p.distance_to(CENTER * SCALE) > (MAP_RADIUS - 2.0) * SCALE:
		return
	var r: float = 3.2 * SCALE if ring else 2.4 * SCALE
	_canvas.draw_circle(p, r + 1.5, Color(0.08, 0.06, 0.04, 0.9))
	_canvas.draw_circle(p, r, color)


## Ponto de objetivo no minimapa; quando fora do raio, fixa uma seta direcional na borda.
func _quest_waypoint(pos: Vector3, color: Color, edge_arrow: bool) -> void:
	var center_px: Vector2 = CENTER * SCALE
	var p: Vector2 = world_to_map(pos)
	var diff: Vector2 = p - center_px
	var max_r: float = (MAP_RADIUS - 3.0) * SCALE
	if diff.length() <= max_r:
		var s: float = 2.6 * SCALE
		var diamond := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
		_canvas.draw_colored_polygon(diamond, color)
		_canvas.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(0.1, 0.08, 0.05), 1.5)
	elif edge_arrow:
		var dir: Vector2 = diff.normalized()
		var tip: Vector2 = center_px + dir * max_r
		var perp := Vector2(-dir.y, dir.x)
		var base: Vector2 = tip - dir * (4.0 * SCALE)
		var tri := PackedVector2Array([tip, base + perp * (2.6 * SCALE), base - perp * (2.6 * SCALE)])
		_canvas.draw_colored_polygon(tri, color)
		_canvas.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.1, 0.08, 0.05), 1.5)


func _icon(pos: Vector3, frame: int) -> void:
	if _icons == null:
		return
	var p: Vector2 = world_to_map(pos)
	if p.distance_to(CENTER * SCALE) > (MAP_RADIUS - 3.0) * SCALE:
		return
	var at: Vector2 = p - Vector2(ICON_SIZE, ICON_SIZE) * SCALE / 2.0
	_canvas.draw_texture_rect_region(_icons, Rect2(at.round(), Vector2(ICON_SIZE, ICON_SIZE) * SCALE), Rect2(ICON_SIZE * frame, 0, ICON_SIZE, ICON_SIZE))
