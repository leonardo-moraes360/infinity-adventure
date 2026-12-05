class_name NpcDialog
extends PanelContainer
## Caixa de papel com retrato (npcs §3.3, V15): NPC com serviço, oferta ou missão para o
## jogador. Mostra retrato (ou a silhueta carimbada de fallback), nome, fala e as opções; fica
## aberta até o jogador fechar. O servidor decide as opções (Player.npc_offers).

signal option_chosen(villager_kind: String, option: String)

const PORTRAITS: String = "res://assets/art/retratos/%s.png"
const LABELS: Dictionary = {"conserto": "Consertar equipamento", "tratamento": "Tratar a Exposição",
	"loja": "Ver a loja", "visual": "Mudar o visual", "missao": "Missão"}

var _portrait: TextureRect
var _name: Label
var _line: Label
var _options: VBoxContainer
var _kind: String = ""
## Opção de segurar em andamento (ação sem volta, ux t_segurar): botão, id, tempo segurado.
var _hold: Dictionary = {}
static var _silhouette: Texture2D


func _ready() -> void:
	visible = false
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_top -= 130
	offset_bottom -= 130
	custom_minimum_size = Vector2(620, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	add_child(row)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(96, 96)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
	col.add_child(_name)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(480, 0)
	col.add_child(_line)
	_options = VBoxContainer.new()
	col.add_child(_options)


## Retrato do NPC ou a silhueta carimbada (pedido de arte enquanto não houver retrato).
static func portrait(kind: String) -> Texture2D:
	var path: String = PORTRAITS % kind
	if ResourceLoader.exists(path):
		return load(path)
	if _silhouette == null:
		var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
		var ink := Color("#3a2614")
		for y: int in 24:
			for x: int in 24:
				var head: bool = Vector2(x - 11.5, y - 8.0).length() <= 5.0
				var body: bool = y >= 14 and absf(x - 11.5) <= 4.0 + (y - 14) * 0.7
				if head or body:
					img.set_pixel(x, y, ink)
		_silhouette = ImageTexture.create_from_image(img)
	return _silhouette


## Tempo de segurar (s) para a opção sem volta (ux t_segurar, em data/missoes/_regras.json).
static func hold_seconds() -> float:
	return float(Catalog.load_json(Quests.RULES).get("rendicao", {}).get("segurar_s", 0.8))


func _process(delta: float) -> void:
	if _hold.is_empty():
		return
	if not visible or not is_instance_valid(_hold["button"]):
		_hold = {}
		return
	_hold["t"] = float(_hold["t"]) + delta
	var need: float = hold_seconds()
	(_hold["button"] as Button).text = "%s %d%%" % [_hold["label"], mini(100, roundi(float(_hold["t"]) / need * 100.0))]
	if float(_hold["t"]) >= need:  # confirma ao fim do tempo, sem esperar soltar
		var id: String = _hold["id"]
		_hold = {}
		visible = false
		option_chosen.emit(_kind, id)


func _cancel_hold() -> void:
	if not _hold.is_empty() and is_instance_valid(_hold["button"]):
		(_hold["button"] as Button).text = "%s (segure)" % _hold["label"]  # soltou antes: nada acontece
	_hold = {}


func open(kind: String, who: String, line: String, offers: Array) -> void:
	_kind = kind
	_hold = {}
	_portrait.texture = portrait(kind)
	_name.text = who
	_line.text = line
	for c: Node in _options.get_children():
		c.queue_free()
	var warned: bool = false
	for o: Variant in offers:
		var id: String = String(o[0]) if o is Array else String(o)
		var b := Button.new()
		b.text = String(o[1]) if o is Array else String(LABELS.get(id, id))
		if o is Array and o.size() > 3 and bool(o[3]):  # segurar para confirmar (Matar, ux §cartão de rendição)
			var label: String = b.text
			b.text = "%s (segure)" % label
			b.button_down.connect(func() -> void: _hold = {"button": b, "id": id, "t": 0.0, "label": label})
			b.button_up.connect(func() -> void: _cancel_hold())
		else:
			b.pressed.connect(func() -> void:
				visible = false
				option_chosen.emit(_kind, id))
		UiKit.style_button(b)
		_options.add_child(b)
		if o is Array and o.size() > 2 and bool(o[2]) and not warned:
			warned = true  # escolha que não se desfaz (missoes §3.4)
			var warn := Label.new()
			warn.text = "Isso não tem volta."
			warn.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
			_options.add_child(warn)
			_options.move_child(warn, 0)
	var close := Button.new()
	close.text = "Até mais (Esc)"
	close.pressed.connect(func() -> void: visible = false)
	UiKit.style_button(close)
	_options.add_child(close)
	visible = true
