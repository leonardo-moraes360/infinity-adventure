class_name BuildWindow
extends PanelContainer
## Menu de construção do acampamento (construcoes §3.6): a lista do que o nível de Construção
## permite (o resto em cinza com o motivo), com custo e duração. Escolher liga a prévia da
## pegada no chão; G confirma no lugar da prévia. O servidor decide (Player.rpc_build).

signal kind_chosen(kind: String)

var _list: VBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Acampamento"))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	box.add_child(_list)
	var hint := Label.new()
	hint.text = "Escolha, ande até o lugar e aperte G. Esc cancela."
	hint.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(hint)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(close)
	box.add_child(footer)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Abre com o nível de Construção do jogador.
func open(level: int) -> void:
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	for c: Node in _list.get_children():
		c.queue_free()
	for kind: String in PlacedRules.cfg().get("tipos", {}):
		_list.add_child(_row(kind, level))


func _row(kind: String, level: int) -> Control:
	var d: Dictionary = PlacedRules.def_of(kind)
	var need: int = int(d.get("nivel", 1))
	var cost: PackedStringArray = []
	for pair: Array in d.get("custo", []):
		cost.append("%d %s" % [int(pair[1]), Items.display_name(String(pair[0]))])
	var b := Button.new()
	b.text = "%s  ·  %s  ·  %d min" % [String(d.get("nome", kind)), ", ".join(cost), roundi(float(d.get("duracao_s", 0)) / 60.0)]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiKit.style_button(b, &"normal" if level < need else &"primary")
	if level < need:
		b.disabled = true
		var lock_path: String = UiKit.ART + "ic_cadeado.png"
		if ResourceLoader.exists(lock_path):
			b.icon = load(lock_path)
		b.tooltip_text = "Precisa de Construção %d." % need
		b.text += "  (Construção %d)" % need
	else:
		b.pressed.connect(func() -> void:
			Sfx.play(&"ui_clique")
			close_window()
			kind_chosen.emit(kind))
	return b


## Prévia no chão: caixas verdes (pode) ou vermelhas (não pode) na pegada.
static func preview_mesh(kind: String, ok: bool) -> Node3D:
	var root := Node3D.new()
	var size: Array = PlacedRules.def_of(kind).get("pegada", [1, 1])
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(float(size[0]) * 0.95, 0.05, float(size[1]) * 0.95)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.4, 0.9, 0.4, 0.55) if ok else Color(0.95, 0.35, 0.3, 0.55)
	mi.material_override = mat
	mi.position = Vector3(float(size[0]) / 2.0, 0.03, float(size[1]) / 2.0)
	root.add_child(mi)
	return root


## Canto da pegada à frente do jogador (2 tiles na direção em que olha).
static func origin_ahead(pos: Vector3, facing: int) -> Vector2i:
	var best := Vector3(0, 0, 1)
	var best_score: float = -INF
	for ang: int in 16:  # a direção de mundo que cai no Dir8 do jogador
		var v := Vector3(cos(TAU * ang / 16.0), 0, sin(TAU * ang / 16.0))
		if Dir8.from_world(v) == facing:
			var score: float = -absf(ang - 8.0)
			if score > best_score:
				best_score = score
				best = v
	var at: Vector3 = pos + best * 2.0
	return Vector2i(floori(at.x), floori(at.z))
