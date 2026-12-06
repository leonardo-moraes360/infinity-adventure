class_name NpcDialog
extends PanelContainer
## Caixa de papel de ofício com retrato (npcs §3.3, V15) e Cartão de Rendição diegético (V5).
##
## - Superfície em papel de ofício (#e9dfc6) com moldura de latão no retrato 96×96.
## - Texto em máquina de escrever respeitando `UiPrefs.chars_per_second()` (clique completa).
## - Em rendição (`kind.begins_with("rendido:")`): carimbo "RENDIDO" com batida, Poupar em
##   botão principal (1 toque) e Matar em botão perigo com barra de segurar (`t_segurar`).
## - Toda fala aberta é registrada em `SpeechLog` (V31).

signal option_chosen(villager_kind: String, option: String)

const PORTRAITS: String = "res://assets/art/retratos/%s.png"
const SILHOUETTE_PATH: String = "res://assets/art/retratos/_silhueta.png"
const LABELS: Dictionary = {
	"conserto": "Consertar equipamento",
	"tratamento": "Tratar a Exposição",
	"loja": "Ver a loja",
	"visual": "Mudar o visual",
	"missao": "Missão",
}

var _portrait: TextureRect
var _name: Label
var _stamp: PanelContainer
var _line: Label
var _options: VBoxContainer
var _kind: String = ""
## Opção de segurar em andamento (ação sem volta, ux t_segurar): button, bar, id, t, label.
var _hold: Dictionary = {}
## Máquina de escrever: caracteres visíveis acumulados.
var _type_chars: float = 0.0
var _typing: bool = false
static var _silhouette: Texture2D


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.paper(14.0))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_top = -114
	offset_bottom = -114
	custom_minimum_size = Vector2(640, 0)

	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)

	var pframe := PanelContainer.new()
	pframe.add_theme_stylebox_override(&"panel", UiKit.slot(true))
	pframe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(96, 96)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pframe.add_child(_portrait)
	row.add_child(pframe)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	_name = Label.new()
	var ft: Font = UiKit.font_title()
	if ft:
		_name.add_theme_font_override(&"font", ft)
	_name.add_theme_font_size_override(&"font_size", UiKit.FS_TITULO)
	_name.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	_stamp = UiKit.stamp("RENDIDO", UiKit.CARIMBO_ESCURO, UiKit.CARIMBO, UiKit.TEXT_LIGHT)
	_stamp.visible = false
	head.add_child(_stamp)
	col.add_child(head)

	var sep := ColorRect.new()
	sep.color = UiKit.PAPEL_300
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)

	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(470, 0)
	_line.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
	_line.add_theme_color_override(&"font_color", UiKit.TINTA_900)
	col.add_child(_line)

	_options = VBoxContainer.new()
	_options.add_theme_constant_override(&"separation", 6)
	col.add_child(_options)


## Retrato do NPC ou povo rendido (RET-01/RET-02), ou silhueta carimbada (RET-03, 96×96).
static func portrait(kind: String) -> Texture2D:
	var key: String = kind
	if key.begins_with("rendido:"):
		var povo: String = key.trim_prefix("rendido:")
		if povo == "goblin":
			povo = "goblins"
		elif povo == "orc":
			povo = "orcs"
		key = "rendido_" + povo
	var path: String = PORTRAITS % key
	if ResourceLoader.exists(path):
		return load(path)
	if _silhouette == null:
		if ResourceLoader.exists(SILHOUETTE_PATH):
			_silhouette = load(SILHOUETTE_PATH)
		else:
			var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
			var ink := UiKit.TINTA_900
			for y: int in 24:
				for x: int in 24:
					var head: bool = Vector2(x - 11.5, y - 8.0).length() <= 5.0
					var body: bool = y >= 14 and absf(x - 11.5) <= 4.0 + (y - 14) * 0.7
					if head or body:
						img.set_pixel(x, y, ink)
			_silhouette = ImageTexture.create_from_image(img)
	return _silhouette


## Tempo de segurar (s) para ação irreversível: usa preferência ajustável (0,5–1,5 s) ou regra.
static func hold_seconds() -> float:
	UiPrefs.ensure_loaded()
	if UiPrefs.hold_seconds > 0.0:
		return UiPrefs.hold_duration()
	return float(Catalog.load_json(Quests.RULES).get("rendicao", {}).get("segurar_s", 0.8))


func _gui_input(event: InputEvent) -> void:
	if _typing and event is InputEventMouseButton and event.pressed:
		finish_typing()
		get_viewport().set_input_as_handled()


func finish_typing() -> void:
	_typing = false
	_line.visible_characters = -1


