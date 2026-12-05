class_name Hud
extends CanvasLayer
## HUD do jogador local: vida, mana/estamina (conforme a classe), XP, poções,
## mensagens e o diálogo de evolução com o Mestre de Classes.

signal potion_requested(kind: int)
signal evolve_requested(class_id: int)

const COLOR_HP: Color = Color("#d8342c")
const COLOR_MANA: Color = Color("#3a64d8")
const COLOR_STAMINA: Color = Color("#5cbc36")
const COLOR_XP: Color = Color("#f0d060")
const COLOR_PANEL: Color = Color(0.06, 0.05, 0.08, 0.78)

var header: Label
var hp_bar: ProgressBar
var mana_bar: ProgressBar
var stamina_bar: ProgressBar
var xp_bar: ProgressBar
var xp_label: Label
var potion_slots: Dictionary = {}  ## kind -> {panel, count, shade}
## Barra de baixo (madeira): vida e recurso à esquerda, XP por cima, atalhos à direita.
var bottom_bar: PanelContainer
## Atalhos de consumível, teclas 1 a 5 (índice 0 = tecla 1). Os três primeiros são as poções.
var consumable_slots: Array[PanelContainer] = []
## Atalhos de skill: Q, E, R, F (Shift + tecla = segunda página, ainda sem skills).
var skill_slots: Array[PanelContainer] = []
var _potion_counts: Dictionary = {}  ## kind -> quantidade no inventário
var _last_state: Dictionary = {}
var hint: Label
var dialog: PanelContainer
var _dialog_intro: Label
var _dialog_choices: VBoxContainer

var _messages: VBoxContainer
## Rastreador de missões ativas, no canto de cima à esquerda.
var quest_tracker: Label
var minimap: Minimap


func _ready() -> void:
	layer = 10
	_build_bottom_bar()
	_build_messages()
	_build_hint()
	_build_quest_tracker()
	_build_dialog()
	_build_day_clock()
	_build_weather_and_status()


# --- Estados e clima (habilidades §3.5, §3.8 regra 4) ---------------------------

var weather_label: Label
var _status_row: HBoxContainer
var _status_shown: int = -1


func _build_weather_and_status() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-Minimap.W * Minimap.SCALE - 12, Minimap.W * Minimap.SCALE + 34)
	box.custom_minimum_size = Vector2(Minimap.W * Minimap.SCALE, 0)
	add_child(box)
	weather_label = _label("", 13)
	weather_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	weather_label.custom_minimum_size = Vector2(Minimap.W * Minimap.SCALE, 0)
	box.add_child(weather_label)
	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override(&"separation", 4)
	box.add_child(_status_row)


## Linha do clima: estado, efeito em uma linha e o aviso de troca (Weather.hud_line).
func set_weather(line: Dictionary) -> void:
	if weather_label == null:
		return
	var text: String = String(line.get("texto", ""))
	if String(line.get("proximo", "")) != "":
		text += "\n%s chega em %d s." % [String(line["proximo"]).capitalize(), int(line["em_s"])]
	weather_label.text = text


## Ícones dos estados do jogador local (máscara do servidor), na ordem de leitura.
func set_status(mask: int) -> void:
	if _status_row == null or mask == _status_shown:
		return
	_status_shown = mask
	for c: Node in _status_row.get_children():
		c.queue_free()
	for k: int in StatusView.ordered(mask):
		var icon := TextureRect.new()
		icon.texture = StatusView.icon(k)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(27, 27)
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.tooltip_text = String(StatusEffects.Kind.keys()[k]).capitalize()
		_status_row.add_child(icon)


# --- Atualização --------------------------------------------------------------

