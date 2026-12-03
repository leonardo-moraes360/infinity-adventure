class_name CreationWindow
extends PanelContainer
## Criação de personagem (D2, D18) e mudança de visual com a Barbeira Rosa.
##
## Cada linha troca uma opção com ‹ e ›; o personagem do jogador mostra a prévia na hora
## (Player.preview_look, só no cliente). Confirmar pede ao servidor, que valida e cobra.

signal preview_changed(look: Dictionary)
signal confirmed(look: Dictionary)
signal cancelled

## [chave, título, opções {id: nome}]
var _rows: Array = []
var _look: Dictionary = {}
var _original: Dictionary = {}
var _paid: bool = false
var _gold: int = 0
var _labels: Dictionary = {}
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
	for row: Array in _rows:
		var line := HBoxContainer.new()
		var caption := Label.new()
		caption.text = row[1]
		caption.custom_minimum_size = Vector2(110, 0)
		line.add_child(caption)
		var prev := Button.new()
		prev.text = "‹"
		prev.pressed.connect(_step.bind(row[0], -1))
		UiKit.style_button(prev)
		line.add_child(prev)
		var value := Label.new()
		value.custom_minimum_size = Vector2(110, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(value)
		_labels[row[0]] = value
		var next := Button.new()
		next.text = "›"
		next.pressed.connect(_step.bind(row[0], 1))
		UiKit.style_button(next)
		line.add_child(next)
		box.add_child(line)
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
		confirmed.emit(_look.duplicate()))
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
	visible = true
	_refresh()


func _set_title(text: String) -> void:
	for l: Label in _title.find_children("*", "Label", true, false):
		l.text = text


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
