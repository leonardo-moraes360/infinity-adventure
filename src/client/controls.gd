class_name Controls
extends RefCounted
## Ações de input do jogo, registradas por código para não depender do editor.

const BINDINGS: Dictionary = {
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"attack": [KEY_SPACE, KEY_J],
	&"interact": [KEY_G],  # D8: E virou slot de skill
	&"skill_q": [KEY_Q],
	&"skill_e": [KEY_E],
	&"skill_r": [KEY_R],
	&"skill_f": [KEY_F],
	&"skill_book": [KEY_K],
	&"potion_vida": [KEY_1],
	&"potion_mana": [KEY_2],
	&"potion_estamina": [KEY_3],
	&"inventory": [KEY_I],
	&"pet_wheel": [KEY_T],  # roda de comandos do pet (pets §3.3)
	&"pet_panel": [KEY_P],  # painel do pet (pets §3.8, §3.9)
	&"trade": [KEY_Y],  # pedir troca a quem está perto, na Vila (economia §3.8)
	&"build": [KEY_B],  # menu de construção do acampamento (construcoes §3.6)
	&"journal": [KEY_L],  # diário do arco do Cinzento (historia §3.3)
	&"world_map": [KEY_M],  # mapa completo da região
	&"speech_log": [KEY_H],  # registro de falas de NPCs (ux V31)
	&"debug_xp": [KEY_F9],
}

## Ação -> slot da barra de skills (Shift soma 4).
const SKILL_ACTIONS: Dictionary = {&"skill_q": 0, &"skill_e": 1, &"skill_r": 2, &"skill_f": 3}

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
