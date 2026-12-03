class_name Combat
extends RefCounted
## Padrões de golpe por tipo de arma (D7, D15). Corpo a corpo acerta em arco na direção
## da mira; armas à distância disparam um projétil que o servidor simula (ShotSystem).

enum Kind { ARCO, PROJETIL }

## tipo de arma -> {kind, range (m), angle (graus, só arco), speed (m/s, só projétil)}
const PATTERNS: Dictionary = {
	"": {"kind": Kind.ARCO, "range": 1.2, "angle": 90.0},  # sem arma: soco
	"porrete": {"kind": Kind.ARCO, "range": 1.6, "angle": 100.0},
	"espada_escudo": {"kind": Kind.ARCO, "range": 1.8, "angle": 110.0},
	"machado": {"kind": Kind.ARCO, "range": 1.9, "angle": 140.0},
	"lanca": {"kind": Kind.ARCO, "range": 2.4, "angle": 40.0},
	"adagas": {"kind": Kind.ARCO, "range": 1.4, "angle": 80.0},
	"arco": {"kind": Kind.PROJETIL, "range": 7.0, "speed": 14.0},
	"besta": {"kind": Kind.PROJETIL, "range": 8.0, "speed": 18.0},
	"cajado": {"kind": Kind.PROJETIL, "range": 6.0, "speed": 10.0},
	"cajado_folha": {"kind": Kind.PROJETIL, "range": 5.0, "speed": 10.0},
	"livro": {"kind": Kind.PROJETIL, "range": 6.0, "speed": 9.0},
	"orbe": {"kind": Kind.PROJETIL, "range": 6.0, "speed": 11.0},
}
## Raio de acerto dos alvos (lobos, animais), em metros.
const TARGET_RADIUS: float = 0.4


static func pattern(weapon_type: String) -> Dictionary:
	return PATTERNS.get(weapon_type, PATTERNS[""])


## Direção no chão (x, z) a partir de um Vector2 do cliente; ZERO se inválida.
static func ground_dir(v: Vector2) -> Vector3:
	if not v.is_finite() or v.length_squared() < 0.0001:
		return Vector3.ZERO
	var n: Vector2 = v.normalized()
	return Vector3(n.x, 0, n.y)


## Alvos vivos dentro do arco: distância até range + raio e ângulo até angle/2.
static func arc_targets(targets: Array, from: Vector3, dir: Vector3, reach: float, angle_deg: float) -> Array:
	var out: Array = []
	var half: float = deg_to_rad(angle_deg) * 0.5
	for t: Node3D in targets:
		if t.is_dead():
			continue
		var to: Vector3 = t.position - from
		to.y = 0
		var d: float = to.length()
		if d > reach + TARGET_RADIUS:
			continue
		# Encostado conta sempre; senão precisa estar dentro do ângulo.
		if d <= TARGET_RADIUS or angle_deg >= 360.0 or absf(dir.signed_angle_to(to / d, Vector3.UP)) <= half:
			out.append(t)
	return out


## Primeiro alvo vivo que um segmento de `from` a `to` (no chão) atravessa, ou null.
static func first_on_segment(targets: Array, from: Vector3, to: Vector3) -> Node3D:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var best: Node3D = null
	var best_t: float = INF
	for t: Node3D in targets:
		if t.is_dead():
			continue
		var p := Vector2(t.position.x, t.position.z)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
		if closest.distance_to(p) <= TARGET_RADIUS:
			var along: float = a.distance_to(closest)
			if along < best_t:
				best_t = along
				best = t
	return best
