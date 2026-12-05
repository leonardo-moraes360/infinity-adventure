class_name Props3D
extends RefCounted
## Props pequenos em geometria com texturas de pixel art: barril, caixote, lenha, varal,
## toco, pedra e cerca. Só decoração: não entram na colisão do servidor, então ficam
## encostados em casas, na beira dos paredões ou espalhados em pouca quantidade.

const CLOTH_COLORS: Array[Color] = [Color("#a8433a"), Color("#e8e0c8"), Color("#3f5f8a"), Color("#c9a04a")]


static func barrel() -> Node3D:
	var root := Node3D.new()
	root.name = "Barril"
	var body := _mesh(_cylinder(0.19, 0.22, 0.5), PixelTextures.material("madeira", Color(1.15, 1.0, 0.85)))
	body.position.y = 0.25
	root.add_child(body)
	for y: float in [0.1, 0.4]:
		var ring := _mesh(_cylinder(0.215, 0.215, 0.04), _flat(Color("#2b2622")))
		ring.position.y = y
		root.add_child(ring)
	return root


static func crate(size: float = 0.42) -> Node3D:
	var box := _mesh(_box(Vector3.ONE * size), PixelTextures.material("madeira", Color(1.35, 1.2, 0.95)))
	box.name = "Caixote"
	box.position.y = size * 0.5
	var root := Node3D.new()
	root.add_child(box)
	return root


static func woodpile() -> Node3D:
	var root := Node3D.new()
	root.name = "Lenha"
	var mat: Material = PixelTextures.material("madeira", Color(1.3, 1.05, 0.8))
	for row: int in 3:
		for i: int in 4 - row:
			var log := _mesh(_cylinder(0.07, 0.07, 0.7), mat)
			log.rotation.x = PI / 2.0
			log.position = Vector3(-0.21 + i * 0.14 + row * 0.07, 0.07 + row * 0.12, 0)
			root.add_child(log)
	return root


## Varal entre dois postes, com roupas de cores sorteadas por `seed_`.
static func clothesline(seed_: int, length: float = 1.4) -> Node3D:
	var root := Node3D.new()
	root.name = "Varal"
	var wood: Material = PixelTextures.material("madeira")
	for x: float in [-length * 0.5, length * 0.5]:
		var post := _mesh(_box(Vector3(0.07, 1.1, 0.07)), wood)
		post.position = Vector3(x, 0.55, 0)
		root.add_child(post)
	var rope := _mesh(_box(Vector3(length, 0.02, 0.02)), _flat(Color("#d8cfb0")))
	rope.position.y = 1.02
	root.add_child(rope)
	var n: int = 3
	for i: int in n:
		var cloth := _mesh(_box(Vector3(0.26, 0.38, 0.02)), _flat(CLOTH_COLORS[(seed_ + i) % CLOTH_COLORS.size()]))
		cloth.position = Vector3(-length * 0.5 + (i + 0.5) * length / n, 0.82, 0)
		root.add_child(cloth)
	return root


static func stump() -> Node3D:
	var root := Node3D.new()
	root.name = "Toco"
	var trunk := _mesh(_cylinder(0.2, 0.25, 0.24), PixelTextures.material("madeira"))
	trunk.position.y = 0.12
	root.add_child(trunk)
	var top := _mesh(_cylinder(0.19, 0.19, 0.02), _flat(Color("#b89a66")))
	top.position.y = 0.245
	root.add_child(top)
	return root


static func rock(size: float) -> Node3D:
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 1.1
	mesh.radial_segments = 7
	mesh.rings = 3
	var r := _mesh(mesh, _flat(Color("#6f6a60")))
	r.name = "Pedra"
	r.position.y = size * 0.25
	var root := Node3D.new()
	root.add_child(r)
	return root


