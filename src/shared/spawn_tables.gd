class_name SpawnTables
extends RefCounted
## Tabelas e parâmetros do diretor de spawn por chunk (doc "Spawn e densidade de mobs",
## ADR 0003). Valores iniciais para balancear, não finais.

enum Cat { PEQUENO, MEDIO, NINHO, GRANDE }

## Raio mínimo entre âncoras (Poisson disk) e cooldown da âncora em s [mín, máx].
const CATEGORIES: Dictionary = {
	Cat.PEQUENO: {"radius": 6.0, "cooldown": [30.0, 45.0]},
	Cat.MEDIO: {"radius": 10.0, "cooldown": [60.0, 90.0]},
	Cat.NINHO: {"radius": 24.0, "cooldown": [150.0, 210.0]},
	Cat.GRANDE: {"radius": 40.0, "cooldown": [300.0, 420.0]},
}

## Categoria de âncora de cada espécie ("lobo" = cena do lobo; o resto, Animal).
const SPECIES_CAT: Dictionary = {
	"esquilo": Cat.PEQUENO, "coelho": Cat.PEQUENO, "passaro": Cat.PEQUENO,
	"veado": Cat.MEDIO, "cobra": Cat.MEDIO, "javali": Cat.MEDIO,
	"lobo": Cat.NINHO, "urso": Cat.GRANDE,
}

## Por zona (id de MapPalette.ZONAS): mobs por chunk 32 × 32 cheio, pesos e bandos [mín, máx].
## Zona sem entrada aqui não tem âncoras (a vila, por exemplo).
const ZONES: Dictionary = {
	2: {"budget": 8, "weights": {"coelho": 30, "esquilo": 30, "passaro": 25, "veado": 15}, "packs": {}},
	3: {"budget": 7, "weights": {"lobo": 35, "cobra": 20, "javali": 20, "veado": 15, "coelho": 10},
		"packs": {"lobo": [2, 3]}},
	4: {"budget": 6, "weights": {"lobo": 30, "javali": 30, "veado": 15, "urso": 15, "esquilo": 10},
		"packs": {"lobo": [3, 5], "javali": [1, 2]}, "max_per_chunk": {"urso": 1}},
}

## Multiplicador de peso à noite (fase 0,55 a 0,95 do ciclo).
const NIGHT_WEIGHTS: Dictionary = {
	"lobo": 1.6, "urso": 1.2, "coelho": 0.6, "esquilo": 0.6, "veado": 0.6, "passaro": 0.0,
}
const NIGHT_FROM: float = 0.55
const NIGHT_TO: float = 0.95

const TICK_HZ: float = 2.0
## No máximo um spawn por chunk a cada SPAWN_GAP segundos.
const SPAWN_GAP: float = 3.0
## Nunca nasce a menos disto de um jogador, nem dentro do retângulo de visão (+ margem).
const MIN_PLAYER_DIST: float = 18.0
const VIEW_HALF: Vector2 = Vector2(10 + 4, 9 + 4)
## Chunk sem jogador no 3 × 3 por este tempo dorme (fica só a contagem).
const SLEEP_AFTER: float = 60.0
const JITTER: float = 0.25
## Membros de um bando nascem até tantos tiles da âncora.
const PACK_SPREAD: int = 2
## Pressão de caça: +1 por abate no chunk, decai 10%/min; cooldown × (1 + p/10), até ×3.
const PRESSURE_DECAY_PER_MIN: float = 0.10
const PRESSURE_MAX_FACTOR: float = 3.0


## Fase do ciclo de dia (0..1) no servidor: mesma conta do cliente (Atmosphere.day_phase),
## com o mesmo --hora= para testes manuais.
static func current_phase() -> float:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hora="):
			return fposmod(arg.get_slice("=", 1).to_float(), 1.0)
	return fposmod(Time.get_unix_time_from_system() / Atmosphere.DAY_LENGTH, 1.0)


## Fator do cooldown pela pressão de caça `p`.
static func pressure_factor(p: float) -> float:
	return minf(PRESSURE_MAX_FACTOR, 1.0 + p / 10.0)


static func is_night(phase: float) -> bool:
	return phase >= NIGHT_FROM and phase < NIGHT_TO


## Pesos da zona já com o ajuste da hora (espécie -> peso).
static func weights(zone: int, phase: float) -> Dictionary:
	var out: Dictionary = {}
	var base: Dictionary = ZONES[zone]["weights"]
	for sp: String in base:
		var w: float = base[sp]
		if is_night(phase):
			w *= NIGHT_WEIGHTS.get(sp, 1.0)
		out[sp] = w
	return out


## Sorteio ponderado; "" se todos os pesos forem zero.
static func pick(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total: float = 0.0
	for sp: String in w:
		total += w[sp]
	if total <= 0.0:
		return ""
	var r: float = rng.randf() * total
	for sp: String in w:
		r -= w[sp]
		if r < 0.0:
			return sp
	return w.keys()[-1]


## Fatores de orçamento e de cooldown com `n` jogadores no 3 × 3 do chunk.
static func budget_factor(n: int) -> float:
	return minf(2.0, 1.0 + 0.4 * (n - 1))


static func cooldown_divisor(n: int) -> float:
	return minf(1.5, 1.0 + 0.2 * (n - 1))
