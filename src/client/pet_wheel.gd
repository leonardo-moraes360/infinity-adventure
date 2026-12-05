class_name PetWheel
extends PanelContainer
## Roda de comandos do pet (pets §3.3): Segue, Ataca, Fica e Recolhe, numa tecla própria (T).
## Ataca vale para o alvo sob o cursor no momento em que a roda abriu (ou, sem alvo, o último
## que o dono acertou). O servidor valida tudo.

signal command_chosen(cmd: String)

const OPTIONS: Array = [["segue", "Segue"], ["ataca", "Ataca"], ["fica", "Fica"], ["recolhe", "Recolhe (liga/desliga)"]]

var _buttons: Dictionary = {}


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	add_child(grid)
	for i: int in OPTIONS.size():
		var o: Array = OPTIONS[i]
		var b := Button.new()
		b.text = "%d · %s" % [i + 1, String(o[1])]
		b.custom_minimum_size = Vector2(200, 40)
		var cmd: String = String(o[0])
		b.pressed.connect(func() -> void:
			visible = false
			command_chosen.emit(cmd))
		UiKit.style_button(b)
		grid.add_child(b)
		_buttons[cmd] = b


## Abre mostrando o modo atual e se Recolhe está ligado.
func open(mode: String, loot_on: bool) -> void:
	for cmd: String in _buttons:
		var b: Button = _buttons[cmd]
		b.modulate = Color(1.0, 0.92, 0.6) if cmd == mode else Color.WHITE
	(_buttons["recolhe"] as Button).text = "4 · Recolhe: %s" % ("ligado" if loot_on else "desligado")
	visible = true


## Atalho 1–4 com a roda aberta.
func pick(i: int) -> void:
	if visible and i >= 0 and i < OPTIONS.size():
		visible = false
		command_chosen.emit(String(OPTIONS[i][0]))
