extends RefCounted
## Relé UDP com atraso fixo nos dois sentidos (simula latência sem root/netem).

var listen := PacketPeerUDP.new()
var server_port: int
var delay_s: float
var ups: Dictionary = {}  # "ip:port" do cliente -> PacketPeerUDP para o servidor
var queue: Array = []     # [t, kind, key, bytes]


func start(listen_port: int, to_port: int, one_way_ms: int) -> Error:
	server_port = to_port
	delay_s = one_way_ms / 1000.0
	return listen.bind(listen_port, "127.0.0.1")


func poll(now: float) -> void:
	while listen.get_available_packet_count() > 0:
		var data: PackedByteArray = listen.get_packet()
		var key: String = "%s:%d" % [listen.get_packet_ip(), listen.get_packet_port()]
		if not ups.has(key):
			var u := PacketPeerUDP.new()
			u.bind(0, "127.0.0.1")
			u.set_dest_address("127.0.0.1", server_port)
			ups[key] = u
		queue.append([now + delay_s, "up", key, data])
	for key: String in ups:
		var u: PacketPeerUDP = ups[key]
		while u.get_available_packet_count() > 0:
			queue.append([now + delay_s, "down", key, u.get_packet()])
	var keep: Array = []
	for e: Array in queue:
		if e[0] > now:
			keep.append(e)
		elif e[1] == "up":
			(ups[e[2]] as PacketPeerUDP).put_packet(e[3])
		else:
			listen.set_dest_address(e[2].get_slice(":", 0), e[2].get_slice(":", 1).to_int())
			listen.put_packet(e[3])
	queue = keep
