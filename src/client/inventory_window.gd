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
const COLOR_OK: Color = UiKit.LATAO_500
const COLOR_HEAVY: Color = Color("#c48438")
const COLOR_STUCK: Color = UiKit.CARIMBO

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
	offset_top = 40  # evita encostar no minimapa (topo direito) e no dock enxuto (base)
	offset_bottom = 40

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Inventário  (I)"))

	var weight_box := Control.new()
	weight_box.custom_minimum_size = Vector2(0, 24)
	_weight_bar = ProgressBar.new()
	_weight_bar.show_percentage = false
	_weight_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bar_art: Array = Hud._art_bar_styles("peso")
	if not bar_art.is_empty():
		_weight_bar.add_theme_stylebox_override(&"background", bar_art[1])
	_weight_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	weight_box.add_child(_weight_bar)
	_weight_label = Label.new()
	_weight_label.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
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
		caption.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
		caption.add_theme_color_override(&"font_color", UiKit.LATAO_300)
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
	_stats_label.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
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
	help.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	help.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(help)


func toggle() -> void:
	if visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)
	else:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)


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
	var kind: String = "peso"
	if ratio > Inventory.LOAD_STUCK:
		kind = "peso_travado"
	elif ratio > Inventory.LOAD_HEAVY:
		kind = "peso_pesado"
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


## Nascimento de quem olha (feitios inertes em cinza; o update recebe do estado).
static var viewer_has_grace: bool = false
static var _seal: Texture2D


## Selo da Relíquia (o vermelho nunca aparece sem ele; itens §3.2).
static func seal() -> Texture2D:
	if _seal:
		return _seal
	var rows: Array = ["..aaa..", ".abbba.", "abbcbba", "abcccba", "abbcbba", ".abbba.", "..aaa.."]
	var cols: Dictionary = {"a": Color("#3a1410"), "b": UiKit.RAR_RELIQUIA, "c": UiKit.TEXT_GOLD}
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	for y: int in 7:
		for x: int in 7:
			var c: String = String(rows[y])[x]
			if c != ".":
				img.set_pixel(x, y, cols[c])
	_seal = ImageTexture.create_from_image(img)
	return _seal


## Linhas do tooltip rico: [[texto, cor], ...]; a primeira é o nome (itens §3.1–3.5, §3.11,
## §3.14). `has_grace` = nascimento de quem olha.
static func describe_lines(it: Array, has_grace: bool) -> Array:
	var def: String = it[0]
	var qty: int = int(it[1])
	var data: Dictionary = it[2] if it.size() > 2 else {}
	var rar: String = String(data.get("rar", "simples"))
	var out: Array = [[Items.instance_name(def, data) + (" ×%d" % qty if qty > 1 else ""),
		UiKit.RARITY.get(rar, UiKit.TEXT_LIGHT) if Items.is_gear(def) else UiKit.TEXT_LIGHT]]
	if not Items.is_gear(def):
		out.append(["%s kg" % _kg(Items.instance_weight({"def": def, "data": data}) * qty), UiKit.TEXTO_MUDO])
		if data.has("q"):  # ferramenta e consumível feitos também mostram grau e artesão (oficios §3.7)
			out.append([Items.grade_of(int(data["q"])) + (" — feito por %s" % String(data["crafter"]) if data.has("crafter") else ""), UiKit.TEXT_LIGHT])
		return out
	var g: Dictionary = Items.gear(def)
	var rnames: Dictionary = Items.feitios_data()["raridade"].get("nomes", {})
	out.append(["%s · %s · %s · tier %d" % [String(rnames.get(rar, "Simples")), Items.procedencia(def).capitalize(),
		Items.SLOT_NAMES[int(g["slot"])], int(g["tier"])], UiKit.TEXTO_MUDO])
	var relic: Dictionary = Items.relic_def(String(data.get("reliquia", "")))
	var desc: String = String(relic.get("desc", Items.description(def)))
	if desc != "":
		out.append([desc, UiKit.TEXTO_MUDO])
	var inst: Dictionary = {"def": def, "data": data}
	for attr: String in ["attack", "defense"]:
		var v: int = Items.stat(inst, attr) if int(data.get("dur", 1)) > 0 else int(g.get(attr, 0))
		if v > 0:
			out.append(["%s %d%s" % ["Ataque" if attr == "attack" else "Defesa", v,
				"" if int(data.get("dur", 1)) > 0 else " (quebrado)"], UiKit.TEXT_LIGHT])
	for f: Variant in data.get("feitios", []):
		if not f is Dictionary:
			continue
		var fd: Dictionary = Items.feitio_def(String(f["id"]))
		var line: String = "%s: %s" % [String(fd.get("nome", f["id"])), String(fd.get("efeito", "")).replace("{v}", str(int(f.get("v", 0))))]
		if Items.feitio_active(String(f["id"]), has_grace):
			out.append([line, UiKit.LATAO_300])
		else:
			out.append([line + " (sem efeito para quem nasceu %s Graça)" % ("com" if has_grace else "sem"), UiKit.TEXTO_MUDO])
	if data.has("q"):
		var made: String = Items.grade_of(int(data["q"]))
		if data.has("crafter"):
			made += " — feito por %s" % String(data["crafter"])
		out.append([made, UiKit.TEXT_LIGHT])
		if data.has("inscricao"):
			out.append(["\"%s\"" % String(data["inscricao"]), UiKit.TEXT_GOLD])
	var prot: PackedStringArray = []
	for state: String in ["garoa", "chuva", "vento"]:
		var raw: float = _raw_protection(inst, state)
		if raw > 0.0:
			prot.append("%s %s%s" % [state, String.num(raw, 2).replace(".", ","), " (teto)" if raw > 0.75 else ""])
	if not prot.is_empty():
		out.append(["Proteção: " + ", ".join(prot), UiKit.TEXT_LIGHT])
	if g.has("weapon"):
		var classes: PackedStringArray = []
		for id: int in GameClasses.WEAPONS:
			if GameClasses.can_use_weapon(id, g["weapon"]):
				classes.append(GameClasses.display_name(id))
		out.append(["Classes: " + ", ".join(classes), UiKit.TEXTO_MUDO])
	out.append(["%s · durabilidade %d / %d" % [Items.wear_state(inst), int(data.get("dur", 0)), Items.max_durability_of(inst)],
		UiKit.VIDA if int(data.get("dur", 1)) <= 0 else UiKit.TEXT_LIGHT])
	out.append(["%s kg" % _kg(Items.instance_weight(inst) * qty), UiKit.TEXTO_MUDO])
	return out


