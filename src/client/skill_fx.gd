class_name SkillFx
extends MeshInstance3D
## Animações visuais de skills no cliente: marcadores de área com impacto dedicado
## (chuva de flechas, coluna de luz sagrada, descarga elétrica, esmagamento) e efeitos
## instantâneos/auras por família de skill (giro, cura, escudo arcano, teleporte, pacto,
## invocação, fôlego, rolamento, fúria, fogo, gelo, sombras). Só cosmético.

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
	# Skills adicionais (buffs, movimento, recuperação, golpes)
	"golpe_firme": Color(1.0, 0.84, 0.45), "rolamento": Color(0.86, 0.82, 0.72),
	"folego": Color(0.62, 0.96, 0.78), "alento": Color(0.68, 1.0, 0.78),
	"investida": Color(1.0, 0.78, 0.42), "grito_de_guerra": Color(0.62, 0.82, 1.0),
	"tiro_perfurante": Color(1.0, 0.92, 0.65), "recuo": Color(0.9, 0.85, 0.68),
	"escudo_arcano": Color(0.5, 0.72, 1.0), "bencao": Color(0.7, 1.0, 0.65),
	"purificar": Color(0.95, 1.0, 0.78), "espirito_lobo": Color(0.7, 0.52, 1.0),
	"drenar_vida": Color(0.88, 0.28, 0.48), "circuito_vaso": Color(0.35, 0.9, 1.0),
	"furia_do_urso": Color(1.0, 0.38, 0.22),
}

const STYLES: Dictionary = {
	"giro": &"whirlwind",
	"golpe_firme": &"shockwave",
	"golpe_esmagador": &"slam",
	"circuito_lamina": &"electric",
	"circuito_descarga": &"electric",
	"circuito_vaso": &"spiral",
	"folego": &"spiral",
	"rolamento": &"dash",
	"investida": &"dash",
	"recuo": &"dash",
	"cura": &"heal",
	"alento": &"heal",
	"purificar": &"heal",
	"regenera": &"heal",
	"bencao": &"heal",
	"escudo": &"dome",
	"escudo_arcano": &"dome",
	"defesa": &"warcry",
	"grito_de_guerra": &"warcry",
	"ataque": &"rage",
	"furia_do_urso": &"rage",
	"teleporte": &"rift",
	"pacto": &"pact",
	"invocar": &"summon",
	"espirito_lobo": &"summon",
	"chuva_de_flechas": &"arrows",
	"luz_sagrada": &"pillar",
	"bola_de_fogo": &"fireball",
	"raio_gelido": &"frost",
	"correntes_sombrias": &"shadow",
	"drenar_vida": &"shadow",
	"armadilha": &"trap",
	"centelha": &"electric",
	"tiro_perfurante": &"dash",
}

const TIME: float = 0.5
## Marcador de área (habilidades §3.4): some este tempo depois do impacto, com clarão.
const FLASH_TIME: float = 0.15


## Estilo de animação usado para um tipo de skill.
static func effect_style(kind: String) -> StringName:
	return STYLES.get(kind, &"shockwave")


## Vida do marcador de uma área com `delay` s: do lançamento até o impacto + o clarão.
static func marker_life(delay: float) -> float:
	return delay + FLASH_TIME


