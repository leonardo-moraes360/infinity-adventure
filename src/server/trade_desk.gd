class_name TradeDesk
extends Node
## Mesa de trocas do servidor (economia §3.8): guarda as sessões (`Trade`), cancela as que
## caem (distância, combate, caído, saiu da Vila, desconectou, pedido vencido) e executa a
## troca confirmada de forma atômica: valida espaço, peso e ouro dos dois, move tudo e grava
## os dois personagens numa transação só (ADR 0002). Falhou qualquer coisa: nada muda.

var world: World
## Sessões abertas: cada peer aponta para a sua (os dois lados dividem o mesmo objeto).
var by_peer: Dictionary = {}


func _physics_process(_delta: float) -> void:
	if multiplayer.is_server() and world:
		tick(Time.get_ticks_msec() / 1000.0)


func _player(peer: int) -> Player:
	return world.get_player(peer) if world else null


## Contexto de regra de um jogador (zona, posição, combate, caído).
func ctx_of(p: Player) -> Dictionary:
	var combat: bool = p._now() - p._last_combat < float(Trade.cfg().get("combate_s", 5.0))
	return Trade.ctx(WorldLayout.zone(floori(p.position.x), floori(p.position.z)), p.position, combat, p.stats.is_dead())


## `from` pede troca a `to`. Devolve "" ou o motivo.
func request(from: Player, to: Player, now: float) -> String:
	if from == to or to == null:
		return "Ninguém para trocar."
	if by_peer.has(from.peer_id) or by_peer.has(to.peer_id):
		return "Já há uma troca em andamento."
	var why: String = Trade.can_request(ctx_of(from), ctx_of(to))
	if why != "":
		return why
	var t := Trade.new(from.peer_id, to.peer_id, now)
	by_peer[from.peer_id] = t
	by_peer[to.peer_id] = t
	_send(t)
	return ""


func session_of(peer: int) -> Trade:
	return by_peer.get(peer)


## Encerra a sessão sem mover nada e avisa os dois.
func cancel(t: Trade, why: String) -> void:
	for p: int in [t.a, t.b]:
		by_peer.erase(p)
		var pl: Player = _player(p)
		if pl:
			if why != "":
				pl.notify(why)
			pl.send_trade_view({})


## Uma volta: pedidos vencidos e sessões que caíram.
func tick(now: float) -> void:
	var seen: Dictionary = {}
	for t: Trade in by_peer.values():
		if seen.has(t):
			continue
		seen[t] = true
		var pa: Player = _player(t.a)
		var pb: Player = _player(t.b)
		if pa == null or pb == null:
			cancel(t, "O outro jogador saiu: troca cancelada.")
		elif t.expired(now):
			cancel(t, "O pedido de troca venceu.")
		else:
			var why: String = Trade.break_reason(ctx_of(pa), ctx_of(pb))
			if why != "":
				cancel(t, why)


## Checagem de uma pilha da oferta de `p` (item de missão, reserva, dono do slot).
func check_for(p: Player) -> Callable:
	return func(def: String, qty: int, slot: int) -> String:
		var it: Variant = p.inventory.slots[slot] if p.inventory.is_valid_slot(slot) else null
		if it == null or String(it["def"]) != def:
			return "Esse item não está mais aí."
		return Trade.item_reason(def, qty, int(it["qty"]), Quests.reserved(p.stats.quests, def))


## Ação de `p` na sua sessão. Devolve "" ou o motivo.
func act(p: Player, action: String, items: Array = [], gold: int = 0) -> String:
	var t: Trade = session_of(p.peer_id)
	if t == null:
		return "Nenhuma troca aberta."
	var why: String = ""
	match action:
		"aceitar":
			why = "" if t.accept(p.peer_id) else "Não há pedido para aceitar."
		"recusar", "cancelar":
			cancel(t, "Troca cancelada.")
			return ""
		"oferta":
			why = t.set_offer(p.peer_id, items, gold, p.stats.gold, check_for(p))
		"travar":
			why = "" if t.lock(p.peer_id) else "Nada para travar."
		"confirmar":
			why = "" if t.confirm(p.peer_id) else "Os dois precisam travar antes."
			if why == "" and t.ready():
				var res: String = execute(t)
				cancel(t, "" if res == "" else res)
				if res == "":
					for q: int in [t.a, t.b]:
						_player(q).notify("Troca feita.")
				return res
	if why != "":
		p.notify(why)
	_send(t)
	return why


