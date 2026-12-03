extends Node
## Nó com os RPC do spike. Mesmo script no servidor e nos clientes (caminho igual).

var log_lines: Array[String] = []
var ch1_hits: int = 0
var ch0_hits: int = 0
## Propriedade replicada por MultiplayerSynchronizer (ON_CHANGE).
var seq: int = 0:
	set(v):
		seq = v
		if not multiplayer.is_server():
			events.append("sync:%d" % v)
var events: Array[String] = []


@rpc("authority", "call_remote", "reliable", 1)
func on_ch1(n: int) -> void:
	ch1_hits += 1
	events.append("rpc1:%d" % n)


@rpc("authority", "call_remote", "reliable")
func on_ch0(n: int) -> void:
	ch0_hits += 1
	events.append("rpc0:%d" % n)
