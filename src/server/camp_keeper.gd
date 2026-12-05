class_name CampKeeper
extends Node
## Servidor: passa o tempo das estruturas de acampamento (construcoes §3.6, §4.2): uma vez por
## segundo gasta a duração com o `k_clima` do tile e tira as que zeraram.

const STEP_S: float = 1.0

var world: World
var _acc: float = 0.0


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or world == null:
		return
	_acc += delta
	while _acc >= STEP_S:
		_acc -= STEP_S
		tick(STEP_S, WorldClock.now())


## Um passo de `dt` s no relógio do mundo `now`.
func tick(dt: float, now: float) -> void:
	for n: Node in world.placed.get_children():
		var p: Placed = n as Placed
		if p == null or p.is_queued_for_deletion():
			continue
		if p.wear(dt, p.climate_k(now)):
			world.on_placed_expired(p)
			p.queue_free()