func _send(t: Trade) -> void:
	for q: int in [t.a, t.b]:
		var pl: Player = _player(q)
		if pl:
			var v: Dictionary = t.view(q)
			var who: String = Session.account_name(t.other(q))
			v["com"] = who if who != "" else "J%d" % t.other(q)
			v["pedi"] = q == t.a
			pl.send_trade_view(v)


## Executa a troca confirmada. Devolve "" ou o motivo (e nada muda).
func execute(t: Trade) -> String:
	var pa: Player = _player(t.a)
	var pb: Player = _player(t.b)
	if pa == null or pb == null:
		return "O outro jogador saiu."
	for pair: Array in [[pa, t.offers[t.a]], [pb, t.offers[t.b]]]:  # a oferta ainda vale agora
		var p: Player = pair[0]
		if int(pair[1]["ouro"]) > p.stats.gold:
			return "Ouro mudou: troca cancelada."
		for it: Array in pair[1]["itens"]:
			if check_for(p).call(String(it[1]), int(it[2]), int(it[0])) != "":
				return "Um item mudou: troca cancelada."
	var snap_a: Array = pa.inventory.snapshot()
	var snap_b: Array = pb.inventory.snapshot()
	var gold_a: int = pa.stats.gold
	var gold_b: int = pb.stats.gold
	var changed_a: PackedInt32Array = []
	var changed_b: PackedInt32Array = []
	var give_a: Array = _take(pa, t.offers[t.a]["itens"], changed_a)
	var give_b: Array = _take(pb, t.offers[t.b]["itens"], changed_b)
	var fits: bool = _put(pb, give_a, changed_b) and _put(pa, give_b, changed_a)
	var ga: int = int(t.offers[t.a]["ouro"])
	var gb: int = int(t.offers[t.b]["ouro"])
	var new_a: int = gold_a - ga + gb
	var new_b: int = gold_b - gb + ga
	fits = fits and new_a <= CharacterStats.max_gold() and new_b <= CharacterStats.max_gold()
	fits = fits and _carries(pa) and _carries(pb)
	if not fits:
		pa.inventory.restore(snap_a)
		pb.inventory.restore(snap_b)
		return "Não cabe tudo (espaço, peso ou ouro): troca cancelada."
	pa.stats.gold = new_a  # troca não é fonte nem sumidouro (economia §3.8 item 6)
	pb.stats.gold = new_b
	if not Session.commit_trade(pa, pb, changed_a, changed_b, snap_a, snap_b):
		pa.stats.gold = gold_a
		pb.stats.gold = gold_b
		return "Falha ao gravar: troca desfeita."
	Telemetry.trade(Session.account_name(t.a), Session.account_name(t.b), ga, gb,
		(t.offers[t.a]["itens"] as Array).size(), (t.offers[t.b]["itens"] as Array).size(), t.flagged())
	for p: Player in [pa, pb]:
		p.stats.progressed.emit()
		p.send_inventory()
		p._publish_state()
	return ""


## Tira as pilhas oferecidas do inventário; devolve [[def, qty, data]].
func _take(p: Player, items: Array, changed: PackedInt32Array) -> Array:
	var out: Array = []
	for it: Array in items:
		var inst: Dictionary = p.inventory.slots[int(it[0])]
		out.append([String(inst["def"]), int(it[2]), (inst["data"] as Dictionary).duplicate(true)])
		for s: int in p.inventory.remove_at(int(it[0]), int(it[2])):
			if not s in changed:
				changed.append(s)
	return out


## Põe as pilhas no inventário; false se não coube tudo.
func _put(p: Player, items: Array, changed: PackedInt32Array) -> bool:
	for it: Array in items:
		var res: Dictionary = p.inventory.add(String(it[0]), int(it[1]), it[2])
		for s: int in res["changed"]:
			if not s in changed:
				changed.append(s)
		if int(res["added"]) < int(it[1]):
			return false
	return true


## Ainda anda com o que carrega (peso até o limite de travar)?
func _carries(p: Player) -> bool:
	return (p.inventory.weight() + p.equipment.weight()) / p.max_carry() <= Inventory.LOAD_STUCK
