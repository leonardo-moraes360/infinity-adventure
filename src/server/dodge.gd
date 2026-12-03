class_name DodgeHistory
extends RefCounted
## Esquiva compensada (ADR-0004 decisão 6; habilidades §3.1 regra 5d). Por jogador, no
## relógio de ticks dele: histórico curto de {posição, invulnerável}, janelas de i-frame dos
## Rolamentos (que podem começar no passado, no view_tick do cliente) e mordidas pendentes
## esperando `w` antes de aplicar. Dano aplicado nunca volta; mobs não são rebobinados.

var _hist: Array = []  # [tick, pos, invuln], mais novo no fim
var _rolls: Array = []  # [de, até) em ticks
var _pending: Array[Dictionary] = []


## Grava o estado do tick (um por tick, até Combat.DODGE_HISTORY_TICKS).
func record(tick: int, pos: Vector3, invuln: bool) -> void:
	_hist.append([tick, pos, invuln])
	while _hist.size() > Combat.DODGE_HISTORY_TICKS:
		_hist.pop_front()
	while not _rolls.is_empty() and _rolls[0][1] < tick - Combat.DODGE_HISTORY_TICKS:
		_rolls.pop_front()


## Posição no tick (ou a mais antiga guardada; null sem histórico).
func pos_at(tick: int) -> Variant:
	if _hist.is_empty():
		return null
	for i: int in range(_hist.size() - 1, -1, -1):
		if _hist[i][0] <= tick:
			return _hist[i][1]
	return _hist[0][1]


## Há registro exato deste tick?
func has_tick(tick: int) -> bool:
	return not _hist.is_empty() and int(_hist[-1][0]) >= tick and int(_hist[0][0]) <= tick


## view_tick limitado a [agora − R_ESQUIVA, agora] (o cliente não compra mais que 150 ms).
static func clamp_view(view_tick: int, now: int) -> int:
	return clampi(view_tick, now - Ticks.from_s(Combat.R_ESQUIVA_S), now)


## Rolamento: i-frame valendo a partir do view_tick (limitado) por `invuln_ticks`.
func add_roll(view_tick: int, now: int, invuln_ticks: int) -> void:
	var from: int = clamp_view(view_tick, now)
	_rolls.append([from, from + invuln_ticks])


## Invulnerável no tick? (histórico gravado ou janela de Rolamento que o cobre)
func invuln_at(tick: int) -> bool:
	for r: Array in _rolls:
		if tick >= r[0] and tick < r[1]:
			return true
	for h: Array in _hist:
		if h[0] == tick:
			return h[2]
	return false


## Espera da mordida (ticks): min(R_ESQUIVA, RTT/2 + 1 tick).
static func wait_ticks(rtt_ms: float) -> int:
	return mini(Ticks.from_s(Combat.R_ESQUIVA_S), Ticks.from_s(rtt_ms / 2000.0) + 1)


## Agenda uma mordida que acertou no fim do preparo `e` para aplicar em `due`.
func add_pending(hit: Dictionary, e: int, due: int) -> void:
	hit["e"] = e
	hit["due"] = due
	_pending.append(hit)


## Mordidas cuja hora chegou (saem da fila).
func due(now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for h: Dictionary in _pending:
		if int(h["due"]) <= now:
			out.append(h)
		else:
			keep.append(h)
	_pending = keep
	return out


func pending_count() -> int:
	return _pending.size()


## Morte/limpeza: descarta pendências.
func clear_pending() -> void:
	_pending.clear()
