class_name Hud
extends CanvasLayer
## HUD do jogador local ("Ofício de Guerra" V13 + V14):
## dock inferior enxuto, medalhão de nível, barras com barra-fantasma (F5) e aviso de vida baixa (F6),
## mostradores de Carga/Exposição (Sem Graça), rastreador e toasts em papel de ofício,
## plaquinha compacta de clima (V12) e diálogo do Mestre unificado no UiKit.

signal potion_requested(kind: int)
signal evolve_requested(class_id: int)

const COLOR_HP: Color = UiKit.VIDA
const COLOR_MANA: Color = UiKit.MANA
const COLOR_STAMINA: Color = UiKit.ESTAMINA
const COLOR_XP: Color = UiKit.XP
const COLOR_PANEL: Color = UiKit.COURO_900

const BOTTOM_HEIGHT: float = 96.0
const QUICK_SIZE := Vector2(52, 52)
const CONSUMABLE_KEYS: Array[String] = ["1", "2", "3", "4", "5"]
const SKILL_KEYS: Array[String] = ["Q", "E", "R", "F"]
const MAX_TOASTS: int = 3

var header: Label
var hp_bar: ProgressBar
var mana_bar: ProgressBar
var stamina_bar: ProgressBar
var xp_bar: ProgressBar
var xp_label: Label
var potion_slots: Dictionary = {}  ## kind -> {panel, count, shade}
var bottom_bar: PanelContainer
var consumable_slots: Array[PanelContainer] = []
var skill_slots: Array[PanelContainer] = []
var _potion_counts: Dictionary = {}
var _last_state: Dictionary = {}
var hint: Label
var dialog: PanelContainer
var _dialog_intro: Label
var _dialog_choices: VBoxContainer

var _messages: VBoxContainer
var quest_tracker: Label
var _quest_panel: PanelContainer
var minimap: Minimap

# V13: medalhão, barra-fantasma (F5), vida baixa (F6), mostradores Sem Graça e clima (V12)
var _level_label: Label
var _hp_ghost: ProgressBar
var _hp_ghost_tween: Tween
var _hp_bar_tween: Tween
var _hp_last: float = -1.0
var _hp_low_active: bool = false
var _hp_warn_icon: TextureRect
var _hp_pulse_tween: Tween

var _sem_graca_box: HBoxContainer
var _carga_fill: ColorRect
var _carga_label: Label
var _exp_needle: ColorRect
var _exp_label: Label
var _exp_track_width: float = 96.0

var weather_label: Label
var _weather_panel: PanelContainer
var _weather_stamp: PanelContainer
var _status_row: HBoxContainer
var _status_shown: int = -1
var _last_toast_text: String = ""
var _last_toast_count: int = 1
var _last_toast_label: Label = null


func _ready() -> void:
	layer = 10
	_build_bottom_bar()
	_build_messages()
	_build_hint()
	_build_quest_tracker()
	_build_dialog()
	_build_day_clock()
	_build_weather_and_status()
	UiKit.apply_theme(self)


# --- Estados e clima (habilidades §3.5, V12) -----------------------------------

func _build_weather_and_status() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-Minimap.W * Minimap.SCALE - 12, Minimap.W * Minimap.SCALE + 34)
	box.custom_minimum_size = Vector2(Minimap.W * Minimap.SCALE, 0)
	box.add_theme_constant_override(&"separation", 6)
	add_child(box)

	_weather_panel = PanelContainer.new()
	_weather_panel.add_theme_stylebox_override(&"panel", UiKit.title())
	_weather_panel.visible = false
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override(&"separation", 6)
	_weather_panel.add_child(wrow)
	wrow.add_child(UiKit.ui_icon("clima", 16))
	weather_label = Label.new()
	var tf: Font = UiKit.font_title()
	if tf:
		weather_label.add_theme_font_override(&"font", tf)
	weather_label.add_theme_font_size_override(&"font_size", 15)
	weather_label.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	weather_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_label.clip_text = true
	wrow.add_child(weather_label)
	_weather_stamp = UiKit.stamp("EFEITO", UiKit.CARIMBO_ESCURO, UiKit.CARIMBO, UiKit.TEXT_LIGHT)
	_weather_stamp.visible = false
	wrow.add_child(_weather_stamp)
	box.add_child(_weather_panel)

	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override(&"separation", 4)
	box.add_child(_status_row)


