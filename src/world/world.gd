class_name World
extends Node3D
## Mundo compartilhado entre servidor e cliente (mesmo caminho de nó nos dois lados,
## exigido pelos RPCs e MultiplayerSpawners).
##
## Servidor: cria lobos e personagens dos jogadores conectados.
## Cliente: desenha chão e cenário a partir de WorldLayout.

const PlayerScene: PackedScene = preload("res://scenes/entities/player.tscn")
const WolfScene: PackedScene = preload("res://scenes/entities/wolf.tscn")
const AnimalScene: PackedScene = preload("res://scenes/entities/animal.tscn")
const VillagerScene: PackedScene = preload("res://scenes/entities/villager.tscn")

const GroundShader: Shader = preload("res://src/world/ground.gdshader")

const GROUND_TEXTURES: Dictionary = {
	WorldLayout.Ground.GRAMA: "res://assets/art/tiles/grama.png",
	WorldLayout.Ground.FLORESTA: "res://assets/art/tiles/floresta.png",
	WorldLayout.Ground.TRILHA: "res://assets/art/tiles/trilha.png",
	WorldLayout.Ground.PEDRA: "res://assets/art/tiles/pedra.png",
	WorldLayout.Ground.AGUA: "res://assets/art/tiles/agua.png",
}

## Força a criação dos visuais mesmo sem janela (usado em testes headless).
static var force_visuals: bool = false

## Se true, o servidor cria também o personagem do próprio processo (listen server).
var host_has_player: bool = false

@onready var players: Node3D = $Players
@onready var monsters: Node3D = $Monsters
@onready var villagers: Node3D = $Villagers


static func visuals_enabled() -> bool:
	return force_visuals or DisplayServer.get_name() != "headless"


static func find(from: Node) -> World:
	return from.get_tree().get_first_node_in_group("world") as World


func _ready() -> void:
	add_to_group("world")
	if visuals_enabled():
		_build_ground()
		_build_props()
		_build_border()
	if multiplayer.is_server():
		_spawn_wolves()
		_spawn_villagers()
		_spawn_animals()
		# O personagem só nasce depois do login (Session, ADR 0002).
		Session.authenticated.connect(spawn_player)
		multiplayer.peer_disconnected.connect(despawn_player)
		if host_has_player:
			Session.login_local(multiplayer.get_unique_id())


func spawn_player(peer_id: int) -> Player:
	var player: Player = PlayerScene.instantiate()
	player.name = str(peer_id)
	player.position = WorldLayout.spawn_point() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(0.4, 0.9))
	players.add_child(player, true)
	Session.attach(player)  # posição e progresso gravados
	print("[world] jogador %d entrou" % peer_id)
	return player


func despawn_player(peer_id: int) -> void:
	var node: Node = players.get_node_or_null(str(peer_id))
	if node:
		node.queue_free()
		print("[world] jogador %d saiu" % peer_id)


func get_player(peer_id: int) -> Player:
	return players.get_node_or_null(str(peer_id)) as Player


func _spawn_wolves() -> void:
	var i: int = 0
	for den: Vector3 in WorldLayout.wolf_dens():
		var wolf: Wolf = WolfScene.instantiate()
		wolf.name = "Lobo%d" % i
		wolf.position = den
		wolf.home = den
		monsters.add_child(wolf, true)
		i += 1


func _spawn_villagers() -> void:
	var i: int = 0
	for spec: Array in WorldLayout.VILLAGERS:
		var v: Villager = VillagerScene.instantiate()
		v.name = "Aldeao%d" % i
		v.kind = spec[0]
		v.position = WorldLayout.cell_center(spec[1].x, spec[1].y)
		v.home = v.position
		for c: Vector2i in spec[2]:
			v.route.append(WorldLayout.cell_center(c.x, c.y))
		villagers.add_child(v, true)
		i += 1


## Aldeão mais próximo dentro de max_range, ou null.
func nearest_villager(from: Vector3, max_range: float) -> Villager:
	var best: Villager = null
	var best_d: float = max_range
	for v: Villager in villagers.get_children():
		var d: float = v.position.distance_to(from)
		if d <= best_d:
			best_d = d
			best = v
	return best


