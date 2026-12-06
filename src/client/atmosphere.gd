class_name Atmosphere
extends CanvasLayer
## Clima visual do cliente: fundo em camadas com parallax, névoa, DoF da câmera, luz,
## cor (tonemap, glow, SSAO, grading, vinheta) e partículas de ambiente.
##
## O fundo é desenhado em 2D atrás do mundo 3D (Environment.background_mode = CANVAS).
## Camadas: céu (gradiente), fundo_serra.png (longe), fundo_mata.png (perto) e uma
## faixa de névoa. Cada camada repete na horizontal e anda mais devagar que a câmera.

const FUNDO: String = "res://assets/art/fundo/"
## px de tela (base 720) por unidade de mundo, no plano do jogador.
const PX_PER_UNIT: float = 720.0 / Iso.CAMERA_VIEW_HEIGHT
## Escala de pixel da arte de fundo (cada pixel vira 2×2 na tela).
const ART_SCALE: float = 2.0

## [arquivo, fator de parallax, altura do horizonte em fração da tela (base da camada), deriva px/s]
const LAYERS: Array = [
	["fundo_nuvens.png", 0.06, 0.34, 1.8],
	["fundo_serra.png", 0.15, 0.44, 0.0],
	["fundo_mata.png", 0.35, 0.52, 0.0],
]
## Camada de horizonte do Front Leste / Campo de Cinzas (AMB-02 / AMB-04 · zonas >= 4).
const FRONT_LAYER: Array = ["fundo_front.png", 0.30, 0.51, 0.0]

## Para onde a luz do sol aponta: vem da esquerda, baixa e um pouco de frente.
const SUN_DIRECTION: Vector3 = Vector3(9, -8, -2)

## Duração de um dia completo no jogo, em segundos reais.
const DAY_LENGTH: float = WorldClock.DAY_LENGTH

var camera: Camera3D
var motes: GPUParticles3D
var env: Environment
var sun: DirectionalLight3D
## Hora do dia fixa (0..1, 0,25 = meio da manhã... ver day_phase) para capturas;
## negativo = segue o relógio. --hora=0.3 na linha de comando.
var fixed_phase: float = -1.0
var _layers: Array[Dictionary] = []
var _sky_rect: TextureRect
var _fog_rect: TextureRect
var _mata_layer: Dictionary = {}
var _front_layer: Dictionary = {}
var _front_blend: float = 0.0
var _wind_time: float = 0.0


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
	env.glow_enabled = Quality.at_least(Quality.Level.MEDIA)
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = Quality.at_least(Quality.Level.MEDIA)
	# névoa volumétrica: raios de luz entre árvores e halo das lanternas
	env.volumetric_fog_enabled = Quality.at_least(Quality.Level.ALTA)
	env.volumetric_fog_density = 0.01
	env.volumetric_fog_albedo = Color(1.0, 0.95, 0.85)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 48.0
	env.ssao_intensity = 3.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.82
	# DoF "tilt-shift": faixa nítida em volta do jogador, desfoque perto e longe
	cam.attributes = CameraAttributesPractical.new()
	apply_dof(cam)
	# sol baixo, quente e de lado: sombras longas para a direita da tela
	sun.light_color = Color(1.0, 0.86, 0.62)
	sun.light_energy = 1.5
	sun.shadow_opacity = 0.9
	# sombra com penumbra (PCSS): o sol tem tamanho aparente, a borda abre com a distância
	sun.light_angular_distance = 1.2 if Quality.at_least(Quality.Level.MEDIA) else 0.0
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 40.0 if Quality.at_least(Quality.Level.MEDIA) else 24.0
	sun.light_volumetric_fog_energy = 1.5
	sun.look_at_from_position(Vector3.ZERO, SUN_DIRECTION)
	parent.add_child(_vignette())
	var motes := _motes()
	parent.add_child(motes)
	var atmo := Atmosphere.new()
	atmo.camera = cam
	atmo.motes = motes
	atmo.env = env
	atmo.sun = sun
	parent.add_child(atmo)
	return atmo


