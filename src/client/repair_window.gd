class_name RepairWindow
extends PanelContainer
## Conserto com o ferreiro (D16): lista o equipamento gasto com o custo e pede ao servidor.
## O preço mostrado é o mesmo cálculo do servidor (Items.repair_cost), que decide no fim.

signal repair_requested(container: int, slot: int)

var _list: VBoxContainer
var _gold: Label
var _all: Button


func _ready() -> void:
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.08, 0.92)
	style.border_color = Color(0.72, 0.58, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	add_theme_stylebox_override(&"panel", style)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(420, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "Ferreiro Bruno — conserto"
	title.add_theme_font_size_override(&"font_size", 18)
	box.add_child(title)
	_gold = Label.new()
	box.add_child(_gold)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 4)
	box.add_child(_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_all = Button.new()
	_all.pressed.connect(func() -> void: repair_requested.emit(0, -1))
	buttons.add_child(_all)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(func() -> void: visible = false)
	buttons.add_child(close)
	box.add_child(buttons)


func open() -> void:
	visible = true


## Redesenha a partir do que o dono vê: views do inventário e do equipamento e o ouro.
func update(inventory_view: Array, equipment_view: Array, gold: int) -> void:
	for c: Node in _list.get_children():
		c.queue_free()
	_gold.text = "Seu ouro: %d" % gold
	var total: int = 0
	for container: int in [1, 0]:
		var view: Array = equipment_view if container == 1 else inventory_view
		for slot: int in view.size():
			var it: Variant = view[slot]
			if it == null or not Items.is_gear(it[0]):
				continue
			var data: Dictionary = it[2] if it.size() > 2 else {}
			var cost: int = Items.repair_cost({"def": it[0], "data": data})
			if cost <= 0:
				continue
			total += cost
			var row := HBoxContainer.new()
			var name := Label.new()
			name.text = "%s%s — %d/%d" % [Items.instance_name(it[0], data), " (equipado)" if container == 1 else "",
				int(data.get("dur", 0)), Items.max_durability(it[0])]
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name)
			var btn := Button.new()
			btn.text = "%d ouro" % cost
			btn.disabled = cost > gold
			btn.pressed.connect(func() -> void: repair_requested.emit(container, slot))
			row.add_child(btn)
			_list.add_child(row)
	if total == 0:
		var none := Label.new()
		none.text = "Ferreiro: Seu equipamento está inteiro. Volte quando a mata cobrar o preço."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(none)
	_all.text = "Consertar tudo (%d ouro)" % total
	_all.disabled = total == 0 or total > gold
