class_name TradeWindow
extends PanelContainer
## Janela de troca entre jogadores (economia §3.8; janela de papel de ux §3.3): as duas ofertas
## lado a lado (até 6 pilhas + ouro), o inventário para escolher, Travar e Confirmar com o
## estado dos dois e, com os dois travados, o resumo do que cada um recebe. Alerta de troca
## desigual pelo valor V dos itens. O servidor decide tudo (Player.rpc_trade); aqui só se pede.

signal action_requested(action: String, items: Array, gold: int)

## Um lado vale mais que `UNEVEN_RATIO` × o outro (e a diferença passa de `UNEVEN_MIN`): alerta.
const UNEVEN_RATIO: float = 2.0
const UNEVEN_MIN: int = 30

var _title: Label
var _status: Label
var _warn: Label
var _mine: VBoxContainer
var _theirs: VBoxContainer
var _inv: GridContainer
var _gold: SpinBox
var _lock: Button
var _confirm: Button
var _accept_row: HBoxContainer
var _main: VBoxContainer
var _view: Dictionary = {}
var _inventory: Array = []
var _gold_have: int = 0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(760, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var head: PanelContainer = UiKit.title_label("Troca")
	box.add_child(head)
	_title = head.find_children("*", "Label", true, false)[0] as Label
	_status = Label.new()
	_status.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(_status)
	_accept_row = HBoxContainer.new()
	_accept_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_accept_row.add_theme_constant_override(&"separation", 8)
	_accept_row.add_child(_button("Aceitar", func() -> void: action_requested.emit("aceitar", [], 0), &"primary"))
	_accept_row.add_child(_button("Recusar", func() -> void: action_requested.emit("recusar", [], 0), &"normal"))
	box.add_child(_accept_row)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override(&"separation", 8)
	box.add_child(_main)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 16)
	_main.add_child(cols)
	_mine = _column(cols, "Você oferece")
	var sep := ColorRect.new()
	sep.color = UiKit.COURO_500
	sep.custom_minimum_size = Vector2(1, 0)
	cols.add_child(sep)
	_theirs = _column(cols, "Você recebe")
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override(&"separation", 6)
	gold_row.add_child(UiKit.item_icon("ouro", 22))
	var gl := Label.new()
	gl.text = "Ouro oferecido:"
	gold_row.add_child(gl)
	_gold = SpinBox.new()
	_gold.min_value = 0
	_gold.step = 1
	_gold.value_changed.connect(func(_v: float) -> void: _send_offer())
	gold_row.add_child(_gold)
	_main.add_child(gold_row)
	var il := Label.new()
	il.text = "Seu inventário (clique para pôr na oferta)"
	il.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	_main.add_child(il)
	_inv = GridContainer.new()
	_inv.columns = 3
	_inv.add_theme_constant_override(&"h_separation", 6)
	_inv.add_theme_constant_override(&"v_separation", 6)
	_main.add_child(_inv)
	_warn = Label.new()
	_warn.add_theme_color_override(&"font_color", UiKit.CARIMBO)
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warn.custom_minimum_size = Vector2(720, 0)
	_main.add_child(_warn)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override(&"separation", 8)
	_lock = _button("Travar", func() -> void: action_requested.emit("travar", [], 0), &"normal")
	_confirm = _button("Confirmar", func() -> void: action_requested.emit("confirmar", [], 0), &"primary")
	row.add_child(_lock)
	row.add_child(_confirm)
	row.add_child(_button("Cancelar (Esc)", func() -> void: action_requested.emit("cancelar", [], 0), &"danger"))
	_main.add_child(row)


func _button(text: String, cb: Callable, variant: StringName = &"normal") -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_clique")
		cb.call())
	UiKit.style_button(b, variant)
	return b


func _column(parent: Control, title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(350, 180)
	var t := Label.new()
	t.text = title
	var ft: Font = UiKit.font_title()
	if ft:
		t.add_theme_font_override(&"font", ft)
	t.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	t.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	col.add_child(t)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 4)
	col.add_child(list)
	parent.add_child(col)
	return list


## Inventário e ouro do jogador local (para escolher o que oferecer).
func set_inventory(view: Array, gold: int) -> void:
	_inventory = view
	_gold_have = gold
	if visible:
		_fill_inventory()


