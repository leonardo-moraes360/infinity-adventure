extends CanvasLayer
## Painel de entrada ao conectar num servidor: nome e senha (kit V13 "Ofício de Guerra").
## Se a conta não existe, o servidor cria na primeira entrada.

signal submitted(name: String, password: String)

var _name: LineEdit
var _password: LineEdit
var _button: Button
var _status: Label


func _ready() -> void:
	layer = 50
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiKit.apply_theme(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiKit.panel())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	box.custom_minimum_size = Vector2(340, 0)
	panel.add_child(box)

	box.add_child(UiKit.title_label("Entrar em Pedravale", UiKit.FS_TITULO))

	_name = LineEdit.new()
	_name.placeholder_text = "Nome"
	_name.max_length = 16
	box.add_child(_name)

	_password = LineEdit.new()
	_password.placeholder_text = "Senha"
	_password.secret = true
	_password.max_length = 72
	box.add_child(_password)

	_button = Button.new()
	_button.text = "Entrar"
	UiKit.style_button(_button, &"primary")
	box.add_child(_button)

	_status = Label.new()
	_status.text = "Primeira vez? A conta é criada ao entrar."
	_status.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_status.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	_button.pressed.connect(_submit)
	_name.text_submitted.connect(func(_t: String) -> void: _password.grab_focus())
	_password.text_submitted.connect(func(_t: String) -> void: _submit())
	_name.grab_focus.call_deferred()


func _submit() -> void:
	if _button.disabled:
		return
	_button.disabled = true
	_status.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	_status.text = "Entrando..."
	submitted.emit(_name.text.strip_edges(), _password.text)


func show_result(ok: bool, message: String) -> void:
	if ok:
		queue_free()
		return
	_button.disabled = false
	_password.text = ""
	_status.add_theme_color_override(&"font_color", UiKit.CARIMBO)
	_status.text = message
	_password.grab_focus()