## Plaquinha de clima compacta (V12): nome + carimbo EFEITO; descrição completa no tooltip.
func set_weather(line: Dictionary) -> void:
	if weather_label == null:
		return
	var estado: String = String(line.get("estado", ""))
	var full_text: String = String(line.get("texto", ""))
	var proximo: String = String(line.get("proximo", ""))
	if estado == "" and full_text == "":
		_weather_panel.visible = false
		return
	_weather_panel.visible = true
	var short_name: String = estado.capitalize() if estado != "" else full_text.split(":")[0]
	if proximo != "":
		short_name += " → %s" % proximo.capitalize()
	weather_label.text = short_name
	var has_effect: bool = estado != "" and estado != "limpo" and estado != "nublado"
	_weather_stamp.visible = has_effect
	var tip: String = full_text
	if proximo != "":
		tip += "\n%s chega em %d s." % [proximo.capitalize(), int(line.get("em_s", 0))]
	_weather_panel.tooltip_text = tip


## Ícones dos estados do jogador local (PNG 16×16 em moldura couro/latão).
func set_status(mask: int) -> void:
	if _status_row == null or mask == _status_shown:
		return
	_status_shown = mask
	for c: Node in _status_row.get_children():
		c.queue_free()
	for k: int in StatusView.ordered(mask):
		var frame := PanelContainer.new()
		var is_buff: bool = k in StatusView.BUFFS
		frame.add_theme_stylebox_override(&"panel",
			UiKit._flat(UiKit.COURO_900, UiKit.CORRENTE_ESCURO if is_buff else UiKit.CARIMBO, 1, 2.0, 3))
		frame.tooltip_text = String(StatusEffects.Kind.keys()[k]).capitalize().replace("_", " ")
		var icon := TextureRect.new()
		icon.texture = StatusView.icon(k)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(icon)
		_status_row.add_child(frame)


# --- Atualização --------------------------------------------------------------

