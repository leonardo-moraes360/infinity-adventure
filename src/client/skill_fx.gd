class_name SkillFx
extends MeshInstance3D
## Efeito visual simples de skill no cliente: um disco no chão que cresce e some.
## Só desenho; o efeito de jogo já foi decidido no servidor.

const COLORS: Dictionary = {
	"giro": Color(1.0, 0.85, 0.5), "defesa": Color(0.6, 0.8, 1.0), "escudo": Color(0.5, 0.7, 1.0),
	"regenera": Color(0.6, 1.0, 0.6), "ataque": Color(1.0, 0.45, 0.3), "chuva_de_flechas": Color(0.95, 0.85, 0.6),
	"luz_sagrada": Color(1.0, 0.95, 0.6), "teleporte": Color(0.75, 0.55, 1.0), "cura": Color(0.6, 1.0, 0.7),
	"pacto": Color(0.8, 0.2, 0.35), "invocar": Color(0.7, 0.5, 1.0),
}
const TIME: float = 0.5


static func spawn(parent: Node, kind: String, at: Vector3, radius: float) -> void:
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