## Mostra a vista que o servidor mandou ({} = a troca acabou: fecha).
func show_view(view: Dictionary) -> void:
	if view.is_empty():
		visible = false
		_view = {}
		return
	_view = view
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	var pending: bool = String(view.get("estado", "")) == Trade.PEDIDO
	_title.text = "Troca com %s" % String(view.get("com", "?"))
	_accept_row.visible = pending and not bool(view.get("pedi", false))
	_main.visible = not pending
	if pending:
		_status.text = "Esperando %s aceitar..." % String(view.get("com", "?")) if bool(view.get("pedi", false)) \
			else "%s quer trocar com você." % String(view.get("com", "?"))
		return
	_fill_offer(_mine, view.get("minha", {}), true)
	_fill_offer(_theirs, view.get("dele", {}), false)
	_gold.max_value = _gold_have
	_gold.set_value_no_signal(int(view.get("minha", {}).get("ouro", 0)))
	var both_locked: bool = bool(view.get("travei", false)) and bool(view.get("travou", false))
	_status.text = "Você: %s · %s: %s" % [_state_word(view, true), String(view.get("com", "?")), _state_word(view, false)]
	if both_locked:
		_status.text += "  ·  Confira o que cada um recebe e confirme."
	_lock.disabled = bool(view.get("travei", false))
	_confirm.disabled = not both_locked or bool(view.get("confirmei", false))
	_warn.text = uneven_warning(view.get("minha", {}), view.get("dele", {}))
	_fill_inventory()


func _state_word(view: Dictionary, mine: bool) -> String:
	if bool(view.get("confirmei" if mine else "confirmou", false)):
		return "confirmou"
	if bool(view.get("travei" if mine else "travou", false)):
		return "travou"
	return "montando"


func _fill_offer(list: VBoxContainer, offer: Dictionary, mine: bool) -> void:
	for c: Node in list.get_children():
		c.queue_free()
	for it: Array in offer.get("itens", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		row.add_child(UiKit.item_icon(String(it[1]), 22))
		var l := Label.new()
		l.text = "%d × %s" % [int(it[2]), Items.display_name(String(it[1]))]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if mine:
			var slot: int = int(it[0])
			row.add_child(_button("Tirar", func() -> void: _remove(slot)))
		list.add_child(row)
	var g := Label.new()
	g.text = "Ouro: %d" % int(offer.get("ouro", 0))
	g.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	list.add_child(g)


func _fill_inventory() -> void:
	for c: Node in _inv.get_children():
		c.queue_free()
	var offered: Array = (_view.get("minha", {}).get("itens", []) as Array).map(func(i: Array) -> int: return int(i[0]))
	for i: int in _inventory.size():
		var it: Variant = _inventory[i]
		if it == null or i in offered:
			continue
		var def: String = String(it[0])
		var b := Button.new()
		b.text = "%s ×%d" % [Items.display_name(def), int(it[1])]
		UiKit.style_button(b)
		var why: String = Trade.item_reason(def, int(it[1]), int(it[1]), 0)
		if why != "":  # item que não troca: cinza com o motivo
			b.disabled = true
			b.tooltip_text = why
		else:
			var slot: int = i
			var qty: int = int(it[1])
			b.pressed.connect(func() -> void: _add(slot, def, qty))
		_inv.add_child(b)


func _items() -> Array:
	return (_view.get("minha", {}).get("itens", []) as Array).duplicate(true)


func _add(slot: int, def: String, qty: int) -> void:
	var items: Array = _items()
	items.append([slot, def, qty])
	action_requested.emit("oferta", items, int(_gold.value))


func _remove(slot: int) -> void:
	var items: Array = _items().filter(func(i: Array) -> bool: return int(i[0]) != slot)
	action_requested.emit("oferta", items, int(_gold.value))


func _send_offer() -> void:
	if not _view.is_empty():
		action_requested.emit("oferta", _items(), int(_gold.value))


## Valor (V de economia + ouro) de uma oferta.
static func offer_value(offer: Dictionary) -> int:
	var v: int = int(offer.get("ouro", 0))
	for it: Array in offer.get("itens", []):
		v += Economy.value(String(it[1])) * int(it[2])
	return v


## Texto do alerta de troca desigual, ou "".
static func uneven_warning(mine: Dictionary, theirs: Dictionary) -> String:
	var give: int = offer_value(mine)
	var get: int = offer_value(theirs)
	if give - get >= UNEVEN_MIN and give > get * UNEVEN_RATIO:
		return "Atenção: você dá bem mais do que recebe (≈ %d contra %d)." % [give, get]
	if get - give >= UNEVEN_MIN and get > give * UNEVEN_RATIO:
		return "Troca desigual a seu favor (≈ %d contra %d). Confira com o outro lado." % [get, give]
	return ""
