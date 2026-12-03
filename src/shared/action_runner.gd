class_name ActionRunner
extends RefCounted
## Máquina de fases de uma ação (ADR-0004 decisão 2; habilidades §3.1, §3.2, §5).
## Pura, sem nó: serve jogador, lobo e animal. Tempos em ticks do servidor; o "agora" é
## sempre passado pelo chamador (Ticks.now() em jogo, um inteiro nos testes).
##
## Comando (Dictionary), com tempos em SEGUNDOS lidos dos dados e convertidos aqui:
##   id (String), code (int, id compacto para o campo `action`), windup, active, recover (s),
##   cancel ("none" | "windup" | "recover" | "any"), move (bool), aim (Vector2),
##   client_seq (int), flags (int), recover_locked (bool: recover que o Rolamento não corta).
##
## Fases: preparo [start, start+windup) → ativo [.., +active) → recuperação [.., +recover).
## step() devolve as transições do tick: WINDUP_END (pagar custo e iniciar recarga),
## ACTIVE_START (aplicar o efeito) e DONE.

enum { WINDUP_END, ACTIVE_START, DONE }
enum Phase { IDLE, WINDUP, ACTIVE, RECOVER }

## Bits de `flags` no campo `action`.
const FLAG_CANCELLED: int = 1
const FLAG_CLOSER: int = 2
const FLAG_GRACE: int = 4
const FLAG_CIRCUIT: int = 8

## Buffer de comando (habilidades §3.1 regra 1, knob 0,1–0,3 s).
var buffer_s: float = 0.2

var seq: int = 0
var id: String = ""
var code: int = 0
var start: int = 0
var windup: int = 0
var active: int = 0
var recover: int = 0
var cancel: String = "none"
var move: bool = true
var aim: Vector2 = Vector2.ZERO
var client_seq: int = 0
var flags: int = 0
var recover_locked: bool = false
## Já emitiu WINDUP_END (custo pago) / ACTIVE_START.
var paid: bool = false
var fired: bool = false

## Comando corrente (o Dictionary recebido; callbacks do dono ficam nele).
var current: Dictionary = {}

var _buffer: Dictionary = {}
var _buffer_until: int = -1


## Entra na hora se livre (devolve true); senão guarda no buffer, substituindo o que já
## estava lá (nunca dois na fila), e devolve false.
func request(cmd: Dictionary, now: int) -> bool:
	if not is_busy():
		_begin(cmd, now)
		return true
	_buffer = cmd
	_buffer_until = now + Ticks.from_s(buffer_s)
	return false


## Avança até `now` e devolve as transições que aconteceram (em ordem). Comando no buffer
## sai assim que a ação corrente termina, se ainda estiver dentro da janela.
func step(now: int) -> Array[int]:
	var out: Array[int] = []
	for guard: int in 4:  # uma ação + no máximo uma do buffer por tick (folga)
		if is_busy():
			if not paid and now >= start + windup:
				paid = true
				out.append(WINDUP_END)
			if not fired and now >= start + windup:
				fired = true
				out.append(ACTIVE_START)
			if now >= start + windup + active + recover:
				id = ""
				out.append(DONE)
			else:
				break
		if _buffer.is_empty():
			break
		if now > _buffer_until:
			_buffer = {}
			break
		var cmd: Dictionary = _buffer
		_buffer = {}
		_begin(cmd, now)
	return out


## Rolamento (§3.1 regra 2): cancela o preparo de ação com `cancel` em windup/any (sem
## pagar nem recarregar) e a recuperação de qualquer ação, menos o recover travado do
## próprio Rolamento. Devolve true se cancelou.
func cancel_by_roll(now: int) -> bool:
	match phase(now):
		Phase.WINDUP:
			if cancel != "windup" and cancel != "any":
				return false
		Phase.RECOVER:
			if recover_locked:
				return false
		_:
			return false
	_stop()
	return true


## Morte ou outra interrupção forçada: cancela sem pagar (se ainda não pagou) e limpa o
## buffer. Devolve true se havia ação.
func abort() -> bool:
	_buffer = {}
	if not is_busy():
		return false
	_stop()
	return true


func is_busy() -> bool:
	return id != ""


func phase(now: int) -> Phase:
	if not is_busy():
		return Phase.IDLE
	if now < start + windup:
		return Phase.WINDUP
	if now < start + windup + active:
		return Phase.ACTIVE
	return Phase.RECOVER


## Pode andar agora? (livre, ou no preparo de ação com `move`).
func can_move(now: int) -> bool:
	var ph: Phase = phase(now)
	return ph == Phase.IDLE or (ph == Phase.WINDUP and move)


## Tick em que o preparo termina (o `windup_until` do bestiário).
func windup_until() -> int:
	return start + windup


func has_buffered() -> bool:
	return not _buffer.is_empty()


## Comando no buffer (vazio se nenhum).
func buffered() -> Dictionary:
	return _buffer


## Campo replicado `action` (ADR-0004 decisão 3):
## [seq, action_id, start_tick, windup, active, recover, aim_x_cm, aim_z_cm, client_seq, flags]
func to_packed() -> PackedInt32Array:
	return PackedInt32Array([seq, code, start, windup, active, recover,
		roundi(aim.x * 100.0), roundi(aim.y * 100.0), client_seq, flags])


func _begin(cmd: Dictionary, now: int) -> void:
	seq += 1
	current = cmd
	id = String(cmd.get("id", "acao"))
	code = int(cmd.get("code", 0))
	start = now
	windup = Ticks.from_s(float(cmd.get("windup", 0.0)))
	active = maxi(1, Ticks.from_s(float(cmd.get("active", 0.0))))  # golpe: 1 tick
	recover = Ticks.from_s(float(cmd.get("recover", 0.0)))
	cancel = String(cmd.get("cancel", "none"))
	move = bool(cmd.get("move", false))
	aim = cmd.get("aim", Vector2.ZERO)
	client_seq = int(cmd.get("client_seq", 0))
	flags = int(cmd.get("flags", 0)) & ~FLAG_CANCELLED
	recover_locked = bool(cmd.get("recover_locked", false))
	paid = false
	fired = false


func _stop() -> void:
	id = ""
	flags |= FLAG_CANCELLED
