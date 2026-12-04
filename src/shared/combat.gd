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

# --- Impacto (habilidades §3.3, §4 F1–F3; ADR-0004). Knobs: habilidades §7. ---

## Variação uniforme do dano (F1 v ∈ [1 − x; 1 + x]).
const DAMAGE_VARIANCE: float = 0.08
## Brecha (+20%) e Trinca (+40%) da F1.
const BRECHA_BONUS: float = 0.2
const TRINCA_BONUS: float = 0.4
## F2: hs = clamp(base + slope × (m × e − 1), min, max), com piso por peso.
const HITSTOP_BASE_MS: float = 40.0
const HITSTOP_SLOPE_MS: float = 30.0
const HITSTOP_MAX_MS: int = 140
## Peso do acerto -> piso em ms (leve é fixo no piso).
const HITSTOP_FLOOR: Dictionary = {&"leve": 40, &"medio": 70, &"pesado": 100}
## F3: k_arma por tipo de arma (provisório no GDD). Projéteis usam PROJECTILE_K.
## Soco ("") não está no GDD: 0,8 provisório.
const KNOCKBACK_K: Dictionary = {
	"": 0.8, "adagas": 0.6, "espada_escudo": 1.0, "porrete": 1.1, "lanca": 0.9, "machado": 1.4,
}
const PROJECTILE_K: float = 0.5
## Empurrão base (k_skill) do 1º/2º elo do básico (habilidades §3.2: 0,2 m) e dos golpes
## de skill/fecho (F3: 0,8 m × k_arma).
const KNOCKBACK_BASIC: float = 0.2
const KNOCKBACK_HEAVY: float = 0.8
## Massa por espécie (F3); quem não está aqui pesa 1,0.
const MASS: Dictionary = {"lobo": 1.0, "javali": 1.6, "urso": 3.0}
## Deslocamentos (ADR-0004 decisão 8; habilidades §7): duração do ativo do dash, do
## empurrão, i-frame extra do Rolamento, fator de empurrão em controlado e o
## Desequilibrado de bater na parede (s).
const DASH_ACTIVE_S: float = 0.18
const KNOCKBACK_S: float = 0.12
const ROLL_INVULN_EXTRA_S: float = 0.1
const WALL_UNBALANCE_S: float = 0.2
## Cadeia do ataque básico corpo a corpo (habilidades §3.2; knobs §7). Elo 1 e 2 sem
## preparo; 3 = fecho. Distância não tem cadeia; o básico com Graça tem o preparo da
## postura de foco (classes §3.1: 0,18 s, anda a ×0,8).
const CHAIN_WINDOW_S: float = 0.8
const BASIC_ELO: Dictionary = {
	"windup": 0.0, "active": 0.0, "recover": 0.10, "cancel": "recover", "move": false,
	"e": 1.0, "cooldown_mult": 1.0, "hitstop": &"leve", "knockback": KNOCKBACK_BASIC, "telegraph": "none",
}
const BASIC_FECHO: Dictionary = {
	"windup": 0.12, "active": 0.0, "recover": 0.22, "cancel": "any", "move": false,
	"e": 1.4, "cooldown_mult": 1.4, "hitstop": &"medio", "knockback": KNOCKBACK_HEAVY, "knockback_weapon": true,
	"unbalance": 1.0, "telegraph": "self",
}
const BASIC_RANGED: Dictionary = {
	"windup": 0.0, "active": 0.0, "recover": 0.10, "cancel": "recover", "move": false,
	"e": 1.0, "cooldown_mult": 1.0, "hitstop": &"leve", "knockback": KNOCKBACK_BASIC, "telegraph": "none",
}
const BASIC_GRACE: Dictionary = {
	"windup": 0.18, "active": 0.0, "recover": 0.10, "cancel": "any", "move": true,
	"e": 1.0, "cooldown_mult": 1.0, "hitstop": &"leve", "knockback": KNOCKBACK_BASIC, "telegraph": "self",
}
## Cadência por tipo de arma (classes §3.4, F2; provisórios): recarga × c, dano × (0,6 + 0,4c).
const CADENCE: Dictionary = {
	"": 1.0, "adagas": 0.75, "espada_escudo": 1.0, "porrete": 1.05, "lanca": 1.1, "machado": 1.3,
	"arco": 1.0, "besta": 1.35, "cajado": 1.0, "orbe": 0.85, "livro": 1.1, "cajado_folha": 0.95,
}
## Guarda (espada e escudo): parado e sem atacar por GUARD_TIME s, dano de frente × GUARD_FACTOR.
const GUARD_TIME: float = 0.4
const GUARD_FACTOR: float = 0.85