func update_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	_last_state = state
	set_status(int(state.get("status", 0)))
	var class_id: int = state["class_id"]
	var has_grace: bool = bool(state.get("graca", false))
	var lvl: int = int(state.get("level", 1))
	_level_label.text = str(lvl)
	header.text = "%s · %s" % [GameClasses.display_name(class_id), "Com Graça" if has_grace else "Sem Graça"]

	# Rastreador em papel de ofício (prioriza missões detalhadas e próximo passo da história)
	var details: Array = state.get("missoes_detalhe", [])
	var next_story: Dictionary = state.get("proxima_historia", {})
	var quest_lines: Array = state.get("missoes", [])
	var formatted: Array[String] = []
	if not details.is_empty():
		for item: Dictionary in details:
			var prefix: String = "[História]" if String(item.get("tipo", "")) == "historia" else "[Sec.]"
			var mark_ok: String = "✓ " if bool(item.get("pronta", false)) else ""
			formatted.append("%s %s\n  %s%s" % [prefix, String(item.get("nome", "")), mark_ok, String(item.get("passo", ""))])
	elif not quest_lines.is_empty():
		for ql: Variant in quest_lines:
			formatted.append(String(ql))
	if not next_story.is_empty() and String(next_story.get("texto", "")) != "":
		formatted.append("▸ %s\n  %s" % [String(next_story.get("titulo", "História")), String(next_story.get("texto", ""))])
	if formatted.is_empty():
		quest_tracker.text = ""
		_quest_panel.visible = false
	else:
		quest_tracker.text = "\n".join(formatted)
		_quest_panel.visible = true
	if minimap:
		minimap.quest_badges = state.get("missao_badges", {})
		minimap.quest_marks = state.get("marcas", [])
		var targets: Array = []
		for item: Dictionary in details:
			var dest: Array = item.get("destino", [])
			if dest.size() >= 2:
				targets.append({"p": dest, "historia": String(item.get("tipo", "")) == "historia"})
				break  # seta principal aponta para o objetivo mais prioritário (História primeiro)
		if targets.is_empty() and not next_story.is_empty():
			var ndest: Array = next_story.get("destino", [])
			if ndest.size() >= 2:
				targets.append({"p": ndest, "historia": true})
		minimap.quest_targets = targets

	# Mostradores dedicados Sem Graça (Carga + Exposição)
	_sem_graca_box.visible = not has_grace
	if not has_grace:
		var carga: int = int(state.get("carga", 0))
		var max_carga: int = maxi(1, int(state.get("max_carga", 100)))
		var cratio: float = clampf(float(carga) / float(max_carga), 0.0, 1.0)
		var tube_h: float = 44.0
		_carga_fill.size.y = tube_h * cratio
		_carga_fill.position.y = 2.0 + tube_h - _carga_fill.size.y
		_carga_label.text = "%d" % carga
		var exposure: int = int(state.get("exposicao", 0))
		var burned: bool = bool(state.get("queimado", false))
		var eratio: float = clampf(float(exposure) / 100.0, 0.0, 1.0)
		_exp_needle.position.x = 2.0 + eratio * (_exp_track_width - 4.0)
		_exp_label.text = "%s %d%%" % [Exposure.label(exposure, burned), exposure]
		_exp_label.add_theme_color_override(&"font_color", UiKit.EXPOSICAO_ALTA if (burned or exposure >= 70) else UiKit.EXPOSICAO)

	_update_hp_bar(float(state["hp"]), float(state["max_hp"]))
	mana_bar.get_parent().visible = state["max_mana"] > 0
	stamina_bar.get_parent().visible = state["max_stamina"] > 0
	_set_bar(mana_bar, state["mana"], state["max_mana"])
	_set_bar(stamina_bar, state["stamina"], state["max_stamina"])
	xp_bar.max_value = maxf(1.0, float(state["xp_next"]))
	xp_bar.value = float(state["xp"])
	xp_label.text = "XP %d / %d" % [state["xp"], state["xp_next"]]
	xp_bar.tooltip_text = xp_label.text

	var cd: float = state.get("potion_cd", 0.0)
	for kind: int in potion_slots:
		var slot: Dictionary = potion_slots[kind]
		var count: int = _potion_counts.get(kind, 0)
		slot["count"].text = str(count)
		var usable: bool = count > 0 and _potion_fits_class(kind, state)
		slot["panel"].modulate = Color.WHITE if usable else Color(1, 1, 1, 0.4)
		slot["shade"].visible = cd > 0.0 and usable


func _update_hp_bar(hp: float, max_hp: float) -> void:
	var mx: float = maxf(1.0, max_hp)
	hp_bar.max_value = mx
	_hp_ghost.max_value = mx
	var label: Label = hp_bar.get_child(0)
	label.text = "%d / %d" % [int(hp), int(max_hp)]
	if _hp_last < 0.0:
		hp_bar.value = hp
		_hp_ghost.value = hp
		_hp_last = hp
	elif not is_equal_approx(hp, _hp_last):
		if _hp_bar_tween and _hp_bar_tween.is_valid():
			_hp_bar_tween.kill()
		_hp_bar_tween = create_tween()
		_hp_bar_tween.tween_property(hp_bar, "value", hp, UiKit.T_BARRA).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if hp < _hp_last and hp > 0.0:  # F5: sangria com barra-fantasma
			if _hp_ghost_tween and _hp_ghost_tween.is_valid():
				_hp_ghost_tween.kill()
			_hp_ghost.value = maxf(_hp_ghost.value, _hp_last)
			_hp_ghost_tween = create_tween()
			_hp_ghost_tween.tween_interval(UiKit.T_SANGRIA_ESPERA)
			_hp_ghost_tween.tween_property(_hp_ghost, "value", hp, UiKit.T_SANGRIA).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			if _hp_ghost_tween and _hp_ghost_tween.is_valid():
				_hp_ghost_tween.kill()
			_hp_ghost.value = hp
		_hp_last = hp
	# F6: aviso de vida baixa (<25% liga, >30% desliga; morte desliga)
	var ratio: float = hp / mx
	if hp <= 0.0:
		_set_hp_low(false)
	elif not _hp_low_active and ratio < UiKit.HP_LOW_ON:
		_set_hp_low(true)
	elif _hp_low_active and ratio > UiKit.HP_LOW_OFF:
		_set_hp_low(false)


