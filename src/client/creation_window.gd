class_name CreationWindow
extends PanelContainer
## Criação de personagem (D2, D18) e mudança de visual com a Barbeira Rosa.
##
## Cada linha troca uma opção com ‹ e ›; o personagem do jogador mostra a prévia na hora
## (Player.preview_look, só no cliente). Confirmar pede ao servidor, que valida e cobra.
## Na criação há também o nascimento: com ou sem Graça (design/game-brief.md), que não
## muda depois e não aparece na barbeira.

signal preview_changed(look: Dictionary)
## `grace` só vale na criação: true = nasceu com Graça (Vagante de mana).
signal confirmed(look: Dictionary, grace: bool)
signal cancelled

## [chave, título, opções {id: nome}]
var _rows: Array = []
var _look: Dictionary = {}
var _original: Dictionary = {}
var _paid: bool = false
var _gold: int = 0
var _labels: Dictionary = {}
var _grace: bool = false
var _grace_line: HBoxContainer
var _grace_label: Label
var _grace_hint: Label
var _title: PanelContainer
var _price: Label
var _confirm: Button
var _cancel: Button


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = 24
	custom_minimum_size = Vector2(320, 0)
	_rows = [
		["sexo", "Sexo", {"m": "Masculino", "f": "Feminino"}],
		["cabelo", "Cabelo", Appearance.HAIR_STYLES],
		["cor_cabelo", "Cor do cabelo", Appearance.HAIR_NAMES],
		["cor_pele", "Pele", Appearance.SKIN_NAMES],
		["cor_olhos", "Olhos", Appearance.EYE_NAMES],
	]
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	_title = UiKit.title_label("Crie seu personagem")
	box.add_child(_title)
	_grace_line = _option_line("Nascimento", _step_grace, box)
	_grace_label = _grace_line.get_child(2)
	_grace_hint = Label.new()
	_grace_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grace_hint.custom_minimum_size = Vector2(300, 0)
	box.add_child(_grace_hint)
	for row: Array in _rows:
		var key: String = row[0]
		var line: HBoxContainer = _option_line(row[1], func(dir: int) -> void: _step(key, dir), box)
		_labels[key] = line.get_child(2)
	_price = Label.new()
	_price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_price)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_cancel = Button.new()
	_cancel.text = "Cancelar"
	_cancel.pressed.connect(func() -> void:
		visible = false
		cancelled.emit())
	UiKit.style_button(_cancel)
	buttons.add_child(_cancel)
	_confirm = Button.new()
	_confirm.pressed.connect(func() -> void:
		visible = false
		confirmed.emit(_look.duplicate(), _grace and not _paid))
	UiKit.style_button(_confirm)
	buttons.add_child(_confirm)
	box.add_child(buttons)


## Abre com a aparência atual. `paid` = mudança na barbeira (com preço); senão é a criação.
func open(current: Dictionary, paid: bool, gold: int) -> void:
	_original = Appearance.sanitize(current)
	_look = _original.duplicate()
	_paid = paid
	_gold = gold
	_set_title("Barbeira Rosa — novo visual" if paid else "Crie seu personagem")
	_cancel.visible = paid
	_grace = false
	_grace_line.visible = not paid
	_grace_hint.visible = not paid
	visible = true
	_refresh()


func _set_title(text: String) -> void:
	for l: Label in _title.find_children("*", "Label", true, false):
		l.text = text


## Linha "Título ‹ valor ›" em `box`; ‹ e › chamam `on_step` com -1 e 1. O valor é o filho 2.
func _option_line(caption_text: String, on_step: Callable, box: Container) -> HBoxContainer:
	var line := HBoxContainer.new()
	var caption := Label.new()
	caption.text = caption_text
	caption.custom_minimum_size = Vector2(110, 0)
	line.add_child(caption)
	var prev := Button.new()
	prev.text = "‹"
	prev.pressed.connect(on_step.bind(-1))
	UiKit.style_button(prev)
	line.add_child(prev)
	var value := Label.new()
	value.custom_minimum_size = Vector2(110, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(value)
	var next := Button.new()
	next.text = "›"
	next.pressed.connect(on_step.bind(1))
	UiKit.style_button(next)
	line.add_child(next)
	box.add_child(line)
	return line


func _step_grace(_dir: int) -> void:
	_grace = not _grace
	_refresh()


func _step(key: String, dir: int) -> void:
	var opts: Array = []
	for row: Array in _rows:
		if row[0] == key:
			opts = row[2].keys()
	var i: int = opts.find(_look[key])
	_look[key] = opts[wrapi(i + dir, 0, opts.size())]
	_refresh()
	preview_changed.emit(_look.duplicate())


func _refresh() -> void:
	_grace_label.text = "Com Graça" if _grace else "Sem Graça"
	var start: int = GameClasses.start_class(_grace)
	_grace_hint.text = "Começa como %s: %s Evolui no nível %d. Não muda depois." \
		% [GameClasses.display_name(start), GameClasses.get_def(start)["description"], Progression.EVOLUTION_LEVEL]
	for row: Array in _rows:
		_labels[row[0]].text = str(row[2].get(_look[row[0]], _look[row[0]]))
	if not _paid:
		_price.text = "Dá para mudar depois com a Barbeira Rosa, na vila (por ouro)."
		_confirm.text = "Começar"
		_confirm.disabled = false
		return
	var cost: int = Appearance.price(_original, _look)
	_price.text = "Custo: %d de ouro (você tem %d). Trocar de sexo custa %d; o resto, %d." \
		% [cost, _gold, Appearance.PRICE_SEX, Appearance.PRICE_LOOK]
	_confirm.text = "Confirmar"
	_confirm.disabled = cost == 0 or cost > _gold
