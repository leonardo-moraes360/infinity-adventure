extends CanvasLayer
## Painel de entrada ao conectar num servidor: nome e senha.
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
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.1, 0.92)
	style.border_color = Color(0.72, 0.58, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(320, 0)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Entrar em Pedravale"
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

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
	box.add_child(_button)

	_status = Label.new()
	_status.text = "Primeira vez? A conta é criada ao entrar."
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
	_status.text = "Entrando..."
	submitted.emit(_name.text.strip_edges(), _password.text)


func show_result(ok: bool, message: String) -> void:
	if ok:
		queue_free()
		return
	_button.disabled = false
	_password.text = ""
	_status.text = message
	_password.grab_focus()
