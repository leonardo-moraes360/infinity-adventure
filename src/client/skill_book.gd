class_name SkillBook
extends PanelContainer
## Livro de skills (tecla K, D5; ux §3.3): caderneta em duas colunas (Básicas / da Classe)
## com ícone da skill, pips de rank (●●○○○), cadeado nas travadas, botão "+" de 32×32 px
## e atualização NO LUGAR (sem recriar linhas, preservando o foco de teclado).

signal rank_up_requested(id: String)
signal variant_requested(id: String, v: String)
signal bind_requested(slot: int, id: String)
signal respec_requested

var _basics_list: VBoxContainer
var _class_list: VBoxContainer
var _points: Label
var _respec: Button
var _last: String = ""
var _last_ids: Array[String] = []
var _row_widgets: Dictionary = {}  ## id -> {row, name, lock, pips, up, slot, rank, var_box}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(760, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	add_child(box)
	box.add_child(UiKit.title_label("Livro de skills  (K)"))

	_points = Label.new()
	_points.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	_points.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	box.add_child(_points)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 16)
	box.add_child(cols)

	_basics_list = _make_column(cols, "Básicas")
	var sep := ColorRect.new()
	sep.color = UiKit.COURO_500
	sep.custom_minimum_size = Vector2(1, 0)
	cols.add_child(sep)
	_class_list = _make_column(cols, "Da Classe")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 8)
	_respec = Button.new()
	_respec.text = "Refazer pontos (%d ouro)" % Skills.RESPEC_PRICE
	_respec.tooltip_text = "Só perto do Mestre de Classes."
	_respec.pressed.connect(func() -> void: respec_requested.emit())
	UiKit.style_button(_respec)
	buttons.add_child(_respec)
	var close := Button.new()
	close.text = "Fechar (K)"
	close.pressed.connect(toggle)
	UiKit.style_button(close, &"primary")
	buttons.add_child(close)
	box.add_child(buttons)


func _make_column(parent: Control, heading: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override(&"separation", 6)
	var h := Label.new()
	h.text = heading
	var ft: Font = UiKit.font_title()
	if ft:
		h.add_theme_font_override(&"font", ft)
	h.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	h.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	wrap.add_child(h)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 6)
	wrap.add_child(list)
	parent.add_child(wrap)
	return list


func toggle() -> void:
	_last = ""
	if visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)
	else:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)


static func _pips_text(rank: int, max_rank: int) -> String:
	var out: String = ""
	for i: int in max_rank:
		out += "●" if i < rank else "○"
	return out


## state = Player.state do jogador local; near_mestre libera o botão de refazer.
func update(state: Dictionary, near_mestre: bool) -> void:
	if not visible or state.is_empty():
		return
	var key: String = "%s|%s|%s|%s|%s|%s" % [state.get("skills"), state.get("bar"), state.get("level"), state.get("class_id"), near_mestre, state.get("variantes")]
	if key == _last:
		return
	_last = key
	var ranks: Dictionary = state.get("skills", {})
	var bar: Array = state.get("bar", [])
	var level: int = int(state.get("level", 1))
	var class_id: int = int(state.get("class_id", 0))
	var free: int = Skills.points_for_level(level) - Skills.spent(ranks)
	_points.text = "Pontos livres: %d" % free
	_respec.disabled = not near_mestre or ranks.is_empty()

	var listed: Array[String] = Skills.for_class(class_id)
	for id: String in ranks:
		if Skills.is_special(id) and int(ranks[id]) > 0 and not id in listed:
			listed.append(id)

	if listed != _last_ids:
		_rebuild_rows(listed)

	for id: String in listed:
		_update_row(id, ranks, bar, level, class_id, state.get("variantes", {}))


