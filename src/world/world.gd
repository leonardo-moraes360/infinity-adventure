class_name World
extends Node3D
## Mundo compartilhado entre servidor e cliente (mesmo caminho de nó nos dois lados,
## exigido pelos RPCs e MultiplayerSpawners).
##
## Servidor: cria lobos e personagens dos jogadores conectados.
## Cliente: desenha chão e cenário a partir de WorldLayout (WorldVisuals).

const PlayerScene: PackedScene = preload("res://scenes/entities/player.tscn")
const WolfScene: PackedScene = preload("res://scenes/entities/wolf.tscn")
const AnimalScene: PackedScene = preload("res://scenes/entities/animal.tscn")
const VillagerScene: PackedScene = preload("res://scenes/entities/villager.tscn")
const GroundItemScene: PackedScene = preload("res://scenes/entities/ground_item.tscn")

## Força a criação dos visuais mesmo sem janela (usado em testes headless).
static var force_visuals: bool = false

## Se true, o servidor cria também o personagem do próprio processo (listen server).
var host_has_player: bool = false

@onready var players: Node3D = $Players
@onready var monsters: Node3D = $Monsters
@onready var villagers: Node3D = $Villagers
@onready var loot: Node3D = $Loot
## Servidor: projéteis em voo (D7).
var shots: ShotSystem

var _loot_seq: int = 0
## Servidor: área de interesse por jogador (ADR 0003).
var interest: Interest
## Cliente: visual do mapa por chunk em volta do personagem (ADR 0003).
var streamer: ChunkStreamer
## Servidor: mobs nascidos por chunk a partir das âncoras do mapa (ADR 0003, etapa 4).
var spawn_director: SpawnDirector
## Servidor e cliente: acertos confirmados (ADR-0004); mesmo caminho nos dois lados.
var combat_feed: CombatFeed
## Servidor: cargas dos pontos de coleta e pesca, compartilhadas entre os jogadores (D11).
var gathering: Gathering = Gathering.new()


static func visuals_enabled() -> bool:
	return force_visuals or DisplayServer.get_name() != "headless"


static func find(from: Node) -> World:
	return from.get_tree().get_first_node_in_group("world") as World


func _ready() -> void:
	add_to_group("world")
	combat_feed = CombatFeed.new()
	combat_feed.name = "CombatFeed"
	add_child(combat_feed)
	if visuals_enabled():
		combat_feed.hit_confirmed.connect(_present_hit)
	if visuals_enabled():
		streamer = ChunkStreamer.new()
		add_child(streamer)
	if multiplayer.is_server():
		shots = ShotSystem.new()
		shots.name = "Shots"
		add_child(shots)
		interest = Interest.new()
		interest.name = "Interest"
		add_child(interest)
		interest.setup([players, monsters, villagers, loot] as Array[Node], players)
		_spawn_wolves()
		_spawn_villagers()
		_spawn_animals()
		spawn_director = SpawnDirector.new()
		spawn_director.setup(players, monsters)
		add_child(spawn_director)
		# O personagem só nasce depois do login (Session, ADR 0002).
		Session.authenticated.connect(spawn_player)
		multiplayer.peer_disconnected.connect(despawn_player)
		combat_feed.deliver_local = host_has_player
		combat_feed.interest = interest
		if host_has_player:
			Session.login_local(multiplayer.get_unique_id())


func spawn_player(peer_id: int) -> Player:
	var player: Player = PlayerScene.instantiate()
	player.name = str(peer_id)
	player.position = WorldLayout.spawn_point() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(0.4, 0.9))
	players.add_child(player, true)
	Session.attach(player)  # posição e progresso gravados
	player.server_spawn_pet()
	print("[world] jogador %d entrou" % peer_id)
	return player


func despawn_player(peer_id: int) -> void:
	var node: Node = players.get_node_or_null(str(peer_id))
	if node:
		node.queue_free()
		print("[world] jogador %d saiu" % peer_id)


## Servidor: põe um item no chão perto de `at`, reservado para `owners` (D3).
func drop_item(instance: Dictionary, at: Vector3, owners: PackedInt32Array = []) -> GroundItem:
	var g: GroundItem = GroundItemScene.instantiate()
	_loot_seq += 1
	g.name = "Item%d" % _loot_seq
	g.setup(instance, owners)
	var spot: Vector3 = at + Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.45, 0.45))
	if not WorldLayout.is_walkable(spot):
		spot = at
	spot.y = WorldLayout.height_at(spot)
	g.position = spot
	loot.add_child(g, true)
	return g


## Item no chão mais próximo de `from` que `peer_id` pode pegar, ou null.
func nearest_ground_item(from: Vector3, max_range: float, peer_id: int) -> GroundItem:
	var best: GroundItem = null
	var best_d: float = max_range
	for g: GroundItem in loot.get_children():
		if not g.taken:
			var d: float = Vector2(g.position.x - from.x, g.position.z - from.z).length()
			if d <= best_d and (peer_id == 0 or g.can_take(peer_id)):
				best = g
				best_d = d
	return best


## Cliente: número e som de um acerto confirmado (nunca por diferença de vida).
func _present_hit(evt: Dictionary) -> void:
	var target: Node3D = evt.get("target_node")
	var flags: int = int(evt["flags"])
	var kind: FloatingText.Kind = FloatingText.Kind.DANO
	if flags & HitEvent.FLAG_ESQUIVOU:
		kind = FloatingText.Kind.ERROU
	elif target is Player:
		kind = FloatingText.Kind.RECEBIDO
	elif flags & (HitEvent.FLAG_BRECHA | HitEvent.FLAG_TRINCA):
		kind = FloatingText.Kind.FORTE
	var shown: Node3D = target if target and target.is_inside_tree() else null
	FloatingText.pop(kind, int(evt["damage"]), _max_hp_of(target), shown, monsters, evt["pos"])
	if int(evt["kind"]) != HitEvent.Kind.INIMIGO:
		Sfx.play(&"ataque_acerto", evt["pos"])


## Vida máxima do alvo, para o tamanho do número (F2 da UX); 0 = desconhecida.
static func _max_hp_of(target: Node) -> float:
	if target is Wolf:
		return float(Wolf.MAX_HP)
	if target is Player:
		return float((target as Player).state.get("max_hp", 100))
	if target is Animal:
		return float(Fauna.SPECIES.get(target.get("species"), {}).get("hp", 0))
	return 0.0


## Id de entidade do HitEvent: nome do nó + índice do root (nomes são únicos por root).
## Fora dos roots (ou null): root 255.
func entity_id(n: Node) -> Dictionary:
	if n == null or not is_instance_valid(n):
		return {"name": "", "root": 255}
	var i: int = _entity_roots().find(n.get_parent())
	return {"name": str(n.name), "root": i if i >= 0 else 255}


## Nó de um id de entidade, ou null se não existe deste lado.
func entity_from_id(id: Dictionary) -> Node3D:
	var roots: Array[Node] = _entity_roots()
	var i: int = int(id.get("root", 255))
	if i < 0 or i >= roots.size() or String(id.get("name", "")).is_empty():
		return null
	return roots[i].get_node_or_null(NodePath(String(id["name"]))) as Node3D


func _entity_roots() -> Array[Node]:
	return [players, monsters, villagers, loot] as Array[Node]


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
	for spec: Array in WorldLayout.villagers():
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
	for spot: Array in WorldLayout.animals():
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
