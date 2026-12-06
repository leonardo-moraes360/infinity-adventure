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
const SCALE: int = 3  ## pixels de tela por pixel de arte
const W: int = 80
const H: int = 80
const CENTER := Vector2(40, 40)
const MAP_RADIUS: float = 35.0
const BODY_RADIUS: float = 31.5  ## trajeto do sol e da lua no meio da faixa
const TILE_PX: float = 2.0  ## pixels de arte por tile no minimapa
const CHUNK: int = 32
const ICON_ALDEAO: int = 0
const ICON_MANSO: int = 1
const ICON_BRAVO: int = 2
const ICON_LOBO: int = 3
const ICON_JOGADOR: int = 4
const MESTRE_COLOR := Color("#f0d060")

## Fonte do terreno; troque para usar outro mapa (ex.: região em chunks).
var data: MinimapData = MinimapData.new()
## Nó cuja posição centraliza o mapa (o jogador local) e a direção da seta (Dir8).
var focus: Node3D
var facing: int = Dir8.S
## Sinais de missão para o minimapa (badges por tipo de aldeão, marcas no chão e destinos).
var quest_badges: Dictionary = {}
var quest_marks: Array = []
var quest_targets: Array = []

var _chunks: Dictionary = {}  ## Vector2i -> ImageTexture
var _canvas: Control
var _arrow: Texture2D
var _icons: Texture2D
var _sky_atlas: AtlasTexture
var _sun: TextureRect
var _moon: TextureRect
var _label: Label
var _phase: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_layer(_load("minimapa_moldura.png"))
	custom_minimum_size.y += 26
	_label = Label.new()
	_label.position = Vector2(0, H * SCALE + 2)
	_label.size = Vector2(W * SCALE, 22)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 15)
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override(&"outline_size", 4)
	add_child(_label)
	_arrow = _load("minimapa_seta.png")
	_icons = _load("minimapa_icones.png")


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
		var region := Rect2(9 * dir, 0, 9, 9)
		var at: Vector2 = CENTER * SCALE - Vector2(9, 9) * SCALE / 2.0
		_canvas.draw_texture_rect_region(_arrow, Rect2(at.round(), Vector2(9, 9) * SCALE), region)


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
	if p.distance_to(CENTER * SCALE) > (MAP_RADIUS - 2.0) * SCALE:
		return
	var at: Vector2 = p - Vector2(5, 5) * SCALE / 2.0
	_canvas.draw_texture_rect_region(_icons, Rect2(at.round(), Vector2(5, 5) * SCALE), Rect2(5 * frame, 0, 5, 5))
