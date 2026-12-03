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


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 10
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
