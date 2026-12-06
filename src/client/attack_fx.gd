class_name AttackFx
extends Node3D
## Animações visuais de ataque no cliente: arcos de corte, estocada de lança, cortes duplos
## de adagas, clarão de disparo/conjuração e faíscas de impacto. Só cosmético; as regras e o
## dano acontecem no servidor.

const WEAPON_STYLE: Dictionary = {
	"": &"blunt",
	"porrete": &"blunt",
	"espada_escudo": &"slash",
	"machado": &"cleave",
	"lanca": &"thrust",
	"adagas": &"dual_slash",
	"arco": &"shot",
	"besta": &"shot",
	"cajado": &"cast",
	"cajado_folha": &"cast",
	"livro": &"cast",
	"orbe": &"cast",
}

const WEAPON_COLOR: Dictionary = {
	"": Color(0.95, 0.9, 0.78),
	"porrete": Color(0.96, 0.84, 0.58),
	"espada_escudo": Color(0.95, 0.97, 1.0),
	"machado": Color(1.0, 0.74, 0.42),
	"lanca": Color(0.9, 0.96, 1.0),
	"adagas": Color(0.78, 0.96, 1.0),
	"arco": Color(0.96, 0.88, 0.65),
	"besta": Color(1.0, 0.82, 0.52),
	"cajado": Color(1.0, 0.65, 0.35),
	"cajado_folha": Color(0.75, 1.0, 0.68),
	"livro": Color(0.76, 0.55, 1.0),
	"orbe": Color(0.72, 0.88, 1.0),
}

const CLOSER_COLOR: Color = Color(1.0, 0.78, 0.32)
const CIRCUIT_COLOR: Color = Color(0.35, 0.9, 1.0)
const GRACE_COLOR: Color = Color(0.95, 0.92, 0.65)


## Estilo visual do ataque para um tipo de arma.
static func weapon_style(weapon_type: String) -> StringName:
	return WEAPON_STYLE.get(weapon_type, &"blunt")


## Duração da animação de golpe (s) conforme elo e fecho.
static func swing_duration(elo: int, is_closer: bool) -> float:
	if is_closer or elo >= 3:
		return 0.28
	return 0.20


## Cor base do efeito para a arma e flags da ação.
static func swing_color(weapon_type: String, is_closer: bool = false, is_circuit: bool = false, is_grace: bool = false) -> Color:
	if is_circuit:
		return CIRCUIT_COLOR
	if is_closer:
		return CLOSER_COLOR
	if is_grace and weapon_style(weapon_type) == &"cast":
		return WEAPON_COLOR.get(weapon_type, GRACE_COLOR)
	return WEAPON_COLOR.get(weapon_type, Color(0.95, 0.92, 0.85))


