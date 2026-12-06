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

## Hit-stop pela metade acima deste RTT próprio (habilidades §5).
const HITSTOP_HALF_RTT_MS: float = 150.0
## Tremor de câmera: golpe que tira pelo menos isto da vida (habilidades §3.3 item 6).
const CAMERA_SHAKE_HP_RATIO: float = 0.15
const CAMERA_SHAKE_M: float = 0.04

## Força a criação dos visuais mesmo sem janela (usado em testes headless).
static var force_visuals: bool = false

## Se true, o servidor cria também o personagem do próprio processo (listen server).
var host_has_player: bool = false

@onready var players: Node3D = $Players
@onready var monsters: Node3D = $Monsters
@onready var villagers: Node3D = $Villagers
## Passos "defender" em andamento, compartilhados por quem tem o mesmo passo (missoes §3.3):
## {Quests.defense_key: {mobs: Array[Node3D], spawned: bool}}.
var quest_defenses: Dictionary = {}
## Servidor: eventos de área, alvos de passo e o Cinzento.
var area_events: AreaEvents
var trade_desk: TradeDesk
var camp_keeper: CampKeeper
@onready var loot: Node3D = $Loot
## Estruturas de acampamento (construcoes §3.6; ADR 0007).
@onready var placed: Node3D = $Placed
const PlacedScene: PackedScene = preload("res://scenes/entities/placed.tscn")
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
## Cliente: instante (s) em que cada tile coletável esgotado volta ao sprite cheio (COL-01).
var _depleted_until: Dictionary = {}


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
		WorldVisuals.clear_depleted_tiles()
		streamer = ChunkStreamer.new()
		add_child(streamer)
		_spawn_board()  # placa do quadro: só visual, em todo cliente
		_spawn_stations()  # estações interativas e portão leste (Via A): só visual
		_spawn_flora_marks()  # nós de flora (bestiário §3.10): só visual
	if multiplayer.is_server():
		shots = ShotSystem.new()
		shots.name = "Shots"
		add_child(shots)
		interest = Interest.new()
		interest.name = "Interest"
		add_child(interest)
		interest.setup([players, monsters, villagers, loot, placed] as Array[Node], players)
		_spawn_wolves()
		_spawn_villagers()
		_spawn_animals()
		spawn_director = SpawnDirector.new()
		spawn_director.setup(players, monsters)
		add_child(spawn_director)
		area_events = AreaEvents.new()  # eventos de área, alvos de passo e o Cinzento (missoes §3.6)
		area_events.name = "AreaEvents"
		area_events.world = self
		add_child(area_events)
		camp_keeper = CampKeeper.new()  # duração das estruturas de acampamento (construcoes §3.6)
		camp_keeper.name = "CampKeeper"
		camp_keeper.world = self
		add_child(camp_keeper)
		trade_desk = TradeDesk.new()  # trocas entre jogadores (economia §3.8)
		trade_desk.name = "TradeDesk"
		trade_desk.world = self
		add_child(trade_desk)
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
	var spot: Vector3 = at + Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.45, 0.45))
	if not WorldLayout.is_walkable(spot):
		spot = at
	spot.y = WorldLayout.height_at(spot)
	var origin: Vector3 = at
	origin.y = WorldLayout.height_at(origin)
	g.setup(instance, owners, origin)
	g.position = spot
	loot.add_child(g, true)
	return g


## Servidor: avisa os clientes interessados que um item foi coletado (só animação cosmética).
func server_notify_loot_picked(from_pos: Vector3, def: String, relic_id: String, collector_peer_id: int, ground_node: Node = null) -> void:
	var to: Dictionary = {}
	if interest:
		if ground_node and is_instance_valid(ground_node):
			for p: int in interest.peers_seeing(ground_node):
				to[p] = true
		var collector: Player = get_player(collector_peer_id)
		if collector and is_instance_valid(collector):
			for p: int in interest.peers_seeing(collector):
				to[p] = true
	to[collector_peer_id] = true
	var me: int = multiplayer.get_unique_id()
	if not host_has_player:
		to.erase(me)
	var peers: PackedInt32Array = multiplayer.get_peers()
	for p: int in to:
		if p == me:
			_present_loot_picked(from_pos, def, relic_id, collector_peer_id)
		elif p in peers:
			_rpc_loot_picked.rpc_id(p, from_pos, def, relic_id, collector_peer_id)


