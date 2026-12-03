class_name CombatFeed
extends Node
## Acerto confirmado (ADR-0004 decisão 4). Nó fixo em World, mesmo caminho no servidor e
## no cliente. O servidor junta os HitEvent do tick e manda um RPC por peer (canal 1),
## só para quem vê o atacante ou o alvo, mais os donos dos dois. No cliente, emite
## `hit_confirmed(evt)`; número, som e animação assinam esse sinal e nada mais.
##
## No evento entregue ao cliente, além dos campos de HitEvent: `attacker_node` e
## `target_node` (Node3D ou null se a entidade não existe deste lado; o evento ainda vale
## para som e número em `pos`) e `server_tick` (tick do servidor ao mandar o lote).

## Emitido no cliente (e no listen server, para o personagem do host) a cada acerto.
signal hit_confirmed(evt: Dictionary)

## Servidor: peer -> Array[Dictionary] de eventos esperando o fim do tick.
var _pending: Dictionary = {}
## Servidor: interesse usado para escolher destinatários (World injeta; testes também).
var interest: Interest
## Servidor: entrega também a quem roda o processo (listen server com personagem).
var deliver_local: bool = false
## Testes: quantos lotes cada peer recebeu (peer -> int) e o último lote por peer.
var sent_batches: Dictionary = {}
var last_batch: Dictionary = {}
## Medição de banda: bytes de lote por peer (sem cabeçalho do RPC).
var sent_bytes: Dictionary = {}


## Servidor: registra um evento e escolhe os destinatários. Devolve os peers.
func server_emit(evt: Dictionary, attacker: Node, target: Node) -> PackedInt32Array:
	var to: Dictionary = {}
	if interest:
		for n: Node in [attacker, target]:
			if n == null or not is_instance_valid(n):
				continue
			for p: int in interest.peers_seeing(n):
				to[p] = true
	for n: Node in [attacker, target]:  # donos sempre recebem
		if n is Player:
			to[(n as Player).peer_id] = true
	var me: int = multiplayer.get_unique_id()
	if not deliver_local:
		to.erase(me)
	for p: int in to:
		_pending.get_or_add(p, []).append(evt)
	return PackedInt32Array(to.keys())


func _physics_process(_delta: float) -> void:
	if _pending.is_empty() or not multiplayer.is_server():
		return
	flush()


## Servidor: manda o lote de cada peer (um RPC por peer por tick).
func flush() -> void:
	var tick: int = Ticks.now()
	var me: int = multiplayer.get_unique_id()
	var peers: PackedInt32Array = multiplayer.get_peers()
	for p: int in _pending:
		var bytes: PackedByteArray = HitEvent.pack_batch(_pending[p])
		sent_batches[p] = int(sent_batches.get(p, 0)) + 1
		sent_bytes[p] = int(sent_bytes.get(p, 0)) + bytes.size()
		last_batch[p] = _pending[p]
		if p == me:
			_receive(tick, bytes)
		elif p in peers:
			_rpc_batch.rpc_id(p, tick, bytes)
	_pending.clear()


@rpc("authority", "call_remote", "reliable", 1)
func _rpc_batch(server_tick: int, bytes: PackedByteArray) -> void:
	_receive(server_tick, bytes)


## Cliente: último server_tick recebido e o quadro local em que chegou.
var _seen_tick: int = 0
var _seen_frame: int = 0


## Cliente: estimativa do tick do servidor que este cliente vê agora (ADR-0004 decisão 6).
func view_tick() -> int:
	if multiplayer.is_server():
		return Ticks.now()
	return _seen_tick + (Engine.get_physics_frames() - _seen_frame) if _seen_tick > 0 else 0


func _receive(server_tick: int, bytes: PackedByteArray) -> void:
	if server_tick > _seen_tick:
		_seen_tick = server_tick
		_seen_frame = Engine.get_physics_frames()
	var world: World = get_parent() as World
	for evt: Dictionary in HitEvent.unpack_batch(bytes):
		evt["server_tick"] = server_tick
		evt["attacker_node"] = world.entity_from_id(evt["attacker"]) if world else null
		evt["target_node"] = world.entity_from_id(evt["target"]) if world else null
		hit_confirmed.emit(evt)
