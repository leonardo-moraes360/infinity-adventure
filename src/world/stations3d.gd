class_name Stations3D
extends RefCounted
## Estações interativas e marcos arquitetônicos híbridos (3D low-poly + props 2.5D em
## pixel art 72 ppu, Síntese 5 — Via A).
##
## Cada construtor monta a estrutura 3D com texturas triplanar 72 ppu de PixelTextures,
## encaixa os billboards 2.5D com normal map de SpriteSheet e, quando há foco de luz
## (fornalha, oficina, quadro, poço, portão), adiciona uma OmniLight3D no grupo
## &"lanternas" para o ciclo de dia e noite.
##
## As pegadas de forja (74,211), oficina (76,211), estufa (76,213) e serraria (72,209)
## são compactas (~1,7–2,0 × 1,4–1,5 u) para nunca colidirem entre si nem com a casa
## vizinha em (72..73, 207..208). O portão leste (156,213) corre no eixo N–S com vão
## livre de 2,0 u centrado na trilha L–O.

const PROPS: String = "res://assets/art/props/"

const STATION_IDS: Array[String] = [
	"forja",
	"oficina",
	"estufa",
	"serraria",
	"quadro",
	"poco",
	"portao",
]


## Monta a estação/marco correspondente a `id`, ou null se desconhecido.
static func build(id: String) -> Node3D:
	match id:
		"forja":
			return forja()
		"oficina":
			return oficina()
		"estufa":
			return estufa()
		"serraria":
			return serraria()
		"quadro":
			return quadro_avisos()
		"poco":
			return poco_praca()
		"portao":
			return portao_leste()
	return null


## 1. Forja do Bruno — telheiro aberto de pedra seca, vigas de madeira, telha e 2.5D
## fornalha + bigorna. Pegada 1,8 × 1,45 u (segura ao lado da oficina).
static func forja() -> Node3D:
	var root := Node3D.new()
	root.name = "EstacaoForja"
	var stone: Material = PixelTextures.material("pedra_seca")
	var wood: Material = PixelTextures.material("madeira")
	var roof: Material = PixelTextures.material("telha")
	var iron: Material = PixelTextures.material("chapa_ferro")
	# Base de pedra seca
	_box(root, Vector3(1.78, 0.14, 1.42), Vector3(0.0, 0.07, 0.0), stone)
	# Mureta traseira corta-vento e base de chaminé
	_box(root, Vector3(1.66, 0.92, 0.22), Vector3(0.0, 0.14 + 0.46, -0.56), stone)
	_box(root, Vector3(0.56, 1.85, 0.46), Vector3(-0.46, 0.14 + 0.925, -0.44), stone)
	_box(root, Vector3(0.64, 0.10, 0.54), Vector3(-0.46, 2.02, -0.44), iron)
	# Quatro postes de madeira
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.58, 0.58]:
			var h: float = 1.62 if z < 0.0 else 1.38
			_box(root, Vector3(0.11, h, 0.11), Vector3(x, 0.14 + h * 0.5, z), wood)
	# Terças superiores
	_box(root, Vector3(1.74, 0.10, 0.11), Vector3(0.0, 1.72, -0.58), wood)
	_box(root, Vector3(1.74, 0.10, 0.11), Vector3(0.0, 1.48, 0.58), wood)
	# Cobertura inclinada de telha (caimento para a frente +Z)
	var canopy: MeshInstance3D = _box(root, Vector3(1.96, 0.10, 1.56), Vector3(0.0, 1.68, 0.02), roof)
	canopy.rotation.x = 0.20
	# Props 2.5D: fornalha acesa à esquerda e bigorna à frente-direita
	_prop(root, "forja_fornalha", Vector3(-0.34, 0.14, -0.10))
	_prop(root, "forja_bigorna", Vector3(0.42, 0.14, 0.24))
	# Brasa quente da fornalha
	_light(root, Vector3(-0.32, 0.72, 0.18), Color(1.0, 0.52, 0.22), 1.15, 3.6)
	return root


