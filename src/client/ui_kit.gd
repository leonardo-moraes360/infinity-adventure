class_name UiKit
extends RefCounted
## Tema de interface V13 ("Ofício de Guerra"): couro escuro, latão gasto, papel de ofício e carimbos.
##
## Peças em 9-slice desenhadas em tools/art/ui_kit.py (assets/art/ui/kit_*.png),
## ampliadas SCALE vezes com nearest para manter o pixel. Fontes V14 em assets/fonts/
## (família pixel Pixel Operator CC0). Sem a arte, cada função devolve um
## StyleBoxFlat com os mesmos tokens, para o jogo e testes headless nunca quebrarem.

const ART: String = "res://assets/art/ui/"
const FONTS: String = "res://assets/fonts/"
const SCALE: int = 2

## Tokens de cor V13 (ux/interface-e-componentes §3.1).
const COURO_950 := Color("#1f1611")
const COURO_900 := Color("#281d17")
const COURO_700 := Color("#3e2c21")
const COURO_500 := Color("#5a402e")
const LATAO_300 := Color("#d8bc7c")
const LATAO_500 := Color("#a98a4c")
const LATAO_700 := Color("#76602f")
const FERRO_500 := Color("#6d706c")
const PAPEL_100 := Color("#e9dfc6")
const PAPEL_300 := Color("#cbbd9a")
const TINTA_900 := Color("#2a1e16")
const TINTA_SUAVE := Color("#5a402e")
const TEXT_LIGHT := Color("#f4ecdc")
const TEXT_GOLD := LATAO_300
const TEXT_DARK := TINTA_900
const TEXTO_MUDO := Color("#a89a84")
const CORRENTE := Color("#7ef0e0")
const CORRENTE_ESCURO := Color("#2fb8b4")
const CARIMBO := Color("#a85a44")
const CARIMBO_ESCURO := Color("#622f26")
const VIDA := Color("#c8402e")
const MANA := Color("#4a6ad0")
const ESTAMINA := Color("#6fa83e")
const XP := LATAO_300
const EXPOSICAO := Color("#b87ad8")
const EXPOSICAO_ALTA := Color("#e8e0ff")

## Raridade (itens §3.2, V17): tons apagados sobre papel; só a Relíquia é vermelha (lacre).
const RAR_SIMPLES := TINTA_900
const RAR_NOTAVEL := Color("#4f5a2e")
const RAR_RARO := Color("#3d5670")
const RAR_RELIQUIA := Color("#7e1f2a")
const RAR_ARO_NOTAVEL := Color("#7d8a52")
const RAR_ARO_RARO := Color("#6f8aa6")
const RAR_ARO_RELIQUIA := Color("#a8323e")
const RARITY: Dictionary = {"simples": RAR_SIMPLES, "notavel": RAR_NOTAVEL, "raro": RAR_RARO, "reliquia": RAR_RELIQUIA}

## Escala tipográfica V14 pixelizada (grade 16 px da Pixel Operator; piso >= 16 px).
const FS_LEGENDA: int = 16
const FS_CORPO: int = 16
const FS_DESTAQUE: int = 24
const FS_TITULO: int = 32
const FS_TELA: int = 32

## Tempos de feedback (ux §3.1, F5, F6).
const T_BARRA: float = 0.15
const T_SANGRIA_ESPERA: float = 0.35
const T_SANGRIA: float = 0.45
const T_PULSO: float = 0.60
const HP_LOW_ON: float = 0.25
const HP_LOW_OFF: float = 0.30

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
static var _font_cache: Dictionary = {}
static var _theme_cache: Theme = null


