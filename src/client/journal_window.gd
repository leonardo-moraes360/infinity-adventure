class_name JournalWindow
extends PanelContainer
## Diário do arco do Cinzento (historia-e-progressao §3.3, §3.4, §3.6): capítulo atual, os
## nomes do Cinzento ouvidos (os outros como "???"), os sonhos relidos em itálico e os títulos.
## Só mostra; o servidor manda só o que o personagem já tem (state["diario"]).

var _title: Label
var _body: VBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.paper(16.0))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(580, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	_title = Label.new()
	_title.text = "Diário"
	var ft: Font = UiKit.font_title()
	if ft:
		_title.add_theme_font_override(&"font", ft)
	_title.add_theme_font_size_override(&"font_size", UiKit.FS_TITULO)
	_title.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	box.add_child(_title)
	var sep := ColorRect.new()
	sep.color = UiKit.PAPEL_300
	sep.custom_minimum_size = Vector2(0, 1)
	box.add_child(sep)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 6)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	var close := Button.new()
	close.text = "Fechar (L / Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(close)
	box.add_child(footer)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Mostra o diário (state["diario"]): missões (próximo passo, ativas, concluídas), nomes do
## Cinzento, sonhos e títulos.
func show_journal(d: Dictionary) -> void:
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	var c: int = int(d.get("capitulo", 0))
	_title.text = "Diário · Capítulo %d: %s" % [c, String(d.get("capitulo_nome", ""))] if c > 0 else "Diário"
	for n: Node in _body.get_children():
		n.queue_free()
	var proxima: Dictionary = d.get("proxima", {})
	var ativas: Array = d.get("ativas", [])
	var concluidas: Array = d.get("concluidas", [])
	if not proxima.is_empty() or not ativas.is_empty() or not concluidas.is_empty():
		_section("Missões e progressão")
		if not proxima.is_empty():
			_line("▸ %s — %s" % [String(proxima.get("titulo", "")), String(proxima.get("texto", ""))])
		for q: Dictionary in ativas:
			var tag: String = "História" if String(q.get("tipo", "")) == "historia" else "Secundária"
			var st: String = "✓ %s" % String(q.get("passo", "")) if bool(q.get("pronta", false)) else String(q.get("passo", ""))
			_line("[%s · Nv %d] %s — %s" % [tag, int(q.get("nivel", 1)), String(q.get("nome", "")), st])
		if not concluidas.is_empty():
			var names_done: Array[String] = []
			for q: Dictionary in concluidas:
				names_done.append(String(q.get("nome", "")))
			_line("Concluídas (%d): %s" % [concluidas.size(), ", ".join(names_done)], true)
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
	var ft: Font = UiKit.font_title()
	if ft:
		l.add_theme_font_override(&"font", ft)
	l.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	l.add_theme_color_override(&"font_color", UiKit.CARIMBO_ESCURO)
	_body.add_child(l)


func _line(text: String, muted: bool = false, italic: bool = false) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	l.add_theme_color_override(&"font_color", UiKit.TINTA_SUAVE if muted else UiKit.TINTA_900)
	if italic:
		var f := FontVariation.new()
		f.base_font = l.get_theme_font(&"font")
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
		l.add_theme_font_override(&"font", f)
	_body.add_child(l)
