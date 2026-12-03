class_name Controls
extends RefCounted
## Ações de input do jogo, registradas por código para não depender do editor.

const BINDINGS: Dictionary = {
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"attack": [KEY_SPACE, KEY_J],
	&"interact": [KEY_E],
	&"potion_vida": [KEY_1],
	&"potion_mana": [KEY_2],
	&"potion_estamina": [KEY_3],
	&"inventory": [KEY_I],
	&"debug_xp": [KEY_F9],
}

const POTION_ACTIONS: Dictionary = {
	&"potion_vida": Items.Potion.VIDA,
	&"potion_mana": Items.Potion.MANA,
	&"potion_estamina": Items.Potion.ESTAMINA,
}


static func ensure_actions() -> void:
	for action: StringName in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event(&"attack", click)


static func move_vector() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
