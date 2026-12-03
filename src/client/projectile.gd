class_name Projectile
extends MeshInstance3D
## Efeito visual de ataque à distância (flecha, magia). Não tem efeito de jogo:
## o dano já foi aplicado pelo servidor.

const COLORS: Dictionary = {
	GameClasses.Id.ARQUEIRO: Color(0.95, 0.85, 0.6),
	GameClasses.Id.MAGO: Color(1.0, 0.55, 0.2),
	GameClasses.Id.CURADOR: Color(1.0, 0.95, 0.55),
	GameClasses.Id.INVOCADOR: Color(0.7, 0.45, 1.0),
	GameClasses.Id.VAGANTE_GRACA: Color(0.75, 0.85, 1.0),
}


static func spawn(parent: Node, from: Vector3, to: Vector3, class_id: int, speed: float = 14.0) -> void:
	var p := Projectile.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	p.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COLORS.get(class_id, Color.WHITE)
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = from
	parent.add_child(p)
	var time: float = flight_time(from, to, speed)
	var tween: Tween = p.create_tween()
	tween.tween_property(p, "position", to, time)
	tween.tween_callback(p.queue_free)


## Duração do voo do projétil (o som de acerto espera por ela).
static func flight_time(from: Vector3, to: Vector3, speed: float = 14.0) -> float:
	return clampf(from.distance_to(to) / speed, 0.05, 1.0)
