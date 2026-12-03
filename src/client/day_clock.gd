class_name DayClock
extends Control
## Marcador da hora no HUD: janela em arco com o céu do momento, o sol (de dia) ou a lua
## (de noite) cruzando da esquerda para a direita sobre a vila, e a hora por extenso.
##
## Fase do ciclo (Atmosphere.day_phase): 0 = nascer do sol (06:00), 0,25 = meio-dia,
## 0,5 = pôr do sol (18:00), 0,75 = meia-noite.

const ART: String = "res://assets/art/ui/"
const SCALE: int = 3
const W: int = 68
const H: int = 38
const CENTER := Vector2(34, 34)
const RADIUS: float = 21.0
## Fase de referência de cada céu da sheet relogio_ceu.png (mesma ordem dos frames).
const SKY_PHASES: Array[float] = [0.94, 0.02, 0.10, 0.25, 0.40, 0.49, 0.56, 0.75]

var _sky: TextureRect
var _sky_atlas: AtlasTexture
var _sun: TextureRect
var _moon: TextureRect
var _label: Label
var _phase: float = -1.0
## Onde fica a linha da hora (px de tela, abaixo do arco por padrão; o HUD a põe
## embaixo do minimapa).
var label_y: float = H * SCALE + 2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H) * SCALE + Vector2(0, 26)
	var sky_tex: Texture2D = _load("relogio_ceu.png")
	if sky_tex == null:
		visible = false  # arte ainda não exportada
		return
	_sky_atlas = AtlasTexture.new()
	_sky_atlas.atlas = sky_tex
	_sky_atlas.region = Rect2(0, 0, W, H)
	_sky = _layer(_sky_atlas)
	_sun = _layer(_load("relogio_sol.png"))
	_moon = _layer(_load("relogio_lua.png"))
	_layer(_load("relogio_paisagem.png"))
	_layer(_load("relogio_moldura.png"))
	_label = Label.new()
	_label.position = Vector2(0, label_y)
	_label.size = Vector2(W * SCALE, 22)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 15)
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override(&"outline_size", 4)
	add_child(_label)


func _load(file: String) -> Texture2D:
	return load(ART + file) if ResourceLoader.exists(ART + file) else null


func _layer(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex:
		r.size = tex.get_size() * SCALE
	add_child(r)
	return r


## Atualiza o marcador. Só redesenha quando a fase muda o bastante (1 minuto do jogo).
func set_phase(phase: float) -> void:
	if not visible or absf(phase - _phase) < 1.0 / 1440.0:
		return
	_phase = phase
	_sky_atlas.region = Rect2(W * nearest_sky(phase), 0, W, H)
	var day: bool = phase < 0.5
	var t: float = (phase if day else phase - 0.5) / 0.5  # 0 nasce à esquerda, 1 se põe à direita
	var at: Vector2 = CENTER + Vector2(cos(PI * (1.0 - t)), -sin(PI * (1.0 - t))) * RADIUS
	var body: TextureRect = _sun if day else _moon
	_sun.visible = day
	_moon.visible = not day
	body.position = (at - body.texture.get_size() / 2.0).round() * SCALE
	_label.text = "%s · %s" % [clock_text(phase), period_name(phase)]


## Índice do céu de referência mais próximo (distância circular).
static func nearest_sky(phase: float) -> int:
	var best: int = 0
	var best_d: float = 2.0
	for i: int in SKY_PHASES.size():
		var d: float = absf(phase - SKY_PHASES[i])
		d = minf(d, 1.0 - d)
		if d < best_d:
			best_d = d
			best = i
	return best


## Hora do relógio (fase 0 = 06:00).
static func clock_text(phase: float) -> String:
	var minutes: int = int(fposmod(6.0 + phase * 24.0, 24.0) * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


static func period_name(phase: float) -> String:
	var h: float = fposmod(6.0 + phase * 24.0, 24.0)
	if h < 6.0:
		return "Madrugada"
	if h < 12.0:
		return "Manhã"
	if h < 18.0:
		return "Tarde"
	return "Noite"
