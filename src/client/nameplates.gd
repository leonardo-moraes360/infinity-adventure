class_name Nameplates
extends CanvasLayer
## Desenha em 2D, por cima do DoF, todo texto que o mundo cria como Label3D (nomes,
## números de dano e balões de fala em papel recortado V15).
##
## - Label3D comuns viram Label 2D nítida.
## - Label3D com meta `speech_bubble = true` viram balões de papel (#e9dfc6) com bico,
##   alfa por distância (F4) e empilhamento anti-sobreposição (F9, máx. 4 simultâneos).

const MAX_BUBBLES: int = 4
const BUBBLE_MAX_W: float = 240.0
const BUBBLE_GAP: float = 4.0

var camera: Camera3D
var _pairs: Dictionary = {}   ## Label3D -> Label (nomes / números)
var _bubbles: Dictionary = {} ## Label3D -> {root: VBoxContainer, label: Label}


static func setup(parent: Node, cam: Camera3D) -> Nameplates:
	var n := Nameplates.new()
	n.camera = cam
	parent.add_child(n)
	return n


## Fórmula F4: alfa do balão/nameplate com a distância (8k..14k m).
static func distance_alpha(dist: float, vis_factor: float = 1.0) -> float:
	var k: float = maxf(0.1, vis_factor)
	if dist <= 8.0 * k:
		return 1.0
	if dist >= 14.0 * k:
		return 0.0
	return clampf(1.0 - (dist - 8.0 * k) / (6.0 * k), 0.0, 1.0)


## Fórmula F8: duração de leitura de uma página de balão (2,5–7,0 s).
static func bubble_duration(text: String) -> float:
	return clampf(1.5 + 0.05 * text.length(), 2.5, 7.0)


## Fórmula F9: resolve empilhamento de balões ordenados por distância crescente.
## Recebe Array de Rect2 (âncoras em tela); devolve Array de {rect: Rect2, receded: bool}.
static func stack_bubbles(anchors: Array[Rect2]) -> Array[Dictionary]:
	var placed: Array[Rect2] = []
	var result: Array[Dictionary] = []
	for i: int in anchors.size():
		var orig: Rect2 = anchors[i]
		var r: Rect2 = orig
		var max_lift: float = orig.size.y * 2.0
		var lifted: float = 0.0
		var receded: bool = false
		var tries: int = 0
		while tries < 8:
			tries += 1
			var hit_y: float = -1.0
			for p: Rect2 in placed:
				if r.intersects(p):
					var overlap: float = r.end.y - p.position.y
					if overlap > 0.0:
						hit_y = maxf(hit_y, overlap + BUBBLE_GAP)
			if hit_y <= 0.0:
				break
			if lifted + hit_y > max_lift:
				r = orig
				receded = true
				break
			r.position.y -= hit_y
			lifted += hit_y
		if not receded:
			placed.append(r)
		result.append({"rect": r, "receded": receded})
	return result


func _ready() -> void:
	layer = 1
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Label3D", true, false):
		_on_node_added(node)


func _on_node_added(node: Node) -> void:
	if not node is Label3D:
		return
	var src: Label3D = node
	if _pairs.has(src) or _bubbles.has(src):
		return
	if bool(src.get_meta(&"speech_bubble", false)):
		_add_bubble(src)
	else:
		_add_label(src)
	src.tree_exiting.connect(_forget.bind(src), CONNECT_ONE_SHOT)


func _add_label(src: Label3D) -> void:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.label_settings = LabelSettings.new()
	label.label_settings.outline_color = Color.BLACK
	add_child(label)
	_pairs[src] = label


func _add_bubble(src: Label3D) -> void:
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override(&"separation", 0)
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override(&"panel", UiKit.paper(8.0))
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(BUBBLE_MAX_W, 0)
	var fb: Font = UiKit.font_body()
	if fb:
		lbl.add_theme_font_override(&"font", fb)
	lbl.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	lbl.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	paper.add_child(lbl)
	root.add_child(paper)
	# Bico de papel apontando para quem fala
	var tail := ColorRect.new()
	tail.color = UiKit.PAPEL_100
	tail.custom_minimum_size = Vector2(10, 6)
	tail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tail)
	root.visible = false
	add_child(root)
	_bubbles[src] = {"root": root, "label": lbl}


