class_name Fauna
extends RefCounted
## Animais da floresta: atributos por espécie (onde nascem: diretor de spawn e mapa).
##
## Temperamento:
##   FOGE       neutro; foge de quem chega perto ou ataca (esquilo, veado, pássaro, coelho)
##   REVIDA     neutro; se atacado, persegue e ataca quem bateu (cobra, javali)
##   AGRESSIVO  ataca quem entra no raio de alerta, como o lobo (urso)

enum Temperament { FOGE, REVIDA, AGRESSIVO }

## espécie -> atributos. "voa": foge voando (ignora obstáculos).
const SPECIES: Dictionary = {
	"esquilo": {"name": "Esquilo", "temperament": Temperament.FOGE, "hp": 6, "xp": 5,
		"speed": 1.0, "flee_speed": 3.4, "fear_radius": 3.0, "shadow": 0.4},
	"coelho": {"name": "Coelho", "temperament": Temperament.FOGE, "hp": 8, "xp": 6,
		"speed": 0.9, "flee_speed": 3.8, "fear_radius": 3.2, "shadow": 0.45},
	"passaro": {"name": "Pássaro", "temperament": Temperament.FOGE, "hp": 4, "xp": 4,
		"speed": 0.7, "flee_speed": 4.2, "fear_radius": 3.5, "shadow": 0.35, "voa": true},
	"veado": {"name": "Veado", "temperament": Temperament.FOGE, "hp": 30, "xp": 15,
		"speed": 1.0, "flee_speed": 4.0, "fear_radius": 4.5, "shadow": 1.0},
	"cobra": {"name": "Cobra", "temperament": Temperament.REVIDA, "hp": 20, "xp": 20,
		"speed": 0.6, "chase_speed": 2.0, "damage": 6, "attack_range": 1.0, "attack_cooldown": 1.3, "shadow": 0.6,
		"windup": 0.5, "material": HitEvent.Mat.CARNE},
	"javali": {"name": "Javali", "temperament": Temperament.REVIDA, "hp": 45, "xp": 35,
		"speed": 0.9, "chase_speed": 2.9, "damage": 9, "attack_range": 1.1, "attack_cooldown": 1.5, "shadow": 0.9,
		"windup": 0.8, "material": HitEvent.Mat.PELO},
	"urso": {"name": "Urso", "temperament": Temperament.AGRESSIVO, "hp": 120, "xp": 80,
		"speed": 0.8, "chase_speed": 2.4, "damage": 16, "attack_range": 1.4, "attack_cooldown": 2.0,
		"aggro_radius": 4.5, "shadow": 1.5, "windup": 1.0, "material": HitEvent.Mat.PELO},
}

## Preparação do golpe (s) e alcance no fim dela (bestiário §4, fonte única): lobo 0,45
## (Wolf.WINDUP), padrão 0,5, javali (bruto) 0,8, urso (patada) 1,0; acerta se
## dist ≤ attack_range × 1,15.
const DEFAULT_WINDUP: float = 0.5
const HIT_RANGE_FACTOR: float = 1.15
## Material padrão do acerto (som por material).
const DEFAULT_MATERIAL: int = HitEvent.Mat.PELO

const LEASH_RADIUS: float = 9.0
const WANDER_RADIUS: float = 2.5
const RESPAWN_TIME: float = 20.0
const POTION_DROP_CHANCE: float = 0.2


static func get_def(species: String) -> Dictionary:
	return SPECIES[species]


static func is_hostile(species: String) -> bool:
	return SPECIES[species]["temperament"] != Temperament.FOGE
