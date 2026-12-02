extends Node
## Raiz do servidor dedicado (headless). Simulação autoritativa vive aqui.


func _ready() -> void:
	Network.peer_joined.connect(func(id: int) -> void: print("[server] peer conectado: %d" % id))
	Network.peer_left.connect(func(id: int) -> void: print("[server] peer desconectado: %d" % id))
	var port: int = Network.requested_port()
	if Network.start_server(port) == OK:
		print("[server] escutando na porta %d" % port)