## Poço da Praça (CON-12): alvenaria de pedra em anel oco, água interna, sarilho de madeira
## com corda/balde, cobertura de telha duas águas e runa ciano da Graça na fachada (+Z).
static func well() -> Node3D:
	var root := Node3D.new()
	root.name = "PocoDaPraca"
	var stone: Material = PixelTextures.material("pedra")
	var stone_cap: Material = PixelTextures.material("pedra", Color(1.08, 1.06, 1.02))
	var wood: Material = PixelTextures.material("madeira")
	var wood_dark: Material = PixelTextures.material("madeira", Color(0.78, 0.72, 0.66))
	var roof: Material = PixelTextures.material("telha")
	var iron: Material = _flat(Color("#3e444e"))
	var brass: Material = _flat(Color("#c4a252"))
	var rope_mat: Material = _flat(Color("#c8b48a"))

	# 1. Plinto octogonal assentado no calçamento da praça
	var plinth := _mesh(_cylinder(0.60, 0.65, 0.12, 8), stone)
	plinth.position.y = 0.06
	root.add_child(plinth)

	# 2. Muro de alvenaria em 8 blocos formando poço oco real + borda saliente
	var segs: int = 8
	var wall_r: float = 0.44
	var wall_w: float = 0.38
	var wall_d: float = 0.14
	for i: int in segs:
		var ang: float = (TAU * float(i)) / float(segs)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var seg := _mesh(_box(Vector3(wall_w, 0.62, wall_d)), stone)
		seg.position = dir * wall_r + Vector3(0.0, 0.41, 0.0)
		seg.rotation.y = ang
		root.add_child(seg)
		var cap := _mesh(_box(Vector3(wall_w + 0.05, 0.09, wall_d + 0.05)), stone_cap)
		cap.position = dir * (wall_r + 0.015) + Vector3(0.0, 0.765, 0.0)
		cap.rotation.y = ang
		root.add_child(cap)

	# 3. Espelho d'água escuro no interior + anel suave de reflexo da Graça
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color("#24425a")
	water_mat.roughness = 0.25
	water_mat.metallic = 0.15
	var water := _mesh(_cylinder(0.39, 0.39, 0.04, 12), water_mat)
	water.position.y = 0.50
	root.add_child(water)

	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.albedo_color = Color("#4cc0c0")
	ripple_mat.emission_enabled = true
	ripple_mat.emission = Color("#2fb8b4")
	ripple_mat.emission_energy_multiplier = 0.65
	var ripple_mesh := TorusMesh.new()
	ripple_mesh.inner_radius = 0.16
	ripple_mesh.outer_radius = 0.20
	var ripple := _mesh(ripple_mesh, ripple_mat)
	ripple.position.y = 0.525
	ripple.scale = Vector3(1.0, 0.15, 1.0)
	root.add_child(ripple)

	# 4. Runa da Graça gravada em pedra/latão na fachada (+Z)
	var plaque_z: float = wall_r + wall_d * 0.5 + 0.015
	var bezel := _mesh(_box(Vector3(0.24, 0.30, 0.035)), brass)
	bezel.position = Vector3(0.0, 0.42, plaque_z)
	root.add_child(bezel)
	var inset := _mesh(_box(Vector3(0.19, 0.25, 0.025)), _flat(Color("#262832")))
	inset.position = Vector3(0.0, 0.42, plaque_z + 0.012)
	root.add_child(inset)

	var grace_mat := StandardMaterial3D.new()
	grace_mat.albedo_color = Color("#7ef0e0")
	grace_mat.emission_enabled = true
	grace_mat.emission = Color("#2fb8b4")
	grace_mat.emission_energy_multiplier = 1.65
	# Glifo vertical da Graça + losango/chevrão central
	var r_v := _mesh(_box(Vector3(0.032, 0.18, 0.02)), grace_mat)
	r_v.position = Vector3(0.0, 0.42, plaque_z + 0.024)
	root.add_child(r_v)
	var r_d := _mesh(_box(Vector3(0.085, 0.085, 0.02)), grace_mat)
	r_d.position = Vector3(0.0, 0.44, plaque_z + 0.026)
	r_d.rotation.z = PI / 4.0
	root.add_child(r_d)
	var r_b := _mesh(_box(Vector3(0.11, 0.024, 0.02)), grace_mat)
	r_b.position = Vector3(0.0, 0.36, plaque_z + 0.024)
	root.add_child(r_b)

	var rune_glow := OmniLight3D.new()
	rune_glow.name = "LuzRunaGraca"
	rune_glow.light_color = Color("#7ef0e0")
	rune_glow.light_energy = 0.45
	rune_glow.omni_range = 1.65
	rune_glow.position = Vector3(0.0, 0.56, plaque_z + 0.18)
	root.add_child(rune_glow)

	# 5. Pilares laterais de madeira, mãos-francesas, sarilho, corda, manivela e balde
	var post_x: float = 0.46
	var post_h: float = 1.12
	for s: float in [-1.0, 1.0]:
		var post := _mesh(_box(Vector3(0.095, post_h, 0.095)), wood)
		post.position = Vector3(s * post_x, 0.72 + post_h * 0.5, 0.0)
		root.add_child(post)
		var brace := _mesh(_box(Vector3(0.06, 0.28, 0.06)), wood_dark)
		brace.position = Vector3(s * (post_x - 0.09), 1.66, 0.0)
		brace.rotation.z = s * 0.75
		root.add_child(brace)

	var cross := _mesh(_box(Vector3(post_x * 2.0 + 0.16, 0.08, 0.09)), wood_dark)
	cross.position = Vector3(0.0, 1.80, 0.0)
	root.add_child(cross)

	# Sarilho (eixo + tambor com corda enrolada + manivela de ferro)
	var drum := _mesh(_cylinder(0.055, 0.055, post_x * 2.0 - 0.06, 8), wood_dark)
	drum.rotation.z = PI / 2.0
	drum.position = Vector3(0.0, 1.28, 0.0)
	root.add_child(drum)
	var coil := _mesh(_cylinder(0.072, 0.072, 0.24, 8), rope_mat)
	coil.rotation.z = PI / 2.0
	coil.position = Vector3(0.0, 1.28, 0.0)
	root.add_child(coil)
	var crank_arm := _mesh(_box(Vector3(0.03, 0.18, 0.03)), iron)
	crank_arm.position = Vector3(post_x + 0.08, 1.22, 0.0)
	root.add_child(crank_arm)
	var crank_pin := _mesh(_cylinder(0.022, 0.022, 0.12, 6), wood)
	crank_pin.rotation.z = PI / 2.0
	crank_pin.position = Vector3(post_x + 0.14, 1.15, 0.0)
	root.add_child(crank_pin)

	# Corda esticada + balde suspenso acima do poço
	var rope := _mesh(_cylinder(0.014, 0.014, 0.36, 6), rope_mat)
	rope.position = Vector3(0.0, 1.10, 0.0)
	root.add_child(rope)
	var bucket := _mesh(_cylinder(0.115, 0.09, 0.18, 8), wood)
	bucket.position = Vector3(0.0, 0.90, 0.0)
	root.add_child(bucket)
	var band := _mesh(_cylinder(0.112, 0.106, 0.025, 8), iron)
	band.position = Vector3(0.0, 0.95, 0.0)
	root.add_child(band)

	# 6. Cobertura duas águas com telhas e empenas de madeira
	var roof_w: float = 1.24
	var roof_d: float = 1.06
	var rise: float = 0.42
	var slope: float = atan2(rise, roof_w * 0.5)
	var panel_len: float = sqrt(rise * rise + roof_w * roof_w * 0.25) + 0.16
	var eaves_y: float = 1.80
	for s: float in [-1.0, 1.0]:
		var panel := _mesh(_box(Vector3(panel_len, 0.08, roof_d)), roof)
		panel.position = Vector3(s * roof_w * 0.25, eaves_y + rise * 0.5 + 0.02, 0.0)
		panel.rotation.z = -s * slope
		root.add_child(panel)
	var ridge := _mesh(_box(Vector3(0.09, 0.08, roof_d + 0.06)), wood_dark)
	ridge.position = Vector3(0.0, eaves_y + rise + 0.05, 0.0)
	root.add_child(ridge)
	var gable_mesh := PrismMesh.new()
	gable_mesh.size = Vector3(roof_w - 0.14, rise - 0.04, roof_d - 0.18)
	var gable := _mesh(gable_mesh, wood_dark)
	gable.position = Vector3(0.0, eaves_y + rise * 0.5 - 0.02, 0.0)
	root.add_child(gable)

	return root


## Trecho de cerca de 1 unidade ao longo de X local, com dois postes e duas tábuas.
static func fence_mesh_parts() -> Array[Mesh]:
	var post := _box(Vector3(0.08, 0.6, 0.08))
	var rail := _box(Vector3(1.0, 0.07, 0.04))
	return [post, rail]


static func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cylinder(top: float, bottom: float, height: float, radial: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = radial
	c.rings = 1
	return c


static var _flats: Dictionary = {}


static func _flat(color: Color) -> StandardMaterial3D:
	if _flats.has(color):
		return _flats[color]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	_flats[color] = m
	return m
