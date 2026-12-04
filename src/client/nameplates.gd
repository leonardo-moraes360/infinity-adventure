class_name Nameplates
extends CanvasLayer
## Desenha em 2D, por cima do DoF, todo texto que o mundo cria como Label3D (nomes,
## números de dano). O Label3D continua no lugar dele, só deixa de ser renderizado
## (layers = 0); aqui uma Label 2D copia texto, cor e posição projetada a cada frame.
##
## Assim os nomes ficam nítidos mesmo com o desfoque de profundidade da câmera.

var camera: Camera3D
var _pairs: Dictionary = {}  # Label3D -> Label


static func setup(parent: Node, cam: Camera3D) -> Nameplates:
	var n := Nameplates.new()
	n.camera = cam
	parent.add_child(n)
	return n


func _ready() -> void:
	layer = 1
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Label3D", true, false):
		_on_node_added(node)


func _on_node_added(node: Node) -> void:
	if node is Label3D and not _pairs.has(node):
		var src: Label3D = node
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.label_settings = LabelSettings.new()
		label.label_settings.outline_color = Color.BLACK
		add_child(label)
		_pairs[src] = label
		src.tree_exiting.connect(_forget.bind(src), CONNECT_ONE_SHOT)


func _forget(src: Label3D) -> void:
	var label: Label = _pairs.get(src)
	if label:
		label.queue_free()
	_pairs.erase(src)


func _process(_delta: float) -> void:
	if camera == null:
		return
	var view_h: float = get_viewport().get_visible_rect().size.y
	var to_view: Transform3D = camera.global_transform.affine_inverse()
	var world: World = World.find(camera)
	var me: Player = world.get_player(multiplayer.get_unique_id()) if world else null
	for src: Label3D in _pairs:
		var label: Label = _pairs[src]
		src.layers = 0
		var pos: Vector3 = src.global_position
		var shown: bool = src.is_visible_in_tree() and not src.text.is_empty() and not camera.is_position_behind(pos)
		if shown and me != null and not src is FloatingText:  # neblina: nomes só até 8 m (§3.8)
			shown = Weather.names_visible(me.position, pos)
		label.visible = shown
		if not shown:
			continue
		var px_per_unit: float = Iso.px_per_unit(camera, view_h, -(to_view * pos).z)
		var settings: LabelSettings = label.label_settings
		settings.font_size = maxi(8, roundi(src.font_size * src.pixel_size * px_per_unit))
		settings.outline_size = maxi(1, roundi(src.outline_size * src.pixel_size * px_per_unit))
		settings.font_color = src.modulate
		settings.outline_color = Color(0, 0, 0, src.modulate.a)
		label.text = src.text
		label.reset_size()
		label.position = camera.unproject_position(pos) - label.size / 2.0