func update_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	_last_state = state
	set_status(int(state.get("status", 0)))
	var class_id: int = state["class_id"]
	header.text = "%s · Nível %d" % [GameClasses.display_name(class_id), state["level"]]
	var quest_lines: Array = state.get("missoes", [])
	quest_tracker.text = ("Missões\n" + "\n".join(quest_lines)) if not quest_lines.is_empty() else ""
	# Exposição (a Queima): só para quem nasceu sem Graça.
	if not state.get("graca", false):
		var exposure: int = int(state.get("exposicao", 0))
		var burned: bool = state.get("queimado", false)
		if exposure > 0 or burned:
			header.text += " · Exposição %d (%s)" % [exposure, Exposure.label(exposure, burned)]
		header.text += " · Carga %d/%d" % [int(state.get("carga", 0)), int(state.get("max_carga", 0))]
	_set_bar(hp_bar, state["hp"], state["max_hp"])
	# Mana e estamina só aparecem para a classe que usa o recurso.
	mana_bar.get_parent().visible = state["max_mana"] > 0
	stamina_bar.get_parent().visible = state["max_stamina"] > 0
	_set_bar(mana_bar, state["mana"], state["max_mana"])
	_set_bar(stamina_bar, state["stamina"], state["max_stamina"])
	xp_bar.max_value = state["xp_next"]
	xp_bar.value = state["xp"]
	xp_label.text = "XP %d / %d" % [state["xp"], state["xp_next"]]
	var cd: float = state.get("potion_cd", 0.0)
	for kind: int in potion_slots:
		var slot: Dictionary = potion_slots[kind]
		var count: int = _potion_counts.get(kind, 0)
		slot["count"].text = str(count)
		var usable: bool = count > 0 and _potion_fits_class(kind, state)
		slot["panel"].modulate = Color.WHITE if usable else Color(1, 1, 1, 0.35)
		slot["shade"].visible = cd > 0.0 and usable


## Contagem das poções da barra a partir do inventário (view = Inventory.to_view()).
func update_inventory(view: Array) -> void:
	_potion_counts.clear()
	for it: Variant in view:
		if it != null:
			var kind: int = Items.potion_kind(it[0])
			if kind >= 0:
				_potion_counts[kind] = int(_potion_counts.get(kind, 0)) + int(it[1])
	update_state(_last_state)


func _potion_fits_class(kind: int, state: Dictionary) -> bool:
	match kind:
		Items.Potion.MANA:
			return state["max_mana"] > 0
		Items.Potion.ESTAMINA:
			return state["max_stamina"] > 0
	return true


func _set_bar(bar: ProgressBar, value: float, max_value: float) -> void:
	bar.max_value = maxf(1.0, max_value)
	bar.value = value
	var label: Label = bar.get_child(0)
	label.text = "%d / %d" % [value, max_value]


func show_message(text: String) -> void:
	var label := _label(text, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_messages.add_child(label)
	while _messages.get_child_count() > 4:
		_messages.get_child(0).free()
	var tween: Tween = label.create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)