static func _texture(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var path: String = ART + file
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Texture2D = load(path) as Texture2D
		if res != null:
			var img: Image = res.get_image()
			img.resize(img.get_width() * SCALE, img.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
			tex = ImageTexture.create_from_image(img)
	_cache[file] = tex
	return tex


static func _load_font(file: String) -> Font:
	if _font_cache.has(file):
		return _font_cache[file]
	var path: String = FONTS + file
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
		if f is FontFile:
			var ff := f as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_font_cache[file] = f
	return f


## Fonte pixel de corpo (Pixel Operator CC0, grade 16 px, acentos pt-BR e dígitos legíveis).
static func font_body() -> Font:
	return _load_font("PixelOperator.ttf")


## Fonte pixel de corpo em negrito (Pixel Operator Bold) para números, relógio e botões.
static func font_body_bold() -> Font:
	return _load_font("PixelOperator-Bold.ttf")


## Fonte pixel de título com peso forte (Pixel Operator HB) para cabeçalhos e plaquinhas.
static func font_title() -> Font:
	return _load_font("PixelOperatorHB.ttf")


static func font_title_medium() -> Font:
	return _load_font("PixelOperator-Bold.ttf")


static func _flat(bg: Color, border: Color, border_w: int = 2, content: float = 8.0, _radius: int = 0) -> StyleBoxFlat:
	var flat := StyleBoxFlat.new()
	flat.bg_color = bg
	flat.border_color = border
	flat.set_border_width_all(border_w)
	flat.set_corner_radius_all(0)
	flat.anti_aliasing = false
	flat.set_content_margin_all(content)
	return flat


static func _box(file: String, margin: int, content: float, fallback: Color, border: Color) -> StyleBox:
	var tex: Texture2D = _texture(file)
	if tex == null:
		return _flat(fallback, border, 2, content, 0)
	var box := StyleBoxTexture.new()
	box.texture = tex
	var m: float = margin * SCALE
	box.texture_margin_left = m
	box.texture_margin_right = m
	box.texture_margin_top = m
	box.texture_margin_bottom = m
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(content)
	return box


## Janela: couro escuro costurado com cantoneiras de latão gasto.
static func panel() -> StyleBox:
	return _box("kit_painel.png", 9, 9 * SCALE + 2, COURO_900, LATAO_500)


## Papel de ofício (#e9dfc6): tooltips, diálogos, rastreador de missão e toasts.
static func paper(content: float = 10.0) -> StyleBox:
	return _box("kit_papel.png", 6, content, PAPEL_100, TINTA_900)


## Plaquinha de título em latão rebitado (texto escuro por cima).
static func title() -> StyleBox:
	var box: StyleBox = _box("kit_titulo.png", 6, 6, LATAO_500, LATAO_300)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


## Slot afundado; `equip` ganha o aro de latão iluminado.
static func slot(equip: bool = false) -> StyleBox:
	return _box("kit_slot_equip.png" if equip else "kit_slot.png", 4, 4, COURO_900, LATAO_500 if equip else LATAO_700)


## Botão 9-slice: normal (couro+latão), primary (latão), danger (couro+carimbo).
static func button(variant: StringName = &"normal") -> StyleBox:
	match variant:
		&"primary":
			return _box("kit_botao_pri.png", 4, 6, LATAO_500, LATAO_300)
		&"danger":
			return _box("kit_botao_perigo.png", 4, 6, COURO_900, CARIMBO)
		_:
			return _box("kit_botao.png", 4, 6, COURO_700, LATAO_500)


## Aro de foco de teclado em Corrente (#7ef0e0, 2 px).
static func focus_box(bg: Color = Color(0, 0, 0, 0), content: float = 6.0) -> StyleBoxFlat:
	return _flat(bg, CORRENTE, 2, content, 3)


## Carimbo pequeno (ex.: CUMPRIDO, RECEBIDO, EFEITO, RENDIDO).
static func stamp(text: String, bg: Color = LATAO_700, border: Color = LATAO_300, ink: Color = TEXT_LIGHT) -> PanelContainer:
	var plate := PanelContainer.new()
	var box := _flat(bg, border, 1, 2.0, 2)
	box.content_margin_left = 6
	box.content_margin_right = 6
	plate.add_theme_stylebox_override(&"panel", box)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.text = text.to_upper()
	var tf: Font = font_title()
	if tf:
		lbl.add_theme_font_override(&"font", tf)
	lbl.add_theme_font_size_override(&"font_size", FS_LEGENDA)
	lbl.add_theme_color_override(&"font_color", ink)
	plate.add_child(lbl)
	return plate


## Rótulo de título já montado: plaquinha de latão com texto pixel forte escuro.
static func title_label(text: String, font_size: int = FS_TITULO) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override(&"panel", title())
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = text
	var tf: Font = font_title()
	if tf:
		label.add_theme_font_override(&"font", tf)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", TINTA_900)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(label)
	return plate


## Botão V13 com estados (normal, hover, apertado, foco ciano, desativado).
static func style_button(b: Button, variant: StringName = &"normal") -> void:
	var states: Dictionary = {
		&"normal": Color.WHITE,
		&"hover": Color(1.14, 1.10, 1.04),
		&"pressed": Color(0.84, 0.80, 0.76),
		&"disabled": Color(0.55, 0.52, 0.50),
	}
	for state: StringName in states:
		var box: StyleBox = button(variant)
		if box is StyleBoxTexture:
			(box as StyleBoxTexture).modulate_color = states[state]
		b.add_theme_stylebox_override(state, box)
	var focus_bg: Color = LATAO_500 if variant == &"primary" else (COURO_900 if variant == &"danger" else COURO_700)
	b.add_theme_stylebox_override(&"focus", focus_box(focus_bg, 6.0))
	var bf: Font = font_body_bold()
	if bf:
		b.add_theme_font_override(&"font", bf)
	b.add_theme_font_size_override(&"font_size", FS_CORPO)
	if variant == &"primary":
		b.add_theme_color_override(&"font_color", TINTA_900)
		b.add_theme_color_override(&"font_hover_color", TINTA_900)
		b.add_theme_color_override(&"font_pressed_color", TINTA_900)
		b.add_theme_color_override(&"font_focus_color", TINTA_900)
	elif variant == &"danger":
		b.add_theme_color_override(&"font_color", Color("#e48a72"))
		b.add_theme_color_override(&"font_hover_color", TEXT_LIGHT)
		b.add_theme_color_override(&"font_pressed_color", TEXT_LIGHT)
		b.add_theme_color_override(&"font_focus_color", TEXT_LIGHT)
	else:
		b.add_theme_color_override(&"font_color", TEXT_LIGHT)
		b.add_theme_color_override(&"font_hover_color", LATAO_300)
		b.add_theme_color_override(&"font_pressed_color", TEXT_LIGHT)
		b.add_theme_color_override(&"font_focus_color", TEXT_LIGHT)
	b.add_theme_color_override(&"font_disabled_color", TEXTO_MUDO)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Mapeia cores de texto de fundo escuro para tinta legível sobre papel de ofício (#e9dfc6).
static func paper_color(c: Color) -> Color:
	if c == TEXT_LIGHT or c == Color.WHITE:
		return TINTA_900
	if c == TEXTO_MUDO:
		return TINTA_SUAVE
	if c == LATAO_300 or c == TEXT_GOLD:
		return LATAO_700
	return c


## Tema global Godot V13: cobre Button, OptionButton, PopupMenu, LineEdit, SpinBox,
## ScrollBar, PanelContainer, Label, ProgressBar e TooltipPanel/TooltipLabel.
static func theme() -> Theme:
	if _theme_cache != null:
		return _theme_cache
	var t := Theme.new()
	var fb: Font = font_body()
	var fbb: Font = font_body_bold()
	if fb:
		t.default_font = fb
	t.default_font_size = FS_CORPO

	# Label
	t.set_color(&"font_color", &"Label", TEXT_LIGHT)
	t.set_font_size(&"font_size", &"Label", FS_CORPO)

	# PanelContainer
	t.set_stylebox(&"panel", &"PanelContainer", panel())

	# Button & OptionButton
	for cls: StringName in [&"Button", &"OptionButton"]:
		if fbb:
			t.set_font(&"font", cls, fbb)
		t.set_font_size(&"font_size", cls, FS_CORPO)
		t.set_stylebox(&"normal", cls, button(&"normal"))
		var hov: StyleBox = button(&"normal")
		if hov is StyleBoxTexture:
			(hov as StyleBoxTexture).modulate_color = Color(1.14, 1.10, 1.04)
		t.set_stylebox(&"hover", cls, hov)
		var prs: StyleBox = button(&"normal")
		if prs is StyleBoxTexture:
			(prs as StyleBoxTexture).modulate_color = Color(0.84, 0.80, 0.76)
		t.set_stylebox(&"pressed", cls, prs)
		var dis: StyleBox = button(&"normal")
		if dis is StyleBoxTexture:
			(dis as StyleBoxTexture).modulate_color = Color(0.55, 0.52, 0.50)
		t.set_stylebox(&"disabled", cls, dis)
		t.set_stylebox(&"focus", cls, focus_box(COURO_700, 6.0))
		t.set_color(&"font_color", cls, TEXT_LIGHT)
		t.set_color(&"font_hover_color", cls, LATAO_300)
		t.set_color(&"font_pressed_color", cls, TEXT_LIGHT)
		t.set_color(&"font_focus_color", cls, TEXT_LIGHT)
		t.set_color(&"font_disabled_color", cls, TEXTO_MUDO)

	# PopupMenu (dropdown do OptionButton)
	t.set_stylebox(&"panel", &"PopupMenu", _flat(COURO_900, LATAO_500, 2, 6.0, 3))
	t.set_stylebox(&"hover", &"PopupMenu", _flat(COURO_700, CORRENTE_ESCURO, 1, 4.0, 2))
	t.set_color(&"font_color", &"PopupMenu", TEXT_LIGHT)
	t.set_color(&"font_hover_color", &"PopupMenu", CORRENTE)
	t.set_color(&"font_disabled_color", &"PopupMenu", TEXTO_MUDO)

	# LineEdit (papel de ofício + tinta escura + foco Corrente)
	var inp_norm := _flat(PAPEL_100, COURO_500, 2, 6.0, 3)
	var inp_focus := _flat(PAPEL_100, CORRENTE, 2, 6.0, 3)
	var inp_ro := _flat(PAPEL_300, LATAO_700, 1, 6.0, 3)
	t.set_stylebox(&"normal", &"LineEdit", inp_norm)
	t.set_stylebox(&"focus", &"LineEdit", inp_focus)
	t.set_stylebox(&"read_only", &"LineEdit", inp_ro)
	t.set_color(&"font_color", &"LineEdit", TINTA_900)
	t.set_color(&"font_uneditable_color", &"LineEdit", TINTA_SUAVE)
	t.set_color(&"font_placeholder_color", &"LineEdit", TINTA_SUAVE)
	t.set_color(&"caret_color", &"LineEdit", TINTA_900)
	t.set_color(&"selection_color", &"LineEdit", Color(0.18, 0.72, 0.71, 0.35))

	# ScrollBars (trilho couro_900 + pegador latão)
	for sb: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", sb, _flat(COURO_950, COURO_500, 1, 2.0, 2))
		t.set_stylebox(&"grabber", sb, _flat(LATAO_700, LATAO_500, 1, 2.0, 2))
		t.set_stylebox(&"grabber_highlight", sb, _flat(LATAO_500, LATAO_300, 1, 2.0, 2))
		t.set_stylebox(&"grabber_pressed", sb, _flat(LATAO_300, PAPEL_100, 1, 2.0, 2))

	# Tooltip nativo em papel de ofício
	t.set_stylebox(&"panel", &"TooltipPanel", paper(8.0))
	t.set_color(&"font_color", &"TooltipLabel", TINTA_900)
	t.set_font_size(&"font_size", &"TooltipLabel", FS_CORPO)

	# RichTextLabel
	t.set_color(&"default_color", &"RichTextLabel", TEXT_LIGHT)
	t.set_font_size(&"normal_font_size", &"RichTextLabel", FS_CORPO)

	# ProgressBar fallback
	t.set_stylebox(&"background", &"ProgressBar", _flat(COURO_900, LATAO_700, 1, 2.0, 2))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(LATAO_500, LATAO_300, 1, 2.0, 2))

	_theme_cache = t
	return t


## Aplica os cursores pixel art UI-27 (padrão e mão de interação) quando há janela gráfica.
static func apply_cursors() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var arrow_path: String = ART + "cursor_padrao.png"
	if ResourceLoader.exists(arrow_path):
		var arrow: Texture2D = load(arrow_path) as Texture2D
		if arrow != null:
			Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, Vector2(2, 2))
	var hand_path: String = ART + "cursor_interacao.png"
	if ResourceLoader.exists(hand_path):
		var hand: Texture2D = load(hand_path) as Texture2D
		if hand != null:
			Input.set_custom_mouse_cursor(hand, Input.CURSOR_POINTING_HAND, Vector2(10, 2))


## Aplica o tema global V13 a um Control (ou aos filhos Control de um CanvasLayer).
static func apply_theme(node: Node) -> void:
	apply_cursors()
	var t: Theme = theme()
	if node is Control:
		var ctrl := node as Control
		ctrl.theme = t
		ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return
	for c: Node in node.get_children():
		if c is Control:
			var ctrl := c as Control
			ctrl.theme = t
			ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Micro-ícone de UI 16×16 (cadeado, quebrado, aviso, clima) em nearest.
static func ui_icon(kind: String, size: int = 16) -> TextureRect:
	var r := TextureRect.new()
	var path: String = "%sic_%s.png" % [ART, kind]
	if ResourceLoader.exists(path):
		r.texture = load(path)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	return r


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
