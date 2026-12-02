extends Node
## Ponto único de acesso à camada de rede (ENet, servidor autoritativo).
##
## Rode como servidor dedicado com:
##   godot --headless -- --server [--port=7777]
## E conecte um cliente com:
##   godot -- --connect=127.0.0.1 [--port=7777]

signal server_started(port: int)
signal connected_to_server
signal connection_failed
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)


func is_server_requested() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--client" in args or not requested_address().is_empty():
		return false
	return DisplayServer.get_name() == "headless" or "--server" in args


## Endereço passado em --connect=ip; vazio significa jogar sozinho (listen server).
func requested_address() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--connect="):
			return arg.get_slice("=", 1)
	return ""


func has_flag(flag: String) -> bool:
	return flag in OS.get_cmdline_user_args()


func requested_port() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			return arg.get_slice("=", 1).to_int()
	return NetConfig.DEFAULT_PORT


func start_server(port: int = NetConfig.DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, NetConfig.MAX_CLIENTS)
	if err != OK:
		push_error("Falha ao iniciar servidor na porta %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(func(id: int) -> void: peer_joined.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: peer_left.emit(id))
	server_started.emit(port)
	return OK


func connect_to_server(address: String = NetConfig.DEFAULT_ADDRESS, port: int = NetConfig.DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		push_error("Falha ao conectar em %s:%d: %s" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func() -> void: connected_to_server.emit(), CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(func() -> void: connection_failed.emit(), CONNECT_ONE_SHOT)
	return OK
