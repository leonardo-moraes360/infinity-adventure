class_name ChestWindow
extends PanelContainer
## Baú de acampamento (construcoes §3.6): o inventário de um lado, o baú (12 slots) do outro;
## clicar move a pilha inteira. Só o dono abre; o servidor decide (Player.rpc_chest).

signal action_requested(action: String, slot: int)

var _inv: GridContainer
var _chest: GridContainer
var _inventory: Array = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(720, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Baú de acampamento"))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 16)
	box.add_child(cols)
	_inv = _column(cols, "Mochila (clique para guardar)")
	var sep := ColorRect.new()
	sep.color = UiKit.COURO_500
	sep.custom_minimum_size = Vector2(1, 0)
	cols.add_child(sep)
	_chest = _column(cols, "Baú (clique para pegar)")
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(close)
	box.add_child(footer)


func _column(parent: Control, title: String) -> GridContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(330, 0)
	var t := Label.new()
	t.text = title
	var ft: Font = UiKit.font_title()
	if ft:
		t.add_theme_font_override(&"font", ft)
	t.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	t.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	col.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"h_separation", 6)
	g.add_theme_constant_override(&"v_separation", 6)
	col.add_child(g)
	parent.add_child(col)
	return g


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Inventário do jogador local (para guardar).
func set_inventory(view: Array) -> void:
	_inventory = view
	if visible:
		_fill(_inv, _inventory, "guardar")


## Conteúdo do baú que o servidor mandou: abre a janela.
func show_chest(view: Array) -> void:
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	_fill(_inv, _inventory, "guardar")
	_fill(_chest, view, "pegar")


func _fill(grid: GridContainer, view: Array, action: String) -> void:
	for c: Node in grid.get_children():
		c.queue_free()
	for i: int in view.size():
		var it: Variant = view[i]
		if it == null:
			continue
		var def: String = String(it[0])
		var data: Dictionary = it[2] if it.size() > 2 and it[2] is Dictionary else {}
		var b := Button.new()
		b.text = "%s ×%d" % [Items.display_name(def), int(it[1])]
		b.icon = Items.icon(def, data)
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiKit.style_button(b)
		var slot: int = i
		b.pressed.connect(func() -> void:
			Sfx.play(&"ui_clique")
			action_requested.emit(action, slot))
		grid.add_child(b)
