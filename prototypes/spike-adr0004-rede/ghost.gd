extends Node
## Só existe no servidor: simula um nó fora do Interest do cliente.

@rpc("authority", "call_remote", "reliable", 1)
func on_ghost(_n: int) -> void:
	pass
