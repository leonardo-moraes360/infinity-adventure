class_name BoardWindow
extends PanelContainer
## Quadro de avisos da Praça do Poço (missoes §3.5): os 3 avisos do dia com remetente, texto,
## progresso e recompensa; aceitar, entregar e trocar. O servidor decide (Player.rpc_board).

signal action_requested(action: String, id: String)

var _list: VBoxContainer
var _info: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(660, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Quadro de avisos"))
	_info = Label.new()
	_info.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(_info)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 10)
	box.add_child(_list)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(close)
	box.add_child(row)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


func show_view(view: Dictionary) -> void:
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	_info.text = "Entregas hoje: %d/%d · trocar um aviso: %s" % [int(view.get("entregas", 0)), int(view.get("max", 3)),
		"grátis" if int(view.get("troca", 0)) == 0 else "%d de ouro" % int(view.get("troca", 0))]
	for c: Node in _list.get_children():
		c.queue_free()
	var ft: Font = UiKit.font_title()
	for a: Dictionary in view.get("avisos", []):
		# Cada aviso é uma folha de papel pregada no quadro (V13)
		var sheet := PanelContainer.new()
		sheet.add_theme_stylebox_override(&"panel", UiKit.paper(10.0))
		var card := VBoxContainer.new()
		card.add_theme_constant_override(&"separation", 6)
		sheet.add_child(card)
		var head_row := HBoxContainer.new()
		head_row.add_theme_constant_override(&"separation", 8)
		var head := Label.new()
		var r: Dictionary = a.get("recompensa", {})
		head.text = "%s  —  %s  (+%d XP, +%d ouro, Vila +%d)" % [String(a["remetente"]), String(a["progresso"]),
			int(r.get("xp", 0)), int(r.get("gold", 0)), int(r.get("vila", 0))]
		if ft:
			head.add_theme_font_override(&"font", ft)
		head.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
		head.add_theme_color_override(&"font_color", UiKit.TINTA_900)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head_row.add_child(head)
		var st: String = String(a["estado"])
		if st == "feito":
			head_row.add_child(UiKit.stamp("CUMPRIDO", UiKit.ESTAMINA.darkened(0.45), UiKit.ESTAMINA, UiKit.TEXT_LIGHT))
		elif st == "ativo":
			head_row.add_child(UiKit.stamp("EM ANDAMENTO", UiKit.COURO_700, UiKit.LATAO_500, UiKit.LATAO_300))
		elif st == "pronto":
			head_row.add_child(UiKit.stamp("PRONTO", UiKit.LATAO_700, UiKit.LATAO_300, UiKit.TEXT_LIGHT))
		card.add_child(head_row)
		var body := Label.new()
		body.text = String(a["texto"])
		body.add_theme_color_override(&"font_color", UiKit.TINTA_900)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(600, 0)
		card.add_child(body)
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override(&"separation", 6)
		var acts: Array = []
		match st:
			"livre":
				acts = [["aceitar", "Aceitar", &"primary"], ["trocar", "Trocar", &"normal"]]
			"pronto":
				acts = [["entregar", "Entregar", &"primary"]]
		for act: Array in acts:
			var b := Button.new()
			b.text = String(act[1])
			var aid: String = String(a["id"])
			var action: String = String(act[0])
			b.pressed.connect(func() -> void:
				Sfx.play(&"ui_clique")
				action_requested.emit(action, aid))
			UiKit.style_button(b, act[2])
			buttons.add_child(b)
		if not acts.is_empty():
			card.add_child(buttons)
		_list.add_child(sheet)