func _set_hp_low(active: bool) -> void:
	if _hp_low_active == active:
		return
	_hp_low_active = active
	_hp_warn_icon.visible = active
	if _hp_pulse_tween and _hp_pulse_tween.is_valid():
		_hp_pulse_tween.kill()
	if active:
		_hp_pulse_tween = create_tween().set_loops()
		_hp_pulse_tween.tween_property(hp_bar, "modulate", Color(1.25, 0.85, 0.80), 0.35)
		_hp_pulse_tween.tween_property(hp_bar, "modulate", Color.WHITE, 0.35)
	else:
		hp_bar.modulate = Color.WHITE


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
	label.text = "%d / %d" % [int(value), int(max_value)]


## Toast em tira de papel de ofício com carimbo e duração F1 (nunca vaza no minimapa).
func show_message(text: String) -> void:
	if text == _last_toast_text and is_instance_valid(_last_toast_label):
		_last_toast_count += 1
		_last_toast_label.text = "%s  ×%d" % [text, _last_toast_count]
		return
	_last_toast_text = text
	_last_toast_count = 1
	var is_alert: bool = text.begins_with("Falha") or text.begins_with("Não") or text.begins_with("Endereço")
	var dur: float = clampf(2.0 + 0.045 * text.length(), 3.0, 8.0) + (1.0 if is_alert else 0.0)
	var toast := PanelContainer.new()
	toast.add_theme_stylebox_override(&"panel", UiKit.paper(8.0))
	toast.custom_minimum_size = Vector2(0, 0)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", 8)
	toast.add_child(hbox)
	if is_alert:
		hbox.add_child(UiKit.stamp("ALERTA", UiKit.CARIMBO_ESCURO, UiKit.CARIMBO, UiKit.TEXT_LIGHT))
	else:
		hbox.add_child(UiKit.stamp("AVISO", UiKit.LATAO_300, UiKit.LATAO_700, UiKit.TINTA_900))
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	label.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(360, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(label)
	_last_toast_label = label
	_messages.add_child(toast)
	while _messages.get_child_count() > MAX_TOASTS:
		_messages.get_child(0).free()
	var tween: Tween = toast.create_tween()
	tween.tween_interval(dur)
	tween.tween_property(toast, "modulate:a", 0.0, 0.4)
	tween.tween_callback(toast.queue_free)


## Sonho vazado (historia §3.6): itálico no centro, alguns segundos, some devagar.
func show_dream(text: String, seconds: float = 4.0) -> void:
	var label := _label(text, 26)
	label.name = "Sonho"
	var italic := FontVariation.new()
	var base_f: Font = UiKit.font_title_medium()
	italic.base_font = base_f if base_f else label.get_theme_font(&"font")
	italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	label.add_theme_font_override(&"font", italic)
	label.add_theme_color_override(&"font_color", UiKit.EXPOSICAO_ALTA)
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


func open_dialog(from_class: int) -> void:
	_fill_dialog(from_class)
	if not dialog.visible:
		Sfx.play(&"ui_abrir")
	UiAnim.abrir(dialog)


func close_dialog() -> void:
	if dialog.visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(dialog)


# --- Construção ---------------------------------------------------------------

func _label(text: String, size: int = UiKit.FS_CORPO) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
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
	var res: Texture2D = load(path) as Texture2D
	if res == null:
		return null
	var img: Image = res.get_image()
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
	var inset: float = -2 * UI_SCALE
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


func _bar(color: Color, title: String, width: float = 196.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 20)
	bar.show_percentage = false
	var art: Array = _art_bar_styles(BAR_KIND.get(title, ""))
	if not art.is_empty():
		bar.custom_minimum_size.y = 8 * UI_SCALE
		bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bar.add_theme_stylebox_override(&"fill", art[0])
		bar.add_theme_stylebox_override(&"background", art[1])
	else:
		bar.add_theme_stylebox_override(&"fill", UiKit._flat(color, color.darkened(0.25), 1, 0.0, 2))
		bar.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_700, 1, 0.0, 2))
	var value := _label("", UiKit.FS_LEGENDA)
	value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(value)
	bar.name = title
	return bar


