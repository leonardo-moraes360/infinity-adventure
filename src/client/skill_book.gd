class_name SkillBook
extends PanelContainer
## Livro de skills (tecla K, D5): skills da classe e as básicas, ranks, pontos livres,
## atalho de cada uma na barra (D8) e refazer os pontos com o Mestre de Classes.

signal rank_up_requested(id: String)
## Escolha no rank 3 das básicas (§3.6): v = "a" ou "b".
signal variant_requested(id: String, v: String)
signal bind_requested(slot: int, id: String)
signal respec_requested

var _list: VBoxContainer
var _points: Label
var _respec: Button
var _last: String = ""


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(520, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Livro de skills  (K)"))
	_points = Label.new()
	_points.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	box.add_child(_points)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	box.add_child(_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_respec = Button.new()
	_respec.text = "Refazer pontos (%d ouro)" % Skills.RESPEC_PRICE
	_respec.tooltip_text = "Só perto do Mestre de Classes."
	_respec.pressed.connect(func() -> void: respec_requested.emit())
	UiKit.style_button(_respec)
	buttons.add_child(_respec)
	var close := Button.new()
	close.text = "Fechar (K)"
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	buttons.add_child(close)
	box.add_child(buttons)


func toggle() -> void:
	_last = ""
	if visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)
	else:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)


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
	for c: Node in _list.get_children():
		c.queue_free()
	var listed: Array[String] = Skills.for_class(class_id)
	for id: String in ranks:  # especiais conhecidas: livros e circuitos encaixados
		if Skills.is_special(id) and int(ranks[id]) > 0 and not id in listed:
			listed.append(id)
	for id: String in listed:
		var def: Dictionary = Skills.DEFS[id]
		var rank: int = int(ranks.get(id, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		row.tooltip_text = def["desc"]
		var name := Label.new()
		name.text = "%s%s" % [def["name"], "  (básica)" if Skills.is_basic(id) else ""]
		name.custom_minimum_size = Vector2(190, 0)
		name.modulate = Color.WHITE if level >= int(def["level"]) else Color(1, 1, 1, 0.45)
		row.add_child(name)
		var info := Label.new()
		info.text = "rank %d/%d" % [rank, Skills.MAX_RANK] if level >= int(def["level"]) \
			else "nível %d" % int(def["level"])
		info.custom_minimum_size = Vector2(90, 0)
		row.add_child(info)
		var up := Button.new()
		up.text = "+"
		up.disabled = Skills.rank_up_block(id, class_id, level, ranks) != ""
		up.tooltip_text = Skills.rank_up_block(id, class_id, level, ranks)
		up.pressed.connect(func() -> void: rank_up_requested.emit(id))
		UiKit.style_button(up)
		row.add_child(up)
		var slot := OptionButton.new()
		slot.add_item("sem atalho", 0)
		for i: int in Skills.BAR_SIZE:
			slot.add_item(Skills.BAR_KEYS[i], i + 1)
		slot.select(bar.find(id) + 1)
		slot.disabled = rank <= 0
		slot.item_selected.connect(func(index: int) -> void:
			if index == 0:
				bind_requested.emit(bar.find(id), "")
			else:
				bind_requested.emit(index - 1, id))
		row.add_child(slot)
		_list.add_child(row)
		if Skills.has_variants(id) and rank >= Skills.VARIANT_RANK:
			_list.add_child(_variant_row(id, String(state.get("variantes", {}).get(id, ""))))


## Linha da escolha do rank 3 (§3.6): dois botões; depois de escolher, mostra a escolhida.
func _variant_row(id: String, chosen: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	row.add_child(gap)
	var title := Label.new()
	title.text = "Rank 3:" if chosen == "" else "Escolhido:"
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
		UiKit.style_button(b)
		row.add_child(b)
	return row