## Sonho vazado (historia §3.6): itálico no centro, alguns segundos, some devagar. A Exposição
## cair no meio não corta (o texto já veio inteiro).
func show_dream(text: String, seconds: float = 4.0) -> void:
	var label := _label(text, 26)
	label.name = "Sonho"
	var italic := FontVariation.new()
	italic.base_font = label.get_theme_font(&"font")
	italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)  # inclina
	label.add_theme_font_override(&"font", italic)
	label.add_theme_color_override(&"font_color", Color(0.86, 0.84, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.modulate.a = 0.0
	add_child(label)
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.6)
	tween.tween_interval(maxf(0.5, seconds - 1.4))
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(label.queue_free)
	Sfx.muffle(seconds)


func set_hint(text: String) -> void:
	hint.text = text
	hint.visible = text != ""


## Abre o diálogo do Mestre com as evoluções da classe de partida `from_class`.
func open_dialog(from_class: int) -> void:
	_fill_dialog(from_class)
	if not dialog.visible:
		Sfx.play(&"ui_abrir")
	dialog.visible = true


func close_dialog() -> void:
	if dialog.visible:
		Sfx.play(&"ui_fechar")
	dialog.visible = false


# --- Construção ---------------------------------------------------------------

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PANEL
	style.border_color = Color("#8a6a3c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	return style


func _label(text: String, size: int = 16) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override(&"outline_size", 4)
	return label


## Arte da UI (assets/art/ui): moldura 9-slice (margem 3 px) e preenchimentos que
## repetem na horizontal, ampliados UI_SCALE vezes com nearest para manter o pixel.
const UI_ART: String = "res://assets/art/ui/"
const UI_SCALE: int = 3
const BAR_KIND: Dictionary = {"Vida": "vida", "Mana": "mana", "Estamina": "estamina", "XP": "xp"}

static var _ui_cache: Dictionary = {}


static func _ui_texture(file: String) -> Texture2D:
	if _ui_cache.has(file):
		return _ui_cache[file]
	var path: String = UI_ART + file
	if not ResourceLoader.exists(path):
		return null
	var img: Image = (load(path) as Texture2D).get_image()
	img.resize(img.get_width() * UI_SCALE, img.get_height() * UI_SCALE, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_ui_cache[file] = tex
	return tex


## [fill, background] com a arte da UI, ou [] se os arquivos não existirem.
static func _art_bar_styles(kind: String) -> Array:
	var frame: Texture2D = _ui_texture("barra_moldura.png")
	var fill_tex: Texture2D = _ui_texture("barra_%s.png" % kind)
	if frame == null or fill_tex == null:
		return []
	var m: float = 3 * UI_SCALE
	var bg := StyleBoxTexture.new()
	bg.texture = frame
	bg.texture_margin_left = m
	bg.texture_margin_right = m
	bg.texture_margin_top = m
	bg.texture_margin_bottom = m
	var fill := StyleBoxTexture.new()
	fill.texture = fill_tex
	fill.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	var inset: float = -2 * UI_SCALE  # o preenchimento fica dentro da moldura
	fill.expand_margin_left = inset
	fill.expand_margin_right = inset
	fill.expand_margin_top = inset
	fill.expand_margin_bottom = inset
	return [fill, bg]


static func _icon(kind: String) -> TextureRect:
	var tex: Texture2D = _ui_texture("icone_%s.png" % kind)
	if tex == null:
		return null
	var icon := TextureRect.new()
	icon.texture = tex
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return icon


func _bar(color: Color, title: String, width: float = 240.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 18)
	bar.show_percentage = false
	var art: Array = _art_bar_styles(BAR_KIND.get(title, ""))
	if not art.is_empty():
		bar.custom_minimum_size.y = 8 * UI_SCALE
		bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bar.add_theme_stylebox_override(&"fill", art[0])
		bar.add_theme_stylebox_override(&"background", art[1])
	else:
		var fill := StyleBoxFlat.new()
		fill.bg_color = color
		fill.set_corner_radius_all(3)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.12, 0.1, 0.14)
		bg.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(&"fill", fill)
		bar.add_theme_stylebox_override(&"background", bg)
	var value := _label("", 13)
	value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(value)
	bar.name = title
	return bar


func _bar_row(parent: Control, title: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var icon: TextureRect = _icon(BAR_KIND.get(title, ""))
	if icon:
		row.add_child(icon)
	var name_label := _label(title, 14)
	name_label.custom_minimum_size.x = 70
	row.add_child(name_label)
	var bar := _bar(color, title)
	row.add_child(bar)
	parent.add_child(row)
	return bar


const BOTTOM_HEIGHT: float = 118.0
const QUICK_SIZE := Vector2(52, 52)
const CONSUMABLE_KEYS: Array[String] = ["1", "2", "3", "4", "5"]
const SKILL_KEYS: Array[String] = ["Q", "E", "R", "F"]


## Barra de madeira de ponta a ponta embaixo: XP atravessando o topo; à esquerda o
## nome e nível com vida e estamina/mana; à direita os atalhos de consumíveis e skills.
func _build_bottom_bar() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.add_theme_stylebox_override(&"panel", UiKit.panel())
	bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_top = -BOTTOM_HEIGHT
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bottom_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	bottom_bar.add_child(row)
	# esquerda: vida e recurso
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 2)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left)
	header = _label("", 15)
	header.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	left.add_child(header)
	hp_bar = _bar_row(left, "Vida", COLOR_HP)
	mana_bar = _bar_row(left, "Mana", COLOR_MANA)
	stamina_bar = _bar_row(left, "Estamina", COLOR_STAMINA)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	# direita: consumíveis (1..5) e skills (Q E R F)
	var right := HBoxContainer.new()
	right.add_theme_constant_override(&"separation", 4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right)
	var kinds: Array = Items.POTIONS.keys()
	for i: int in CONSUMABLE_KEYS.size():
		var slot: PanelContainer = _quick_slot(CONSUMABLE_KEYS[i], false)
		right.add_child(slot)
		consumable_slots.append(slot)
		if i < kinds.size():
			_fill_potion_slot(slot, kinds[i])
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	right.add_child(gap)
	for key: String in SKILL_KEYS:
		var slot: PanelContainer = _quick_slot(key, true)
		slot.tooltip_text = "Skill (%s; Shift+%s: segunda página)" % [key, key]
		right.add_child(slot)
		skill_slots.append(slot)
	_build_xp_strip()


## Slot de atalho com a tecla no canto de cima; `skill` usa o aro dourado.
func _quick_slot(key: String, skill: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiKit.slot(skill))
	panel.custom_minimum_size = QUICK_SIZE
	var label := _label(key, 12)
	label.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD if skill else UiKit.TEXT_LIGHT)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 1
	panel.add_child(label)
	return panel