func _spawn_animals() -> void:
	var i: int = 0
	for spot: Array in Fauna.SPOTS:
		var a: Animal = AnimalScene.instantiate()
		a.name = "Animal%d" % i
		a.species = spot[0]
		a.position = WorldLayout.cell_center(spot[1].x, spot[1].y)
		a.home = a.position
		monsters.add_child(a, true)
		i += 1


## Alvo vivo mais próximo (lobo ou animal) dentro de max_range, ou null.
func nearest_target(from: Vector3, max_range: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_range
	for t: Node3D in get_tree().get_nodes_in_group("targets"):
		if t.is_dead():
			continue
		var d: float = t.position.distance_to(from)
		if d <= best_d:
			best_d = d
			best = t
	return best


func nearest_wolf(from: Vector3, max_range: float) -> Wolf:
	var best: Wolf = null
	var best_d: float = max_range
	for wolf: Wolf in get_tree().get_nodes_in_group("wolves"):
		if wolf.is_dead():
			continue
		var d: float = wolf.position.distance_to(from)
		if d <= best_d:
			best_d = d
			best = wolf
	return best


# --- Visual -------------------------------------------------------------------

const ART: String = "res://assets/art/"

## Sprite de cada caractere do mapa: lista de candidatos (o primeiro que existir).
## Variações <nome>_2.png, <nome>_3.png... são sorteadas por tile, de forma fixa.
const PROP_SPRITES: Dictionary = {
	"O": ["props/arvore_carvalho.png"],
	"T": ["props/arvore_pinheiro.png"],
	"F": ["props/arvore_frutifera.png", "props/arvore_carvalho.png"],
	"b": ["props/arbusto.png"],
	"B": ["props/arbusto_frutifero.png", "props/arbusto.png"],
	"P": ["props/poco.png"],
	"M": ["personagens/mestre_de_classes.png"],
}


func _build_ground() -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	# agrupa tiles por textura (tipo de chão + variação) para um MultiMesh por textura
	var cells: Dictionary = {}
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			var kind: int = WorldLayout.ground(WorldLayout.cell(x, z))
			var png: String = _variant(GROUND_TEXTURES[kind], x, z)
			if not cells.has(png):
				cells[png] = []
			var y: float = -0.03 if kind == WorldLayout.Ground.AGUA else 0.0
			cells[png].append(WorldLayout.cell_center(x, z) + Vector3(0, y, 0))
	_add_ground_meshes(ground, cells)


## Um MultiMesh por textura de chão (tipo + variação).
func _add_ground_meshes(parent: Node3D, cells: Dictionary) -> void:
	for png: String in cells:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		var mat := ShaderMaterial.new()
		mat.shader = GroundShader
		mat.set_shader_parameter(&"albedo_tex", load(png))
		var normal_png: String = SpriteSheet.normal_map_path(png)
		if SpriteSheet.exists(normal_png):
			mat.set_shader_parameter(&"normal_tex", load(normal_png))
		quad.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		var positions: Array = cells[png]
		mm.instance_count = positions.size()
		for i: int in positions.size():
			mm.set_instance_transform(i, Transform3D(Basis(), positions[i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = png.get_file().get_basename()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


## Largura (em tiles) do anel de cenário em volta do mapa, só visual: esconde o vazio
## na borda da tela. Fora do mapa nada é andável (WorldLayout.cell devolve "").
const BORDER: int = 12


## Chão e mata em volta do mapa, continuando o tipo de chão da borda mais próxima.
func _build_border() -> void:
	var border := Node3D.new()
	border.name = "Borda"
	add_child(border)
	var w: int = WorldLayout.width()
	var h: int = WorldLayout.height()
	var cells: Dictionary = {}
	for z: int in range(-BORDER, h + BORDER):
		for x: int in range(-BORDER, w + BORDER):
			if x >= 0 and x < w and z >= 0 and z < h:
				continue
			var cx: int = clampi(x, 0, w - 1)
			var cz: int = clampi(z, 0, h - 1)
			var kind: int = WorldLayout.ground(WorldLayout.cell(cx, cz))
			if kind == WorldLayout.Ground.TRILHA or kind == WorldLayout.Ground.PEDRA:
				kind = WorldLayout.Ground.GRAMA
			var png: String = _variant(GROUND_TEXTURES[kind], x, z)
			if not cells.has(png):
				cells[png] = []
			var y: float = -0.03 if kind == WorldLayout.Ground.AGUA else 0.0
			cells[png].append(WorldLayout.cell_center(x, z) + Vector3(0, y, 0))
			# mata fechando a borda: mais densa quanto mais longe do mapa
			var dist: int = maxi(absi(x - cx), absi(z - cz))
			var h_rand: int = absi(hash(Vector2i(x * 7, z * 13)))
			if kind != WorldLayout.Ground.AGUA and dist >= 2 and h_rand % 100 < mini(20 + dist * 6, 70):
				var tree: String = "props/arvore_pinheiro.png" if cx >= 23 or h_rand % 3 == 0 else "props/arvore_carvalho.png"
				var png_tree: String = SpriteSheet.first_existing([ART + tree])
				if not png_tree.is_empty():
					var jitter := Vector3(float(h_rand % 7) / 10.0 - 0.3, 0, float(h_rand / 7 % 7) / 10.0 - 0.3)
					var sprite: Sprite3D = SpriteSheet.make_billboard(_variant(png_tree, x, z))
					sprite.position = WorldLayout.cell_center(x, z) + jitter
					if dist > 4:
						sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					border.add_child(sprite)
	_add_ground_meshes(border, cells)


## Escolhe, de forma fixa por tile, entre <base>.png, <base>_2.png, <base>_3.png...
func _variant(base_png: String, x: int, z: int) -> String:
	var options: Array[String] = [base_png]
	var n: int = 2
	while SpriteSheet.exists("%s_%d.png" % [base_png.get_basename(), n]):
		options.append("%s_%d.png" % [base_png.get_basename(), n])
		n += 1
	if options.size() == 1:
		return base_png
	var h: int = absi(hash(Vector2i(x, z)))
	return options[h % options.size()]


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			var ch: String = WorldLayout.cell(x, z)
			var at: Vector3 = WorldLayout.cell_center(x, z)
			if ch == "H":
				var side: String = WorldLayout.house_facing(x, z)
				var png: String = SpriteSheet.first_existing([ART + "props/casa_%s.png" % side, ART + "props/casa.png"])
				_prop(props, png, at + Vector3(0.5, 0, 0.5))
				_lantern(props, at + Vector3(0.5, 0.6, 1.6))
			elif PROP_SPRITES.has(ch):
				var candidates: Array = PROP_SPRITES[ch].map(func(p: String) -> String: return ART + p)
				var png: String = SpriteSheet.first_existing(candidates)
				if png.is_empty():
					continue  # arte ainda não existe (ex.: arbustos): não desenha nada
				_prop(props, _variant(png, x, z), at)
				if ch == "P":
					_lantern(props, at + Vector3(0, 0.8, 0.6))
					Sfx.attach_loop(props, &"poco_agua", at)
				elif ch == "M":
					props.add_child(_name_label("Mestre de Classes", at, SpriteSheet.frame_size(png).y))


func _prop(parent: Node3D, png: String, at: Vector3) -> void:
	var sprite: Sprite3D = SpriteSheet.make_billboard(png)
	sprite.position = at
	parent.add_child(sprite)


func _name_label(text: String, at: Vector3, height_px: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.007
	label.font_size = 28
	label.outline_size = 8
	label.modulate = Color(1.0, 0.85, 0.4)
	label.no_depth_test = true
	label.position = at + Vector3(0, height_px * Iso.PIXEL_SIZE * Iso.BILLBOARD_Y_SCALE + 0.15, 0)
	return label


## Luz quente e curta de lanterna (afeta chão e sprites com normal map).
func _lantern(parent: Node3D, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.9
	light.omni_range = 2.6
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	parent.add_child(light)
	Sfx.attach_loop(parent, &"lanterna_crepitar", at)