func _hp_bar_row(parent: Control) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var icon: TextureRect = _icon("vida")
	if icon:
		row.add_child(icon)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(196, 8 * UI_SCALE)
	# Barra-fantasma (F5) por trás da barra principal
	_hp_ghost = ProgressBar.new()
	_hp_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_ghost.show_percentage = false
	_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ghost_art: Array = _art_bar_styles("fantasma")
	if not ghost_art.is_empty():
		_hp_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_hp_ghost.add_theme_stylebox_override(&"fill", ghost_art[0])
		_hp_ghost.add_theme_stylebox_override(&"background", ghost_art[1])
	else:
		_hp_ghost.add_theme_stylebox_override(&"fill", UiKit._flat(UiKit.PAPEL_100, UiKit.PAPEL_300, 1, 0.0, 2))
		_hp_ghost.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_700, 1, 0.0, 2))
	stack.add_child(_hp_ghost)

	var bar := _bar(COLOR_HP, "Vida", 196.0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Fundo transparente na barra principal para deixar a barra-fantasma aparecer
	bar.add_theme_stylebox_override(&"background", StyleBoxEmpty.new())
	stack.add_child(bar)
	row.add_child(stack)

	_hp_warn_icon = UiKit.ui_icon("aviso", 18)
	_hp_warn_icon.visible = false
	_hp_warn_icon.tooltip_text = "Vida baixa (< 25%)"
	row.add_child(_hp_warn_icon)
	parent.add_child(row)
	return bar


func _bar_row(parent: Control, title: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var icon: TextureRect = _icon(BAR_KIND.get(title, ""))
	if icon:
		row.add_child(icon)
	var bar := _bar(color, title, 196.0)
	row.add_child(bar)
	parent.add_child(row)
	return bar


func _vsep() -> ColorRect:
	var s := ColorRect.new()
	s.color = UiKit.COURO_500
	s.custom_minimum_size = Vector2(1, 56)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


## Dock inferior enxuto V13 centralizado: XP fino no topo, medalhão + barras, Sem Graça, skills e consumíveis.
func _build_bottom_bar() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.add_theme_stylebox_override(&"panel", UiKit.panel())
	bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_bar.offset_bottom = -10
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bottom_bar)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 6)
	bottom_bar.add_child(outer)

	# Faixa fina de XP no topo interno do dock
	var xp_wrap := Control.new()
	xp_wrap.custom_minimum_size = Vector2(0, 10)
	xp_bar = ProgressBar.new()
	xp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	xp_bar.show_percentage = false
	var xp_art: Array = _art_bar_styles("xp")
	if not xp_art.is_empty():
		xp_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		xp_bar.add_theme_stylebox_override(&"fill", xp_art[0])
		xp_bar.add_theme_stylebox_override(&"background", xp_art[1])
	else:
		xp_bar.add_theme_stylebox_override(&"fill", UiKit._flat(COLOR_XP, UiKit.LATAO_700, 1, 0.0, 2))
		xp_bar.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_700, 1, 0.0, 2))
	xp_wrap.add_child(xp_bar)
	xp_label = Label.new()
	xp_label.visible = false
	xp_wrap.add_child(xp_label)
	outer.add_child(xp_wrap)

	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	outer.add_child(row)

	# 1) Medalhão de nível
	var medal := PanelContainer.new()
	var mstyle := UiKit._flat(UiKit.COURO_700, UiKit.LATAO_300, 2, 4.0, 26)
	medal.add_theme_stylebox_override(&"panel", mstyle)
	medal.custom_minimum_size = Vector2(54, 54)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mcol := VBoxContainer.new()
	mcol.alignment = BoxContainer.ALIGNMENT_CENTER
	mcol.add_theme_constant_override(&"separation", -4)
	var nv := Label.new()
	nv.text = "NV"
	nv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_theme_font_size_override(&"font_size", 11)
	nv.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	mcol.add_child(nv)
	_level_label = Label.new()
	_level_label.text = "1"
	var tf: Font = UiKit.font_title()
	if tf:
		_level_label.add_theme_font_override(&"font", tf)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override(&"font_size", 24)
	_level_label.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
	mcol.add_child(_level_label)
	medal.add_child(mcol)
	row.add_child(medal)

	# 2) Nome da classe + barras de Vida/Recurso
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 3)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left)
	header = Label.new()
	if tf:
		header.add_theme_font_override(&"font", tf)
	header.add_theme_font_size_override(&"font_size", 16)
	header.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	left.add_child(header)
	hp_bar = _hp_bar_row(left)
	mana_bar = _bar_row(left, "Mana", COLOR_MANA)
	stamina_bar = _bar_row(left, "Estamina", COLOR_STAMINA)

	# 3) Mostradores dedicados Sem Graça (Tubo de Carga + Medidor de Exposição)
	_sem_graca_box = HBoxContainer.new()
	_sem_graca_box.add_theme_constant_override(&"separation", 10)
	_sem_graca_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sem_graca_box.add_child(_vsep())
	# Tubo vertical de Carga
	var cg_col := VBoxContainer.new()
	cg_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cg_col.add_theme_constant_override(&"separation", 2)
	var tube := PanelContainer.new()
	tube.add_theme_stylebox_override(&"panel", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_500, 1, 0.0, 3))
	tube.custom_minimum_size = Vector2(18, 48)
	tube.tooltip_text = "Carga dos circuitos (Corrente)"
	var tube_inner := Control.new()
	tube_inner.custom_minimum_size = Vector2(16, 46)
	_carga_fill = ColorRect.new()
	_carga_fill.color = UiKit.CORRENTE_ESCURO
	_carga_fill.position = Vector2(2, 46)
	_carga_fill.size = Vector2(12, 0)
	tube_inner.add_child(_carga_fill)
	tube.add_child(tube_inner)
	cg_col.add_child(tube)
	_carga_label = Label.new()
	_carga_label.text = "0"
	_carga_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_carga_label.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_carga_label.add_theme_color_override(&"font_color", UiKit.CORRENTE)
	cg_col.add_child(_carga_label)
	_sem_graca_box.add_child(cg_col)

	# Medidor de Exposição com 3 faixas e agulha
	var ex_col := VBoxContainer.new()
	ex_col.alignment = BoxContainer.ALIGNMENT_CENTER
	ex_col.add_theme_constant_override(&"separation", 3)
	_exp_label = Label.new()
	_exp_label.text = "Estável 0%"
	_exp_label.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_exp_label.add_theme_color_override(&"font_color", UiKit.EXPOSICAO)
	ex_col.add_child(_exp_label)
	var ex_panel := PanelContainer.new()
	ex_panel.add_theme_stylebox_override(&"panel", UiKit._flat(UiKit.COURO_950, UiKit.LATAO_500, 1, 2.0, 3))
	ex_panel.tooltip_text = "Exposição (a Queima): Estável · Exposto · Queimado"
	var ex_track := Control.new()
	ex_track.custom_minimum_size = Vector2(_exp_track_width, 14)
	var z1 := ColorRect.new()
	z1.color = UiKit.COURO_500
	z1.position = Vector2(2, 3)
	z1.size = Vector2(32, 8)
	ex_track.add_child(z1)
	var z2 := ColorRect.new()
	z2.color = UiKit.EXPOSICAO
	z2.position = Vector2(36, 3)
	z2.size = Vector2(32, 8)
	ex_track.add_child(z2)
	var z3 := ColorRect.new()
	z3.color = UiKit.EXPOSICAO_ALTA
	z3.position = Vector2(70, 3)
	z3.size = Vector2(24, 8)
	ex_track.add_child(z3)
	_exp_needle = ColorRect.new()
	_exp_needle.color = UiKit.TEXT_LIGHT
	_exp_needle.position = Vector2(2, 0)
	_exp_needle.size = Vector2(3, 14)
	ex_track.add_child(_exp_needle)
	ex_panel.add_child(ex_track)
	ex_col.add_child(ex_panel)
	var ex_sub := Label.new()
	ex_sub.text = "A Queima"
	ex_sub.add_theme_font_size_override(&"font_size", 13)
	ex_sub.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	ex_col.add_child(ex_sub)
	_sem_graca_box.add_child(ex_col)
	row.add_child(_sem_graca_box)

	row.add_child(_vsep())

	# 4) Skills (Q E R F) e Consumíveis (1..5)
	var right := HBoxContainer.new()
	right.add_theme_constant_override(&"separation", 4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right)
	for key: String in SKILL_KEYS:
		var slot: PanelContainer = _quick_slot(key, true)
		slot.tooltip_text = "Skill (%s; Shift+%s: segunda página)" % [key, key]
		right.add_child(slot)
		skill_slots.append(slot)
	right.add_child(_vsep())
	var kinds: Array = Items.POTIONS.keys()
	for i: int in CONSUMABLE_KEYS.size():
		var slot: PanelContainer = _quick_slot(CONSUMABLE_KEYS[i], false)
		right.add_child(slot)
		consumable_slots.append(slot)
		if i < kinds.size():
			_fill_potion_slot(slot, kinds[i])


