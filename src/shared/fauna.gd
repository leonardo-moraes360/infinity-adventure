class_name Fauna
extends RefCounted
## Animais da floresta: atributos por espécie (onde nascem: diretor de spawn e mapa).
##
## Temperamento:
##   FOGE       neutro; foge de quem chega perto ou ataca (esquilo, veado, pássaro, coelho)
##   REVIDA     neutro; se atacado, persegue e ataca quem bateu (cobra, javali)
##   AGRESSIVO  ataca quem entra no raio de alerta, como o lobo (urso)

enum Temperament { FOGE, REVIDA, AGRESSIVO }

## Dados das espécies (ADR-0006): data/fauna/especies.json. SPECIES mantém a forma antiga
## (só os animais; o lobo fica em WOLF) para quem já lê daqui.
const DATA: String = "res://data/fauna/especies.json"
const TEMPERAMENTS: Dictionary = {"foge": Temperament.FOGE, "revida": Temperament.REVIDA, "agressivo": Temperament.AGRESSIVO}
const MATERIALS: Dictionary = {"pelo": HitEvent.Mat.PELO, "carne": HitEvent.Mat.CARNE, "placa": HitEvent.Mat.PLACA,
	"espirito": HitEvent.Mat.ESPIRITO}
const REQUIRED: Dictionary = {"nome": TYPE_STRING, "temperamento": TYPE_STRING, "hp": TYPE_INT, "xp": TYPE_INT,
	"speed": TYPE_FLOAT, "shadow": TYPE_FLOAT, "nivel": TYPE_ARRAY, "diel": TYPE_STRING, "tracos": TYPE_ARRAY}

## espécie -> atributos (forma antiga: name, temperament enum, material enum, ...). Sem o lobo.
static var SPECIES: Dictionary = _build(false)
## O lobo (Wolf ainda é cena própria; bestiário §3.1 o une ao Animal depois).
static var WOLF: Dictionary = _build(true)


static func _build(wolf: bool) -> Dictionary:
	var raw: Dictionary = Catalog.load_json(DATA)
	var all: Dictionary = Catalog.validated(DATA, raw.get("especies", {}), REQUIRED)
	var out: Dictionary = {}
	for id: String in all:
		if (id == "lobo") != wolf:
			continue
		var r: Dictionary = (all[id] as Dictionary).duplicate()
		r["name"] = r["nome"]
		r["temperament"] = TEMPERAMENTS.get(r["temperamento"], Temperament.FOGE)
		if r.has("material"):
			r["material"] = MATERIALS.get(r["material"], HitEvent.Mat.PELO)
		if wolf:
			return r
		out[id] = r
	return out


## Comportamento por hora e clima (bestiário §3.2, §3.2.1). Puro: `phase` é a fase do dia e
## `weather` o estado de clima da zona do bicho. Devolve {asleep, sheltered, fear, alert, alarm}:
## dormindo (fora do diel), abrigado (chuva), multiplicadores de medo, alerta e alarme.
static func behaviour(def: Dictionary, phase: float, weather: StringName) -> Dictionary:
	var b: Dictionary = Catalog.load_json(DATA).get("comportamento", {})
	var diel: String = String(def.get("diel", "sempre"))
	var active: bool = true
	match diel:
		"diurno":
			active = phase < 0.5
		"noturno":
			active = WorldClock.is_rule_night(phase)
		"crepuscular":
			active = false
			for r: Array in b.get("crepuscular", []):
				if phase >= float(r[0]) and phase < float(r[1]):
					active = true
	var sheltered: bool = weather == &"chuva" and diel in b.get("abrigo_chuva", [])
	var asleep: bool = not active and not sheltered
	var night_bold: bool = WorldClock.is_rule_night(phase) and (diel == "noturno" or def.get("name", "") == "Lobo")
	var fear: float = float(b.get("medo_dormindo", 0.4)) if (asleep or sheltered) else 1.0
	if "presa" in def.get("tracos", []):
		fear *= float(b.get("medo_presa", {}).get(String(weather), 1.0))
	return {"asleep": asleep, "sheltered": sheltered, "fear": fear,
		"alert": float(b.get("alerta_noite", 1.3)) if night_bold else 1.0,
		"alarm": float(b.get("alarme", {}).get(String(weather), 1.0)),
		"sneak": float(b.get("golpe_furtivo", 1.5)) if asleep else 1.0}


## Variante de uma espécie (bloco `variantes` dos dados), como o lobo jovem: {de, nome,
## nivel, foge_vida, sem_matilha, por_ancora, borda}. Vazio se `id` não é variante.
static func variant(id: String) -> Dictionary:
	var v: Variant = Catalog.load_json(DATA).get("variantes", {}).get(id, {})
	return v if v is Dictionary else {}


## Espécie de base (a própria, ou a de que a variante deriva: lobo_jovem -> lobo).
static func base_of(id: String) -> String:
	return String(variant(id).get("de", id))


## Faixa de nível de uma zona (bestiário §3.5); vazia fora das zonas com bicho.
static func zone_band(zone: int) -> Array:
	return Catalog.load_json(DATA).get("zonas_nivel", {}).get(str(zone), [])


## Nível de um bicho que nasce numa zona (bestiário §4): sorteio na faixa da espécie cortada
## pela da zona, com peso 2× nos dois terços de baixo.
static func roll_level(species: String, zone: int, rng: RandomNumberGenerator) -> int:
	var base: String = base_of(species)
	var def: Dictionary = WOLF if base == "lobo" else SPECIES.get(base, {})
	var band: Array = variant(species).get("nivel", def.get("nivel", [1, 1]))
	var lo: int = int(band[0])
	var hi: int = int(band[1])
	var z: Array = zone_band(zone)
	if not z.is_empty() and maxi(lo, int(z[0])) <= mini(hi, int(z[1])):
		lo = maxi(lo, int(z[0]))
		hi = mini(hi, int(z[1]))
	var cut: int = lo + int(floor((hi - lo + 1) * 2.0 / 3.0))  # dois terços de baixo pesam 2×
	var weights: Array[float] = []
	var total: float = 0.0
	for l: int in range(lo, hi + 1):
		var w: float = 2.0 if l < cut or hi == lo else 1.0
		weights.append(w)
		total += w
	var r: float = rng.randf() * total
	for i: int in weights.size():
		r -= weights[i]
		if r < 0.0:
			return lo + i
	return hi


## Atributos no nível (bestiário §4): vida, dano e XP a partir do nível base da espécie
## (o primeiro da faixa). Hostis (revida/agressivo) ×1,5 em vida e dano.
static func scaled(species: String, level: int) -> Dictionary:
	species = base_of(species)  # variante escala pelo nível base da espécie (lobo jovem: L_base 5)
	var def: Dictionary = WOLF if species == "lobo" else SPECIES[species]
	var esc: Dictionary = Catalog.load_json(DATA).get("escala", {})
	var d: int = level - int(def["nivel"][0])
	var hostile: bool = def["temperament"] != Temperament.FOGE
	var k: float = float(esc.get("k_hostil", 1.5)) if hostile else 1.0
	return {
		"hp": maxi(1, roundi(float(def["hp"]) * k * (1.0 + float(esc.get("vida_por_nivel", 0.12)) * d))),
		"damage": maxi(1, roundi(float(def.get("damage", 0)) * k * (1.0 + float(esc.get("dano_por_nivel", 0.08)) * d))),
		"xp": maxi(int(esc.get("xp_min", 1)), roundi(float(def["xp"]) * (1.0 + float(esc.get("xp_por_nivel", 0.08)) * d)
			* float(esc.get("k_xp_abate", 0.075)))),
	}


## Preparação padrão do golpe (s) e alcance no fim dela (bestiário §4, fonte única; os
## tempos por espécie estão nos dados): acerta se dist ≤ attack_range × 1,15.
const DEFAULT_WINDUP: float = 0.5
const HIT_RANGE_FACTOR: float = 1.15
## Material padrão do acerto (som por material).
const DEFAULT_MATERIAL: int = HitEvent.Mat.PELO

const LEASH_RADIUS: float = 9.0
const WANDER_RADIUS: float = 2.5
const RESPAWN_TIME: float = 20.0


static func get_def(species: String) -> Dictionary:
	return SPECIES[species]


static func is_hostile(species: String) -> bool:
	return SPECIES[species]["temperament"] != Temperament.FOGE
