class_name RepairWindow
extends PanelContainer
## Conserto com o ferreiro (D16; ux §3.3): barra de durabilidade por peça, atualização
## NO LUGAR (sem perder foco), carimbo "CONSERTADO" ao reparar e contador de ouro animado.

signal repair_requested(container: int, slot: int)

var _list: VBoxContainer
var _gold: Label
var _all: Button
var _empty: Label
var _last_gold: int = -1
var _rows: Dictionary = {}  ## "container:slot" -> {row, name, bar, btn, stamp, broken}


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(480, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	add_child(box)
	box.add_child(UiKit.title_label("Ferreiro Bruno — conserto"))

	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override(&"separation", 6)
	gold_row.add_child(UiKit.item_icon("ouro", 24))
	_gold = Label.new()
	_gold.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	_gold.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	gold_row.add_child(_gold)
	box.add_child(gold_row)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	box.add_child(_list)

	_empty = Label.new()
	_empty.text = "Ferreiro: Seu equipamento está inteiro. Volte quando a mata cobrar o preço."
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	_empty.visible = false
	_list.add_child(_empty)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 8)
	_all = Button.new()
	_all.pressed.connect(func() -> void: repair_requested.emit(0, -1))
	UiKit.style_button(_all, &"primary")
	buttons.add_child(_all)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	buttons.add_child(close)
	box.add_child(buttons)


func open() -> void:
	Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Atualiza as peças NO LUGAR: peças recém-consertadas ganham carimbo "CONSERTADO" sem piscar a lista.
func update(inventory_view: Array, equipment_view: Array, gold: int) -> void:
	if _last_gold >= 0 and _last_gold != gold and visible:
		UiAnim.contar(_gold, _last_gold, gold, "Seu ouro: ")
	else:
		_gold.text = "Seu ouro: %d" % gold
	_last_gold = gold

	var seen: Dictionary = {}
	var total: int = 0
	for container: int in [1, 0]:
		var view: Array = equipment_view if container == 1 else inventory_view
		for slot: int in view.size():
			var it: Variant = view[slot]
			if it == null or not Items.is_gear(it[0]):
				continue
			var data: Dictionary = it[2] if it.size() > 2 else {}
			var cost: int = Items.repair_cost({"def": it[0], "data": data})
			var key: String = "%d:%d" % [container, slot]
			var dur: int = int(data.get("dur", 0))
			var max_dur: int = maxi(1, Items.max_durability_of({"def": it[0], "data": data}))
			if cost <= 0:
				# Se estava na lista e acabou de ser consertada, mostra carimbo "CONSERTADO"!
				if _rows.has(key):
					seen[key] = true
					_mark_repaired(_rows[key], max_dur)
				continue
			seen[key] = true
			total += cost
			if not _rows.has(key):
				_rows[key] = _create_row(container, slot, it[0])
			var w: Dictionary = _rows[key]
			(w["name"] as Label).text = "%s%s" % [Items.instance_name(it[0], data), " (equipado)" if container == 1 else ""]
			var bar: ProgressBar = w["bar"]
			bar.max_value = max_dur
			bar.value = dur
			bar.tooltip_text = "Durabilidade %d / %d" % [dur, max_dur]
			(w["dur_lbl"] as Label).text = "%d/%d" % [dur, max_dur]
			(w["broken"] as TextureRect).visible = dur <= 0
			var btn: Button = w["btn"]
			btn.visible = true
			btn.text = "%d ouro" % cost
			btn.disabled = cost > gold
			(w["stamp"] as PanelContainer).visible = false

	# Remove linhas que não existem mais (ex.: item movido/vendido)
	for key: String in _rows.keys():
		if not seen.has(key):
			(_rows[key]["row"] as Node).queue_free()
			_rows.erase(key)

	_empty.visible = _rows.is_empty()
	_all.text = "Consertar tudo (%d ouro)" % total
	_all.disabled = total == 0 or total > gold


func _create_row(container: int, slot: int, def_id: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.add_child(UiKit.item_icon(def_id, 24))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 2)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override(&"separation", 4)
	var broken := UiKit.ui_icon("quebrado", 14)
	broken.visible = false
	name_row.add_child(broken)
	var name_lbl := Label.new()
	name_lbl.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	name_row.add_child(name_lbl)
	info.add_child(name_row)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override(&"separation", 6)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(140, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_700, 1, 0.0, 2))
	bar.add_theme_stylebox_override(&"fill", UiKit._flat(UiKit.LATAO_500, UiKit.LATAO_300, 0, 0.0, 2))
	bar_row.add_child(bar)
	var dur_lbl := Label.new()
	dur_lbl.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	dur_lbl.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	bar_row.add_child(dur_lbl)
	info.add_child(bar_row)
	row.add_child(info)

	var stamp := UiKit.stamp("CONSERTADO", UiKit.LATAO_700, UiKit.LATAO_300, UiKit.TEXT_LIGHT)
	stamp.visible = false
	row.add_child(stamp)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(88, 32)
	btn.pressed.connect(func() -> void: repair_requested.emit(container, slot))
	UiKit.style_button(btn, &"normal")
	row.add_child(btn)

	_list.add_child(row)
	return {"row": row, "name": name_lbl, "bar": bar, "dur_lbl": dur_lbl, "btn": btn, "stamp": stamp, "broken": broken}


func _mark_repaired(w: Dictionary, max_dur: int) -> void:
	var bar: ProgressBar = w["bar"]
	bar.max_value = max_dur
	bar.value = max_dur
	(w["dur_lbl"] as Label).text = "%d/%d" % [max_dur, max_dur]
	(w["broken"] as TextureRect).visible = false
	(w["btn"] as Button).visible = false
	var stamp: PanelContainer = w["stamp"]
	if not stamp.visible:
		stamp.visible = true
		UiAnim.batida(stamp)
