class_name OptionsWindow
extends PanelContainer
## Tela de Opções & Acessibilidade (ux/interface-e-componentes §3.4):
## escala da interface (80–150%), reduzir movimento (V9), sem tremor de tela,
## velocidade de texto e tempo de segurar para ações irreversíveis (t_segurar).

signal prefs_changed

var _scale_val: Label
var _motion_btn: Button
var _shake_btn: Button
var _speed_val: Label
var _hold_val: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(460, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	add_child(box)
	box.add_child(UiKit.title_label("Opções & Acessibilidade  (Esc)"))

	# 1) Escala da interface (80%–150%)
	_scale_val = _stepper_row(box, "Escala da interface",
		func() -> void: _step_scale(-UiPrefs.SCALE_STEP),
		func() -> void: _step_scale(UiPrefs.SCALE_STEP))

	# 2) Reduzir movimento (V9)
	_motion_btn = _toggle_row(box, "Reduzir movimento (V9)", func() -> void:
		UiPrefs.reduce_motion = not UiPrefs.reduce_motion
		_commit())

	# 3) Sem tremor de tela
	_shake_btn = _toggle_row(box, "Sem tremor de tela", func() -> void:
		UiPrefs.no_screen_shake = not UiPrefs.no_screen_shake
		_commit())

	# 4) Velocidade do texto
	_speed_val = _stepper_row(box, "Velocidade do texto",
		func() -> void: _step_speed(-1),
		func() -> void: _step_speed(1))

	# 5) Segurar para Matar (t_segurar: 0,5–1,5 s)
	_hold_val = _stepper_row(box, "Segurar ação irreversível",
		func() -> void: _step_hold(-UiPrefs.HOLD_STEP),
		func() -> void: _step_hold(UiPrefs.HOLD_STEP))

	var note := Label.new()
	note.text = "Teclas: I Inventário · K Skills · L Diário · H Registro de falas · Esc Fecha / Opções"
	note.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	note.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var close := Button.new()
	close.text = "Fechar (Esc)"
	UiKit.style_button(close, &"primary")
	close.pressed.connect(close_window)
	foot.add_child(close)
	box.add_child(foot)

	_refresh()


func open_window() -> void:
	UiPrefs.ensure_loaded()
	_refresh()
	Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


func _stepper_row(parent: Control, label_text: String, on_prev: Callable, on_next: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(32, 32)
	UiKit.style_button(prev)
	prev.pressed.connect(on_prev)
	row.add_child(prev)
	var val := Label.new()
	val.custom_minimum_size = Vector2(130, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	row.add_child(val)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(32, 32)
	UiKit.style_button(next)
	next.pressed.connect(on_next)
	row.add_child(next)
	parent.add_child(row)
	return val


func _toggle_row(parent: Control, label_text: String, on_toggle: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(120, 32)
	UiKit.style_button(btn)
	btn.pressed.connect(on_toggle)
	row.add_child(btn)
	parent.add_child(row)
	return btn


func _step_scale(delta: float) -> void:
	UiPrefs.ui_scale = snappedf(clampf(UiPrefs.ui_scale + delta, UiPrefs.SCALE_MIN, UiPrefs.SCALE_MAX), UiPrefs.SCALE_STEP)
	_commit()


func _step_speed(delta: int) -> void:
	UiPrefs.text_speed = clampi(UiPrefs.text_speed + delta, 0, UiPrefs.SPEED_LABELS.size() - 1)
	_commit()


func _step_hold(delta: float) -> void:
	UiPrefs.hold_seconds = snappedf(clampf(UiPrefs.hold_seconds + delta, UiPrefs.HOLD_MIN, UiPrefs.HOLD_MAX), UiPrefs.HOLD_STEP)
	_commit()


func _commit() -> void:
	Sfx.play(&"ui_clique")
	UiPrefs.save()
	_refresh()
	prefs_changed.emit()


func _refresh() -> void:
	UiPrefs.ensure_loaded()
	_scale_val.text = "%d%%" % roundi(UiPrefs.ui_scale * 100.0)
	_motion_btn.text = "Ativado" if UiPrefs.reduce_motion else "Desativado"
	_shake_btn.text = "Ativado" if UiPrefs.no_screen_shake else "Desativado"
	_speed_val.text = UiPrefs.SPEED_LABELS[clampi(UiPrefs.text_speed, 0, UiPrefs.SPEED_LABELS.size() - 1)]
	_hold_val.text = "%s s" % String.num(UiPrefs.hold_seconds, 1).replace(".", ",")
