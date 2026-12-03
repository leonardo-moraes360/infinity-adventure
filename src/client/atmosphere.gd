class_name Atmosphere
extends CanvasLayer
## Clima visual do cliente: fundo em camadas com parallax, névoa, DoF da câmera e luz.
##
## O fundo é desenhado em 2D atrás do mundo 3D (Environment.background_mode = CANVAS).
## Camadas: céu (gradiente), fundo_serra.png (longe), fundo_mata.png (perto) e uma
## faixa de névoa. Cada camada repete na horizontal e anda mais devagar que a câmera.

const FUNDO: String = "res://assets/art/fundo/"
## px de tela por unidade de mundo na direção "direita" (câmera ortográfica size 11,25 em 720 px)
## Escala de pixel da arte de fundo (cada pixel vira 2×2 na tela).
const ART_SCALE: float = 2.0

## [arquivo, fator de parallax, altura do horizonte em fração da tela (base da camada)]
const LAYERS: Array = [
	["fundo_serra.png", 0.15, 0.42],
	["fundo_mata.png", 0.35, 0.5],
]

var camera: Camera3D
var _layers: Array[Dictionary] = []


static func setup(parent: Node3D, cam: Camera3D, env_node: WorldEnvironment, sun: DirectionalLight3D) -> Atmosphere:
	var env: Environment = env_node.environment
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.8, 0.86)
	env.fog_density = 0.6
	env.fog_depth_begin = 22.0
	env.fog_depth_end = 45.0
	env.fog_sky_affect = 0.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 24.0
	attrs.dof_blur_far_transition = 14.0
	attrs.dof_blur_amount = 0.06
	cam.attributes = attrs
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_opacity = 0.65
	sun.directional_shadow_max_distance = 40.0
	var atmo := Atmosphere.new()
	atmo.camera = cam
	parent.add_child(atmo)
	return atmo


func _ready() -> void:
	layer = -10
	follow_viewport_enabled = false
	var sky := TextureRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.texture = _gradient([Color("#9fc4d8"), Color("#d8e4dc"), Color("#2a4a22"), Color("#1e3618")], [0.0, 0.45, 0.55, 1.0])
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	for spec: Array in LAYERS:
		var path: String = FUNDO + spec[0]
		if not ResourceLoader.exists(path):
			continue
		var sprite := Sprite2D.new()
		sprite.texture = load(path)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sprite.region_enabled = true
		sprite.centered = false
		sprite.scale = Vector2(ART_SCALE, ART_SCALE)
		add_child(sprite)
		_layers.append({"sprite": sprite, "factor": spec[1], "horizon": spec[2]})
	var fog := TextureRect.new()
	fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog.texture = _gradient([Color(0.85, 0.9, 0.92, 0.0), Color(0.85, 0.9, 0.92, 0.55), Color(0.85, 0.9, 0.92, 0.0)], [0.3, 0.5, 0.7])
	fog.stretch_mode = TextureRect.STRETCH_SCALE
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fog)


func _process(_delta: float) -> void:
	if camera == null:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var px_per_unit: float = 720.0 / camera.size  # acompanha o zoom da câmera
	var cam_x: float = camera.global_position.dot(Iso.SCREEN_RIGHT) * px_per_unit
	var cam_y: float = -camera.global_position.dot(Iso.SCREEN_UP) * px_per_unit * 0.577
	for l: Dictionary in _layers:
		var sprite: Sprite2D = l["sprite"]
		var tex_size: Vector2 = sprite.texture.get_size()
		var scroll: float = cam_x * l["factor"] / ART_SCALE
		sprite.region_rect = Rect2(scroll, 0, view.x / ART_SCALE + 1, tex_size.y)
		sprite.position = Vector2(0, view.y * l["horizon"] - tex_size.y * ART_SCALE - cam_y * l["factor"])


static func _gradient(colors: Array, offsets: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 256
	return tex