## Desenha o efeito. Com `duration` > 0 é um marcador de área: anel no raio exato, miolo
## que enche até o impacto em `duration`, animação de impacto da skill e some FLASH_TIME depois.
static func spawn(parent: Node, kind: String, at: Vector3, radius: float, duration: float = 0.0) -> void:
	if parent == null:
		return
	if duration > 0.0:
		_spawn_marker(parent, kind, at, radius, duration)
		return
	var r: float = maxf(0.35, radius)
	var c: Color = COLORS.get(kind, Color.WHITE)
	var style: StringName = effect_style(kind)
	var fx: SkillFx = _disk(r, Color(c.r, c.g, c.b, 0.5))
	fx.set_meta("style", String(style))
	fx.position = at + Vector3(0.0, 0.05, 0.0)
	fx.scale = Vector3(0.3, 1.0, 0.3)
	parent.add_child(fx)
	var mat: StandardMaterial3D = fx.material_override
	var life: float = TIME
	var tw: Tween = fx.create_tween().set_parallel()
	tw.tween_property(fx, "scale", Vector3.ONE, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, life)

	match style:
		&"whirlwind":
			_attach_whirlwind(fx, tw, r, c, 0.42)
		&"heal":
			_attach_rising_motes(fx, tw, r, c, 10, 2.0, 0.65)
			life = 0.65
		&"dome":
			_attach_shield_dome(fx, tw, maxf(r * 0.55, 0.85), c, 0.6)
			life = 0.6
		&"warcry":
			_attach_warcry_rings(fx, tw, r, c, 0.55)
			life = 0.55
		&"rage":
			_attach_rage_burst(fx, tw, maxf(r, 1.0), c, 0.6)
			life = 0.6
		&"rift":
			_attach_teleport_rift(fx, tw, maxf(r, 0.8), c, 0.45)
		&"pact":
			_attach_pact_surge(fx, tw, maxf(r, 0.9), c, 0.55)
			life = 0.55
		&"summon":
			_attach_summon_circle(fx, tw, maxf(r, 0.9), c, 0.65)
			life = 0.65
		&"spiral":
			_attach_spiral_recovery(fx, tw, maxf(r, 0.85), c, 0.55)
			life = 0.55
		&"dash":
			_attach_dash_puffs(fx, tw, maxf(r, 0.65), c, 0.35)
		&"fireball":
			_attach_fireball_explosion(fx, tw, r, c, 0.52)
			life = 0.52
		&"frost":
			_attach_frost_burst(fx, tw, r, c, 0.5)
		&"electric":
			_attach_electric_burst(fx, tw, r, c, 0.45)
		&"slam":
			_attach_slam_debris(fx, tw, r, c, 0.5)
		&"shadow":
			_attach_shadow_vortex(fx, tw, r, c, 0.55)
			life = 0.55
		&"trap":
			_attach_ring_pulse(fx, tw, r, c, 0.4)
		_:
			_attach_ring_pulse(fx, tw, r, c, 0.45)

	tw.chain().tween_callback(fx.queue_free)


static func _disk(r: float, color: Color) -> SkillFx:
	var fx := SkillFx.new()
	var disk := CylinderMesh.new()
	disk.top_radius = r
	disk.bottom_radius = r
	disk.height = 0.02
	fx.mesh = disk
	fx.material_override = _mat(color)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fx


static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


static func _mesh_child(parent: Node, mesh: Mesh, color: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _mat(color)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


static func _spawn_marker(parent: Node, kind: String, at: Vector3, radius: float, duration: float) -> void:
	var c: Color = COLORS.get(kind, Color.WHITE)
	var style: StringName = effect_style(kind)
	var ring: SkillFx = _disk(radius, Color(c.r, c.g, c.b, 0.22))
	ring.position = at + Vector3(0.0, 0.04, 0.0)
	ring.set_meta("life", marker_life(duration))
	ring.set_meta("style", String(style))
	parent.add_child(ring)

	var fill: SkillFx = _disk(radius, Color(c.r, c.g, c.b, 0.35))
	fill.position = Vector3(0.0, 0.01, 0.0)
	fill.scale = Vector3(0.05, 1.0, 0.05)
	ring.add_child(fill)

	# Anel fino na borda para melhorar leitura do raio exato
	var border := _mesh_child(ring, AttackFx._ring_mesh(maxf(0.05, radius - 0.09), radius, 24), Color(c.r, c.g, c.b, 0.72))
	border.position = Vector3(0.0, 0.02, 0.0)

	var fill_mat: StandardMaterial3D = fill.material_override
	var ring_mat: StandardMaterial3D = ring.material_override
	var border_mat: StandardMaterial3D = border.material_override

	# Animação de chegada/impacto específica da skill (filhos de `ring` para respeitar ciclo de vida)
	_attach_marker_impact(ring, style, radius, c, duration)

	var tw: Tween = ring.create_tween()
	tw.tween_property(fill, "scale", Vector3.ONE, duration)  # enche no tempo do delay
	tw.tween_callback(func() -> void: fill_mat.albedo_color.a = 0.85)  # clarão no impacto
	tw.set_parallel(true)
	tw.tween_property(fill_mat, "albedo_color:a", 0.0, FLASH_TIME)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, FLASH_TIME)
	tw.tween_property(border_mat, "albedo_color:a", 0.0, FLASH_TIME)
	tw.set_parallel(false)
	tw.tween_callback(ring.queue_free)