## 2. Oficina de Circuitos — bancada de pedra lavrada com chapa de ferro, toldo de
## lona em duas águas leves e máquina de corrente 2.5D. Pegada 1,78 × 1,42 u.
static func oficina() -> Node3D:
	var root := Node3D.new()
	root.name = "EstacaoOficina"
	var stone: Material = PixelTextures.material("pedra_lavrada")
	var wood: Material = PixelTextures.material("madeira")
	var iron: Material = PixelTextures.material("chapa_ferro")
	var brass: Material = PixelTextures.material("metal_pinho")
	var canvas: Material = PixelTextures.material("lona")
	# Base lavrada
	_box(root, Vector3(1.76, 0.14, 1.38), Vector3(0.0, 0.07, 0.0), stone)
	# Parede de fundo meia-altura revestida de chapa + friso de metal-pinho
	_box(root, Vector3(1.62, 0.96, 0.18), Vector3(0.0, 0.14 + 0.48, -0.54), iron)
	_box(root, Vector3(1.66, 0.08, 0.22), Vector3(0.0, 1.12, -0.54), brass)
	# Postes estruturais
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.54, 0.54]:
			var h: float = 1.58 if z < 0.0 else 1.36
			_box(root, Vector3(0.10, h, 0.10), Vector3(x, 0.14 + h * 0.5, z), wood)
	# Toldo de lona industrial esticado
	var awning: MeshInstance3D = _box(root, Vector3(1.90, 0.08, 1.48), Vector3(0.0, 1.62, 0.02), canvas)
	awning.rotation.x = 0.18
	# Bancada lateral de testes
	_box(root, Vector3(0.56, 0.56, 0.46), Vector3(-0.46, 0.14 + 0.28, -0.14), wood)
	_box(root, Vector3(0.60, 0.06, 0.50), Vector3(-0.46, 0.72, -0.14), brass)
	# Prop 2.5D central-direita: máquina de corrente
	_prop(root, "oficina_maquina_corrente", Vector3(0.24, 0.14, 0.06))
	# Centelha fria de cristal/corrente
	_light(root, Vector3(0.24, 0.95, 0.28), Color(0.55, 0.85, 1.0), 0.85, 3.0)
	return root


## 3. Estufa de Ervas — mureta baixa de pedra seca, arcada de madeira e painéis de
## vidro_estufa em duas águas com bancada de ervas 2.5D. Pegada 1,78 × 1,42 u.
static func estufa() -> Node3D:
	var root := Node3D.new()
	root.name = "EstacaoEstufa"
	var stone: Material = PixelTextures.material("pedra_seca")
	var wood: Material = PixelTextures.material("madeira")
	var glass: Material = PixelTextures.material("vidro_estufa")
	# Base e muretas laterais/fundo de pedra seca
	_box(root, Vector3(1.76, 0.12, 1.38), Vector3(0.0, 0.06, 0.0), stone)
	_box(root, Vector3(1.72, 0.34, 0.16), Vector3(0.0, 0.12 + 0.17, -0.58), stone)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.16, 0.34, 1.32), Vector3(sx * 0.78, 0.12 + 0.17, 0.0), stone)
	# Esqueleto de madeira da estufa
	for x: float in [-0.78, 0.0, 0.78]:
		_box(root, Vector3(0.08, 1.18, 0.08), Vector3(x, 0.46 + 0.59, -0.58), wood)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.08, 1.18, 0.08), Vector3(sx * 0.78, 0.46 + 0.59, 0.58), wood)
		_box(root, Vector3(0.08, 0.08, 1.24), Vector3(sx * 0.78, 1.62, 0.0), wood)
	# Painéis de vidro atrás e nas laterais
	_box(root, Vector3(1.50, 1.08, 0.05), Vector3(0.0, 1.02, -0.58), glass)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.05, 1.08, 1.12), Vector3(sx * 0.78, 1.02, 0.0), glass)
	# Telhado em duas águas de vidro + cumeeira de madeira
	for sx: float in [-1.0, 1.0]:
		var pane: MeshInstance3D = _box(root, Vector3(0.98, 0.06, 1.40), Vector3(sx * 0.42, 1.84, 0.0), glass)
		pane.rotation.z = -sx * 0.44
	_box(root, Vector3(0.10, 0.10, 1.44), Vector3(0.0, 2.04, 0.0), wood)
	# Prop 2.5D: bancada de ervas no centro
	_prop(root, "estufa_bancada_ervas", Vector3(0.0, 0.12, 0.14))
	return root


