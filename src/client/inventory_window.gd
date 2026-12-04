class_name InventoryWindow
extends PanelContainer
## Janela do inventário (tecla I): equipamento, grade de slots, peso e lixeira.
##
## Só desenha e pede ações ao servidor (sinais); o estado real chega por update().
## Arrastar move a pilha (Shift + arrastar leva metade), clique direito usa (equipa)
## ou desequipa, soltar na área de baixo larga no chão.

signal move_requested(from: int, to: int, qty: int)
signal use_requested(slot: int)
signal discard_requested(slot: int)
signal equip_requested(inv_slot: int)
signal unequip_requested(equip_slot: int, to_slot: int)

const INV: StringName = &"inv"
const EQUIP: StringName = &"equip"

const COLUMNS: int = 6
const SLOT_SIZE: Vector2 = Vector2(52, 52)
const COLOR_OK: Color = Color("#5cbc36")
const COLOR_HEAVY: Color = Color("#e0a030")
const COLOR_STUCK: Color = Color("#d8342c")

var _grid: GridContainer
var _weight_bar: ProgressBar
var _weight_label: Label
var _slots: Array[SlotView] = []
var _equip_slots: Array[SlotView] = []
var _view: Array = []
var _equip_view: Array = []
var _stats_label: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -24
	offset_top = -70  # sobe um pouco para não encostar na barra de baixo do HUD
	offset_bottom = -70

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Inventário  (I)"))

	var weight_box := Control.new()
	weight_box.custom_minimum_size = Vector2(0, 24)
	_weight_bar = ProgressBar.new()
	_weight_bar.show_percentage = false
	_weight_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bar_art: Array = Hud._art_bar_styles("estamina")
	if not bar_art.is_empty():
		_weight_bar.add_theme_stylebox_override(&"background", bar_art[1])
	_weight_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	weight_box.add_child(_weight_bar)
	_weight_label = Label.new()
	_weight_label.add_theme_font_size_override(&"font_size", 12)
	_weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weight_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weight_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	weight_box.add_child(_weight_label)
	box.add_child(weight_box)

	var equip_row := HBoxContainer.new()
	equip_row.add_theme_constant_override(&"separation", 10)
	box.add_child(equip_row)
	for eq: int in Items.Slot.values():
		var col := VBoxContainer.new()
		col.add_theme_constant_override(&"separation", 2)
		var caption := Label.new()
		caption.text = Items.SLOT_NAMES[eq]
		caption.add_theme_font_size_override(&"font_size", 11)
		caption.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(caption)
		var slot := SlotView.new()
		slot.index = eq
		slot.container = EQUIP
		slot.window = self
		col.add_child(slot)
		equip_row.add_child(col)
		_equip_slots.append(slot)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override(&"font_size", 12)
	_stats_label.size_flags_vertical = Control.SIZE_SHRINK_END
	equip_row.add_child(_stats_label)

	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 4)
	_grid.add_theme_constant_override(&"v_separation", 4)
	box.add_child(_grid)
	for i: int in Inventory.SIZE:
		var slot := SlotView.new()
		slot.index = i
		slot.window = self
		_grid.add_child(slot)
		_slots.append(slot)

	var trash := TrashView.new()
	trash.window = self
	box.add_child(trash)
	var help := Label.new()
	help.text = "Arraste para mover (Shift: metade) · botão direito usa"
	help.add_theme_font_size_override(&"font_size", 11)
	help.modulate = Color(1, 1, 1, 0.7)
	box.add_child(help)


func toggle() -> void:
	visible = not visible


## view/equip_view = Inventory.to_view(); carry = (peso, máximo) em kg;
## attack/defense = totais do personagem (state).
func update(view: Array, carry: Vector2, equip_view: Array = [], attack: int = 0, defense: int = 0, gold: int = 0) -> void:
	_view = view
	_equip_view = equip_view
	for i: int in _slots.size():
		_slots[i].show_item(view[i] if i < view.size() else null)
	for i: int in _equip_slots.size():
		_equip_slots[i].show_item(equip_view[i] if i < equip_view.size() else null)
	set_stats(attack, defense)
	var ratio: float = carry.x / maxf(0.001, carry.y)
	_weight_bar.max_value = Inventory.LOAD_STUCK
	_weight_bar.value = minf(ratio, Inventory.LOAD_STUCK)
	var color: Color = COLOR_OK
	if ratio > Inventory.LOAD_STUCK:
		color = COLOR_STUCK
	elif ratio > Inventory.LOAD_HEAVY:
		color = COLOR_HEAVY
	var kind: String = "estamina"
	if ratio > Inventory.LOAD_STUCK:
		kind = "vida"
	elif ratio > Inventory.LOAD_HEAVY:
		kind = "xp"
	var art: Array = Hud._art_bar_styles(kind)
	if art.is_empty():
		var fill := StyleBoxFlat.new()
		fill.bg_color = color
		_weight_bar.add_theme_stylebox_override(&"fill", fill)
	else:
		_weight_bar.add_theme_stylebox_override(&"fill", art[0])
	var status: String = ""
	if ratio > Inventory.LOAD_STUCK:
		status = " · travado"
	elif ratio > Inventory.LOAD_HEAVY:
		status = " · pesado"
	_weight_label.text = "Peso %s / %s kg%s · Ouro %d" % [_kg(carry.x), _kg(carry.y), status, gold]



func set_stats(attack: int, defense: int) -> void:
	var text: String = "Ataque %d\nDefesa %d" % [attack, defense]
	if _stats_label.text != text:
		_stats_label.text = text


static func _kg(v: float) -> String:
	return String.num(v, 1).replace(".", ",")