func _fill_potion_slot(panel: PanelContainer, kind: int) -> void:
	panel.tooltip_text = "%s (+%d)" % [Items.potion_name(kind), Items.POTIONS[kind]["restore"]]
	panel.gui_input.connect(_on_slot_input.bind(kind))
	var icon := TextureRect.new()
	icon.texture = Items.icon(Items.potion_def(kind))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(40, 40)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(icon)
	panel.move_child(icon, 0)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.visible = false
	panel.add_child(shade)
	var count := _label("0", 14)
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(count)
	potion_slots[kind] = {"panel": panel, "count": count, "shade": shade}


## XP numa faixa que atravessa o topo da barra de baixo, por cima da moldura.
func _build_xp_strip() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root.offset_top = -BOTTOM_HEIGHT - 10
	root.offset_bottom = -BOTTOM_HEIGHT + 10
	root.offset_left = 40
	root.offset_right = -40
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	xp_bar = ProgressBar.new()
	xp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	xp_bar.show_percentage = false
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: Array = _art_bar_styles("xp")
	if not art.is_empty():
		xp_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		xp_bar.add_theme_stylebox_override(&"fill", art[0])
		xp_bar.add_theme_stylebox_override(&"background", art[1])
	else:
		var fill := StyleBoxFlat.new()
		fill.bg_color = COLOR_XP
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.08, 0.07, 0.1, 0.85)
		xp_bar.add_theme_stylebox_override(&"fill", fill)
		xp_bar.add_theme_stylebox_override(&"background", bg)
	root.add_child(xp_bar)
	xp_label = _label("", 12)
	xp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(xp_label)


func _on_slot_input(event: InputEvent, kind: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		potion_requested.emit(kind)
		get_viewport().set_input_as_handled()


func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_messages.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_messages.offset_top = 24
	_messages.custom_minimum_size = Vector2(600, 0)
	_messages.offset_left = -300
	_messages.offset_right = 300
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_messages)


func _build_quest_tracker() -> void:
	quest_tracker = _label("", 15)
	quest_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	quest_tracker.offset_left = 20
	quest_tracker.offset_top = 20
	quest_tracker.add_theme_color_override(&"font_color", Color("#f0e0b0"))
	quest_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quest_tracker)


func _build_hint() -> void:
	hint = _label("", 16)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -BOTTOM_HEIGHT - 48
	hint.offset_bottom = -BOTTOM_HEIGHT - 22
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.visible = false
	add_child(hint)


## Minimapa com o relógio de dia e noite dentro, no canto de cima à direita.
func _build_day_clock() -> void:
	minimap = Minimap.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-Minimap.W * Minimap.SCALE - 12, 10)
	add_child(minimap)


## Fase do ciclo de dia e noite (Atmosphere.day_phase) para o relógio do minimapa.
func set_day_phase(phase: float) -> void:
	if minimap:
		minimap.set_phase(phase)


## Liga o minimapa ao jogador local (posição e direção).
func set_minimap_focus(player: Node3D) -> void:
	if minimap:
		minimap.focus = player


## Põe no diálogo do Mestre só as classes do caminho de nascimento de `from_class`.
func _fill_dialog(from_class: int) -> void:
	_dialog_intro.text = "Você chegou longe, %s. Quem nasceu %s Graça escolhe entre estes caminhos. A escolha é definitiva." \
		% [GameClasses.display_name(from_class), "com" if GameClasses.has_grace(from_class) else "sem"]
	for child: Node in _dialog_choices.get_children():
		_dialog_choices.remove_child(child)
		child.queue_free()
	for class_id: int in GameClasses.evolutions_of(from_class):
		var def: Dictionary = GameClasses.get_def(class_id)
		var button := Button.new()
		var resource: String = "mana" if GameClasses.uses_mana(class_id) else "estamina"
		button.text = "%s  (%s) — %s" % [def["name"], resource, def["description"]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(func() -> void:
			Sfx.play(&"ui_clique")
			evolve_requested.emit(class_id)
			close_dialog())
		_dialog_choices.add_child(button)


func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.add_theme_stylebox_override(&"panel", _panel_style())
	dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	dialog.custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	dialog.add_child(box)
	var title := _label("Mestre de Classes", 22)
	title.add_theme_color_override(&"font_color", Color("#f0d060"))
	box.add_child(title)
	_dialog_intro = _label("", 15)
	_dialog_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_dialog_intro)
	_dialog_choices = VBoxContainer.new()
	_dialog_choices.add_theme_constant_override(&"separation", 8)
	box.add_child(_dialog_choices)
	var cancel := Button.new()
	cancel.text = "Ainda não"
	cancel.pressed.connect(close_dialog)
	box.add_child(cancel)
	dialog.visible = false
	add_child(dialog)