static func _attach_marker_impact(ring: Node3D, style: StringName, radius: float, c: Color, duration: float) -> void:
	match style:
		&"arrows":
			# Chuva de flechas descendo em rajada ao longo do delay até cravar no chão
			var count: int = 12
			var fall_time: float = clampf(duration * 0.45, 0.12, 0.26)
			for i: int in count:
				var ang: float = TAU * float(i) / float(count) + randf_range(-0.2, 0.2)
				var dist: float = radius * sqrt(randf_range(0.08, 0.92))
				var land := Vector3(cos(ang) * dist, 0.18, sin(ang) * dist)
				var start := land + Vector3(randf_range(-0.4, 0.4), 5.5, randf_range(-0.4, 0.4))
				var arrow_mesh := BoxMesh.new()
				arrow_mesh.size = Vector3(0.05, 0.65, 0.05)
				var arrow := _mesh_child(ring, arrow_mesh, Color(c.r, c.g, c.b, 0.0))
				arrow.position = start
				arrow.rotation = Vector3(randf_range(-0.12, 0.12), ang, randf_range(-0.12, 0.12))
				var delay_i: float = maxf(0.0, duration - fall_time) * float(i) / float(count)
				var atw: Tween = ring.create_tween()
				atw.tween_interval(delay_i)
				atw.tween_property(arrow.material_override, "albedo_color:a", 0.95, 0.04)
				atw.tween_property(arrow, "position", land, fall_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				atw.tween_property(arrow.material_override, "albedo_color:a", 0.0, FLASH_TIME)
		&"pillar":
			# Luz sagrada: coluna dourada descendo no instante do impacto
			var cyl := CylinderMesh.new()
			cyl.top_radius = radius * 0.78
			cyl.bottom_radius = radius * 0.92
			cyl.height = 6.5
			cyl.radial_segments = 18
			var beam := _mesh_child(ring, cyl, Color(1.0, 0.97, 0.72, 0.0))
			beam.position = Vector3(0.0, 3.25, 0.0)
			beam.scale = Vector3(0.25, 1.0, 0.25)
			var ptw: Tween = ring.create_tween()
			ptw.tween_interval(maxf(0.0, duration - 0.06))
			ptw.set_parallel(true)
			ptw.tween_property(beam.material_override, "albedo_color:a", 0.78, 0.06)
			ptw.tween_property(beam, "scale", Vector3(1.1, 1.0, 1.1), 0.08).set_ease(Tween.EASE_OUT)
			ptw.set_parallel(false)
			ptw.tween_property(beam.material_override, "albedo_color:a", 0.0, FLASH_TIME)
		&"electric":
			# Descarga: arcos elétricos radiais estourando no fim do delay
			var dtw: Tween = ring.create_tween()
			dtw.tween_interval(maxf(0.0, duration - 0.03))
			dtw.set_parallel(true)
			for i: int in 6:
				var ang: float = TAU * float(i) / 6.0
				var bolt_mesh := BoxMesh.new()
				bolt_mesh.size = Vector3(0.08, 0.08, radius * 0.95)
				var bolt := _mesh_child(ring, bolt_mesh, Color(0.6, 0.96, 1.0, 0.0))
				bolt.position = Vector3(sin(ang) * radius * 0.45, 0.35, cos(ang) * radius * 0.45)
				bolt.rotation.y = ang
				dtw.tween_property(bolt.material_override, "albedo_color:a", 0.95, 0.03)
				dtw.tween_property(bolt, "scale", Vector3(1.4, 2.2, 1.15), FLASH_TIME)
				dtw.tween_property(bolt.material_override, "albedo_color:a", 0.0, FLASH_TIME).set_delay(0.03)
		&"slam":
			# Golpe esmagador: cacos subindo no fim do preparo
			var stw: Tween = ring.create_tween()
			stw.tween_interval(maxf(0.0, duration - 0.02))
			stw.set_parallel(true)
			for i: int in 6:
				var ang: float = TAU * float(i) / 6.0
				var rock_mesh := BoxMesh.new()
				rock_mesh.size = Vector3(0.14, 0.14, 0.14)
				var rock := _mesh_child(ring, rock_mesh, Color(c.r, c.g, c.b, 0.0))
				rock.position = Vector3(cos(ang) * radius * 0.3, 0.1, sin(ang) * radius * 0.3)
				stw.tween_property(rock.material_override, "albedo_color:a", 0.9, 0.02)
				stw.tween_property(rock, "position", Vector3(cos(ang) * radius * 0.95, 0.65, sin(ang) * radius * 0.95), FLASH_TIME).set_ease(Tween.EASE_OUT)
				stw.tween_property(rock.material_override, "albedo_color:a", 0.0, FLASH_TIME).set_delay(0.02)


# --- Efeitos instantâneos por família -----------------------------------------

static func _attach_whirlwind(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 2:
		var blade := _mesh_child(fx, AttackFx._crescent_mesh(r * 0.42, r * 1.05, PI * 1.35, 18), Color(c.r, c.g, c.b, 0.85))
		blade.position = Vector3(0.0, 0.5 + i * 0.18, 0.0)
		blade.rotation.y = i * PI
		tw.tween_property(blade, "rotation:y", blade.rotation.y + TAU * 1.35, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(blade.material_override, "albedo_color:a", 0.0, dur)


static func _attach_rising_motes(fx: Node3D, tw: Tween, r: float, c: Color, count: int, height: float, dur: float) -> void:
	var halo := _mesh_child(fx, AttackFx._ring_mesh(r * 0.72, r * 0.95, 22), Color(c.r, c.g, c.b, 0.75))
	halo.position = Vector3(0.0, 0.12, 0.0)
	tw.tween_property(halo, "position:y", height * 0.65, dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo.material_override, "albedo_color:a", 0.0, dur)
	for i: int in count:
		var ang: float = TAU * float(i) / float(count)
		var rad: float = minf(r, 1.8) * randf_range(0.25, 0.85)
		var sp := SphereMesh.new()
		sp.radius = 0.06
		sp.height = 0.12
		var mote := _mesh_child(fx, sp, Color(minf(1.0, c.r + 0.2), minf(1.0, c.g + 0.2), minf(1.0, c.b + 0.2), 0.9))
		mote.position = Vector3(cos(ang) * rad, 0.15, sin(ang) * rad)
		var end_ang: float = ang + 1.1
		tw.tween_property(mote, "position", Vector3(cos(end_ang) * rad * 0.85, height * randf_range(0.7, 1.1), sin(end_ang) * rad * 0.85), dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(mote.material_override, "albedo_color:a", 0.0, dur)


static func _attach_shield_dome(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = r
	dome_mesh.height = r * 1.9
	dome_mesh.radial_segments = 16
	dome_mesh.rings = 8
	var dome := _mesh_child(fx, dome_mesh, Color(c.r, c.g, c.b, 0.42))
	dome.position = Vector3(0.0, r * 0.85, 0.0)
	dome.scale = Vector3(0.35, 0.35, 0.35)
	tw.tween_property(dome, "scale", Vector3(1.12, 1.12, 1.12), dur * 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(dome.material_override, "albedo_color:a", 0.0, dur)

	var band := _mesh_child(fx, AttackFx._ring_mesh(r * 0.9, r * 1.08, 18), Color(0.85, 0.94, 1.0, 0.8))
	band.position = Vector3(0.0, r * 0.85, 0.0)
	band.rotation.x = 0.35
	tw.tween_property(band, "rotation:y", TAU, dur)
	tw.tween_property(band.material_override, "albedo_color:a", 0.0, dur)


static func _attach_warcry_rings(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 2:
		var ring := _mesh_child(fx, AttackFx._ring_mesh(r * 0.65, r * 0.9, 22), Color(c.r, c.g, c.b, 0.78))
		ring.position = Vector3(0.0, 0.45 + i * 0.35, 0.0)
		ring.scale = Vector3(0.25, 1.0, 0.25)
		var delay: float = i * 0.08
		tw.tween_property(ring, "scale", Vector3(1.18, 1.0, 1.18), dur - delay).set_delay(delay).set_ease(Tween.EASE_OUT)
		tw.tween_property(ring, "position:y", 1.1 + i * 0.4, dur - delay).set_delay(delay)
		tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur - delay).set_delay(delay)


static func _attach_rage_burst(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 8:
		var ang: float = TAU * float(i) / 8.0
		var flame_mesh := CylinderMesh.new()
		flame_mesh.top_radius = 0.01
		flame_mesh.bottom_radius = 0.11
		flame_mesh.height = 0.55
		flame_mesh.radial_segments = 6
		var flame := _mesh_child(fx, flame_mesh, Color(c.r, c.g, c.b, 0.88))
		flame.position = Vector3(cos(ang) * r * 0.45, 0.25, sin(ang) * r * 0.45)
		tw.tween_property(flame, "position", Vector3(cos(ang) * r * 0.85, 1.65, sin(ang) * r * 0.85), dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(flame, "scale", Vector3(0.3, 1.5, 0.3), dur)
		tw.tween_property(flame.material_override, "albedo_color:a", 0.0, dur)


static func _attach_teleport_rift(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = r * 0.45
	col_mesh.bottom_radius = r * 0.65
	col_mesh.height = 2.6
	col_mesh.radial_segments = 14
	var col := _mesh_child(fx, col_mesh, Color(c.r, c.g, c.b, 0.68))
	col.position = Vector3(0.0, 1.3, 0.0)
	tw.tween_property(col, "scale", Vector3(0.12, 1.35, 0.12), dur).set_ease(Tween.EASE_IN)
	tw.tween_property(col.material_override, "albedo_color:a", 0.0, dur)
	_attach_rising_motes(fx, tw, r, c, 6, 2.2, dur)


static func _attach_pact_surge(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var outer := _mesh_child(fx, AttackFx._ring_mesh(r * 0.75, r, 18), Color(c.r, c.g, c.b, 0.85))
	outer.position = Vector3(0.0, 0.12, 0.0)
	outer.scale = Vector3(1.25, 1.0, 1.25)
	tw.tween_property(outer, "scale", Vector3(0.2, 1.0, 0.2), dur * 0.7).set_ease(Tween.EASE_IN)
	tw.tween_property(outer.material_override, "albedo_color:a", 0.0, dur)

	var mana_col := CylinderMesh.new()
	mana_col.top_radius = 0.25
	mana_col.bottom_radius = 0.42
	mana_col.height = 2.2
	mana_col.radial_segments = 12
	var col := _mesh_child(fx, mana_col, Color(0.42, 0.68, 1.0, 0.65))
	col.position = Vector3(0.0, 1.1, 0.0)
	col.scale = Vector3(0.3, 0.2, 0.3)
	tw.tween_property(col, "scale", Vector3(1.0, 1.2, 1.0), dur * 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(col.material_override, "albedo_color:a", 0.0, dur)


static func _attach_summon_circle(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var sigil := _mesh_child(fx, AttackFx._ring_mesh(r * 0.7, r, 16), Color(c.r, c.g, c.b, 0.85))
	sigil.position = Vector3(0.0, 0.08, 0.0)
	tw.tween_property(sigil, "rotation:y", PI * 1.5, dur)
	tw.tween_property(sigil.material_override, "albedo_color:a", 0.0, dur)
	_attach_rising_motes(fx, tw, r, c, 8, 1.8, dur)


static func _attach_spiral_recovery(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 2:
		var ring := _mesh_child(fx, AttackFx._ring_mesh(r * 0.5, r * 0.72, 18), Color(c.r, c.g, c.b, 0.78))
		ring.position = Vector3(0.0, 0.15 + i * 0.25, 0.0)
		ring.rotation.x = 0.22 * (1.0 if i == 0 else -1.0)
		tw.tween_property(ring, "position:y", 1.75 + i * 0.25, dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(ring, "rotation:y", TAU, dur)
		tw.tween_property(ring, "scale", Vector3(0.65, 1.0, 0.65), dur)
		tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur)


static func _attach_dash_puffs(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 5:
		var ang: float = TAU * float(i) / 5.0
		var sp := SphereMesh.new()
		sp.radius = 0.14
		sp.height = 0.22
		var puff := _mesh_child(fx, sp, Color(c.r, c.g, c.b, 0.65))
		puff.position = Vector3(cos(ang) * 0.2, 0.18, sin(ang) * 0.2)
		tw.tween_property(puff, "position", Vector3(cos(ang) * r * 0.9, 0.45, sin(ang) * r * 0.9), dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "scale", Vector3(1.5, 1.5, 1.5), dur)
		tw.tween_property(puff.material_override, "albedo_color:a", 0.0, dur)


static func _attach_fireball_explosion(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var core_mesh := SphereMesh.new()
	core_mesh.radius = r * 0.6
	core_mesh.height = r * 1.2
	var core := _mesh_child(fx, core_mesh, Color(1.0, 0.72, 0.22, 0.75))
	core.position = Vector3(0.0, 0.45, 0.0)
	core.scale = Vector3(0.25, 0.25, 0.25)
	tw.tween_property(core, "scale", Vector3(1.25, 1.05, 1.25), dur * 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(core.material_override, "albedo_color:a", 0.0, dur)
	_attach_rage_burst(fx, tw, r, c, dur)


static func _attach_frost_burst(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 6:
		var ang: float = TAU * float(i) / 6.0
		var spike_mesh := CylinderMesh.new()
		spike_mesh.top_radius = 0.01
		spike_mesh.bottom_radius = 0.1
		spike_mesh.height = 0.65
		spike_mesh.radial_segments = 5
		var spike := _mesh_child(fx, spike_mesh, Color(c.r, c.g, c.b, 0.88))
		spike.position = Vector3(cos(ang) * r * 0.35, 0.25, sin(ang) * r * 0.35)
		spike.rotation = Vector3(sin(ang) * 0.35, 0.0, -cos(ang) * 0.35)
		spike.scale = Vector3(0.3, 0.2, 0.3)
		tw.tween_property(spike, "scale", Vector3(1.0, 1.2, 1.0), dur * 0.45).set_ease(Tween.EASE_OUT)
		tw.tween_property(spike.material_override, "albedo_color:a", 0.0, dur)


static func _attach_electric_burst(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	for i: int in 6:
		var ang: float = TAU * float(i) / 6.0 + 0.2
		var bolt_mesh := BoxMesh.new()
		bolt_mesh.size = Vector3(0.07, 0.07, r * 0.9)
		var bolt := _mesh_child(fx, bolt_mesh, Color(c.r, c.g, c.b, 0.92))
		bolt.position = Vector3(sin(ang) * r * 0.45, 0.5, cos(ang) * r * 0.45)
		bolt.rotation.y = ang
		bolt.rotation.x = randf_range(-0.2, 0.2)
		tw.tween_property(bolt, "scale", Vector3(1.5, 2.0, 1.2), dur * 0.5).set_ease(Tween.EASE_OUT)
		tw.tween_property(bolt.material_override, "albedo_color:a", 0.0, dur)


static func _attach_slam_debris(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	_attach_ring_pulse(fx, tw, r, c, dur)
	for i: int in 6:
		var ang: float = TAU * float(i) / 6.0
		var rock_mesh := BoxMesh.new()
		rock_mesh.size = Vector3(0.14, 0.14, 0.14)
		var rock := _mesh_child(fx, rock_mesh, Color(c.r, c.g, c.b, 0.9))
		rock.position = Vector3(cos(ang) * r * 0.25, 0.12, sin(ang) * r * 0.25)
		tw.tween_property(rock, "position", Vector3(cos(ang) * r * 0.95, 0.85, sin(ang) * r * 0.95), dur).set_ease(Tween.EASE_OUT)
		tw.tween_property(rock, "rotation", Vector3(2.0, 2.5, 1.5), dur)
		tw.tween_property(rock.material_override, "albedo_color:a", 0.0, dur)


static func _attach_shadow_vortex(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var ring := _mesh_child(fx, AttackFx._ring_mesh(r * 0.55, r * 0.95, 18), Color(c.r, c.g, c.b, 0.82))
	ring.position = Vector3(0.0, 0.25, 0.0)
	tw.tween_property(ring, "rotation:y", -TAU * 1.2, dur)
	tw.tween_property(ring, "position:y", 1.0, dur)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur)
	_attach_rising_motes(fx, tw, r * 0.8, c, 6, 1.4, dur)


static func _attach_ring_pulse(fx: Node3D, tw: Tween, r: float, c: Color, dur: float) -> void:
	var ring := _mesh_child(fx, AttackFx._ring_mesh(r * 0.65, r, 20), Color(c.r, c.g, c.b, 0.8))
	ring.position = Vector3(0.0, 0.12, 0.0)
	ring.scale = Vector3(0.35, 1.0, 0.35)
	tw.tween_property(ring, "scale", Vector3(1.2, 1.0, 1.2), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, dur)
