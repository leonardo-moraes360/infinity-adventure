extends Node
## Raiz do servidor dedicado (headless). Simulação autoritativa vive no World.


func _ready() -> void:
	Network.peer_joined.connect(func(id: int) -> void: print("[server] peer conectado: %d" % id))
	Network.peer_left.connect(func(id: int) -> void: print("[server] peer desconectado: %d" % id))
	var port: int = Network.requested_port()
	if Network.start_server(port) != OK:
		get_tree().quit(1)
		return
	print("[server] escutando na porta %d" % port)
	get_parent().add_world.call_deferred(false)
