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
		if p.kind == "bau" and _keep_chest(p, now):
			continue
		if p.wear(dt, p.climate_k(now)):
			world.on_placed_expired(p)
			p.queue_free()


## Baú (construcoes §3.6): com itens e o dono online não expira; dono offline além da
## carência esvazia no guarda-volumes e some. Devolve true se já tratou este passo.
func _keep_chest(p: Placed, now: float) -> bool:
	var online: bool = world.players.get_children().any(func(n: Node) -> bool:
		return n is Player and (n as Player).owner_key() == p.owner_key)
	if online:
		p.offline_since = -1.0
		if p.has_items():
			p.left_s = maxf(p.left_s - STEP_S, 1.0)  # gasta, mas não some com itens e o dono por perto
			p.wear(0.0)
			return true
		return false
	if p.offline_since < 0.0:
		p.offline_since = now
	if now - p.offline_since >= float(PlacedRules.cfg().get("bau", {}).get("carencia_s", 600)):
		world.on_placed_expired(p)
		p.queue_free()
		return true
	return false
