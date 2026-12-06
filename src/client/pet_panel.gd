class_name PetPanel
extends PanelContainer
## Painel do pet (pets §3.1, §3.8, §3.9): nome, nível, vida, fome visível e a faixa do vínculo
## como palavra (sem barra numérica); renomear; e Soltar, segurando o botão 1,5 s. Abre sozinho
## ao domar, com o nome sugerido para editar. O servidor decide (rpc_rename_pet, rpc_release_pet).

signal rename_requested(new_name: String)
signal release_requested

var _title: Label
var _info: Label
var _name_edit: LineEdit
var _release: Button
var _hold_bar: ProgressBar
var _hold_t: float = -1.0
var _pet_name: String = ""


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(440, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var head: PanelContainer = UiKit.title_label("Pet")
	box.add_child(head)
	_title = head.find_children("*", "Label", true, false)[0] as Label
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	_name_edit = LineEdit.new()
	_name_edit.max_length = Pets.NAME_MAX
	_name_edit.custom_minimum_size = Vector2(240, 0)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.placeholder_text = "Nome (3 a 14 letras)"
	row.add_child(_name_edit)
	var rename := Button.new()
	rename.text = "Dar nome"
	rename.pressed.connect(func() -> void:
		Sfx.play(&"ui_clique")
		rename_requested.emit(_name_edit.text.strip_edges()))
	UiKit.style_button(rename, &"primary")
	row.add_child(rename)
	box.add_child(row)

	# Ação irreversível com botão de perigo + barra de progresso de segurar (V5)
	var hold_box := VBoxContainer.new()
	hold_box.add_theme_constant_override(&"separation", 2)
	_release = Button.new()
	_release.text = "Soltar (segure)"
	_release.button_down.connect(func() -> void: _hold_t = 0.0)
	_release.button_up.connect(func() -> void:
		_hold_t = -1.0
		_hold_bar.value = 0.0
		_release.text = "Soltar (segure)")  # soltou antes: nada acontece
	UiKit.style_button(_release, &"danger")
	hold_box.add_child(_release)
	_hold_bar = ProgressBar.new()
	_hold_bar.show_percentage = false
	_hold_bar.max_value = 100.0
	_hold_bar.value = 0.0
	_hold_bar.custom_minimum_size = Vector2(0, 6)
	_hold_bar.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.CARIMBO, 1, 0.0, 2))
	_hold_bar.add_theme_stylebox_override(&"fill", UiKit._flat(UiKit.CARIMBO, UiKit.CARIMBO, 0, 0.0, 2))
	hold_box.add_child(_hold_bar)
	box.add_child(hold_box)

	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(close)
	box.add_child(footer)


func close_window() -> void:
	_hold_t = -1.0
	if _hold_bar:
		_hold_bar.value = 0.0
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Atualiza com o estado do pet (state["pet"]); vazio = sem pet: fecha.
func show_pet(p: Dictionary, focus_name: bool = false) -> void:
	if p.is_empty():
		visible = false
		return
	_pet_name = String(p["nome"])
	_title.text = "%s · Nv %d" % [_pet_name, int(p["nivel"])]
	_info.text = "%s · vida %d/%d · fome %d/100 (%s) · %s" % [String(p["especie"]), int(p["vida"]), int(p["vida_max"]),
		int(p["fome"]), String(p["dieta"]), String(p["vinculo"])]
	if focus_name or not _name_edit.has_focus():
		_name_edit.text = _pet_name
	if not visible:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	if focus_name:
		_name_edit.grab_focus()
		_name_edit.select_all()


func _process(delta: float) -> void:
	if _hold_t < 0.0 or not visible:
		return
	_hold_t += delta
	var pct: float = clampf(_hold_t / Pets.RELEASE_HOLD_S * 100.0, 0.0, 100.0)
	_hold_bar.value = pct
	_release.text = "Soltar %s? Ele não volta. %d%%" % [_pet_name, roundi(pct)]
	if _hold_t >= Pets.RELEASE_HOLD_S:
		_hold_t = -1.0
		_hold_bar.value = 0.0
		_release.text = "Soltar (segure)"
		close_window()
		release_requested.emit()
