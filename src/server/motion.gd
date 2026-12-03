class_name Motion
extends RefCounted
## Deslocamento por ticks no servidor (ADR-0004 decisão 8; habilidades §3.1 regra 4).
## Rolamento, Investida, Recuo, Teleporte e empurrão andam um passo por tick ao longo da
## duração, com colisão (WorldLayout.slide). O caminho é calculado inteiro no início:
## o mapa é estático, então já se sabe se vai bater na parede (o HitEvent leva o aviso).

## Fração mínima do passo que precisa avançar na direção; abaixo disso bateu na parede.
const BLOCKED_FRACTION: float = 0.5

## Posições restantes, uma por tick.
var _path: Array[Vector3] = []
var _on_done: Callable
## Bateu na parede antes do fim.
var hit_wall: bool = false
## Distância que sobrou ao bater (o GDD a converte em Desequilibrado).
var remaining: float = 0.0
## Direção do deslocamento (no chão).
var dir: Vector3 = Vector3.ZERO


## Começa um deslocamento de `distance` m na direção `direction` em `ticks` passos.
## `on_done` é chamado no tick do último passo (Investida acerta aí).
func start(from: Vector3, direction: Vector3, distance: float, ticks: int, on_done: Callable = Callable()) -> void:
	dir = Vector3(direction.x, 0, direction.z).normalized()
	var plan: Dictionary = simulate(from, dir * distance, ticks)
	_path = plan["path"]
	hit_wall = plan["blocked"]
	remaining = plan["remaining"]
	_on_done = on_done
	if _path.is_empty() and on_done.is_valid():
		on_done.call()


## Teleporte percorrido: linha reta até `to` em `ticks`, sem colisão no meio (o destino já
## foi validado por quem chamou).
func start_free(from: Vector3, to: Vector3, ticks: int, on_done: Callable = Callable()) -> void:
	dir = Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	_path = []
	hit_wall = false
	remaining = 0.0
	var n: int = maxi(1, ticks)
	for i: int in range(1, n + 1):
		var p: Vector3 = from.lerp(to, float(i) / n)
		p.y = WorldLayout.height_at(p) if i == n else lerpf(from.y, to.y, float(i) / n)
		_path.append(p)
	_on_done = on_done


## Plano puro: {path: posições por tick, blocked, remaining, end}.
static func simulate(from: Vector3, offset: Vector3, ticks: int) -> Dictionary:
	var path: Array[Vector3] = []
	var n: int = maxi(1, ticks)
	var step: Vector3 = Vector3(offset.x, 0, offset.z) / n
	var step_len: float = step.length()
	var pos: Vector3 = from
	var blocked: bool = false
	var remaining: float = 0.0
	if step_len < 0.0001:
		return {"path": path, "blocked": false, "remaining": 0.0, "end": from}
	var unit: Vector3 = step / step_len
	for i: int in n:
		var next: Vector3 = WorldLayout.slide(pos, step)
		var advanced: float = Vector3(next.x - pos.x, 0, next.z - pos.z).dot(unit)
		if advanced < step_len * BLOCKED_FRACTION:
			blocked = true
			remaining = step_len * (n - i) - maxf(0.0, advanced)
			if advanced > 0.0:
				path.append(next)
			break
		pos = next
		path.append(pos)
	return {"path": path, "blocked": blocked, "remaining": remaining,
		"end": path[-1] if not path.is_empty() else from}


## Em andamento?
func active() -> bool:
	return not _path.is_empty()


## Próxima posição (um tick). Chama `on_done` no último passo.
func step(current: Vector3) -> Vector3:
	if _path.is_empty():
		return current
	var p: Vector3 = _path.pop_front()
	if _path.is_empty() and _on_done.is_valid():
		var cb: Callable = _on_done
		_on_done = Callable()
		cb.call()
	return p


## Para (morte, por exemplo) sem chamar on_done.
func stop() -> void:
	_path.clear()
	_on_done = Callable()
