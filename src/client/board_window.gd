class_name BoardWindow
extends PanelContainer
## Quadro de avisos da Praça do Poço (missoes §3.5): os 3 avisos do dia com remetente, texto,
## progresso e recompensa; aceitar, entregar e trocar. O servidor decide (Player.rpc_board).

signal action_requested(action: String, id: String)

var _list: VBoxContainer
var _info: Label


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(640, 0)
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
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(close)
	box.add_child(row)


func show_view(view: Dictionary) -> void:
	visible = true
	_info.text = "Entregas hoje: %d/%d · trocar um aviso: %s" % [int(view.get("entregas", 0)), int(view.get("max", 3)),
		"grátis" if int(view.get("troca", 0)) == 0 else "%d de ouro" % int(view.get("troca", 0))]
	for c: Node in _list.get_children():
		c.queue_free()
	for a: Dictionary in view.get("avisos", []):
		var card := VBoxContainer.new()
		var head := Label.new()
		var r: Dictionary = a.get("recompensa", {})
		head.text = "%s  —  %s  (+%d XP, +%d de ouro, Vila +%d)" % [String(a["remetente"]), String(a["progresso"]),
			int(r.get("xp", 0)), int(r.get("gold", 0)), int(r.get("vila", 0))]
		head.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
		card.add_child(head)
		var body := Label.new()
		body.text = String(a["texto"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(600, 0)
		card.add_child(body)
		var buttons := HBoxContainer.new()
		var st: String = String(a["estado"])
		var acts: Array = []
		match st:
			"livre":
				acts = [["aceitar", "Aceitar"], ["trocar", "Trocar"]]
			"pronto":
				acts = [["entregar", "Entregar"]]
			"ativo":
				acts = []
			"feito":
				acts = []
		if st == "feito" or st == "ativo":
			var s := Label.new()
			s.text = "Cumprido" if st == "feito" else "Em andamento"
			s.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
			buttons.add_child(s)
		for act: Array in acts:
			var b := Button.new()
			b.text = String(act[1])
			var aid: String = String(a["id"])
			var action: String = String(act[0])
			b.pressed.connect(func() -> void: action_requested.emit(action, aid))
			UiKit.style_button(b)
			buttons.add_child(b)
		card.add_child(buttons)
		_list.add_child(card)
