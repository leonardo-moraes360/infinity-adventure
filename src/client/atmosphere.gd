class_name Atmosphere
extends CanvasLayer
## Clima visual do cliente: fundo em camadas com parallax, névoa, DoF da câmera, luz,
## cor (tonemap, glow, SSAO, grading, vinheta) e partículas de ambiente.
##
## O fundo é desenhado em 2D atrás do mundo 3D (Environment.background_mode = CANVAS).
## Camadas: céu (gradiente), fundo_serra.png (longe), fundo_mata.png (perto) e uma
## faixa de névoa. Cada camada repete na horizontal e anda mais devagar que a câmera.

const FUNDO: String = "res://assets/art/fundo/"
## px de tela por unidade de mundo na direção "direita" (câmera ortográfica size 11,25 em 720 px)
const PX_PER_UNIT: float = 64.0
## Escala de pixel da arte de fundo (cada pixel vira 2×2 na tela).
const ART_SCALE: float = 2.0

## [arquivo, fator de parallax, altura do horizonte em fração da tela (base da camada)]
const LAYERS: Array = [
	["fundo_serra.png", 0.15, 0.42],
	["fundo_mata.png", 0.35, 0.5],
]

## Distância da câmera ao jogador (CAMERA_OFFSET do cliente); centro da faixa nítida.
const FOCUS_DISTANCE: float = 17.32
## Para onde a luz do sol aponta: vem da esquerda, baixa e um pouco de frente.
const SUN_DIRECTION: Vector3 = Vector3(9, -8, -2)

## Recuo do chão em profundidade, igual ao `push` de src/world/ground.gdshader.
const GROUND_PUSH: float = 3.0

var camera: Camera3D
var motes: GPUParticles3D
var _layers: Array[Dictionary] = []


static func setup(parent: Node3D, cam: Camera3D, env_node: WorldEnvironment, sun: DirectionalLight3D) -> Atmosphere:
	var env: Environment = env_node.environment
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(0.75, 0.68, 0.5)
	env.fog_density = 0.35
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 32.0
	# cor: tonemap filmic, glow só no que é bem claro (janelas, lanternas), grading leve
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.ambient_light_color = Color(0.55, 0.62, 0.85)  # sombra puxada para o frio
	env.ambient_light_energy = 0.42
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = true
	env.ssao_intensity = 3.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.82
	# DoF "tilt-shift": faixa nítida em volta do jogador, desfoque perto e longe
	var focus: float = cam.position.length() if cam.position != Vector3.ZERO else FOCUS_DISTANCE
	cam.attributes = CameraAttributesPractical.new()
	apply_dof(cam, focus)
	# sol baixo, quente e de lado: sombras longas para a direita da tela
	sun.light_color = Color(1.0, 0.86, 0.62)
	sun.light_energy = 1.5
	sun.shadow_opacity = 0.9
	sun.directional_shadow_max_distance = 40.0
	sun.look_at_from_position(Vector3.ZERO, SUN_DIRECTION)
	parent.add_child(_vignette())
	var motes := _motes()
	parent.add_child(motes)
	var atmo := Atmosphere.new()
	atmo.camera = cam
	atmo.motes = motes
	parent.add_child(atmo)
	return atmo


## Ajusta a faixa nítida ao tamanho da câmera ortográfica: com câmera mais perto
## (size menor), a tela cobre menos profundidade e a faixa encolhe junto. Chame de
## novo se mudar camera.size em jogo. Em size 11,25: nítido de focus−3 a focus+4.
static func apply_dof(cam: Camera3D, focus: float = FOCUS_DISTANCE) -> void:
	var attrs := cam.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var k: float = cam.size / 11.25
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = focus - 3.0 * k
	attrs.dof_blur_near_transition = 5.0 * k
	attrs.dof_blur_far_enabled = true
	# +GROUND_PUSH: o chão é desenhado recuado em profundidade (ground.gdshader)
	attrs.dof_blur_far_distance = focus + GROUND_PUSH + 1.0 * k
	attrs.dof_blur_far_transition = 5.0 * k
	attrs.dof_blur_amount = 0.12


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
	if motes:  # poeira e pólen acompanham o ponto que a câmera olha
		motes.global_position = camera.global_position - camera.global_basis.z * FOCUS_DISTANCE + Vector3(0, 1.2, 0)
	var view: Vector2 = get_viewport().get_visible_rect().size
	var cam_x: float = camera.global_position.dot(Iso.SCREEN_RIGHT) * PX_PER_UNIT
	var cam_y: float = -camera.global_position.dot(Iso.SCREEN_UP) * PX_PER_UNIT * 0.577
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


## Escurece as bordas da tela (acima do mundo, abaixo do HUD e dos nomes).
static func _vignette() -> CanvasLayer:
	var layer_node := CanvasLayer.new()
	layer_node.name = "Vinheta"
	layer_node.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float v = smoothstep(0.35, 0.85, length((UV - 0.5) * vec2(1.1, 1.0)));
	COLOR = vec4(0.03, 0.02, 0.01, v * 0.85);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	layer_node.add_child(rect)
	return layer_node


## Partículas de poeira e pólen brilhando na luz, em volta do jogador.
static func _motes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Poeira"
	p.amount = 90
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-16, -4, -16), Vector3(32, 8, 32))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(12, 1.5, 12)
	pm.gravity = Vector3(0.05, 0.02, 0)
	pm.direction = Vector3(1, 0.3, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.2
	var alpha := Gradient.new()
	alpha.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	alpha.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = alpha
	pm.color_ramp = ramp
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.92, 0.6)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.5)
	m.emission_energy_multiplier = 3.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = m
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
