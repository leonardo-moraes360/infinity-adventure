extends TestCase
## CombatFeed e CombatResolver (ADR-0004 decisão 4; story combate/002): destinatários pelo
## interesse, donos sempre, um lote por peer por tick e um evento por dano aplicado.

var players: Node3D
var mobs: Node3D
var interest: Interest
var feed: CombatFeed


func before_each() -> void:
	var m := MapData.new()
	m.size = Vector2i(256, 256)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(256 * 256)
	m.cells.fill(".".unicode_at(0))
	WorldLayout.use(m)
	players = Node3D.new()
	mobs = Node3D.new()
	tree.root.add_child(players)
	tree.root.add_child(mobs)
	interest = Interest.new()
	tree.root.add_child(interest)
	interest.setup([players, mobs] as Array[Node], players)
	feed = CombatFeed.new()
	feed.interest = interest
	tree.root.add_child(feed)


func after_each() -> void:
	for n: Node in [players, mobs, interest, feed]:
		n.queue_free()
	WorldLayout.use(null)
	await frames(1)


func _entity(parent: Node, node_name: String, tile: Vector2) -> Node3D:
	var e := Node3D.new()
	e.name = node_name
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.public_visibility = false
	e.add_child(sync)
	e.position = Vector3(tile.x + 0.5, 0, tile.y + 0.5)
	parent.add_child(e)
	return e


func _to(attacker: Node, target: Node) -> Array:
	var a: Array = Array(feed.server_emit({"damage": 1}, attacker, target))
	a.sort()
	return a


func test_destinatarios_pelo_interesse() -> void:
	var p5 := _entity(players, "5", Vector2(40, 40))  # chunk (1, 1)
	_entity(players, "6", Vector2(230, 230))  # chunk (7, 7): longe de tudo
	var perto := _entity(mobs, "Perto", Vector2(70, 10))  # vizinho do 5
	var longe := _entity(mobs, "Longe", Vector2(130, 40))  # fora do 5
	interest.refresh()
	eq(_to(perto, longe), [5], "atacante dentro, alvo fora: recebe")
	eq(_to(longe, perto), [5], "o inverso também")
	eq(_to(longe, longe), [], "quem não vê nenhum dos dois não recebe (6 nem 5)")
	eq(_to(p5, longe), [5], "dono do atacante sempre")
	var p6: Node3D = players.get_node("6")
	eq(_to(longe, p6), [6], "dono do alvo sempre")


func test_um_lote_por_peer_por_tick() -> void:
	_entity(players, "5", Vector2(40, 40))
	var perto := _entity(mobs, "Perto", Vector2(70, 10))
	interest.refresh()
	feed.server_emit({"damage": 3, "attacker": {"name": "5", "root": 0}, "target": {"name": "Perto", "root": 1}}, null, perto)
	feed.server_emit({"damage": 4, "attacker": {"name": "5", "root": 0}, "target": {"name": "Perto", "root": 1}}, null, perto)
	feed.flush()
	eq(feed.sent_batches.get(5, 0), 1, "um RPC")
	eq(feed.last_batch[5].size(), 2, "com os dois eventos")
	feed.flush()
	eq(feed.sent_batches.get(5, 0), 1, "nada pendente, nada sai")


func test_entidade_ausente_ainda_serve_pela_posicao() -> void:
	var got: Array[Dictionary] = []
	feed.hit_confirmed.connect(func(e: Dictionary) -> void: got.append(e))
	var evt: Dictionary = {"tick": 1, "attacker": {"name": "Sumiu", "root": 1}, "target": {"name": "X", "root": 1},
		"damage": 9, "pos": Vector3(3, 0, 4)}
	feed._receive(10, HitEvent.pack_batch([evt]))
	eq(got.size(), 1)
	eq(got[0]["target_node"], null, "sem World/entidade: nulo")
	eq(got[0]["pos"], Vector3(3, 0, 4), "posição para som e número")