## Faixa nítida em volta do ponto que a câmera segue, desfoque perto e longe. Escala
## com CAMERA_VIEW_HEIGHT (zoom): câmera mais perto, faixa menor. Chame de novo se o
## zoom mudar em jogo.
static func apply_dof(cam: Camera3D, focus: float = Iso.camera_distance()) -> void:
	var attrs := cam.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var k: float = Iso.CAMERA_VIEW_HEIGHT / 11.25
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = focus - 4.0 * k
	attrs.dof_blur_near_transition = 5.0 * k
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = focus + 5.0 * k
	attrs.dof_blur_far_transition = 7.0 * k
	attrs.dof_blur_amount = 0.12


func _ready() -> void:
	layer = -10
	follow_viewport_enabled = false
	var sky := TextureRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.texture = _gradient([Color("#94bed6"), Color("#d6e2de"), Color("#2a442c"), Color("#1b2e1e")], [0.0, 0.46, 0.56, 1.0])
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	_sky_rect = sky
	for spec: Array in LAYERS:
		var entry: Dictionary = _add_parallax_layer(spec)
		if not entry.is_empty():
			_layers.append(entry)
			if String(spec[0]) == "fundo_mata.png":
				_mata_layer = entry
	var front_entry: Dictionary = _add_parallax_layer(FRONT_LAYER)
	if not front_entry.is_empty():
		(front_entry["sprite"] as Sprite2D).modulate.a = 0.0
		_layers.append(front_entry)
		_front_layer = front_entry
	var fog := TextureRect.new()
	fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog.texture = _gradient([Color(0.85, 0.9, 0.92, 0.0), Color(0.85, 0.9, 0.92, 0.42), Color(0.85, 0.9, 0.92, 0.0)], [0.30, 0.48, 0.68])
	fog.stretch_mode = TextureRect.STRETCH_SCALE
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fog)
	_fog_rect = fog


func _add_parallax_layer(spec: Array) -> Dictionary:
	var path: String = FUNDO + String(spec[0])
	if not ResourceLoader.exists(path):
		return {}
	var sprite := Sprite2D.new()
	sprite.name = String(spec[0]).get_basename()
	sprite.texture = load(path)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sprite.region_enabled = true
	sprite.centered = false
	sprite.scale = Vector2(ART_SCALE, ART_SCALE)
	add_child(sprite)
	return {
		"sprite": sprite,
		"factor": float(spec[1]),
		"horizon": float(spec[2]),
		"drift": float(spec[3]) if spec.size() > 3 else 0.0,
	}


func _process(delta: float) -> void:
	if camera == null:
		return
	_wind_time += delta
	var focus_pos: Vector3 = camera.global_position - camera.global_basis.z * Iso.camera_distance()
	var zone_id: int = WorldLayout.zone(int(floorf(focus_pos.x)), int(floorf(focus_pos.z)))
	var target_front: float = 1.0 if zone_id >= 4 else 0.0
	_front_blend = move_toward(_front_blend, target_front, delta * 1.2)
	if env and sun:
		_apply_time_of_day(day_phase())
	if motes:  # poeira e pólen acompanham o ponto que a câmera olha
		motes.global_position = focus_pos + Vector3(0, 1.2, 0)
	var view: Vector2 = get_viewport().get_visible_rect().size
	var cam_x: float = camera.global_position.dot(Iso.SCREEN_RIGHT) * PX_PER_UNIT
	var cam_y: float = -camera.global_position.dot(Iso.SCREEN_UP) * PX_PER_UNIT * 0.3
	for l: Dictionary in _layers:
		var sprite: Sprite2D = l["sprite"]
		var tex_size: Vector2 = sprite.texture.get_size()
		var scroll: float = (cam_x * float(l["factor"]) / ART_SCALE) + _wind_time * float(l["drift"])
		sprite.region_rect = Rect2(scroll, 0, view.x / ART_SCALE + 1, tex_size.y)
		sprite.position = Vector2(0, view.y * float(l["horizon"]) - tex_size.y * ART_SCALE - cam_y * float(l["factor"]))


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


# --- Dia e noite ----------------------------------------------------------------