@rpc("authority", "call_remote", "unreliable")
func _rpc_loot_picked(from_pos: Vector3, def: String, relic_id: String, collector_peer_id: int) -> void:
	_present_loot_picked(from_pos, def, relic_id, collector_peer_id)


func _present_loot_picked(from_pos: Vector3, def: String, relic_id: String, collector_peer_id: int) -> void:
	if not visuals_enabled():
		return
	LootFx.spawn_pickup(self, from_pos, def, relic_id, collector_peer_id)


func _process(_delta: float) -> void:
	if _depleted_until.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	for tile: Vector2i in _depleted_until.keys():
		if now >= float(_depleted_until[tile]):
			_depleted_until.erase(tile)
			WorldVisuals.set_tile_depleted(tile, false)
			if streamer:
				streamer.refresh_prop_tile(tile, false)


## Servidor: avisa clientes que um ponto de coleta esgotou para trocar o sprite (COL-01).
func server_notify_gather_depleted(tile: Vector2i, respawn_s: float) -> void:
	if host_has_player:
		_present_gather_depleted(tile, respawn_s)
	if multiplayer and multiplayer.multiplayer_peer != null:
		for p: int in multiplayer.get_peers():
			_rpc_gather_depleted.rpc_id(p, tile, respawn_s)


@rpc("authority", "call_remote", "reliable")
func _rpc_gather_depleted(tile: Vector2i, respawn_s: float) -> void:
	_present_gather_depleted(tile, respawn_s)


func _present_gather_depleted(tile: Vector2i, respawn_s: float) -> void:
	if not visuals_enabled():
		return
	WorldVisuals.set_tile_depleted(tile, true)
	_depleted_until[tile] = Time.get_ticks_msec() / 1000.0 + maxf(respawn_s, 0.1)
	if streamer:
		streamer.refresh_prop_tile(tile, true)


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
	if flags & HitEvent.FLAG_RESISTE:  # F4: o controle não pegou (§5 "Imune por Resistência")
		FloatingText.pop(FloatingText.Kind.RESISTE, 0, _max_hp_of(target), shown, monsters, evt["pos"] + Vector3(0, 0.3, 0))
	HitSound.play(evt, _max_hp_of(target), get_player(multiplayer.get_unique_id()))
	_animate_hit(evt, target)


## Hit-stop, vibração, flash e recuo no motor (story animacao/003); só com acerto
## confirmado, um hit-stop por (atacante, ação) com o maior valor.
func _animate_hit(evt: Dictionary, target: Node3D) -> void:
	if int(evt["flags"]) & HitEvent.FLAG_ESQUIVOU:
		return
	var hs: float = int(evt["hitstop_ms"]) / 1000.0
	if _own_rtt_ms() > HITSTOP_HALF_RTT_MS:
		hs *= 0.5  # rede ruim: hit-stop pela metade para não parecer travado
	var weight: int = 2 if int(evt["hitstop_ms"]) >= 100 else (1 if int(evt["hitstop_ms"]) >= 70 else 0)
	var attacker: Node3D = evt.get("attacker_node")
	var key: String = "%s|%d" % [String(evt["attacker"].get("name", "")), int(evt["action_seq"])]
	if attacker and attacker.get("anim") is SpriteMotion:
		(attacker.get("anim") as SpriteMotion).hit_as_attacker(hs, key)
	if target and target.get("anim") is SpriteMotion:
		var from: Vector3 = target.position - (attacker.position if attacker else evt["pos"])
		(target.get("anim") as SpriteMotion).hit_as_target(hs, weight, from, key)
	if visuals_enabled() and monsters != null:
		var hit_pos: Vector3 = target.position if target and target.is_inside_tree() else evt["pos"]
		var is_strong: bool = bool(int(evt["flags"]) & (HitEvent.FLAG_BRECHA | HitEvent.FLAG_TRINCA))
		AttackFx.spawn_hit_burst(monsters, hit_pos, weight, is_strong)
	var me: Player = get_player(multiplayer.get_unique_id())
	if me and target == me and weight >= 2 and int(evt["damage"]) >= CAMERA_SHAKE_HP_RATIO * _max_hp_of(me):
		_shake_camera()