## Proteção bruta (sem teto) da peça contra o estado, para mostrar "(teto)".
static func _raw_protection(inst: Dictionary, state: String) -> float:
	var d: Dictionary = Catalog.load_json(Items.WEATHER_PROTECTION_DATA)
	var p: float = float(d.get("pecas", {}).get(inst["def"], {}).get(state, 0.0))
	if state in d.get("feitio_encerada", []):
		p += int(Items.feitio_values(inst["data"]).get("clima_p", 0)) / 100.0
	return p


## Tooltip montado em papel de ofício V13 (RichTextLabel com tinta escura, título Gupter e selo na Relíquia).
static func make_tooltip(it: Array, has_grace: bool) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiKit.paper(10.0))
	var rt := RichTextLabel.new()
	rt.fit_content = true
	rt.bbcode_enabled = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.custom_minimum_size = Vector2(288, 0)
	var fb: Font = UiKit.font_body()
	var ft: Font = UiKit.font_title()
	if fb:
		rt.add_theme_font_override(&"normal_font", fb)
	rt.add_theme_font_size_override(&"normal_font_size", UiKit.FS_CORPO)
	rt.add_theme_color_override(&"default_color", UiKit.TINTA_900)
	var data: Dictionary = it[2] if it.size() > 2 else {}
	var lines: Array = describe_lines(it, has_grace)
	for i: int in lines.size():
		if i == 0 and ft:
			rt.push_font(ft, UiKit.FS_DESTAQUE)
		if i == 0 and String(data.get("rar", "")) == "reliquia":
			rt.add_image(seal(), 15, 15)
			rt.add_text(" ")
		rt.push_color(UiKit.paper_color(lines[i][1]))
		rt.add_text(String(lines[i][0]))
		rt.pop()
		if i == 0 and ft:
			rt.pop()
		if i < lines.size() - 1:
			rt.newline()
	panel.add_child(rt)
	return panel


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
		_icon.custom_minimum_size = Vector2(40, 40)
		_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
			_item = null
			return
		var def: String = it[0]
		var qty: int = int(it[1])
		var data: Dictionary = it[2] if it.size() > 2 else {}
		_icon.texture = Items.icon(def, data)
		_fallback.text = "" if _icon.texture else _initials(Items.display_name(def))
		_count.text = str(qty) if qty > 1 else ""
		tooltip_text = InventoryWindow.describe(it)
		_item = it
		# Equipamento quebrado aparece apagado.
		modulate = Color(1, 0.55, 0.55) if Items.is_gear(def) and int(data.get("dur", 1)) <= 0 else Color.WHITE

	var _item: Variant = null

	func _make_custom_tooltip(_for_text: String) -> Object:
		if _item == null:
			return null
		return InventoryWindow.make_tooltip(_item, InventoryWindow.viewer_has_grace)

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
		var data: Dictionary = it[2] if it.size() > 2 else {}
		var tex: Texture2D = Items.icon(it[0], data)
		if tex:
			var wrap := Control.new()
			wrap.custom_minimum_size = Vector2(40, 40)
			var img := TextureRect.new()
			img.texture = tex
			img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.size = Vector2(40, 40)
			img.modulate = Color(1, 1, 1, 0.8)
			wrap.add_child(img)
			if qty > 1:
				var badge := Label.new()
				badge.text = "×%d" % qty
				badge.add_theme_font_size_override(&"font_size", 12)
				badge.position = Vector2(20, 24)
				wrap.add_child(badge)
			set_drag_preview(wrap)
		else:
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