## 4. Serraria & Guarda-volumes — galpão aberto de madeira e ardósia com serra de
## toras e armário de guarda-volumes 2.5D. Pegada 1,98 × 1,42 u (respeita casa ao norte).
static func serraria() -> Node3D:
	var root := Node3D.new()
	root.name = "EstacaoSerraria"
	var wood: Material = PixelTextures.material("madeira")
	var stone: Material = PixelTextures.material("pedra_seca")
	var slate: Material = PixelTextures.material("ardosia")
	# Tablado elevado de madeira sobre sapatas de pedra
	_box(root, Vector3(1.96, 0.10, 1.40), Vector3(0.0, 0.05, 0.0), stone)
	_box(root, Vector3(1.92, 0.08, 1.36), Vector3(0.0, 0.14, 0.0), wood)
	# 6 postes de madeira (vão livre na frente para o jogador encostar)
	for x: float in [-0.88, 0.06, 0.88]:
		_box(root, Vector3(0.10, 1.60, 0.10), Vector3(x, 0.18 + 0.80, -0.60), wood)
	for x: float in [-0.88, 0.88]:
		_box(root, Vector3(0.10, 1.38, 0.10), Vector3(x, 0.18 + 0.69, 0.58), wood)
	# Parede traseira de madeira na baia do guarda-volumes (direita)
	_box(root, Vector3(0.84, 1.35, 0.10), Vector3(0.46, 0.18 + 0.675, -0.60), wood)
	# Cobertura de ardósia com caimento para frente
	var roof_mesh: MeshInstance3D = _box(root, Vector3(2.12, 0.10, 1.54), Vector3(0.0, 1.70, 0.0), slate)
	roof_mesh.rotation.x = 0.18
	# Props 2.5D: serra de toras à esquerda e guarda-volumes à direita
	_prop(root, "serraria_serra_toras", Vector3(-0.36, 0.18, 0.12))
	_prop(root, "serraria_guarda_volumes", Vector3(0.50, 0.18, -0.10))
	return root


## 5. Quadro de Avisos — base de pedra, dois postes de madeira com telheirinho de
## telha, painel 2.5D quadro_avisos e lamparina. Substitui o BoxMesh provisório.
static func quadro_avisos() -> Node3D:
	var root := Node3D.new()
	root.name = "QuadroDeAvisos"
	var stone: Material = PixelTextures.material("pedra_seca")
	var wood: Material = PixelTextures.material("madeira")
	var roof: Material = PixelTextures.material("telha")
	# Degrau de pedra
	_box(root, Vector3(1.36, 0.10, 0.66), Vector3(0.0, 0.05, 0.0), stone)
	# Postes laterais de apoio do telheirinho
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.09, 1.54, 0.09), Vector3(sx * 0.58, 0.10 + 0.77, -0.06), wood)
	# Telheirinho de duas águas pequenas
	for sz: float in [-1.0, 1.0]:
		var flap: MeshInstance3D = _box(root, Vector3(1.44, 0.07, 0.44), Vector3(0.0, 1.72, -0.06 + sz * 0.16), roof)
		flap.rotation.x = sz * 0.36
	# Prop 2.5D do quadro de contratos
	_prop(root, "quadro_avisos", Vector3(0.0, 0.10, 0.06))
	# Lamparina quente junto ao quadro
	_light(root, Vector3(0.0, 1.48, 0.28), Color(1.0, 0.74, 0.42), 0.75, 2.8)
	# Rótulo discreto acima da cobertura (mantém a leitura do antigo _spawn_board)
	var label := Label3D.new()
	label.text = "Quadro de avisos"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.006
	label.font_size = 24
	label.outline_size = 8
	label.position = Vector3(0.0, 2.15, 0.0)
	root.add_child(label)
	return root


