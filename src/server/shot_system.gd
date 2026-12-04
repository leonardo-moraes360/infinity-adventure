class_name ShotSystem
extends Node
## Projéteis e áreas simulados no servidor (D7 e skills). Cada disparo anda em linha reta
## na velocidade da arma/skill e acerta o primeiro alvo vivo que cruzar o caminho (ou todos,
## se `pierce`), ou some no alcance. Áreas caem depois de `delay` e acertam todos no raio.
## O cliente só desenha; o dano e os efeitos são decididos aqui, via Player.server_apply_hit.

## {owner: Player, pos, dir, speed, left (m), damage, fx: {pierce, splash, ...}, hit: {}}
var _shots: Array[Dictionary] = []
## {owner: Player, pos, radius, delay, damage, fx}
var _areas: Array[Dictionary] = []


func fire(owner: Player, from: Vector3, dir: Vector3, speed: float, reach: float, damage: int, fx: Dictionary = {}) -> void:
	speed *= Weather.combat_factor(from, "velocidade_projetil")  # vento (habilidades §3.8)
	reach *= Weather.combat_factor(from, "alcance_projetil")  # neblina
	_shots.append({"owner": owner, "pos": from, "dir": dir, "speed": speed, "left": reach,
		"damage": damage, "fx": fx, "hit": {}})


func drop_area(owner: Player, at: Vector3, radius: float, delay: float, damage: int, fx: Dictionary = {}) -> void:
	_areas.append({"owner": owner, "pos": at, "radius": radius, "delay": delay, "damage": damage, "fx": fx})


func active() -> int:
	return _shots.size() + _areas.size()


func _physics_process(delta: float) -> void:
	step(delta)


## Avança tudo. Separado do _physics_process para os testes.
func step(delta: float) -> void:
	if _shots.is_empty() and _areas.is_empty():
		return
	var targets: Array = get_tree().get_nodes_in_group("targets")
	var keep: Array[Dictionary] = []
	for s: Dictionary in _shots:
		var owner: Player = s["owner"]
		if not is_instance_valid(owner):
			continue
		var travel: float = minf(s["speed"] * delta, s["left"])
		var to: Vector3 = s["pos"] + s["dir"] * travel
		var done: bool = false
		var candidates: Array = targets.filter(func(t: Node3D) -> bool: return not s["hit"].has(t.get_instance_id()))
		var hit: Node3D = Combat.first_on_segment(candidates, s["pos"], to)
		while hit:
			s["hit"][hit.get_instance_id()] = true
			_impact(owner, hit, s["damage"], s["fx"], targets)
			var pierce: Variant = s["fx"].get("pierce", false)
			if pierce is int:  # atravessa N alvos (Fagulha, §3.6)
				s["fx"]["pierce"] = int(pierce) - 1
				pierce = int(pierce) >= 1
			if not pierce:
				done = true
				break
			candidates = candidates.filter(func(t: Node3D) -> bool: return t != hit)
			hit = Combat.first_on_segment(candidates, s["pos"], to)
		if done:
			continue
		s["pos"] = to
		s["left"] -= travel
		if s["left"] > 0.001:
			keep.append(s)
	_shots = keep
	var pending: Array[Dictionary] = []
	for a: Dictionary in _areas:
		a["delay"] -= delta
		if a["delay"] > 0.0:
			pending.append(a)
			continue
		var owner: Player = a["owner"]
		if not is_instance_valid(owner):
			continue
		for t: Node3D in _in_radius(targets, a["pos"], a["radius"]):
			owner.server_apply_hit(t, a["damage"], a["fx"])
	_areas = pending


## Acerto de projétil: no alvo e, com `splash`, em todos em volta do ponto de impacto.
func _impact(owner: Player, hit: Node3D, damage: int, fx: Dictionary, targets: Array) -> void:
	var splash: float = float(fx.get("splash", 0.0))
	if splash <= 0.0:
		owner.server_apply_hit(hit, damage, fx)
		return
	for t: Node3D in _in_radius(targets, hit.position, splash):
		owner.server_apply_hit(t, damage, fx)


static func _in_radius(targets: Array, at: Vector3, radius: float) -> Array:
	return targets.filter(func(t: Node3D) -> bool:
		var d := Vector2(t.position.x - at.x, t.position.z - at.z)
		return not t.is_dead() and d.length() <= radius + Combat.TARGET_RADIUS)
