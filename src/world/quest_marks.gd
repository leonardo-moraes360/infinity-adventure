class_name QuestMarks
extends Node3D
## Marcas de missão no chão (missoes §3.3), só no cliente e só para quem tem o passo: pista
## (G), próxima marca do rastro, alvo de "usar_em" (G) e ponto de "estar_a_noite". O servidor
## manda a lista em `state["marcas"]` ([{p: [x, z], t, g, n}]); aqui só se desenha.

## Cor por objetivo: pista e alvo em ouro (pedem G), rastro em palha clara (lê sobre terra e
## grama), noite em azul, posto de defesa em vermelho, marco de guiar em verde.
const COLORS: Dictionary = {"coletar_pista": Color("#e8c15a"), "usar_em": Color("#e8c15a"),
	"seguir_rastro": Color("#f3e2b0"), "ir": Color("#f0cf6a"), "estar_a_noite": Color("#7fa6e0"),
	"defender": Color("#d9634a"), "guiar": Color("#8fc46a"), "escoltar": Color("#e8c15a")}

var _shown: Array = []
var _t: float = 0.0


## Troca as marcas desenhadas quando a lista mudar.
func show_marks(marks: Array) -> void:
	if marks == _shown:
		return
	_shown = marks.duplicate(true)
	for c: Node in get_children():
		c.queue_free()
	for m: Dictionary in marks:
		add_child(_build(m))


func _process(delta: float) -> void:
	_t += delta
	for c: Node in get_children():
		var top: Node3D = c.get_node_or_null("Topo")
		if top:  # flutua devagar para chamar o olho
			top.position.y = 0.75 + sin(_t * 2.4) * 0.08
			top.rotation.y = _t * 1.5


## Uma marca: disco no chão e um losango flutuando por cima.
func _build(m: Dictionary) -> Node3D:
	var pos := Vector3(float(m["p"][0]), 0.0, float(m["p"][1]))
	var root := Node3D.new()
	root.position = Vector3(pos.x, WorldLayout.height_at(pos) + 0.03, pos.z)
	var color: Color = COLORS.get(String(m["t"]), Color.WHITE)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35 if m["t"] == "seguir_rastro" else 0.5
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 0.02
	disc.mesh = cyl
	disc.material_override = _mat(Color(color, 0.7))
	root.add_child(disc)
	var top := MeshInstance3D.new()
	top.name = "Topo"
	var prism := PrismMesh.new()
	prism.size = Vector3(0.3, 0.42, 0.3)
	top.mesh = prism
	top.rotation_degrees.z = 180.0
	top.material_override = _mat(color)
	root.add_child(top)
	return root


static func _mat(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	if c.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat
