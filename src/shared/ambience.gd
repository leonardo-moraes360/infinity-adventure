class_name Ambience
extends RefCounted
## Ambiência em camadas (som §3.3, §3.1, §4): a cama da zona e do período, os eventos soltos e
## a camada de guerra pela cicatriz do tile. Regra pura; o cliente toca pelo `Sfx`.

## Zona -> [cama de dia, cama de noite].
const BEDS: Dictionary = {1: [&"amb_vila", &"amb_vila_noite"], 2: [&"amb_orla_dia", &"amb_orla_noite"],
	3: [&"amb_floresta", &"amb_floresta_noite"], 4: [&"amb_pinheiral_dia", &"amb_pinheiral_noite"],
	5: [&"amb_campos_dia", &"amb_campos_noite"], 6: [&"amb_colinas_dia", &"amb_colinas_noite"]}
## Zona -> eventos soltos (tabela de §3.3).
const EVENTS: Dictionary = {
	1: [&"evt_poco_manivela", &"evt_martelo", &"evt_sino", &"evt_carroca", &"evt_chapa"],
	5: [&"evt_moinho", &"evt_peixe", &"evt_galho"],
	2: [&"evt_galho", &"evt_amuleto"],
	3: [&"lobo_uivo", &"evt_sussurro", &"evt_galho"],
	4: [&"evt_metal_estaca", &"evt_terra_cratera", &"evt_caixa_marcha", &"evt_estrondo"],
	6: [&"evt_cascalho", &"evt_bandeira"],
}
## Fração de guerra da zona (V2, §3.1): Vila e Campos 0,1; Orla 0,25; Floresta 0,4; leste 0,6.
const WAR_DOSE: Dictionary = {1: 0.1, 5: 0.1, 2: 0.25, 3: 0.4, 4: 0.6, 6: 0.6}
const EVENT_MIN_S: float = 6.0
const EVENT_MAX_S: float = 18.0
const EVENT_NEAR_M: float = 8.0
const EVENT_FAR_M: float = 20.0
const FADE_ZONE_S: float = 3.0
const FADE_PERIOD_S: float = 20.0
const NIGHT: Array[StringName] = [&"noite", &"madrugada"]


## Cama da zona no período.
static func bed(zone: int, period: StringName) -> StringName:
	var pair: Array = BEDS.get(zone, BEDS[1])
	return pair[1] if period in NIGHT else pair[0]


## Mistura de guerra (§4): clamp(dose_zona + 0,5 · cicatriz, 0, 0,8).
static func war_mix(zone: int, scar: float) -> float:
	return clampf(float(WAR_DOSE.get(zone, 0.1)) + 0.5 * scar, 0.0, 0.8)


## Volume da camada de guerra (dB): −24 + 12 · mix_guerra.
static func war_db(zone: int, scar: float) -> float:
	return -24.0 + 12.0 * war_mix(zone, scar)


## Próximo evento solto da zona, sem repetir o anterior.
static func pick_event(zone: int, last: StringName, rng: RandomNumberGenerator) -> StringName:
	var opts: Array = (EVENTS.get(zone, []) as Array).filter(func(e: StringName) -> bool: return e != last)
	if opts.is_empty():
		opts = EVENTS.get(zone, [])
	return opts[rng.randi() % opts.size()] if not opts.is_empty() else &""


## Intervalo até o próximo evento solto: U(6, 18) s.
static func next_gap(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(EVENT_MIN_S, EVENT_MAX_S)


## Posição de um evento solto: em volta do ouvinte, a 8–20 m.
static func event_position(center: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var ang: float = rng.randf() * TAU
	var d: float = rng.randf_range(EVENT_NEAR_M, EVENT_FAR_M)
	return center + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