func _forget(src: Label3D) -> void:
	if _pairs.has(src):
		var label: Label = _pairs[src]
		if is_instance_valid(label):
			label.queue_free()
		_pairs.erase(src)
	if _bubbles.has(src):
		var b: Dictionary = _bubbles[src]
		if is_instance_valid(b["root"]):
			(b["root"] as Control).queue_free()
		_bubbles.erase(src)


func _process(_delta: float) -> void:
	if camera == null:
		return
	var view_h: float = get_viewport().get_visible_rect().size.y
	var to_view: Transform3D = camera.global_transform.affine_inverse()
	var world: World = World.find(camera)
	var me: Player = world.get_player(multiplayer.get_unique_id()) if world else null

	# 1) Nameplates e FloatingText
	for src: Label3D in _pairs:
		var label: Label = _pairs[src]
		src.layers = 0
		var pos: Vector3 = src.global_position
		var shown: bool = src.is_visible_in_tree() and not src.text.is_empty() and not camera.is_position_behind(pos)
		if shown and me != null and not src is FloatingText:
			shown = Weather.names_visible(me.position, pos)
		label.visible = shown
		if not shown:
			continue
		var px_per_unit: float = Iso.px_per_unit(camera, view_h, -(to_view * pos).z)
		var settings: LabelSettings = label.label_settings
		settings.font_size = maxi(13, roundi(src.font_size * src.pixel_size * px_per_unit))
		settings.outline_size = maxi(2, roundi(src.outline_size * src.pixel_size * px_per_unit))
		settings.font_color = src.modulate
		settings.outline_color = Color(0, 0, 0, src.modulate.a)
		label.text = src.text
		label.reset_size()
		label.position = camera.unproject_position(pos) - label.size / 2.0

	# 2) Balões de fala V15 (F4 distância + F9 empilhamento máx. 4)
	var candidates: Array[Dictionary] = []
	for src: Label3D in _bubbles:
		var b: Dictionary = _bubbles[src]
		var root: Control = b["root"]
		src.layers = 0
		var pos: Vector3 = src.global_position
		var shown: bool = src.is_visible_in_tree() and not src.text.is_empty() and not camera.is_position_behind(pos)
		var dist: float = me.position.distance_to(pos) if me != null else 0.0
		var alpha: float = distance_alpha(dist, 1.0) if me != null else 1.0
		if not shown or alpha <= 0.01:
			root.visible = false
			continue
		var lbl: Label = b["label"]
		if lbl.text != src.text:
			lbl.text = src.text
			root.reset_size()
		var screen: Vector2 = camera.unproject_position(pos)
		var rect := Rect2(screen - Vector2(root.size.x * 0.5, root.size.y), root.size)
		candidates.append({"root": root, "dist": dist, "alpha": alpha, "rect": rect})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	var active: Array[Rect2] = []
	var shown_count: int = mini(MAX_BUBBLES, candidates.size())
	for i: int in candidates.size():
		if i < shown_count:
			active.append(candidates[i]["rect"])
		else:
			(candidates[i]["root"] as Control).visible = false
	var stacked: Array[Dictionary] = stack_bubbles(active)
	for i: int in shown_count:
		var root: Control = candidates[i]["root"]
		var st: Dictionary = stacked[i]
		var r: Rect2 = st["rect"]
		var receded: bool = bool(st["receded"])
		root.visible = true
		root.position = r.position
		root.scale = Vector2(0.9, 0.9) if (receded and not UiPrefs.reduce_motion) else Vector2.ONE
		root.z_index = -1 if receded else 1
		root.modulate.a = float(candidates[i]["alpha"]) * (0.6 if receded else 1.0)
