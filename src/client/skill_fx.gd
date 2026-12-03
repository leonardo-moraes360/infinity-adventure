class_name SkillFx
extends MeshInstance3D
## Efeito visual simples de skill no cliente: um disco no chão que cresce e some.
## Só desenho; o efeito de jogo já foi decidido no servidor.

const COLORS: Dictionary = {
	"giro": Color(1.0, 0.85, 0.5), "defesa": Color(0.6, 0.8, 1.0), "escudo": Color(0.5, 0.7, 1.0),
	"regenera": Color(0.6, 1.0, 0.6), "ataque": Color(1.0, 0.45, 0.3), "chuva_de_flechas": Color(0.95, 0.85, 0.6),
	"luz_sagrada": Color(1.0, 0.95, 0.6), "teleporte": Color(0.75, 0.55, 1.0), "cura": Color(0.6, 1.0, 0.7),
	"pacto": Color(0.8, 0.2, 0.35), "invocar": Color(0.7, 0.5, 1.0),
	# Cores de toda skill com área, marcador ou preparo no chão (habilidades §3.4, §3.7).
	"golpe_esmagador": Color(1.0, 0.7, 0.35), "circuito_descarga": Color(0.35, 0.85, 1.0),
	"bola_de_fogo": Color(1.0, 0.5, 0.25), "raio_gelido": Color(0.6, 0.85, 1.0),
	"armadilha": Color(0.75, 0.6, 0.4), "correntes_sombrias": Color(0.55, 0.35, 0.75),
	"circuito_lamina": Color(0.35, 0.85, 1.0), "centelha": Color(1.0, 0.92, 0.65),
}
const TIME: float = 0.5
## Marcador de área (habilidades §3.4): some este tempo depois do impacto, com clarão.
const FLASH_TIME: float = 0.15


## Vida do marcador de uma área com `delay` s: do lançamento até o impacto + o clarão.
static func marker_life(delay: float) -> float:
	return delay + FLASH_TIME


## Desenha o efeito. Com `duration` > 0 é um marcador de área: anel no raio exato, miolo
## que enche até o impacto em `duration`, clarão e some FLASH_TIME depois.
static func spawn(parent: Node, kind: String, at: Vector3, radius: float, duration: float = 0.0) -> void:
	if duration > 0.0:
		_spawn_marker(parent, kind, at, radius, duration)
		return
	var fx := SkillFx.new()
	var disk := CylinderMesh.new()
	disk.top_radius = maxf(0.3, radius)
	disk.bottom_radius = maxf(0.3, radius)
	disk.height = 0.02
	fx.mesh = disk
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = COLORS.get(kind, Color.WHITE)
	c.a = 0.55
	mat.albedo_color = c
	fx.material_override = mat
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.position = at + Vector3(0, 0.05, 0)
	fx.scale = Vector3(0.3, 1, 0.3)
	parent.add_child(fx)
	var tween: Tween = fx.create_tween().set_parallel()
	tween.tween_property(fx, "scale", Vector3.ONE, TIME)
	tween.tween_property(mat, "albedo_color:a", 0.0, TIME)
	tween.chain().tween_callback(fx.queue_free)


static func _disk(r: float, color: Color) -> SkillFx:
	var fx := SkillFx.new()
	var disk := CylinderMesh.new()
	disk.top_radius = r
	disk.bottom_radius = r
	disk.height = 0.02
	fx.mesh = disk
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	fx.material_override = mat
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fx


static func _spawn_marker(parent: Node, kind: String, at: Vector3, radius: float, duration: float) -> void:
	var c: Color = COLORS.get(kind, Color.WHITE)
	var ring: SkillFx = _disk(radius, Color(c.r, c.g, c.b, 0.22))
	ring.position = at + Vector3(0, 0.04, 0)
	ring.set_meta("life", marker_life(duration))
	parent.add_child(ring)
	var fill: SkillFx = _disk(radius, Color(c.r, c.g, c.b, 0.35))
	fill.position = Vector3(0, 0.01, 0)
	fill.scale = Vector3(0.05, 1, 0.05)
	ring.add_child(fill)
	var fill_mat: StandardMaterial3D = fill.material_override
	var ring_mat: StandardMaterial3D = ring.material_override
	var tw: Tween = ring.create_tween()
	tw.tween_property(fill, "scale", Vector3.ONE, duration)  # enche no tempo do delay
	tw.tween_callback(func() -> void: fill_mat.albedo_color.a = 0.85)  # clarão no impacto
	tw.set_parallel(true)
	tw.tween_property(fill_mat, "albedo_color:a", 0.0, FLASH_TIME)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, FLASH_TIME)
	tw.set_parallel(false)
	tw.tween_callback(ring.queue_free)
