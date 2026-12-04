class_name Interest
extends Node
## Área de interesse no servidor (ADR 0003, decisão 5).
##
## Cada jogador remoto só recebe as entidades perto dele: entra no interesse o que está nos
## 3 × 3 chunks em volta do personagem e sai só o que fica fora dos 5 × 5 (histerese, para
## nada piscar na borda). A aplicação é por MultiplayerSynchronizer.set_visibility_for:
## o MultiplayerSpawner cria e remove o nó no cliente conforme a visibilidade.
##
## Entidades = filhos de Players, Monsters, Villagers e Loot com um nó "Sync"; o primeiro
## root é o dos jogadores (nome do nó = peer id). O próprio
## personagem é sempre visível para o dono (senão os RPCs dele falhariam).

const RATE_HZ: float = 4.0
## Distância em chunks (Chebyshev) para entrar e para sair do interesse.
const ENTER: int = 1
const LEAVE: int = 2

var _roots: Array[Node] = []
var _acc: float = 0.0
var _dirty: bool = false
## peer_id -> { entidade (Node) -> true } com o que está visível para ele.
var _visible: Dictionary = {}
## Índice reverso: entidade -> { peer_id -> true } (quem a vê; sem o dono do personagem).
var _seen_by: Dictionary = {}


func setup(roots: Array[Node], players: Node) -> void:
	_roots = roots
	for root: Node in roots:
		root.child_entered_tree.connect(func(_n: Node) -> void: _dirty = true)
	players.child_entered_tree.connect(_on_player_added)
	multiplayer.peer_disconnected.connect(_forget_peer)


## Decide quem entra e quem sai do interesse de um jogador. Puro, para testar sem rede.
## `shown`: entidade -> true (o que ele vê agora). `chunks`: entidade -> chunk atual.
## Retorna [entram, saem].
static func diff(player_chunk: Vector2i, shown: Dictionary, chunks: Dictionary) -> Array:
	var enter: Array = []
	var leave: Array = []
	for e: Variant in chunks:
		var d: Vector2i = (chunks[e] - player_chunk).abs()
		var dist: int = maxi(d.x, d.y)
		if shown.has(e):
			if dist > LEAVE:
				leave.append(e)
		elif dist <= ENTER:
			enter.append(e)
	for e: Variant in shown:
		if not chunks.has(e):
			leave.append(e)  # entidade saiu do mundo
	return [enter, leave]


func _physics_process(delta: float) -> void:
	_acc += delta
	# entidade nova (lobo que nasceu, item no chão) aparece já no próximo frame
	if _acc < 1.0 / RATE_HZ and not _dirty:
		return
	_acc = 0.0
	refresh()


## Recalcula o interesse de todos os jogadores remotos agora.
func refresh() -> void:
	_dirty = false
	var chunks: Dictionary = {}
	for root: Node in _roots:
		for e: Node in root.get_children():
			if e is Node3D and e.has_node("Sync") and not e.is_queued_for_deletion():
				chunks[e] = WorldLayout.chunk_of(e.position)
	for p: Node in _roots[0].get_children():
		var player := p as Node3D
		if player == null or not player.has_node("Sync") or player.is_queued_for_deletion():
			continue
		var peer: int = _peer_of(player)
		if peer == multiplayer.get_unique_id():
			continue
		var shown: Dictionary = _visible.get_or_add(peer, {})
		shown.erase(player)  # o próprio personagem fica fora da conta: sempre visível
		var own_chunks: Dictionary = chunks.duplicate()
		own_chunks.erase(player)
		for e: Node in chunks:  # alvo de passo: só para quem tem o passo (missoes §3.6)
			if e.has_method("can_be_seen_by") and not e.can_be_seen_by(peer):
				own_chunks.erase(e)
		var changes: Array = diff(WorldLayout.chunk_of(player.position), shown, own_chunks)
		for e: Node in changes[0]:
			_set_visible(e, peer, true)
			shown[e] = true
			_seen_by.get_or_add(e, {})[peer] = true
		for e: Variant in changes[1]:
			if is_instance_valid(e):
				_set_visible(e, peer, false)
			shown.erase(e)
			_unsee(e, peer)


## Quantas entidades cada jogador vê, fora ele mesmo (para testes e métricas).
func visible_count(peer: int) -> int:
	return _visible.get(peer, {}).size()


## O jogador `peer` recebe a entidade `e`? (o próprio personagem, sempre)
func sees(peer: int, e: Node) -> bool:
	return (e.get_parent() == _roots[0] and _peer_of(e) == peer) or _visible.get(peer, {}).has(e)


## Peers que recebem a entidade `e` agora (índice reverso; ADR-0004, CombatFeed).
## Inclui o dono, se `e` é um personagem.
func peers_seeing(e: Node) -> PackedInt32Array:
	var out: Dictionary = _seen_by.get(e, {}).duplicate()
	if e.get_parent() == _roots[0]:
		out[_peer_of(e)] = true
	return PackedInt32Array(out.keys())


func _unsee(e: Variant, peer: int) -> void:
	var by: Dictionary = _seen_by.get(e, {})
	by.erase(peer)
	if by.is_empty():
		_seen_by.erase(e)


func _forget_peer(peer: int) -> void:
	for e: Variant in _visible.get(peer, {}):
		_unsee(e, peer)
	_visible.erase(peer)


func _on_player_added(node: Node) -> void:
	# O dono precisa receber o próprio personagem já; o resto vem no próximo refresh.
	if node.has_node("Sync") and _peer_of(node) != multiplayer.get_unique_id():
		_set_visible(node, _peer_of(node), true)


## O nome do nó do personagem é o peer id (World.spawn_player); vale antes do _ready.
static func _peer_of(player: Node) -> int:
	return str(player.name).to_int()


func _set_visible(e: Node, peer: int, value: bool) -> void:
	if not multiplayer.get_peers().has(peer):
		return  # peer já saiu (ou teste sem rede): só a contabilidade muda
	var sync: MultiplayerSynchronizer = e.get_node("Sync")
	sync.set_visibility_for(peer, value)
