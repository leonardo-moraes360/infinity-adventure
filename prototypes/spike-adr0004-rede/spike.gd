extends SceneTree
## Spike do ADR-0004 (etapa 0), descartável. Um servidor e dois clientes ENet no mesmo
## processo, cada um com seu SceneMultiplayer; cliente B passa por um relé com atraso.
##   godot --headless --path . -s prototypes/spike-adr0004-rede/spike.gd
## Peers criados com os parâmetros de src/autoload/network.gd (create_server(port, MAX)).

const PORT: int = 7810
const RELAY_PORT: int = 7811
const ONE_WAY_MS: int = 60
const Relay = preload("res://prototypes/spike-adr0004-rede/relay.gd")
const ThingScript = preload("res://prototypes/spike-adr0004-rede/thing.gd")
const GhostScript = preload("res://prototypes/spike-adr0004-rede/ghost.gd")

var roots: Dictionary = {}
var relay := Relay.new()
var t: float = 0.0
var results: Array[String] = []


func _initialize() -> void:
	print("Godot ", Engine.get_version_info()["string"])
	relay.start(RELAY_PORT, PORT, ONE_WAY_MS)
	var srv := ENetMultiplayerPeer.new()
	print("create_server: ", error_string(srv.create_server(PORT, NetConfig.MAX_CLIENTS)))
	_make_root("Server", srv, true)
	var a := ENetMultiplayerPeer.new()
	a.create_client("127.0.0.1", PORT)
	_make_root("A", a, false)
	var b := ENetMultiplayerPeer.new()
	b.create_client("127.0.0.1", RELAY_PORT)
	_make_root("B", b, false)
	_run.call_deferred()


func _make_root(n: String, peer: ENetMultiplayerPeer, server: bool) -> void:
	var r := Node.new()
	r.name = n
	root.add_child(r)
	var mp := SceneMultiplayer.new()
	set_multiplayer(mp, NodePath("/root/" + n))
	mp.multiplayer_peer = peer
	var thing: Node = ThingScript.new()
	thing.name = "Thing"
	r.add_child(thing)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:seq"))
	cfg.property_set_replication_mode(NodePath(".:seq"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	sync.root_path = NodePath("..")
	sync.replication_interval = 0.0
	sync.delta_interval = 0.0
	thing.add_child(sync)
	if server:
		var ghost: Node = GhostScript.new()
		ghost.name = "Ghost"
		r.add_child(ghost)
	roots[n] = r


func _process(delta: float) -> bool:
	t += delta
	relay.poll(Time.get_ticks_msec() / 1000.0)
	return false


func _wait(sec: float) -> void:
	var end: float = t + sec
	while t < end:
		await process_frame


func _peers() -> PackedInt32Array:
	return (roots["Server"] as Node).multiplayer.get_peers()


func _run() -> void:
	await _wait(1.5)
	var srv: Node = roots["Server"]
	var peers: PackedInt32Array = _peers()
	print("peers no servidor: ", peers)
	if peers.size() < 2:
		print("FALHA: clientes não conectaram")
		quit(1)
		return
	var id_a: int = (roots["A"] as Node).multiplayer.get_unique_id()
	var id_b: int = (roots["B"] as Node).multiplayer.get_unique_id()
	var s_thing: Node = srv.get_node("Thing")
	var a_thing: Node = roots["A"].get_node("Thing")
	var b_thing: Node = roots["B"].get_node("Thing")

	# (2) canal 1 com create_server(port, MAX) (channel_count padrão)
	var enet: ENetMultiplayerPeer = srv.multiplayer.multiplayer_peer
	print("--- (2) canal 1")
	for i: int in 5:
		s_thing.on_ch1.rpc_id(id_a, i)
	await _wait(0.5)
	results.append("(2) canais ENet negociados com A: %d (SceneMultiplayer reserva os de sistema)" % enet.get_peer(id_a).get_channels())
	results.append("(2) rpc canal 1 recebidos pelo A: %d/5" % a_thing.ch1_hits)

	# (1) RPC para nó inexistente no cliente
	print("--- (1) RPC para nó ausente (espera-se erro de log no A)")
	srv.get_node("Ghost").on_ghost.rpc_id(id_a, 1)
	await _wait(0.3)
	s_thing.on_ch0.rpc_id(id_a, 42)
	s_thing.on_ch1.rpc_id(id_a, 43)
	await _wait(0.5)
	var still: bool = id_a in _peers()
	results.append("(1) após RPC a nó ausente: A conectado=%s, rpc seguinte canal0=%d canal1=%d" % [still, a_thing.ch0_hits, a_thing.ch1_hits - 5])
	# Repete muitas vezes: conexão segue de pé?
	for i: int in 50:
		srv.get_node("Ghost").on_ghost.rpc_id(id_a, i)
	await _wait(0.5)
	s_thing.on_ch0.rpc_id(id_a, 44)
	await _wait(0.3)
	results.append("(1b) após 50 RPC a nó ausente: A conectado=%s, rpc seguinte chegou=%s" % [id_a in _peers(), a_thing.ch0_hits == 2])

	# (3) RTT no servidor
	print("--- (3) RTT")
	await _wait(4.0)
	for id: int in [id_a, id_b]:
		var pp: ENetPacketPeer = enet.get_peer(id)
		results.append("(3) RTT peer %s (%s): %d ms; variância %d" % [id, "A direto" if id == id_a else "B com relé %d ms ida" % ONE_WAY_MS,
			int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)),
			int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))])

	# (4) ordem sync ON_CHANGE x RPC no mesmo tick
	print("--- (4) ordem sync x rpc")
	for who: Node in [a_thing, b_thing]:
		who.events.clear()
	for k: int in range(1, 41):
		# mesmo frame: muda propriedade e manda RPC (canal 1 e padrão em frames alternados)
		s_thing.seq = k
		if k % 2 == 0:
			s_thing.on_ch1.rpc(k)
		else:
			s_thing.on_ch0.rpc(k)
		await process_frame
		await process_frame
	await _wait(1.0)
	for pair: Array in [["A", a_thing], ["B", b_thing]]:
		var ev: Array[String] = pair[1].events
		var sync_first: int = 0
		var rpc_first: int = 0
		var missing_sync: int = 0
		for k: int in range(1, 41):
			var si: int = ev.find("sync:%d" % k)
			var ri: int = maxi(ev.find("rpc0:%d" % k), ev.find("rpc1:%d" % k))
			if si < 0:
				missing_sync += 1
			elif si < ri:
				sync_first += 1
			else:
				rpc_first += 1
		results.append("(4) %s: sync antes do rpc=%d, rpc antes do sync=%d, sync ausente (coalescido)=%d; amostra %s" % [pair[0], sync_first, rpc_first, missing_sync, ev.slice(0, 8)])

	print("\n=== RESULTADOS ===")
	for r: String in results:
		print(r)
	quit(0)
