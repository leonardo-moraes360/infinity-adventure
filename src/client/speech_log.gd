class_name SpeechLog
extends PanelContainer
## Registro de falas (ux/interface-e-componentes §3.3, V31): guarda as últimas 50 falas
## de NPCs (balão ou caixa de diálogo) com o nome de quem falou. Aberto com tecla H.

const MAX_LINES: int = 50

static var entries: Array[Dictionary] = []  ## [{speaker: String, text: String}]

var _list: VBoxContainer
var _scroll: ScrollContainer
var _empty: Label


## Registra uma fala no histórico (ignora repetição consecutiva idêntica).
static func record(speaker: String, text: String) -> void:
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return
	var who: String = speaker.strip_edges()
	if who.is_empty():
		who = "Voz"
	if not entries.is_empty():
		var last: Dictionary = entries[-1]
		if String(last["speaker"]) == who and String(last["text"]) == clean:
			return
	entries.append({"speaker": who, "text": clean})
	while entries.size() > MAX_LINES:
		entries.pop_front()


static func clear_all() -> void:
	entries.clear()


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = 24
	custom_minimum_size = Vector2(400, 380)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	box.add_child(UiKit.title_label("Registro de falas  (H)"))

	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override(&"panel", UiKit.paper(10.0))
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(paper)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(360, 260)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	_empty = Label.new()
	_empty.text = "Nenhuma fala registrada ainda."
	_empty.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_empty.add_theme_color_override(&"font_color", UiKit.TINTA_SUAVE)
	_list.add_child(_empty)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var close := Button.new()
	close.text = "Fechar (H)"
	UiKit.style_button(close)
	close.pressed.connect(close_window)
	foot.add_child(close)
	box.add_child(foot)


func toggle() -> void:
	if visible:
		close_window()
	else:
		open_window()


func open_window() -> void:
	refresh()
	Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


func refresh() -> void:
	for c: Node in _list.get_children():
		if c != _empty:
			c.queue_free()
	_empty.visible = entries.is_empty()
	var ft: Font = UiKit.font_title()
	for e: Dictionary in entries:
		var line_box := VBoxContainer.new()
		line_box.add_theme_constant_override(&"separation", 1)
		var who := Label.new()
		who.text = String(e["speaker"])
		if ft:
			who.add_theme_font_override(&"font", ft)
		who.add_theme_font_size_override(&"font_size", 16)
		who.add_theme_color_override(&"font_color", UiKit.TINTA_900)
		line_box.add_child(who)
		var txt := Label.new()
		txt.text = String(e["text"])
		txt.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
		txt.add_theme_color_override(&"font_color", UiKit.TINTA_SUAVE)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(330, 0)
		line_box.add_child(txt)
		_list.add_child(line_box)
	if _scroll:
		_scroll.set_deferred(&"scroll_vertical", 999999)