## Tremor leve de câmera: só o jogador local, só em hit-stop pesado e golpe forte.
func _shake_camera() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var tw: Tween = cam.create_tween()
	for i: int in 4:
		tw.tween_property(cam, "h_offset", CAMERA_SHAKE_M * (1.0 if i % 2 == 0 else -1.0), 0.03)
	tw.tween_property(cam, "h_offset", 0.0, 0.03)


func _own_rtt_ms() -> float:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer and not multiplayer.is_server():
		var server: ENetPacketPeer = (peer as ENetMultiplayerPeer).get_peer(1)
		if server:
			return server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	return 0.0


## Vida máxima do alvo, para o tamanho do número (F2 da UX); 0 = desconhecida.
static func _max_hp_of(target: Node) -> float:
	if target is Wolf:
		return float((target as Wolf).max_hp)
	if target is Player:
		return float((target as Player).state.get("max_hp", 100))
	if target is Animal:
		return float(target.call("max_hp"))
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


## Sprites dos nós de coleta botânica em assets/art/props/no_<item>.png (COL-02 / COL-03 / vila).
const FLORA_NODE_SPRITES: Dictionary = {
	"raiz_de_bruxa": "res://assets/art/props/no_raiz_de_bruxa.png",
	"flor_da_lua": "res://assets/art/props/no_flor_da_lua.png",
	"musgo_de_veio": "res://assets/art/props/no_musgo_de_veio.png",
	"trigo": "res://assets/art/props/no_trigo.png",
	"cardo_cinza": "res://assets/art/props/no_cardo_cinza.png",
	"junco": "res://assets/art/props/no_junco.png",
}


## Caminho do sprite de prop do nó de coleta botânica, ou "" se o item ainda usa ícone provisório.
static func flora_node_sprite_path(item: String) -> String:
	var path: String = FLORA_NODE_SPRITES.get(item, "")
	return path if not path.is_empty() and SpriteSheet.exists(path) else ""


## Nós de flora fora do mapa de caracteres (data/oficios/nos.json): billboard definitivo no chão
## quando existe sprite dedicado (no_<item>.png), com fallback para o ícone do item.
func _spawn_flora_marks() -> void:
	for tile: Vector2i in Gathering.nodes():
		var n: Dictionary = Gathering.nodes()[tile]
		var item: String = String(n["item"])
		var at: Vector3 = WorldLayout.cell_center(tile.x, tile.y)
		var ground_y: float = WorldLayout.height_at(at)
		var png: String = flora_node_sprite_path(item)
		if not png.is_empty():
			var sprite: Sprite3D = SpriteSheet.make_billboard(png)
			sprite.position = Vector3(at.x, ground_y, at.z)
			add_child(sprite)
			continue
		var s := Sprite3D.new()
		s.texture = Items.icon(item)
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.pixel_size = 0.02
		s.position = Vector3(at.x, ground_y + 0.5, at.z)
		add_child(s)


func _spawn_board() -> void:
	if not visuals_enabled():
		return
	var t: Array = Contracts.cfg().get("quadro", [0, 0])
	if int(t[0]) >= WorldLayout.width() or int(t[1]) >= WorldLayout.height():
		return
	var root: Node3D = Stations3D.quadro_avisos()
	root.position = WorldLayout.cell_center(int(t[0]), int(t[1]))
	root.position.y = WorldLayout.height_at(root.position)
	add_child(root)