func _rebuild_rows(listed: Array[String]) -> void:
	_last_ids = listed.duplicate()
	_row_widgets.clear()
	for c: Node in _basics_list.get_children():
		c.queue_free()
	for c: Node in _class_list.get_children():
		c.queue_free()
	for id: String in listed:
		var def: Dictionary = Skills.DEFS[id]
		var target_list: VBoxContainer = _basics_list if Skills.is_basic(id) else _class_list
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override(&"separation", 4)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		row.tooltip_text = def["desc"]

		var ic := TextureRect.new()
		ic.texture = Skills.icon(id)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(32, 32)
		row.add_child(ic)

		var name_col := VBoxContainer.new()
		name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_col.add_theme_constant_override(&"separation", 0)
		var name_lbl := Label.new()
		name_lbl.text = String(def["name"])
		name_lbl.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
		name_col.add_child(name_lbl)
		var sub_row := HBoxContainer.new()
		sub_row.add_theme_constant_override(&"separation", 4)
		var lock := UiKit.ui_icon("cadeado", 14)
		lock.visible = false
		sub_row.add_child(lock)
		var pips := Label.new()
		pips.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
		sub_row.add_child(pips)
		name_col.add_child(sub_row)
		row.add_child(name_col)

		var up := Button.new()
		up.text = "+"
		up.custom_minimum_size = Vector2(32, 32)
		up.pressed.connect(func() -> void: rank_up_requested.emit(id))
		UiKit.style_button(up, &"primary")
		row.add_child(up)

		var slot := OptionButton.new()
		slot.custom_minimum_size = Vector2(88, 32)
		slot.add_item("—", 0)
		for i: int in Skills.BAR_SIZE:
			slot.add_item(Skills.BAR_KEYS[i], i + 1)
		slot.item_selected.connect(func(index: int) -> void:
			if index == 0:
				bind_requested.emit(_current_bar_index(id), "")
			else:
				bind_requested.emit(index - 1, id))
		row.add_child(slot)

		wrap.add_child(row)
		var var_box := VBoxContainer.new()
		var_box.visible = false
		wrap.add_child(var_box)
		target_list.add_child(wrap)

		_row_widgets[id] = {
			"row": row, "name": name_lbl, "lock": lock, "pips": pips,
			"up": up, "slot": slot, "rank": -1, "var_box": var_box, "var_chosen": "",
		}


var _cached_bar: Array = []


func _current_bar_index(id: String) -> int:
	return _cached_bar.find(id)


func _update_row(id: String, ranks: Dictionary, bar: Array, level: int, class_id: int, variants: Dictionary) -> void:
	_cached_bar = bar
	var w: Dictionary = _row_widgets[id]
	var def: Dictionary = Skills.DEFS[id]
	var rank: int = int(ranks.get(id, 0))
	var unlocked: bool = level >= int(def["level"])
	(w["name"] as Label).add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT if unlocked else UiKit.TEXTO_MUDO)
	(w["lock"] as TextureRect).visible = not unlocked
	var pips_lbl: Label = w["pips"]
	if unlocked:
		pips_lbl.text = "%s  (%d/%d)" % [_pips_text(rank, Skills.MAX_RANK), rank, Skills.MAX_RANK]
		pips_lbl.add_theme_color_override(&"font_color", UiKit.LATAO_300 if rank > 0 else UiKit.TEXTO_MUDO)
	else:
		pips_lbl.text = "Nível %d" % int(def["level"])
		pips_lbl.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	if int(w["rank"]) >= 0 and rank > int(w["rank"]):
		UiAnim.batida(pips_lbl)
	w["rank"] = rank

	var up: Button = w["up"]
	var block: String = Skills.rank_up_block(id, class_id, level, ranks)
	up.disabled = block != ""
	up.tooltip_text = block if block != "" else "Subir rank de %s" % String(def["name"])

	var slot: OptionButton = w["slot"]
	var want_idx: int = bar.find(id) + 1
	if slot.selected != want_idx:
		slot.select(want_idx)
	slot.disabled = rank <= 0

	var var_box: VBoxContainer = w["var_box"]
	if Skills.has_variants(id) and rank >= Skills.VARIANT_RANK:
		var chosen: String = String(variants.get(id, ""))
		if not var_box.visible or String(w["var_chosen"]) != chosen:
			w["var_chosen"] = chosen
			for c: Node in var_box.get_children():
				c.queue_free()
			var_box.add_child(_variant_row(id, chosen))
			var_box.visible = true
	else:
		var_box.visible = false


func _variant_row(id: String, chosen: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(36, 0)
	row.add_child(gap)
	var title := Label.new()
	title.text = "Rank 3:" if chosen == "" else "Escolhido:"
	title.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	title.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	row.add_child(title)
	for v: String in ["a", "b"]:
		var vd: Dictionary = Skills.variant_def(id, v)
		if chosen != "" and chosen != v:
			continue
		var b := Button.new()
		b.text = String(vd["nome"])
		b.tooltip_text = String(vd["desc"])
		b.disabled = chosen != ""
		b.pressed.connect(func() -> void: variant_requested.emit(id, v))
		UiKit.style_button(b, &"primary" if chosen == "" else &"normal")
		row.add_child(b)
	return row
