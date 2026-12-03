extends RefCounted
## Banda de combate por peer (ADR-0004 decisão 9; story combate/005). Servidor em processo,
## 4 jogadores e 10 lobos brigando por 10 s; mede o que o servidor mandaria a cada peer:
## lotes do CombatFeed (+30 B de cabeçalho de RPC por lote) e mudanças do campo `action`
## (44 B) e de `attack_seq` dos lobos (8 B) para quem vê a entidade.
##   godot --headless --path . -s tools/net/combat_bandwidth.gd (este arquivo roda pelo lançador)
## Imprime a média sustentada e o pior segundo, em KB/s, por peer.

const SECONDS: int = 10
const RPC_HEADER: int = 30
const ACTION_BYTES: int = 44
const SEQ_BYTES: int = 8

var world: World
var per_second: Dictionary = {}  # peer -> Array[int] de bytes por segundo
var last_action: Dictionary = {}  # entidade -> valor visto


var tree: SceneTree
var root: Window


func run(t: SceneTree) -> void:
	tree = t
	root = t.root
	Session.start_server(":memory:")
	world = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	root.add_child(world)
	for i: int in 3:
		await tree.physics_frame
	var spot: Vector3 = WorldLayout.spawn_point()
	for f: Vector3 in WorldLayout.find_all(","):
		if f.distance_to(spot) > 25.0 and WorldLayout.is_walkable(f + Vector3(2, 0, 2)):
			spot = f
			break
	var players: Array[Player] = []
	for peer: int in [2, 3, 4, 5]:
		var p: Player = world.spawn_player(peer)
		p.position = spot + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		players.append(p)
	var near: Array[Node3D] = []
	var placed: int = 0
	var tries: int = 0
	while placed < 10 and tries < 2000:
		tries += 1
		var at: Vector3 = spot + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		if WorldLayout.is_walkable(at):
			near.append(world.spawn_director._spawn_default("lobo", at, at))
			placed += 1
	world.interest.refresh()
	print("[banda] setup ok: %d jogadores, %d lobos perto" % [players.size(), placed])
	var frames_total: int = SECONDS * NetConfig.TICK_HZ
	for f: int in frames_total:
		var sec: int = f / NetConfig.TICK_HZ
		for p: Player in players:
			p.stats.hp = p.stats.max_hp()
			p.stats.stamina = p.stats.max_stamina()
			p.server_attack()
		var i: int = 0
		for w: Node3D in near:
			if w.is_dead():
				w.hp = Wolf.MAX_HP  # mantém 10 lobos na briga
			if f % 30 == 0:  # cola os lobos nos jogadores: pior caso, todos brigando
				var p: Player = players[i % players.size()]
				w.position = WorldLayout.slide(p.position, Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9)))
			i += 1
		var before: Dictionary = world.combat_feed.sent_bytes.duplicate()
		var batches0: Dictionary = world.combat_feed.sent_batches.duplicate()
		await tree.physics_frame
		world.combat_feed.flush()
		for peer: int in [2, 3, 4, 5]:
			var b: int = int(world.combat_feed.sent_bytes.get(peer, 0)) - int(before.get(peer, 0))
			b += (int(world.combat_feed.sent_batches.get(peer, 0)) - int(batches0.get(peer, 0))) * RPC_HEADER
			_add(peer, sec, b)
		for e: Node in players + tree.get_nodes_in_group("wolves"):
			var v: Variant = e.get("action") if e is Player else e.get("attack_seq")
			if last_action.get(e) != v:
				last_action[e] = v
				for peer: int in world.interest.peers_seeing(e):
					_add(peer, sec, ACTION_BYTES if e is Player else SEQ_BYTES)
	print("=== Banda de combate por peer (KB/s): 4 jogadores + 10 lobos, %d s ===" % SECONDS)
	for peer: int in per_second:
		var arr: Array = per_second[peer]
		var total: int = 0
		var worst: int = 0
		for b: int in arr:
			total += b
			worst = maxi(worst, b)
		print("peer %d: média %.2f KB/s, pior segundo %.2f KB/s, eventos de acerto %d lotes" % [peer,
			total / 1024.0 / arr.size(), worst / 1024.0, int(world.combat_feed.sent_batches.get(peer, 0))])
	tree.quit(0)


func _add(peer: int, sec: int, b: int) -> void:
	var arr: Array = per_second.get_or_add(peer, [])
	while arr.size() <= sec:
		arr.append(0)
	arr[sec] += b
