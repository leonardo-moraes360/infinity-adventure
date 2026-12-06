class_name Projectile
extends MeshInstance3D
## Efeito visual de ataque à distância e projéteis de skill (flecha, bola de fogo,
## raio gélido, correntes sombrias, drenar vida, centelha). Só cosmético: o dano já
## foi simulado no servidor.

const COLORS: Dictionary = {
	GameClasses.Id.ARQUEIRO: Color(0.95, 0.85, 0.6),
	GameClasses.Id.MAGO: Color(1.0, 0.55, 0.2),
	GameClasses.Id.CURADOR: Color(1.0, 0.95, 0.55),
	GameClasses.Id.INVOCADOR: Color(0.7, 0.45, 1.0),
	GameClasses.Id.VAGANTE_GRACA: Color(0.75, 0.85, 1.0),
}

const SKILL_COLORS: Dictionary = {
	"centelha": Color(1.0, 0.92, 0.62),
	"tiro_perfurante": Color(1.0, 0.92, 0.65),
	"bola_de_fogo": Color(1.0, 0.46, 0.16),
	"raio_gelido": Color(0.55, 0.88, 1.0),
	"correntes_sombrias": Color(0.58, 0.34, 0.82),
	"drenar_vida": Color(0.88, 0.24, 0.45),
}


static func spawn(parent: Node, from: Vector3, to: Vector3, class_id: int, speed: float = 14.0, skill_id: String = "") -> void:
	if parent == null:
		return
	var p := Projectile.new()
	var color: Color = SKILL_COLORS.get(skill_id, COLORS.get(class_id, Color.WHITE))
	var is_arrow: bool = skill_id == "tiro_perfurante" or (skill_id == "" and class_id == GameClasses.Id.ARQUEIRO)
	var is_heavy: bool = skill_id in ["bola_de_fogo", "tiro_perfurante", "correntes_sombrias", "drenar_vida"]

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = from

	if is_arrow:
		var shaft := BoxMesh.new()
		shaft.size = Vector3(0.055, 0.055, 0.55 if skill_id == "tiro_perfurante" else 0.42)
		p.mesh = shaft
	elif skill_id == "raio_gelido":
		var shard := CylinderMesh.new()
		shard.top_radius = 0.01
		shard.bottom_radius = 0.08
		shard.height = 0.46
		shard.radial_segments = 6
		p.mesh = shard
	else:
		var sphere := SphereMesh.new()
		var r: float = 0.16 if skill_id == "bola_de_fogo" else (0.12 if is_heavy else 0.09)
		sphere.radius = r
		sphere.height = r * 2.0
		p.mesh = sphere

	# Cauda luminosa alinhada ao voo
	var tail := MeshInstance3D.new()
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.04 if is_arrow else 0.09, 0.04 if is_arrow else 0.09, 0.55 if is_heavy else 0.34)
	tail.mesh = tail_mesh
	var tail_mat := StandardMaterial3D.new()
	tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tail_mat.albedo_color = Color(color.r, color.g, color.b, 0.48)
	tail.material_override = tail_mat
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.position = Vector3(0.0, 0.0, 0.25 if is_heavy else 0.18)
	p.add_child(tail)

	if skill_id == "bola_de_fogo":
		var halo := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.24
		hs.height = 0.48
		halo.mesh = hs
		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.albedo_color = Color(1.0, 0.78, 0.28, 0.38)
		halo.material_override = hmat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(halo)

	parent.add_child(p)
	var delta_v: Vector3 = to - from
	if delta_v.length_squared() > 0.0001:
		p.look_at(to, Vector3.UP)
		if skill_id == "raio_gelido":
			p.rotate_object_local(Vector3.RIGHT, -PI * 0.5)

	var time: float = flight_time(from, to, speed)
	var tween: Tween = p.create_tween()
	tween.tween_property(p, "position", to, time)
	tween.tween_callback(func() -> void:
		if is_instance_valid(parent):
			if skill_id == "bola_de_fogo":
				SkillFx.spawn(parent, "bola_de_fogo", Vector3(to.x, from.y - 0.55, to.z), 1.6)
			elif skill_id == "raio_gelido":
				SkillFx.spawn(parent, "raio_gelido", Vector3(to.x, from.y - 0.55, to.z), 0.9)
			elif skill_id == "correntes_sombrias":
				SkillFx.spawn(parent, "correntes_sombrias", Vector3(to.x, from.y - 0.55, to.z), 0.85)
			elif skill_id == "drenar_vida":
				SkillFx.spawn(parent, "drenar_vida", Vector3(to.x, from.y - 0.55, to.z), 0.85)
			elif skill_id == "centelha":
				AttackFx.spawn_hit_burst(parent, to - Vector3(0.0, 0.4, 0.0), 0, false, color)
		p.queue_free())


## Duração do voo do projétil (o som de acerto espera por ela).
static func flight_time(from: Vector3, to: Vector3, speed: float = 14.0) -> float:
	return clampf(from.distance_to(to) / speed, 0.05, 1.0)