func item_at(slot: int, container: StringName = INV) -> Variant:
	var v: Array = _equip_view if container == EQUIP else _view
	return v[slot] if slot >= 0 and slot < v.size() else null


## Texto do tooltip de um item da view ([def, qty, data?]).
static func describe(it: Array) -> String:
	var def: String = it[0]
	var qty: int = int(it[1])
	var data: Dictionary = it[2] if it.size() > 2 else {}
	var lines: PackedStringArray = [Items.instance_name(def, data) + (" ×%d" % qty if qty > 1 else "")]
	if Items.is_gear(def):
		var g: Dictionary = Items.gear(def)
		lines.append("%s · tier %d" % [Items.SLOT_NAMES[int(g["slot"])], int(g["tier"])])
		var inst: Dictionary = {"def": def, "data": data}
		for attr: String in ["attack", "defense"]:
			var base: int = int(g.get(attr, 0)) + int(data.get("bonus", {}).get(attr, 0))
			if base > 0:
				lines.append("%s +%d%s" % ["Ataque" if attr == "attack" else "Defesa", base,
					"" if Items.stat(inst, attr) > 0 else " (quebrado)"])
		if g.has("weapon"):
			var classes: PackedStringArray = []
			for id: int in GameClasses.WEAPONS:
				if GameClasses.can_use_weapon(id, g["weapon"]):
					classes.append(GameClasses.display_name(id))
			lines.append("Classes: " + ", ".join(classes))
		lines.append("Durabilidade %d / %d" % [int(data.get("dur", 0)), Items.max_durability_of({"def": def, "data": data})])
	lines.append("%s kg" % _kg(Items.weight(def) * qty))
	return "\n".join(lines)


## Uma célula da grade.
class SlotView extends PanelContainer:
	var index: int = 0
	var container: StringName = InventoryWindow.INV
	var window: InventoryWindow
	var _icon: TextureRect
	var _fallback: Label
	var _count: Label

	func _ready() -> void:
		custom_minimum_size = InventoryWindow.SLOT_SIZE
		add_theme_stylebox_override(&"panel", UiKit.slot(container == InventoryWindow.EQUIP))
		_icon = TextureRect.new()
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)
		_fallback = Label.new()  # sem arte ainda: iniciais do nome
		_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_fallback.add_theme_font_size_override(&"font_size", 16)
		_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fallback)
		_count = Label.new()
		_count.add_theme_font_size_override(&"font_size", 12)
		_count.size_flags_horizontal = Control.SIZE_SHRINK_END
		_count.size_flags_vertical = Control.SIZE_SHRINK_END
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_count)

	func show_item(it: Variant) -> void:
		if it == null:
			_icon.texture = null
			_fallback.text = ""
			_count.text = ""
			tooltip_text = ""
			return
		var def: String = it[0]
		var qty: int = int(it[1])
		_icon.texture = Items.icon(def)
		_fallback.text = "" if _icon.texture else _initials(Items.display_name(def))
		_count.text = str(qty) if qty > 1 else ""
		tooltip_text = InventoryWindow.describe(it)
		# Equipamento quebrado aparece apagado.
		var data: Dictionary = it[2] if it.size() > 2 else {}
		modulate = Color(1, 0.55, 0.55) if Items.is_gear(def) and int(data.get("dur", 1)) <= 0 else Color.WHITE

	static func _initials(name: String) -> String:
		var parts: PackedStringArray = name.split(" ", false)
		var out: String = ""
		for p: String in parts:
			if p.length() > 2:
				out += p[0].to_upper()
		return out.substr(0, 2)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and window.item_at(index, container) != null:
			if container == InventoryWindow.EQUIP:
				window.unequip_requested.emit(index, -1)
			else:
				window.use_requested.emit(index)
			accept_event()

	func _get_drag_data(_at: Vector2) -> Variant:
		var it: Variant = window.item_at(index, container)
		if it == null:
			return null
		var qty: int = int(it[1])
		if Input.is_key_pressed(KEY_SHIFT) and qty > 1:
			qty = qty / 2
		var preview := Label.new()
		preview.text = "%s ×%d" % [Items.display_name(it[0]), qty]
		set_drag_preview(preview)
		if container == InventoryWindow.EQUIP:
			return {"equip_slot": index}
		return {"inv_slot": index, "qty": qty, "def": it[0]}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if not data is Dictionary:
			return false
		if container == InventoryWindow.EQUIP:  # só equipamento do slot certo
			return data.has("inv_slot") and Items.is_gear(data["def"]) \
				and int(Items.gear(data["def"])["slot"]) == index
		if data.has("equip_slot"):
			return true
		return data.has("inv_slot") and int(data["inv_slot"]) != index

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if container == InventoryWindow.EQUIP:
			window.equip_requested.emit(int(data["inv_slot"]))
			return
		if data.has("equip_slot"):
			window.unequip_requested.emit(int(data["equip_slot"]), index)
			return
		var qty: int = int(data["qty"])
		var src: Variant = window.item_at(int(data["inv_slot"]))
		if src != null and qty >= int(src[1]):
			qty = -1  # pilha inteira (permite trocar com outro item)
		window.move_requested.emit(int(data["inv_slot"]), index, qty)


## Área para soltar e descartar.
class TrashView extends PanelContainer:
	var window: InventoryWindow

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 34)
		add_theme_stylebox_override(&"panel", UiKit.button())
		self_modulate = Color(1.0, 0.62, 0.55)  # madeira avermelhada: área de largar
		var label := Label.new()
		label.text = "Solte aqui para largar no chão"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 12)
		add_child(label)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("inv_slot")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		window.discard_requested.emit(int(data["inv_slot"]))
