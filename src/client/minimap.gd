class_name Minimap
extends Control
## Minimapa redondo do HUD, preso embaixo do relógio de dia e noite.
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
const W: int = 72
const H: int = 68
const CENTER := Vector2(36, 35)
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

var _chunks: Dictionary = {}  ## Vector2i -> ImageTexture
var _canvas: Control
var _arrow: Texture2D
var _icons: Texture2D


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
	var frame := TextureRect.new()
	frame.texture = _load("minimapa_moldura.png")
	frame.size = mask.size
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_arrow = _load("minimapa_seta.png")
	_icons = _load("minimapa_icones.png")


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
		_icon(v.position, ICON_ALDEAO)
	for a: Node3D in tree.get_nodes_in_group("animals"):
		if not a.is_dead():
			_icon(a.position, ICON_BRAVO if Fauna.is_hostile(a.species) else ICON_MANSO)
	for wolf: Node3D in tree.get_nodes_in_group("wolves"):
		if not wolf.is_dead():
			_icon(wolf.position, ICON_LOBO)
	for p: Node3D in tree.get_nodes_in_group("players"):
		if p != focus:
			_icon(p.position, ICON_JOGADOR)
	var m: Vector2 = world_to_map(WorldLayout.mestre_position())
	_canvas.draw_rect(Rect2(m - Vector2(SCALE, SCALE) * 1.5, Vector2(SCALE, SCALE) * 3), Color.BLACK)
	_canvas.draw_rect(Rect2(m - Vector2(SCALE, SCALE) * 0.5, Vector2(SCALE, SCALE)), MESTRE_COLOR)
	if _arrow:
		var dir: int = int(focus.get("facing")) if "facing" in focus else facing
		var region := Rect2(9 * dir, 0, 9, 9)
		var at: Vector2 = CENTER * SCALE - Vector2(9, 9) * SCALE / 2.0
		_canvas.draw_texture_rect_region(_arrow, Rect2(at.round(), Vector2(9, 9) * SCALE), region)


func _icon(pos: Vector3, frame: int) -> void:
	if _icons == null:
		return
	var p: Vector2 = world_to_map(pos)
	if p.distance_to(CENTER * SCALE) > 31.0 * SCALE:
		return
	var at: Vector2 = p - Vector2(5, 5) * SCALE / 2.0
	_canvas.draw_texture_rect_region(_icons, Rect2(at.round(), Vector2(5, 5) * SCALE), Rect2(5 * frame, 0, 5, 5))
