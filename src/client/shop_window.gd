class_name ShopWindow
extends PanelContainer
## Loja do Otávio (economia §3.3, §3.6, §4.2, §4.5; itens §3.12): compra à esquerda, venda de
## material à direita. Os preços mostrados são o mesmo cálculo do servidor (Economy), que
## decide no fim. Venda que dá 0 pede um segundo clique ("confirmar").

signal buy_requested(def: String)
signal sell_requested(def: String, qty: int, confirm_zero: bool)

var _buy: VBoxContainer
var _sell: VBoxContainer
var _gold: Label
var _confirm_zero: String = ""
var _last: String = ""


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(900, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Otávio — loja"))
	var gold_row := HBoxContainer.new()
	gold_row.add_child(UiKit.item_icon("ouro", 28))
	_gold = Label.new()
	_gold.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	gold_row.add_child(_gold)
	box.add_child(gold_row)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 16)
	box.add_child(cols)
	_buy = _column(cols, "Comprar")
	_sell = _column(cols, "Vender (só material)")
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(close)
	box.add_child(row)


func _column(parent: Control, title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(430, 0)
	var t := Label.new()
	t.text = title
	t.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	col.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	parent.add_child(col)
	return list


func open() -> void:
	visible = true
	_confirm_zero = ""
	_last = ""


## Redesenha a partir do que o dono vê: inventário, ouro e o estado da loja do servidor.
func update(inventory_view: Array, gold: int, loja: Dictionary) -> void:
	var key: String = "%s|%s|%s|%s" % [inventory_view, gold, loja, _confirm_zero]
	if key == _last:
		return
	_last = key
	_gold.text = "Seu ouro: %d" % gold
	for c: Node in _buy.get_children() + _sell.get_children():
		c.queue_free()
	var rep: int = int(loja.get("rep", 0))
	var tools: Array = loja.get("ferramentas", [])
	for def: String in Economy.shop_list():
		var price: int = Economy.shop_price(def, rep, tools)
		var b := _row(_buy, def, "%d de ouro" % price if price > 0 else "grátis (1ª)", "Comprar")
		b.disabled = price > gold
		b.pressed.connect(func() -> void: buy_requested.emit(def))
	var counts: Dictionary = {}
	for it: Variant in inventory_view:
		if it != null and Economy.sellable(String(it[0])):
			counts[it[0]] = int(counts.get(it[0], 0)) + int(it[1])
	var sold: Dictionary = loja.get("vendido_hoje", {})
	for def: String in counts:
		var deal: Dictionary = Economy.sale({def: counts[def]}, sold)
		var note: String = "%d × → %d de ouro" % [counts[def], int(deal["gold"])]
		if int(deal["over"][def]) > 0:
			note += " (disso já tenho bastante hoje)"
		var zero: bool = int(deal["gold"]) == 0
		var b := _row(_sell, def, note, "Confirmar (0 de ouro)" if zero and _confirm_zero == def else "Vender")
		b.pressed.connect(func() -> void:
			if zero and _confirm_zero != def:
				_confirm_zero = def  # 1º clique avisa; o 2º vende por 0
				_last = ""
				update(inventory_view, gold, loja)
				return
			_confirm_zero = ""
			sell_requested.emit(def, int(counts[def]), zero))
	if counts.is_empty():
		var none := Label.new()
		none.text = "Nada que o Otávio compre."
		none.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
		_sell.add_child(none)


func _row(list: VBoxContainer, def: String, price: String, action: String) -> Button:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(UiKit.item_icon(def, 24))
	var name := Label.new()
	name.text = Items.display_name(def)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	name.tooltip_text = "%s — %s" % [name.text, price]
	name.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name)
	var cost := Label.new()
	cost.text = price
	cost.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(cost)
	var b := Button.new()
	b.text = action
	UiKit.style_button(b)
	row.add_child(b)
	list.add_child(row)
	return b
