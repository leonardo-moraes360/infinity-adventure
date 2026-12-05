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
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(700, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Baú de acampamento"))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 16)
	box.add_child(cols)
	_inv = _column(cols, "Mochila (clique para guardar)")
	_chest = _column(cols, "Baú (clique para pegar)")
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	box.add_child(close)


func _column(parent: Control, title: String) -> GridContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(330, 0)
	var t := Label.new()
	t.text = title
	t.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	col.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	col.add_child(g)
	parent.add_child(col)
	return g


## Inventário do jogador local (para guardar).
func set_inventory(view: Array) -> void:
	_inventory = view
	if visible:
		_fill(_inv, _inventory, "guardar")


## Conteúdo do baú que o servidor mandou: abre a janela.
func show_chest(view: Array) -> void:
	visible = true
	_fill(_inv, _inventory, "guardar")
	_fill(_chest, view, "pegar")


func _fill(grid: GridContainer, view: Array, action: String) -> void:
	for c: Node in grid.get_children():
		c.queue_free()
	for i: int in view.size():
		var it: Variant = view[i]
		if it == null:
			continue
		var b := Button.new()
		b.text = "%s ×%d" % [Items.display_name(String(it[0])), int(it[1])]
		UiKit.style_button(b)
		var slot: int = i
		b.pressed.connect(func() -> void: action_requested.emit(action, slot))
		grid.add_child(b)
