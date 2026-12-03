class_name House3D
extends RefCounted
## Casa em geometria (2×2 tiles): base de pedra, paredes de reboco com enxaimel, porta,
## janelas acesas e telhado de duas águas com a empena virada para a fachada.
##
## Provisória até o kit modular da fase 4; as texturas vêm de PixelTextures.

## Lado da fachada (como em WorldLayout.HOUSE_FACING) → rotação em Y. A casa é montada
## com a porta para +Z (para baixo na tela) e girada.
const FACING_ROTATION: Dictionary = {"s": 0.0, "l": PI / 2.0, "n": PI, "o": -PI / 2.0}

const WIDTH: float = 2.0    # ao longo da fachada
const DEPTH: float = 1.9
const WALL_HEIGHT: float = 1.45
const PLINTH: float = 0.3
## Posição da lanterna ao lado da porta, em coordenadas locais da casa.
const LANTERN_LOCAL: Vector3 = Vector3(0.62, 1.15, DEPTH * 0.5 + 0.45)


static func build(facing: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Casa"
	root.rotation.y = FACING_ROTATION.get(facing, 0.0)
	var plaster: Material = PixelTextures.material("reboco")
	var wood: Material = PixelTextures.material("madeira")
	var roof: Material = PixelTextures.material("telha")
	var stone: Material = PixelTextures.material("pedra")
	var w: float = WIDTH
	var d: float = DEPTH
	var h: float = WALL_HEIGHT
	_box(root, Vector3(w + 0.12, PLINTH, d + 0.12), Vector3(0, PLINTH * 0.5, 0), stone)
	_box(root, Vector3(w, h, d), Vector3(0, PLINTH + h * 0.5, 0), plaster)
	# enxaimel nas quatro faces
	for side: int in 4:
		var rot: float = side * PI / 2.0
		var face_w: float = w if side % 2 == 0 else d
		var face_d: float = d if side % 2 == 0 else w
		var frame := Node3D.new()
		frame.rotation.y = rot
		root.add_child(frame)
		var z: float = face_d * 0.5 + 0.02
		for x: float in [-face_w * 0.5 + 0.06, 0.0 if side != 0 else -0.5, face_w * 0.5 - 0.06]:
			_box(frame, Vector3(0.1, h, 0.05), Vector3(x, PLINTH + h * 0.5, z), wood)
		for y: float in [PLINTH + 0.05, PLINTH + h * 0.55, PLINTH + h - 0.05]:
			_box(frame, Vector3(face_w, 0.09, 0.05), Vector3(0, y, z), wood)
	# porta e janelas na fachada (+Z)
	var fz: float = d * 0.5 + 0.05
	_box(root, Vector3(0.48, 0.95, 0.06), Vector3(0.05, PLINTH + 0.475, fz), wood)
	var glow: StandardMaterial3D = window_material()
	for x: float in [-0.62]:
		_box(root, Vector3(0.38, 0.34, 0.06), Vector3(x, PLINTH + h * 0.62, fz), wood)
		_box(root, Vector3(0.26, 0.22, 0.04), Vector3(x, PLINTH + h * 0.62, fz + 0.03), glow)
	for side: float in [-1.0, 1.0]:  # uma janela em cada lateral
		_box(root, Vector3(0.06, 0.34, 0.38), Vector3(side * (w * 0.5 + 0.05), PLINTH + h * 0.62, 0), wood)
		_box(root, Vector3(0.04, 0.22, 0.26), Vector3(side * (w * 0.5 + 0.08), PLINTH + h * 0.62, 0), glow)
	# telhado de duas águas: cumeeira ao longo de Z, empena na fachada
	var rise: float = w * 0.45
	var slope: float = atan2(rise, w * 0.5)
	var length: float = sqrt(rise * rise + w * w * 0.25) + 0.28
	var top: float = PLINTH + h
	for s: float in [-1.0, 1.0]:
		var panel := _box(root, Vector3(length, 0.12, d + 0.5), Vector3(s * w * 0.25, top + rise * 0.5 + 0.04, 0), roof)
		panel.rotation.z = -s * slope
	var gable := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(w, rise, d)
	gable.mesh = prism
	gable.material_override = plaster
	gable.position = Vector3(0, top + rise * 0.5, 0)
	root.add_child(gable)
	_box(root, Vector3(0.32, 0.9, 0.32), Vector3(w * 0.26, top + rise * 0.75, -d * 0.2), stone)
	return root


static var _window: StandardMaterial3D


## Material das janelas acesas, compartilhado: o ciclo de dia e noite muda o brilho.
static func window_material() -> StandardMaterial3D:
	if _window == null:
		_window = StandardMaterial3D.new()
		_window.albedo_color = Color("#2a2010")
		_window.emission_enabled = true
		_window.emission = Color(1.0, 0.7, 0.35)
		_window.emission_energy_multiplier = 1.4
	return _window


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