## 6. Poço da Praça — calçamento circular/octogonal em pedra lavrada + cobertura 3D
## leve e prop 2.5D poco_praca (72 ppu).
static func poco_praca() -> Node3D:
	var root := Node3D.new()
	root.name = "EstacaoPoco"
	var stone: Material = PixelTextures.material("pedra_lavrada")
	var wood: Material = PixelTextures.material("madeira")
	var roof: Material = PixelTextures.material("telha")
	# Base octogonal de pedra
	var apron := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.78
	cyl.bottom_radius = 0.84
	cyl.height = 0.12
	cyl.radial_segments = 8
	apron.mesh = cyl
	apron.material_override = stone
	apron.position = Vector3(0.0, 0.06, 0.0)
	root.add_child(apron)
	# Esteios e telhadinho leve
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.09, 1.48, 0.09), Vector3(sx * 0.54, 0.12 + 0.74, -0.06), wood)
	for sz: float in [-1.0, 1.0]:
		var flap: MeshInstance3D = _box(root, Vector3(1.36, 0.07, 0.52), Vector3(0.0, 1.66, -0.06 + sz * 0.18), roof)
		flap.rotation.x = sz * 0.42
	# Prop 2.5D do poço com roldana e balde
	_prop(root, "poco_praca", Vector3(0.0, 0.12, 0.04))
	_light(root, Vector3(0.0, 1.25, 0.42), Color(1.0, 0.76, 0.44), 0.85, 3.0)
	return root


## 7. Portão Leste & Guarita — arco fortificado no eixo N–S (trilha passa livre no
## sentido L–O, vão de 2,0 u centrado em z=0), guarita de pedra lavrada + ardósia ao
## norte e props 2.5D: manivela, sino de alerta e sacos de areia.
static func portao_leste() -> Node3D:
	var root := Node3D.new()
	root.name = "PortaoLeste"
	var stone: Material = PixelTextures.material("pedra_lavrada")
	var rough: Material = PixelTextures.material("pedra_seca")
	var wood: Material = PixelTextures.material("madeira")
	var slate: Material = PixelTextures.material("ardosia")
	var iron: Material = PixelTextures.material("chapa_ferro")
	# Dois pilares principais em N (-Z) e S (+Z) deixando vão livre de 2,0 u na trilha L–O
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(0.95, 2.35, 0.90), Vector3(0.0, 1.175, sz * 1.45), stone)
		_box(root, Vector3(1.06, 0.18, 1.00), Vector3(0.0, 2.40, sz * 1.45), rough)
	# Passadiço/verga sobre o vão (altura livre 2,05 u)
	_box(root, Vector3(0.86, 0.42, 2.90), Vector3(0.0, 2.26, 0.0), wood)
	_box(root, Vector3(0.94, 0.14, 3.00), Vector3(0.0, 2.52, 0.0), iron)
	# Grade erguida sob a verga (puramente visual, acima da cabeça)
	_box(root, Vector3(0.12, 0.36, 1.96), Vector3(0.0, 1.92, 0.0), iron)
	# Guarita elevada no pilar norte (-Z)
	_box(root, Vector3(1.04, 0.72, 1.04), Vector3(0.0, 2.84, -1.45), wood)
	for sx: float in [-1.0, 1.0]:
		var flap: MeshInstance3D = _box(root, Vector3(0.76, 0.08, 1.24), Vector3(sx * 0.32, 3.34, -1.45), slate)
		flap.rotation.z = -sx * 0.42
	# Props 2.5D: manivela ao lado do pilar sul, sino no pilar norte e barricada de sacos de areia
	_prop(root, "portao_manivela", Vector3(-0.66, 0.0, 1.22))
	_prop(root, "portao_sino", Vector3(-0.62, 0.0, -1.16))
	_prop(root, "guarita_sacos_areia", Vector3(0.68, 0.0, 1.56))
	# Lanternas nos dois pilares
	_light(root, Vector3(-0.56, 1.65, -1.05), Color(1.0, 0.72, 0.38), 0.95, 3.6)
	_light(root, Vector3(-0.56, 1.65, 1.05), Color(1.0, 0.72, 0.38), 0.95, 3.6)
	return root


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _prop(parent: Node3D, prop_name: String, pos: Vector3) -> Sprite3D:
	var png: String = PROPS + prop_name + ".png"
	if not SpriteSheet.exists(png):
		return null
	var s: Sprite3D = SpriteSheet.make_billboard(png)
	s.name = prop_name
	s.position = pos
	parent.add_child(s)
	return s


static func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 2.0
	l.add_to_group(&"lanternas")
	parent.add_child(l)
	return l
