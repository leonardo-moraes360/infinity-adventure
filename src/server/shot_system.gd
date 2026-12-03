class_name ShotSystem
extends Node
## Projéteis simulados no servidor (D7). Cada disparo anda em linha reta na velocidade
## da arma; acerta o primeiro alvo vivo que cruzar o caminho ou some no alcance máximo.
## O cliente só desenha (Player.attack_seq / attack_target); o dano é decidido aqui.

## {owner: Player, pos: Vector3, dir: Vector3, speed, left (m), damage}
var _shots: Array[Dictionary] = []


func fire(owner: Player, from: Vector3, dir: Vector3, speed: float, reach: float, damage: int) -> void:
	_shots.append({"owner": owner, "pos": from, "dir": dir, "speed": speed, "left": reach, "damage": damage})


func active() -> int:
	return _shots.size()


func _physics_process(delta: float) -> void:
	step(delta)


## Avança todos os projéteis. Separado do _physics_process para os testes.
func step(delta: float) -> void:
	if _shots.is_empty():
		return
	var targets: Array = get_tree().get_nodes_in_group("targets")
	var keep: Array[Dictionary] = []
	for s: Dictionary in _shots:
		var owner: Player = s["owner"]
		if not is_instance_valid(owner):
			continue
		var travel: float = minf(s["speed"] * delta, s["left"])
		var to: Vector3 = s["pos"] + s["dir"] * travel
		var hit: Node3D = Combat.first_on_segment(targets, s["pos"], to)
		if hit:
			owner.server_resolve_hit(hit, s["damage"])
			continue
		s["pos"] = to
		s["left"] -= travel
		if s["left"] > 0.001:
			keep.append(s)
	_shots = keep
