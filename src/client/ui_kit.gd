class_name UiKit
extends RefCounted
## Tema de interface no estilo do minimapa: moldura de madeira com cravos dourados.
##
## Peças em 9-slice desenhadas em tools/art/ui_kit.py (assets/art/ui/kit_*.png),
## ampliadas SCALE vezes com nearest para manter o pixel. Sem a arte, cada função
## devolve um StyleBoxFlat parecido, para o jogo não quebrar.
##
## Uso: painel.add_theme_stylebox_override(&"panel", UiKit.panel())

const ART: String = "res://assets/art/ui/"
const SCALE: int = 2
const TEXT_LIGHT := Color("#f4ecdc")
const TEXT_GOLD := Color("#f0d060")
const TEXT_DARK := Color("#3a2614")

## Tokens de cor (ux/interface-e-componentes §3.3).
const LATAO_300 := Color("#d8bc7c")
const VIDA := Color("#c8402e")
const ESTAMINA := Color("#6fa83e")
const TEXTO_MUDO := Color("#a89a84")
## Raridade (itens §3.2, V17): tons apagados; só a Relíquia é vermelha (lacre), sempre com selo.
const RAR_SIMPLES := Color("#e8e0d0")
const RAR_NOTAVEL := Color("#c49a5c")
const RAR_RARO := Color("#8eaac4")
const RAR_RELIQUIA := Color("#a8382e")
const RARITY: Dictionary = {"simples": RAR_SIMPLES, "notavel": RAR_NOTAVEL, "raro": RAR_RARO, "reliquia": RAR_RELIQUIA}

## Texto flutuante (ux §3.3, F2, F3, §5; knobs provisórios). fs_base 28 = o antigo
## 36 × 0,008 em tela, então pixel = 36 × 0,008 / 28.
const FLOAT_FS_BASE: float = 28.0
const FLOAT_FS_GAIN: float = 0.6
const FLOAT_STRONG_MULT: float = 1.3
const FLOAT_PIXEL: float = 36.0 * 0.008 / 28.0
const FLOAT_OUTLINE: int = 10
const FLOAT_HEIGHT: float = 1.4
const FLOAT_RISE: float = 0.8
const FLOAT_LIFE: float = 0.7
const FLOAT_FADE_DELAY: float = 0.25
const FLOAT_ARC: float = 0.12
const FLOAT_POP_SCALE: float = 1.25
const FLOAT_POP_TIME: float = 0.08
const FLOAT_STACK_WINDOW: float = 0.4
const FLOAT_STACK_STEP: float = 0.25
const FLOAT_STACK_SIDE: float = 0.15
const FLOAT_STACK_MAX: int = 4
const FLOAT_MAX_ALIVE: int = 24

static var _cache: Dictionary = {}


static func _texture(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var path: String = ART + file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var img: Image = (load(path) as Texture2D).get_image()
		img.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
		tex = ImageTexture.create_from_image(img)
	_cache[file] = tex
	return tex


static func _box(file: String, margin: int, content: float, fallback: Color, border: Color) -> StyleBox:
	var tex: Texture2D = _texture(file)
	if tex == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = fallback
		flat.border_color = border
		flat.set_border_width_all(2)
		flat.set_content_margin_all(content)
		return flat
	var box := StyleBoxTexture.new()
	box.texture = tex
	var m: float = margin * SCALE
	box.texture_margin_left = m
	box.texture_margin_right = m
	box.texture_margin_top = m
	box.texture_margin_bottom = m
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.set_content_margin_all(content)
	return box


## Janela: moldura de madeira, filete dourado e cravos nos cantos.
static func panel() -> StyleBox:
	return _box("kit_painel.png", 9, 9 * SCALE + 4, Color(0.14, 0.12, 0.16, 0.95), Color("#a87a4a"))


## Plaquinha de título (texto escuro por cima).
static func title() -> StyleBox:
	var box: StyleBox = _box("kit_titulo.png", 6, 6, Color("#a87e52"), Color("#c09030"))
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


## Slot afundado; `equip` ganha o aro dourado dos espaços de equipamento.
static func slot(equip: bool = false) -> StyleBox:
	return _box("kit_slot_equip.png" if equip else "kit_slot.png", 4, 4, Color(0.11, 0.09, 0.13), Color("#5e422a"))


## Botão ou faixa de madeira.
static func button() -> StyleBox:
	return _box("kit_botao.png", 4, 6, Color("#86603a"), Color("#3e2c1e"))


## Rótulo de título já montado: plaquinha com o texto.
static func title_label(text: String, font_size: int = 17) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override(&"panel", title())
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(label)
	return plate


## Botão de madeira com estados (normal, passando o mouse, apertado, desativado).
static func style_button(b: Button) -> void:
	var states: Dictionary = {&"normal": Color.WHITE, &"hover": Color(1.15, 1.1, 1.0), &"pressed": Color(0.8, 0.75, 0.7),
		&"disabled": Color(0.55, 0.55, 0.55), &"focus": Color.WHITE}
	for state: StringName in states:
		var box: StyleBox = button()
		if box is StyleBoxTexture:
			(box as StyleBoxTexture).modulate_color = states[state]
		b.add_theme_stylebox_override(state, box)
	b.add_theme_color_override(&"font_color", TEXT_LIGHT)
	b.add_theme_color_override(&"font_hover_color", TEXT_GOLD)
	b.add_theme_color_override(&"font_disabled_color", Color(0.6, 0.55, 0.5))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Ícone de item (40×40) dimensionado em nearest, para pôr ao lado de textos (ex.: ouro).
static func item_icon(id: String, size: int = 32) -> TextureRect:
	var r := TextureRect.new()
	var path: String = "res://assets/art/itens/%s.png" % id
	if ResourceLoader.exists(path):
		r.texture = load(path)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	return r