## Fase do dia, 0..1: 0 = nascer do sol, 0,25 = meio-dia, 0,5 = pôr do sol, 0,75 =
## meia-noite. Vem do relógio do sistema, então todos os clientes veem a mesma hora.
func day_phase() -> float:
	if fixed_phase >= 0.0:
		return fixed_phase
	return WorldClock.day_phase()  # hora do mundo (do servidor; ADR-0005)


const DAY_SUN := Color(1.0, 0.86, 0.62)
const DUSK_SUN := Color(1.0, 0.55, 0.3)
const MOON := Color(0.55, 0.65, 1.0)
const DAY_AMBIENT := Color(0.55, 0.62, 0.85)
const NIGHT_AMBIENT := Color(0.22, 0.28, 0.55)
const DAY_FOG := Color(0.75, 0.68, 0.5)
const NIGHT_FOG := Color(0.12, 0.16, 0.3)
const DAY_HORIZON_TINT := Color(1.0, 1.0, 1.0)
const DUSK_HORIZON_TINT := Color(1.0, 0.78, 0.64)
const NIGHT_HORIZON_TINT := Color(0.36, 0.46, 0.72)


## Tonalidade do céu e das camadas parallax conforme hora do dia (0..1).
static func horizon_tint_for_phase(phase: float) -> Color:
	var height: float = sin(phase * TAU)
	var day: float = smoothstep(-0.12, 0.22, height)
	var dusk: float = 1.0 - smoothstep(0.0, 0.38, absf(height))
	var base: Color = NIGHT_HORIZON_TINT.lerp(DAY_HORIZON_TINT, day)
	return base.lerp(DUSK_HORIZON_TINT, dusk * 0.85)


## Sol (ou lua) cruzando da esquerda para a direita, cores, névoa, lanternas e janelas.
func _apply_time_of_day(phase: float) -> void:
	var a: float = phase * TAU
	var height: float = sin(a)  # >0 de dia
	var day: float = smoothstep(-0.08, 0.2, height)  # 0 noite, 1 dia
	var low: float = 1.0 - smoothstep(0.0, 0.45, absf(height))  # perto do horizonte
	# de onde vem a luz; mesmo ao meio-dia o sol fica baixo (sombras longas, estilo HD-2D)
	var from := Vector3(-cos(a), 0.25 + absf(height) * 0.45, 0.35)
	if height < 0.0:
		from.x = -from.x  # a lua cruza no mesmo sentido
	sun.look_at_from_position(Vector3.ZERO, -from.normalized())
	sun.light_color = MOON.lerp(DAY_SUN.lerp(DUSK_SUN, low), day)
	sun.light_energy = lerpf(0.35, 1.5, day)
	env.ambient_light_color = NIGHT_AMBIENT.lerp(DAY_AMBIENT, day)
	env.ambient_light_energy = lerpf(0.3, 0.42, day)
	env.fog_light_color = NIGHT_FOG.lerp(DAY_FOG.lerp(DUSK_SUN * 0.8, low * 0.5), day)
	env.volumetric_fog_albedo = Color(0.6, 0.7, 1.0).lerp(Color(1.0, 0.95, 0.85), day)
	var lamp: float = lerpf(2.2, 0.7, day)
	for light: Node in get_tree().get_nodes_in_group(&"lanternas"):
		(light as OmniLight3D).light_energy = lamp
	House3D.window_material().emission_energy_multiplier = lerpf(3.0, 0.9, day)
	if motes:  # de noite a poeira vira vaga-lume
		var m := (motes.draw_pass_1 as QuadMesh).material as StandardMaterial3D
		m.emission = Color(1.0, 0.9, 0.5).lerp(Color(0.7, 1.0, 0.35), 1.0 - day)
		m.emission_energy_multiplier = lerpf(6.0, 3.0, day)
	var htint: Color = horizon_tint_for_phase(phase)
	if _sky_rect:
		_sky_rect.modulate = htint
	if _fog_rect:
		_fog_rect.modulate = htint
	for l: Dictionary in _layers:
		var sp: Sprite2D = l["sprite"]
		var col := htint
		if not _mata_layer.is_empty() and sp == _mata_layer["sprite"]:
			col.a = 1.0 - _front_blend
		elif not _front_layer.is_empty() and sp == _front_layer["sprite"]:
			col.a = _front_blend
		sp.modulate = col