## Slot de atalho 52×52 com tecla legível (FS_LEGENDA) no canto de cima.
func _quick_slot(key: String, skill: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiKit.slot(skill))
	panel.custom_minimum_size = QUICK_SIZE
	var label := _label(key, UiKit.FS_LEGENDA)
	label.add_theme_color_override(&"font_color", UiKit.LATAO_300 if skill else UiKit.TEXT_LIGHT)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 2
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
	shade.color = Color(0.09, 0.06, 0.06, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.visible = false
	panel.add_child(shade)
	var count := _label("0", UiKit.FS_LEGENDA)
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	count.size_flags_vertical = Control.SIZE_SHRINK_END
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.z_index = 2
	panel.add_child(count)
	potion_slots[kind] = {"panel": panel, "count": count, "shade": shade}


func _on_slot_input(event: InputEvent, kind: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		potion_requested.emit(kind)
		get_viewport().set_input_as_handled()


func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_messages.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_messages.offset_top = 16
	_messages.offset_left = -280
	_messages.offset_right = 280
	_messages.custom_minimum_size = Vector2(560, 0)
	_messages.add_theme_constant_override(&"separation", 6)
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_messages)


func _build_quest_tracker() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.add_theme_stylebox_override(&"panel", UiKit.paper(10.0))
	_quest_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_quest_panel.offset_left = 16
	_quest_panel.offset_top = 16
	_quest_panel.custom_minimum_size = Vector2(260, 0)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	_quest_panel.add_child(box)
	var title := Label.new()
	title.text = "Missões"
	var tf: Font = UiKit.font_title()
	if tf:
		title.add_theme_font_override(&"font", tf)
	title.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	title.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	box.add_child(title)
	quest_tracker = Label.new()
	quest_tracker.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	quest_tracker.add_theme_color_override(&"font_color", UiKit.TINTA_SUAVE)
	quest_tracker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_tracker.custom_minimum_size = Vector2(240, 0)
	quest_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(quest_tracker)
	add_child(_quest_panel)


func _build_hint() -> void:
	hint = _label("", UiKit.FS_DESTAQUE)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -BOTTOM_HEIGHT - 44
	hint.offset_bottom = -BOTTOM_HEIGHT - 16
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.visible = false
	add_child(hint)


func _build_day_clock() -> void:
	minimap = Minimap.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-Minimap.W * Minimap.SCALE - 12, 10)
	add_child(minimap)


func set_day_phase(phase: float) -> void:
	if minimap:
		minimap.set_phase(phase)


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
		UiKit.style_button(button, &"normal")
		button.pressed.connect(func() -> void:
			Sfx.play(&"ui_clique")
			evolve_requested.emit(class_id)
			close_dialog())
		_dialog_choices.add_child(button)


func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.add_theme_stylebox_override(&"panel", UiKit.panel())
	dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	dialog.custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	dialog.add_child(box)
	box.add_child(UiKit.title_label("Mestre de Classes"))
	_dialog_intro = Label.new()
	_dialog_intro.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_dialog_intro.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
	_dialog_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_dialog_intro)
	_dialog_choices = VBoxContainer.new()
	_dialog_choices.add_theme_constant_override(&"separation", 8)
	box.add_child(_dialog_choices)
	var cancel := Button.new()
	cancel.text = "Ainda não"
	UiKit.style_button(cancel, &"normal")
	cancel.pressed.connect(close_dialog)
	box.add_child(cancel)
	dialog.visible = false
	add_child(dialog)
