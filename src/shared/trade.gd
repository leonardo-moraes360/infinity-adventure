class_name Trade
extends RefCounted
## Sessão de troca direta entre dois jogadores (economia §3.8, V32): pedido que expira, ofertas
## de até 6 pilhas + ouro, trava e confirmação dupla (qualquer mudança destrava tudo).
## Só regra; quem move os itens e grava é o servidor (story troca/002).

const DATA: String = "res://data/economia/troca.json"
const PEDIDO: String = "pedido"
const ABERTA: String = "aberta"

var a: int
var b: int
var state: String = PEDIDO
var created_at: float
## peer -> {itens: [[slot, def, qty]], ouro}
var offers: Dictionary = {}
var locked: Dictionary = {}
var confirmed: Dictionary = {}


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


## Contexto de um jogador para as regras: {zona, pos: Vector3, combate: bool, caido: bool}.
static func ctx(zone: int, pos: Vector3, in_combat: bool, dead: bool) -> Dictionary:
	return {"zona": zone, "pos": pos, "combate": in_combat, "caido": dead}


## Pode pedir troca? Devolve "" ou o motivo (economia §3.8 itens 1 e 2).
static func can_request(from: Dictionary, to: Dictionary) -> String:
	var d: Dictionary = cfg()
	var safe: int = int(d.get("zona_segura", 1))
	if int(from["zona"]) != safe or int(to["zona"]) != safe:
		return "Troca só dentro da Vila."
	if bool(from["caido"]) or bool(to["caido"]):
		return "Ninguém troca caído."
	if bool(from["combate"]) or bool(to["combate"]):
		return "Não dá para trocar em combate."
	if (from["pos"] as Vector3).distance_to(to["pos"]) > float(d.get("pedir_m", 5.0)):
		return "Chegue mais perto para trocar."
	return ""


## A sessão em andamento cai? (economia §3.8 item 4: > 8 m, combate, caído.) "" = segue.
static func break_reason(pa: Dictionary, pb: Dictionary) -> String:
	if (pa["pos"] as Vector3).distance_to(pb["pos"]) > float(cfg().get("cancela_m", 8.0)):
		return "Longe demais: troca cancelada."
	if bool(pa["combate"]) or bool(pb["combate"]):
		return "Combate: troca cancelada."
	if bool(pa["caido"]) or bool(pb["caido"]):
		return "Alguém caiu: troca cancelada."
	if int(pa["zona"]) != int(cfg().get("zona_segura", 1)) or int(pb["zona"]) != int(cfg().get("zona_segura", 1)):
		return "Saiu da Vila: troca cancelada."
	return ""


## O item pode ir para a troca? `reserved` = unidades presas por missão ativa (itens §5).
static func item_reason(def: String, qty: int, have: int, reserved: int) -> String:
	if def in cfg().get("itens_de_missao", []):
		return "Item de missão não se troca."
	if qty <= 0 or qty > have:
		return "Você não tem tudo isso."
	if qty > have - reserved:
		return "Parte disso está reservada para uma missão."
	return ""


func _init(from_peer: int, to_peer: int, now: float) -> void:
	a = from_peer
	b = to_peer
	created_at = now
	for p: int in [a, b]:
		offers[p] = {"itens": [], "ouro": 0}
		locked[p] = false
		confirmed[p] = false


func has(peer: int) -> bool:
	return peer == a or peer == b


func other(peer: int) -> int:
	return b if peer == a else a


## O pedido passou do prazo sem resposta?
func expired(now: float) -> bool:
	return state == PEDIDO and now - created_at > float(cfg().get("pedido_s", 30.0))


## O convidado aceita: abre a janela.
func accept(peer: int) -> bool:
	if state != PEDIDO or peer != b:
		return false
	state = ABERTA
	return true


## Troca a oferta de `peer`: itens [[slot, def, qty]] e ouro. `check` (def, qty, slot) -> motivo
## valida cada pilha; `gold_have` é o ouro que ele tem. Qualquer mudança destrava os dois lados.
## Devolve "" ou o motivo (e a oferta não muda).
func set_offer(peer: int, items: Array, gold: int, gold_have: int, check: Callable) -> String:
	if state != ABERTA or not has(peer):
		return "Nenhuma troca aberta."
	if items.size() > int(cfg().get("pilhas", 6)):
		return "No máximo %d pilhas." % int(cfg().get("pilhas", 6))
	if gold < 0 or gold > gold_have:
		return "Você não tem esse ouro."
	var slots: Dictionary = {}
	for it: Array in items:
		if slots.has(int(it[0])):
			return "A mesma pilha duas vezes."
		slots[int(it[0])] = true
		var why: String = check.call(String(it[1]), int(it[2]), int(it[0]))
		if why != "":
			return why
	var new_offer: Dictionary = {"itens": items.duplicate(true), "ouro": gold}
	if new_offer != offers[peer]:
		offers[peer] = new_offer
		_unlock_all()
	return ""


func _unlock_all() -> void:
	for p: int in [a, b]:
		locked[p] = false
		confirmed[p] = false


## Trava a própria oferta (etapa a).
func lock(peer: int) -> bool:
	if state != ABERTA or not has(peer):
		return false
	locked[peer] = true
	return true


## Confirma a tela final (etapa b): só com os dois travados.
func confirm(peer: int) -> bool:
	if state != ABERTA or not has(peer) or not (bool(locked[a]) and bool(locked[b])):
		return false
	confirmed[peer] = true
	return true


## Os dois confirmaram: o servidor executa.
func ready() -> bool:
	return state == ABERTA and bool(confirmed[a]) and bool(confirmed[b])


## Ouro num só sentido acima do alerta e nada de volta (vigia, economia §3.8 item 6).
func flagged() -> bool:
	var lim: int = int(cfg().get("alerta_ouro", 300))
	for p: int in [a, b]:
		var q: int = other(p)
		if int(offers[p]["ouro"]) > lim and int(offers[q]["ouro"]) == 0 and (offers[q]["itens"] as Array).is_empty():
			return true
	return false


## Vista para o cliente de `peer`: as duas ofertas e os estados.
func view(peer: int) -> Dictionary:
	var q: int = other(peer)
	return {"estado": state, "minha": offers[peer], "dele": offers[q],
		"travei": locked[peer], "travou": locked[q], "confirmei": confirmed[peer], "confirmou": confirmed[q]}