static func cadence(weapon_type: String) -> float:
	return float(CADENCE.get(weapon_type, 1.0))


## Velocidade ao andar no preparo de ação com `move` (postura de foco; classes §7).
const FOCUS_MOVE: float = 0.8


## Tempos e pesos do básico: elo 1–2, 3 (fecho), ou 0 para distância (com ou sem Graça).
static func basic_action(elo: int, grace: bool) -> Dictionary:
	if elo == 0:
		return BASIC_GRACE if grace else BASIC_RANGED
	return BASIC_FECHO if elo >= 3 else BASIC_ELO


## Fator do empurrão em alvo atordoado ou preso (habilidades §3.3 item 2).
const CONTROLLED_KNOCKBACK: float = 0.5
## Esquiva compensada (ADR-0004 decisão 6; habilidades §3.1 regra 5d): quanto o servidor
## volta no tempo para o i-frame (e teto de `w`) e o tamanho do histórico por jogador.
const R_ESQUIVA_S: float = 0.15
const DODGE_HISTORY_TICKS: int = 12
## Teleporte percorrido ao longo do ativo (escolha do dono no ADR-0004) ou instantâneo.
const TELEPORT_TRAVERSE: bool = true


## F1 (fonte única de dano): round(A × arma × m × e × g × v × (1 + 0,2·B) × (1 + 0,4·T)),
## mínimo 1. `rng` injetável (servidor); sem rng, v = 1.
static func damage(a: float, arma: float, m: float, e: float, g: float,
		rng: RandomNumberGenerator = null, brecha: bool = false, trinca: bool = false) -> int:
	var v: float = 1.0
	if rng != null:
		v = rng.randf_range(1.0 - DAMAGE_VARIANCE, 1.0 + DAMAGE_VARIANCE)
	var b: float = (1.0 + BRECHA_BONUS) if brecha else 1.0
	var t: float = (1.0 + TRINCA_BONUS) if trinca else 1.0
	return maxi(1, roundi(a * arma * m * e * g * v * b * t))


## Fator da arma no básico (classes F2): 0,6 + 0,4 × cadência.
static func weapon_factor(cadence: float) -> float:
	return 0.6 + 0.4 * cadence


## F2: hit-stop em ms pelo multiplicador da skill (m), elo (e) e peso (leve/medio/pesado).
static func hitstop_ms(m: float, e: float, weight: StringName) -> int:
	if weight == &"nenhum":  # dano no tempo (Em brasa): sem hit-stop
		return 0
	var floor_ms: int = int(HITSTOP_FLOOR.get(weight, HITSTOP_FLOOR[&"leve"]))
	if weight == &"leve":
		return floor_ms
	var hs: float = clampf(HITSTOP_BASE_MS + HITSTOP_SLOPE_MS * (m * e - 1.0), HITSTOP_BASE_MS, HITSTOP_MAX_MS)
	return clampi(maxi(roundi(hs), floor_ms), floor_ms, HITSTOP_MAX_MS)


## F3: empurrão em metros = k_skill × k_arma ÷ massa; metade se atordoado/preso.
static func knockback(k_skill: float, k_arma: float, massa: float, controlled: bool = false) -> float:
	var kb: float = k_skill * k_arma / maxf(massa, 0.01)
	return kb * CONTROLLED_KNOCKBACK if controlled else kb


## Massa de uma espécie para a F3.
static func mass_of(species: String) -> float:
	return float(MASS.get(species, 1.0))


## k_arma da F3 para um tipo de arma (projéteis: PROJECTILE_K).
static func weapon_knockback_k(weapon_type: String) -> float:
	if pattern(weapon_type)["kind"] == Kind.PROJETIL:
		return PROJECTILE_K
	return float(KNOCKBACK_K.get(weapon_type, KNOCKBACK_K[""]))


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