## Estações interativas da vila (estacoes.json) e Portão Leste (lugares.json) em 3D+2.5D.
func _spawn_stations() -> void:
	if not visuals_enabled():
		return
	var container := Node3D.new()
	container.name = "Estacoes"
	var w: int = WorldLayout.width()
	var h: int = WorldLayout.height()
	for id: String in Recipes.stations_cfg().get("estacoes", {}):
		var pt: Vector2 = Recipes.station_point(id)
		if pt.x < 0.0 or pt.y < 0.0 or int(pt.x) >= w or int(pt.y) >= h:
			continue
		var station: Node3D = Stations3D.build(id)
		if station == null:
			continue
		var pos := Vector3(pt.x, 0.0, pt.y)
		pos.y = WorldLayout.height_at(pos)
		station.position = pos
		container.add_child(station)
	var gate: Variant = Catalog.load_json(Villager.PLACES).get("lugares", {}).get("portao")
	if gate is Array and gate.size() >= 2 and int(gate[0]) < w and int(gate[1]) < h:
		var node: Node3D = Stations3D.portao_leste()
		node.position = WorldLayout.cell_center(int(gate[0]), int(gate[1]))
		node.position.y = WorldLayout.height_at(node.position)
		container.add_child(node)
	add_child(container)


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
	for k: String in Villager.KIND_IDS:  # NPCs fora do mapa compilado: nascem num lugar nomeado
		var where: String = String(Villager.profile(k).get("nasce_em", ""))
		var t: Variant = Catalog.load_json(Villager.PLACES).get("lugares", {}).get(where)
		if not t is Array:
			continue
		var v: Villager = VillagerScene.instantiate()
		v.name = "Aldeao%d" % i
		v.kind = k
		v.position = WorldLayout.cell_center(int(t[0]), int(t[1]))
		v.home = v.position
		villagers.add_child(v, true)
		i += 1


## Aldeão mais próximo dentro de max_range, ou null.
func nearest_villager(from: Vector3, max_range: float) -> Villager:
	var best: Villager = null
	var best_d: float = max_range
	for v: Villager in villagers.get_children():
		if v.absent:
			continue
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


## Ferramenta de desenvolvimento (--fauna-demo): um bicho de cada espécie em arco à direita
## de `around`, para a prévia da arte. Não renasce.
func spawn_demo_animals(species: PackedStringArray, around: Vector3) -> void:
	var n: int = species.size()
	for i: int in n:
		if not Fauna.SPECIES.has(species[i]):
			continue
		var a: Animal = AnimalScene.instantiate()
		a.name = "DemoAnimal%d" % i
		a.species = species[i]
		var ang: float = deg_to_rad(-30.0 + 90.0 * float(i) / maxf(n - 1, 1))
		a.position = around + Vector3(cos(ang), 0, sin(ang)) * 2.4
		a.home = a.position
		a.respawns = false
		monsters.add_child(a, true)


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


## Estruturas de acampamento no formato das regras ([{kind, origin, owner}]).
func placed_rules_list() -> Array:
	var out: Array = []
	for p: Node in placed.get_children():
		if p is Placed and not p.is_queued_for_deletion():
			out.append((p as Placed).as_rule())
	return out


## Estrutura de acampamento a até `r` de `pos`, ou null.
func placed_near(pos: Vector3, r: float) -> Placed:
	var best: Placed = null
	var best_d: float = r
	for p: Node in placed.get_children():
		if p is Placed and not p.is_queued_for_deletion() and (p as Placed).position.distance_to(pos) <= best_d:
			best_d = (p as Placed).position.distance_to(pos)
			best = p
	return best


## A estrutura saiu do mundo (venceu, carência do dono, desmontada): o baú esvazia no
## guarda-volumes do carpinteiro numa transação (construcoes §3.6; ADR 0007 decisão 5).
func on_placed_expired(p: Placed) -> void:
	if p.kind != "bau" or not p.has_items():
		return
	var moved: int = -1
	if Session.store and p.owner_char_id >= 0:
		moved = Session.store.move_chest_to_stash(p.owner_char_id)
	p.chest = Inventory.new(p.chest.size())  # o que estava no baú agora mora no guarda-volumes
	for n: Node in players.get_children():
		if n is Player and (n as Player).owner_key() == p.owner_key:
			(n as Player).notify("Seu baú de acampamento foi para o guarda-volumes do carpinteiro (%d itens, 7 dias)." % maxi(moved, 0))


## Fogueira (ou braseiro) acesa a até `r` tiles de `pos`, ou null.
func fire_near(pos: Vector3, r: float) -> Placed:
	for n: Node in placed.get_children():
		var p: Placed = n as Placed
		if p and not p.is_queued_for_deletion() and p.kind in PlacedRules.cfg().get("fogo", {}).get("tipos", []) \
				and Vector2(p.position.x - pos.x, p.position.z - pos.z).length() <= r:
			return p
	return null