func _process(delta: float) -> void:
	if _typing:
		var cps: float = UiPrefs.chars_per_second()
		if cps <= 0.0:
			finish_typing()
		else:
			_type_chars += cps * delta
			if int(_type_chars) >= _line.text.length():
				finish_typing()
			else:
				_line.visible_characters = int(_type_chars)
	if _hold.is_empty():
		return
	if not visible or not is_instance_valid(_hold["button"]):
		_hold = {}
		return
	_hold["t"] = float(_hold["t"]) + delta
	var need: float = hold_seconds()
	var frac: float = clampf(float(_hold["t"]) / maxf(0.05, need), 0.0, 1.0)
	(_hold["button"] as Button).text = "%s  %d%%" % [_hold["label"], roundi(frac * 100.0)]
	if _hold.has("bar") and is_instance_valid(_hold["bar"]):
		(_hold["bar"] as ProgressBar).value = frac * 100.0
	if float(_hold["t"]) >= need:  # confirma ao fim do tempo, sem esperar soltar
		var id: String = _hold["id"]
		_hold = {}
		close_dialog()
		option_chosen.emit(_kind, id)


func _cancel_hold() -> void:
	if not _hold.is_empty():
		if is_instance_valid(_hold["button"]):
			(_hold["button"] as Button).text = "%s  (segure %s s)" % [_hold["label"], String.num(hold_seconds(), 1).replace(".", ",")]
		if _hold.has("bar") and is_instance_valid(_hold["bar"]):
			(_hold["bar"] as ProgressBar).value = 0.0
	_hold = {}


func close_dialog() -> void:
	_hold = {}
	_typing = false
	if visible:
		Sfx.play(&"ui_fechar")
		UiAnim.fechar(self)


func open(kind: String, who: String, line: String, offers: Array) -> void:
	_kind = kind
	_hold = {}
	var is_surrender: bool = kind.begins_with("rendido:")
	_portrait.texture = portrait(kind)
	_name.text = who
	_stamp.visible = is_surrender
	_line.text = line
	SpeechLog.record(who, line)
	if UiPrefs.chars_per_second() > 0.0:
		_type_chars = 0.0
		_typing = true
		_line.visible_characters = 0
	else:
		finish_typing()

	for c: Node in _options.get_children():
		c.queue_free()

	var warned: bool = false
	var first_primary: Button = null
	for i: int in offers.size():
		var o: Variant = offers[i]
		var id: String = String(o[0]) if o is Array else String(o)
		var b := Button.new()
		var base_label: String = String(o[1]) if o is Array else String(LABELS.get(id, id))
		b.text = base_label
		var needs_hold: bool = o is Array and o.size() > 3 and bool(o[3])
		if needs_hold:
			var hold_box := VBoxContainer.new()
			hold_box.add_theme_constant_override(&"separation", 2)
			b.text = "%s  (segure %s s)" % [base_label, String.num(hold_seconds(), 1).replace(".", ",")]
			UiKit.style_button(b, &"danger")
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 100.0
			bar.value = 0.0
			bar.custom_minimum_size = Vector2(0, 6)
			bar.add_theme_stylebox_override(&"background", UiKit._flat(UiKit.COURO_950, UiKit.CARIMBO, 1, 0.0, 2))
			bar.add_theme_stylebox_override(&"fill", UiKit._flat(UiKit.CARIMBO, UiKit.CARIMBO, 0, 0.0, 2))
			b.button_down.connect(func() -> void: _hold = {"button": b, "bar": bar, "id": id, "t": 0.0, "label": base_label})
			b.button_up.connect(func() -> void: _cancel_hold())
			hold_box.add_child(b)
			hold_box.add_child(bar)
			_options.add_child(hold_box)
		else:
			var variant: StringName = &"primary" if first_primary == null else &"normal"
			if first_primary == null:
				first_primary = b
			UiKit.style_button(b, variant)
			b.pressed.connect(func() -> void:
				Sfx.play(&"ui_clique")
				close_dialog()
				option_chosen.emit(_kind, id))
			_options.add_child(b)
		if o is Array and o.size() > 2 and bool(o[2]) and not warned:
			warned = true
			var warn := Label.new()
			warn.text = "Isso não tem volta."
			warn.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
			warn.add_theme_color_override(&"font_color", UiKit.CARIMBO_ESCURO)
			_options.add_child(warn)
			_options.move_child(warn, 0)

	var close := Button.new()
	close.text = "Até mais (Esc)"
	UiKit.style_button(close, &"normal")
	close.pressed.connect(close_dialog)
	_options.add_child(close)

	Sfx.play(&"ui_abrir")
	UiAnim.abrir(self)
	if is_surrender:
		UiAnim.batida(_stamp)
	if first_primary:
		first_primary.grab_focus.call_deferred()
