class_name CreationWindow
extends PanelContainer
## Criação de personagem (D2, D18; ux §3.3) e mudança de visual com a Barbeira Rosa.
##
## Na criação, o nascimento ("Sem Graça" vs "Com Graça") ganha destaque em dois cartões
## com carimbo DEFINITIVO; aparência vem abaixo com seletores ‹ › (alvo mínimo 32×32).

signal preview_changed(look: Dictionary)
signal confirmed(look: Dictionary, grace: bool)
signal cancelled

var _rows: Array = []
var _look: Dictionary = {}
var _original: Dictionary = {}
var _paid: bool = false
var _gold: int = 0
var _labels: Dictionary = {}
var _grace: bool = false
var _birth_box: VBoxContainer
var _card_sem: Button
var _card_com: Button
var _grace_hint: Label
var _title: PanelContainer
var _price: Label
var _confirm: Button
var _cancel: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = 24
	custom_minimum_size = Vector2(380, 0)
	_rows = [
		["sexo", "Sexo", {"m": "Masculino", "f": "Feminino"}],
		["cabelo", "Cabelo", Appearance.HAIR_STYLES],
		["cor_cabelo", "Cor do cabelo", Appearance.HAIR_NAMES],
		["cor_pele", "Pele", Appearance.SKIN_NAMES],
		["cor_olhos", "Olhos", Appearance.EYE_NAMES],
	]

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	add_child(box)
	_title = UiKit.title_label("Crie seu personagem")
	box.add_child(_title)

	# Bloco de Nascimento em destaque (só na criação, oculto na Barbeira)
	_birth_box = VBoxContainer.new()
	_birth_box.add_theme_constant_override(&"separation", 6)
	var bhead := HBoxContainer.new()
	bhead.add_theme_constant_override(&"separation", 8)
	var blbl := Label.new()
	blbl.text = "Nascimento"
	var ft: Font = UiKit.font_title()
	if ft:
		blbl.add_theme_font_override(&"font", ft)
	blbl.add_theme_font_size_override(&"font_size", UiKit.FS_DESTAQUE)
	blbl.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	bhead.add_child(blbl)
	bhead.add_child(UiKit.stamp("DEFINITIVO", UiKit.CARIMBO_ESCURO, UiKit.CARIMBO, UiKit.TEXT_LIGHT))
	_birth_box.add_child(bhead)

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override(&"separation", 8)
	_card_sem = _birth_card("Sem Graça\nEstamina · Circuitos\nExposição (A Queima)", false)
	_card_com = _birth_card("Com Graça\nMana · Magia Imperial\nCaminhos da Academia", true)
	cards.add_child(_card_sem)
	cards.add_child(_card_com)
	_birth_box.add_child(cards)

	_grace_hint = Label.new()
	_grace_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grace_hint.custom_minimum_size = Vector2(340, 0)
	_grace_hint.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_grace_hint.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	_birth_box.add_child(_grace_hint)
	box.add_child(_birth_box)

	var sep := ColorRect.new()
	sep.color = UiKit.COURO_500
	sep.custom_minimum_size = Vector2(0, 1)
	box.add_child(sep)

	for row: Array in _rows:
		var key: String = row[0]
		var line: HBoxContainer = _option_line(row[1], func(dir: int) -> void: _step(key, dir), box)
		_labels[key] = line.get_child(2)

	_price = Label.new()
	_price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_price.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
	_price.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(_price)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 8)
	_cancel = Button.new()
	_cancel.text = "Cancelar"
	_cancel.pressed.connect(func() -> void:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)
		cancelled.emit())
	UiKit.style_button(_cancel)
	buttons.add_child(_cancel)
	_confirm = Button.new()
	_confirm.pressed.connect(func() -> void:
		Sfx.play(&"ui_clique")
		UiAnim.fechar(self)
		confirmed.emit(_look.duplicate(), _grace and not _paid))
	UiKit.style_button(_confirm, &"primary")
	buttons.add_child(_confirm)
	box.add_child(buttons)


func _birth_card(text: String, is_grace: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(160, 74)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		_grace = is_grace
		Sfx.play(&"ui_clique")
		_refresh())
	UiKit.style_button(b)
	return b


## Abre com a aparência atual. `paid` = mudança na barbeira (com preço); senão é a criação.
func open(current: Dictionary, paid: bool, gold: int) -> void:
	_original = Appearance.sanitize(current)
	_look = _original.duplicate()
	_paid = paid
	_gold = gold
	_set_title("Barbeira Rosa — novo visual" if paid else "Crie seu personagem")
	_cancel.visible = paid
	_grace = false
	_birth_box.visible = not paid
	Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)
	_refresh()


func _set_title(text: String) -> void:
	for l: Label in _title.find_children("*", "Label", true, false):
		l.text = text


func _option_line(caption_text: String, on_step: Callable, box: Container) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 6)
	var caption := Label.new()
	caption.text = caption_text
	caption.custom_minimum_size = Vector2(118, 0)
	line.add_child(caption)
	var prev := Button.new()
	prev.text = "‹"
	prev.custom_minimum_size = Vector2(32, 32)
	prev.pressed.connect(on_step.bind(-1))
	UiKit.style_button(prev)
	line.add_child(prev)
	var value := Label.new()
	value.custom_minimum_size = Vector2(124, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.add_theme_color_override(&"font_color", UiKit.LATAO_300)
	line.add_child(value)
	var next := Button.new()
	next.text = "›"
	next.custom_minimum_size = Vector2(32, 32)
	next.pressed.connect(on_step.bind(1))
	UiKit.style_button(next)
	line.add_child(next)
	box.add_child(line)
	return line


func _step(key: String, dir: int) -> void:
	var opts: Array = []
	for row: Array in _rows:
		if row[0] == key:
			opts = row[2].keys()
	var i: int = opts.find(_look[key])
	_look[key] = opts[wrapi(i + dir, 0, opts.size())]
	Sfx.play(&"ui_clique")
	_refresh()
	preview_changed.emit(_look.duplicate())


func _refresh() -> void:
	# Destaca o cartão escolhido com aro ciano CORRENTE
	var active_box := UiKit._flat(UiKit.COURO_700, UiKit.CORRENTE, 2, 8.0, 4)
	var idle_box := UiKit._flat(UiKit.COURO_900, UiKit.LATAO_700, 1, 8.0, 4)
	_card_sem.add_theme_stylebox_override(&"normal", idle_box if _grace else active_box)
	_card_com.add_theme_stylebox_override(&"normal", active_box if _grace else idle_box)
	_card_sem.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO if _grace else UiKit.TEXT_LIGHT)
	_card_com.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT if _grace else UiKit.TEXTO_MUDO)

	var start: int = GameClasses.start_class(_grace)
	_grace_hint.text = "Começa como %s: %s Evolui no nível %d. Não muda depois." \
		% [GameClasses.display_name(start), GameClasses.get_def(start)["description"], Progression.EVOLUTION_LEVEL]
	for row: Array in _rows:
		_labels[row[0]].text = str(row[2].get(_look[row[0]], _look[row[0]]))
	if not _paid:
		_price.text = "A aparência pode ser mudada depois na Barbeira Rosa (por ouro)."
		_confirm.text = "Começar"
		_confirm.disabled = false
		return
	var cost: int = Appearance.price(_original, _look)
	_price.text = "Custo: %d de ouro (você tem %d). Trocar de sexo custa %d; o resto, %d." \
		% [cost, _gold, Appearance.PRICE_SEX, Appearance.PRICE_LOOK]
	_confirm.text = "Confirmar"
	_confirm.disabled = cost == 0 or cost > _gold
