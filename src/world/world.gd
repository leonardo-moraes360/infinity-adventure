class_name World
extends Node3D
## Mundo compartilhado entre servidor e cliente (mesmo caminho de nó nos dois lados,
## exigido pelos RPCs e MultiplayerSpawners).
##
## Servidor: cria lobos e personagens dos jogadores conectados.
## Cliente: desenha chão e cenário a partir de WorldLayout.

const PlayerScene: PackedScene = preload("res://scenes/entities/player.tscn")
const WolfScene: PackedScene = preload("res://scenes/entities/wolf.tscn")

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


static func visuals_enabled() -> bool:
	return force_visuals or DisplayServer.get_name() != "headless"


static func find(from: Node) -> World:
	return from.get_tree().get_first_node_in_group("world") as World


func _ready() -> void:
	add_to_group("world")
	if visuals_enabled():
		_build_ground()
		_build_props()
	if multiplayer.is_server():
		_spawn_wolves()
		multiplayer.peer_connected.connect(spawn_player)
		multiplayer.peer_disconnected.connect(despawn_player)
		if host_has_player:
			spawn_player(multiplayer.get_unique_id())


func spawn_player(peer_id: int) -> Player:
	var player: Player = PlayerScene.instantiate()
	player.name = str(peer_id)
	player.position = WorldLayout.spawn_point() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(0.4, 0.9))
	players.add_child(player, true)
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

func _build_ground() -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	# fundo além das bordas do mapa
	var back := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	back.mesh = plane
	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = Color("#2a4a22")
	back.material_override = back_mat
	back.position = Vector3(WorldLayout.width() / 2.0, -0.05, WorldLayout.height() / 2.0)
	ground.add_child(back)

	var cells: Dictionary = {}
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			var kind: int = WorldLayout.ground(WorldLayout.cell(x, z))
			if not cells.has(kind):
				cells[kind] = []
			cells[kind].append(WorldLayout.cell_center(x, z))
	for kind: int in cells:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(GROUND_TEXTURES[kind])
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		quad.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		var positions: Array = cells[kind]
		mm.instance_count = positions.size()
		for i: int in positions.size():
			var y: float = -0.03 if kind == WorldLayout.Ground.AGUA else 0.0
			mm.set_instance_transform(i, Transform3D(Basis(), positions[i] + Vector3(0, y, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Ground%d" % kind
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mmi)


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	for z: int in WorldLayout.height():
		for x: int in WorldLayout.width():
			var ch: String = WorldLayout.cell(x, z)
			var at: Vector3 = WorldLayout.cell_center(x, z)
			match ch:
				"O":
					_prop(props, "res://assets/art/props/arvore_carvalho.png", 56, at)
				"T":
					_prop(props, "res://assets/art/props/arvore_pinheiro.png", 56, at)
				"H":
					_prop(props, "res://assets/art/props/casa.png", 64, at + Vector3(0.5, 0, 0.5))
				"P":
					_prop(props, "res://assets/art/props/poco.png", 40, at)
				"M":
					_prop(props, "res://assets/art/personagens/mestre_de_classes.png", 32, at)
					var label := Label3D.new()
					label.text = "Mestre de Classes"
					label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					label.pixel_size = 0.006
					label.font_size = 28
					label.outline_size = 8
					label.modulate = Color(1.0, 0.85, 0.4)
					label.no_depth_test = true
					label.position = at + Vector3(0, 1.75, 0)
					props.add_child(label)


func _prop(parent: Node3D, png: String, height_px: float, at: Vector3) -> void:
	var sprite: Sprite3D = SpriteSheet.make_billboard(png)
	SpriteSheet.feet_pivot(sprite, height_px)
	sprite.position = at
	parent.add_child(sprite)