## Gera a animação de ataque na cena (arco de corte, estocada, disparo ou conjuração).
static func spawn_swing(
	parent: Node,
	origin: Vector3,
	aim: Vector3,
	weapon_type: String,
	elo: int = 1,
	is_closer: bool = false,
	is_circuit: bool = false,
	is_grace: bool = false,
	override_color: Color = Color(0, 0, 0, 0),
) -> AttackFx:
	if parent == null:
		return null
	var dir := Vector3(aim.x, 0.0, aim.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3(0.0, 0.0, 1.0)
	else:
		dir = dir.normalized()
	var fx := AttackFx.new()
	fx.position = origin + Vector3(0.0, 0.65, 0.0)
	fx.rotation.y = atan2(dir.x, dir.z)
	var style: StringName = weapon_style(weapon_type)
	var color: Color = override_color if override_color.a > 0.01 else swing_color(weapon_type, is_closer, is_circuit, is_grace)
	var pat: Dictionary = Combat.pattern(weapon_type)
	var reach: float = float(pat.get("range", 1.5))
	var arc_deg: float = float(pat.get("angle", 100.0))
	var dur: float = swing_duration(elo, is_closer)
	fx.set_meta("style", String(style))
	fx.set_meta("elo", 3 if is_closer else elo)
	fx.set_meta("duration", dur)
	parent.add_child(fx)

	match style:
		&"slash":
			fx._build_slash(reach, arc_deg, elo, is_closer, color, dur, 0.28)
		&"cleave":
			fx._build_slash(reach * 1.05, maxf(arc_deg, 130.0), elo, is_closer, color, dur * 1.15, 0.42)
		&"blunt":
			fx._build_slash(reach * 0.95, arc_deg, elo, is_closer, color, dur, 0.34)
			fx._add_tip_burst(Vector3(0.0, -0.1, reach * 0.72), color, 0.34 if is_closer else 0.22, dur)
		&"dual_slash":
			fx._build_dual_slash(reach, arc_deg, is_closer, color, dur)
		&"thrust":
			fx._build_thrust(reach, is_closer, color, dur)
		&"shot":
			fx._build_muzzle_flash(color, 0.16)
		&"cast":
			fx._build_cast_flash(color, is_closer or is_circuit, 0.24)
		_:
			fx._build_slash(reach, arc_deg, elo, is_closer, color, dur, 0.26)
	return fx


## Faíscas e anel breve de impacto ao confirmar um acerto (chamado em World._animate_hit).
static func spawn_hit_burst(parent: Node, pos: Vector3, weight: int = 0, is_strong: bool = false, color: Color = Color(1.0, 0.92, 0.7)) -> AttackFx:
	if parent == null:
		return null
	var fx := AttackFx.new()
	fx.position = pos + Vector3(0.0, 0.6, 0.0)
	fx.set_meta("style", "hit_burst")
	fx.set_meta("weight", weight)
	parent.add_child(fx)
	var count: int = 5 + weight * 2 + (3 if is_strong else 0)
	var radius: float = 0.28 + weight * 0.12 + (0.12 if is_strong else 0.0)
	var dur: float = 0.18 + weight * 0.04
	var c: Color = Color(1.0, 0.76, 0.32) if is_strong else color

	var ring := _ring_mesh(radius * 0.55, radius * 0.85, 16)
	var ring_node := _make_mesh_node(ring, Color(c.r, c.g, c.b, 0.75))
	ring_node.rotation.x = randf_range(-0.35, 0.35)
	ring_node.scale = Vector3(0.25, 1.0, 0.25)
	fx.add_child(ring_node)
	var tw: Tween = fx.create_tween().set_parallel()
	tw.tween_property(ring_node, "scale", Vector3(1.25, 1.0, 1.25), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(ring_node.material_override, "albedo_color:a", 0.0, dur)

	for i: int in count:
		var ang: float = TAU * float(i) / float(count) + randf_range(-0.25, 0.25)
		var elev: float = randf_range(-0.25, 0.45)
		var shard := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.045, 0.045, 0.14 + weight * 0.04)
		shard.mesh = bm
		var mat := _unshaded_mat(Color(c.r, c.g, c.b, 0.95))
		shard.material_override = mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var v := Vector3(cos(ang), elev, sin(ang)).normalized()
		shard.look_at_from_position(Vector3.ZERO, v, Vector3.UP)
		fx.add_child(shard)
		var dist: float = radius * randf_range(0.85, 1.45)
		tw.tween_property(shard, "position", v * dist, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(shard, "scale", Vector3(0.2, 0.2, 0.2), dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur)

	tw.chain().tween_callback(fx.queue_free)
	return fx


func _build_slash(reach: float, arc_deg: float, elo: int, is_closer: bool, color: Color, dur: float, width: float) -> void:
	var outer: float = clampf(reach * (1.12 if is_closer else 0.95), 0.9, 2.5)
	var inner: float = maxf(0.25, outer - width * (1.45 if is_closer else 1.0))
	var sweep: float = deg_to_rad(clampf(arc_deg * (1.18 if is_closer else 1.0), 75.0, 210.0))
	var flip_dir: float = -1.0 if (elo % 2 == 0 and not is_closer) else 1.0
	var mesh := _crescent_mesh(inner, outer, sweep, 14)
	var slash := _make_mesh_node(mesh, Color(color.r, color.g, color.b, 0.88))
	slash.rotation.z = deg_to_rad(14.0 * flip_dir)
	slash.rotation.y = -sweep * 0.35 * flip_dir
	slash.scale = Vector3(0.75, 1.0, 0.75)
	add_child(slash)

	var core := _make_mesh_node(_crescent_mesh(lerpf(inner, outer, 0.55), outer * 1.02, sweep * 0.82, 12), Color(1.0, 1.0, 1.0, 0.92))
	slash.add_child(core)

	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(slash, "rotation:y", sweep * 0.32 * flip_dir, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(slash, "scale", Vector3(1.12, 1.0, 1.12), dur * 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash.material_override, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.tween_property(core.material_override, "albedo_color:a", 0.0, dur * 0.8).set_ease(Tween.EASE_IN)

	if is_closer:
		var wave := _make_mesh_node(_ring_mesh(outer * 0.45, outer * 0.95, 18), Color(color.r, color.g, color.b, 0.65))
		wave.position = Vector3(0.0, -0.52, outer * 0.25)
		wave.scale = Vector3(0.35, 1.0, 0.35)
		add_child(wave)
		tw.tween_property(wave, "scale", Vector3(1.3, 1.0, 1.3), dur * 1.1).set_ease(Tween.EASE_OUT)
		tw.tween_property(wave.material_override, "albedo_color:a", 0.0, dur * 1.1)

	tw.chain().tween_callback(queue_free)


func _build_dual_slash(reach: float, arc_deg: float, is_closer: bool, color: Color, dur: float) -> void:
	var outer: float = clampf(reach * (1.1 if is_closer else 0.95), 0.85, 2.0)
	var inner: float = maxf(0.25, outer - 0.24)
	var sweep: float = deg_to_rad(clampf(arc_deg * 1.1, 75.0, 150.0))
	var tw: Tween = create_tween().set_parallel()
	for idx: int in 2:
		var side: float = 1.0 if idx == 0 else -1.0
		var slash := _make_mesh_node(_crescent_mesh(inner, outer, sweep, 10), Color(color.r, color.g, color.b, 0.85))
		slash.rotation.z = deg_to_rad(28.0 * side)
		slash.rotation.y = -sweep * 0.35 * side
		slash.position.y = 0.08 * side
		add_child(slash)
		var delay: float = 0.04 * idx
		tw.tween_property(slash, "rotation:y", sweep * 0.35 * side, dur).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		tw.tween_property(slash.material_override, "albedo_color:a", 0.0, dur).set_delay(delay)
	tw.chain().tween_callback(queue_free)


func _build_thrust(reach: float, is_closer: bool, color: Color, dur: float) -> void:
	var length: float = clampf(reach * (1.05 if is_closer else 0.9), 1.2, 2.8)
	var spear := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.01
	cone.bottom_radius = 0.16 if is_closer else 0.11
	cone.height = length
	cone.radial_segments = 8
	spear.mesh = cone
	spear.rotation.x = PI * 0.5
	spear.position = Vector3(0.0, 0.0, length * 0.22)
	spear.scale = Vector3(0.8, 0.35, 0.8)
	var mat := _unshaded_mat(Color(color.r, color.g, color.b, 0.9))
	spear.material_override = mat
	spear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spear)

	var ring := _make_mesh_node(_ring_mesh(0.14, 0.28 if is_closer else 0.22, 14), Color(1.0, 1.0, 1.0, 0.8))
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0.0, 0.0, 0.45)
	ring.scale = Vector3(0.4, 1.0, 0.4)
	add_child(ring)

	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(spear, "position:z", length * 0.58, dur * 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(spear, "scale", Vector3(1.15, 1.05, 1.15), dur * 0.5).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.tween_property(ring, "position:z", length * 0.8, dur * 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "scale", Vector3(1.4, 1.0, 1.4), dur * 0.8)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur * 0.85)
	tw.chain().tween_callback(queue_free)


func _build_muzzle_flash(color: Color, dur: float) -> void:
	var ring := _make_mesh_node(_ring_mesh(0.12, 0.28, 14), Color(color.r, color.g, color.b, 0.85))
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0.0, 0.05, 0.45)
	ring.scale = Vector3(0.35, 1.0, 0.35)
	add_child(ring)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(ring, "position:z", 0.9, dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "scale", Vector3(1.25, 1.0, 1.25), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(queue_free)


func _build_cast_flash(color: Color, heavy: bool, dur: float) -> void:
	var r: float = 0.52 if heavy else 0.38
	var sigil := _make_mesh_node(_ring_mesh(r * 0.55, r, 16), Color(color.r, color.g, color.b, 0.85))
	sigil.rotation.x = PI * 0.5
	sigil.position = Vector3(0.0, 0.05, 0.52)
	sigil.scale = Vector3(0.3, 1.0, 0.3)
	add_child(sigil)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(sigil, "scale", Vector3(1.2, 1.0, 1.2), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(sigil, "rotation:z", PI * 0.75, dur)
	tw.tween_property(sigil.material_override, "albedo_color:a", 0.0, dur)
	for i: int in 4:
		var ang: float = TAU * float(i) / 4.0
		var mote := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.045
		sp.height = 0.09
		mote.mesh = sp
		var m_mat := _unshaded_mat(Color(1.0, 1.0, 1.0, 0.9))
		mote.material_override = m_mat
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mote.position = Vector3(cos(ang) * 0.12, sin(ang) * 0.12 + 0.05, 0.45)
		add_child(mote)
		tw.tween_property(mote, "position", Vector3(cos(ang) * r * 1.15, sin(ang) * r * 1.15 + 0.05, 0.85), dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(m_mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(queue_free)


func _add_tip_burst(at: Vector3, color: Color, radius: float, dur: float) -> void:
	var burst := _make_mesh_node(_ring_mesh(radius * 0.3, radius, 14), Color(color.r, color.g, color.b, 0.75))
	burst.position = at
	burst.scale = Vector3(0.3, 1.0, 0.3)
	add_child(burst)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(burst, "scale", Vector3(1.3, 1.0, 1.3), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(burst.material_override, "albedo_color:a", 0.0, dur)


static func _unshaded_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


static func _make_mesh_node(mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _unshaded_mat(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Meia-lua afilada nas pontas no plano XZ, centrada em +Z.
static func _crescent_mesh(inner_r: float, outer_r: float, sweep_rad: float, segments: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	var half: float = sweep_rad * 0.5
	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(-half, half, t)
		var taper: float = sin(t * PI)  # afina nas pontas para formato de crescente
		var r_in: float = lerpf(outer_r, inner_r, taper)
		var s: float = sin(ang)
		var c: float = cos(ang)
		verts.append(Vector3(s * r_in, 0.0, c * r_in))
		verts.append(Vector3(s * outer_r, 0.0, c * outer_r))
	for i: int in segments:
		var a: int = i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Anel plano no plano XZ.
static func _ring_mesh(inner_r: float, outer_r: float, segments: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for i: int in range(segments + 1):
		var ang: float = TAU * float(i) / float(segments)
		var s: float = sin(ang)
		var c: float = cos(ang)
		verts.append(Vector3(s * inner_r, 0.0, c * inner_r))
		verts.append(Vector3(s * outer_r, 0.0, c * outer_r))
	for i: int in segments:
		var a: int = i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
