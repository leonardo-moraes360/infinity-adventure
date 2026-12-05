class_name JournalWindow
extends PanelContainer
## Diário do arco do Cinzento (historia-e-progressao §3.3, §3.4, §3.6): capítulo atual, os
## nomes do Cinzento ouvidos (os outros como "???"), os sonhos relidos em itálico e os títulos.
## Só mostra; o servidor manda só o que o personagem já tem (state["diario"]).

var _title: Label
var _body: VBoxContainer


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var head: PanelContainer = UiKit.title_label("Diário")
	box.add_child(head)
	_title = head.find_children("*", "Label", true, false)[0] as Label
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 4)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	box.add_child(close)


## Mostra o diário (state["diario"]).
func show_journal(d: Dictionary) -> void:
	visible = true
	var c: int = int(d.get("capitulo", 0))
	_title.text = "Diário · Capítulo %d: %s" % [c, String(d.get("capitulo_nome", ""))] if c > 0 else "Diário"
	for n: Node in _body.get_children():
		n.queue_free()
	_section("Os nomes do Cinzento")
	for pair: Array in d.get("nomes", []):
		_line("%s — %s" % [String(pair[0]), String(pair[1])], pair[0] == "???")
	var dreams: Array = d.get("sonhos", [])
	if not dreams.is_empty() or bool(d.get("emprestado", false)):
		_section("Sonhos")
		for t: String in dreams:
			_line(t.replace("\n", " "), false, true)
		if bool(d.get("emprestado", false)):
			_line("A bruxa leu um sonho por você: \"Onde estou? Está escuro e todos me mordem.\"", false, true)
	var titles: Array = d.get("titulos", [])
	if not titles.is_empty():
		_section("Títulos")
		for t: String in titles:
			_line(t)


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	_body.add_child(l)


func _line(text: String, muted: bool = false, italic: bool = false) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	l.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO if muted else UiKit.TEXT_LIGHT)
	if italic:
		var f := FontVariation.new()
		f.base_font = l.get_theme_font(&"font")
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
		l.add_theme_font_override(&"font", f)
	_body.add_child(l)
