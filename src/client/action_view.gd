class_name ActionView
extends RefCounted
## Cliente: lê o campo replicado `action` de uma entidade (ADR-0004 decisão 3) e a predição
## local do dono (decisão 5). Puro, sem nó: diz o que a apresentação deve fazer.
##
## O cliente não converte tick do servidor em hora local: segura o preparo pelos
## windup_ticks inteiros a partir de quando recebeu (vê o mundo uma ida atrasado).

## Índices do PackedInt32Array `action`.
enum { SEQ, CODE, START, WINDUP, ACTIVE, RECOVER, AIM_X, AIM_Z, CLIENT_SEQ, FLAGS }

## Margem além do RTT para a confirmação da ação prevista chegar (s).
const PREDICT_MARGIN_S: float = 0.1

var _last_seq: int = -1
var _last_flags: int = 0
## Predição do dono: client_seq esperado e prazo (s do relógio local); 0 = nenhuma.
var predicted_seq: int = 0
var predict_deadline: float = 0.0
var _next_client_seq: int = 0


## Nova ação recebida? Devolve {event: "start" | "cancel" | "none", fire_in: s até o efeito,
## predicted: true se o dono já começou a animação desta ação}.
func on_action(a: PackedInt32Array) -> Dictionary:
	if a.size() < 10:
		return {"event": "none"}
	var seq: int = a[SEQ]
	var flags: int = a[FLAGS]
	if seq == _last_seq and flags == _last_flags:
		return {"event": "none"}
	var first_seen: bool = _last_seq < 0
	var same: bool = seq == _last_seq
	_last_seq = seq
	_last_flags = flags
	if flags & ActionRunner.FLAG_CANCELLED:
		if predicted_seq != 0 and a[CLIENT_SEQ] == predicted_seq:
			predicted_seq = 0
		return {"event": "cancel"}
	if same or first_seen:
		return {"event": "none"}  # entrou já em andamento (spawn): nada a tocar
	var predicted: bool = predicted_seq != 0 and a[CLIENT_SEQ] == predicted_seq
	if predicted:
		predicted_seq = 0
		predict_deadline = 0.0
	return {"event": "start", "fire_in": float(a[WINDUP]) / NetConfig.TICK_HZ, "predicted": predicted,
		"code": a[CODE], "aim": Vector2(a[AIM_X], a[AIM_Z]) / 100.0, "flags": flags,
		"windup_s": float(a[WINDUP]) / NetConfig.TICK_HZ}


## Dono: registra uma ação prevista e devolve o client_seq a mandar ao servidor.
func predict(now_s: float, rtt_s: float) -> int:
	_next_client_seq += 1
	predicted_seq = _next_client_seq
	predict_deadline = now_s + rtt_s + PREDICT_MARGIN_S
	return predicted_seq


## Dono: a predição venceu sem confirmação (ou o servidor recusou)? Corta a animação.
func prediction_failed(now_s: float) -> bool:
	if predicted_seq != 0 and now_s > predict_deadline:
		predicted_seq = 0
		return true
	return false


## Recusa explícita do servidor (cue de erro): cancela a predição pendente.
func refuse() -> bool:
	if predicted_seq == 0:
		return false
	predicted_seq = 0
	return true


## Fases vistas pelo cliente `t` ticks depois de receber: "windup", "active", "recover", "done".
static func phase_at(a: PackedInt32Array, t: int) -> String:
	if a.size() < 10 or a[FLAGS] & ActionRunner.FLAG_CANCELLED:
		return "done"
	if t < a[WINDUP]:
		return "windup"
	if t < a[WINDUP] + a[ACTIVE]:
		return "active"
	if t < a[WINDUP] + a[ACTIVE] + a[RECOVER]:
		return "recover"
	return "done"
