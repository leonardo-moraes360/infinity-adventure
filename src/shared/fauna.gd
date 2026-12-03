class_name Fauna
extends RefCounted
## Animais da floresta: atributos por espécie e onde cada um vive.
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
		"speed": 0.6, "chase_speed": 2.0, "damage": 6, "attack_range": 1.0, "attack_cooldown": 1.3, "shadow": 0.6},
	"javali": {"name": "Javali", "temperament": Temperament.REVIDA, "hp": 45, "xp": 35,
		"speed": 0.9, "chase_speed": 2.9, "damage": 9, "attack_range": 1.1, "attack_cooldown": 1.5, "shadow": 0.9},
	"urso": {"name": "Urso", "temperament": Temperament.AGRESSIVO, "hp": 120, "xp": 80,
		"speed": 0.8, "chase_speed": 2.4, "damage": 16, "attack_range": 1.4, "attack_cooldown": 2.0,
		"aggro_radius": 4.5, "shadow": 1.5},
}

## [espécie, célula]
const SPOTS: Array = [
	["esquilo", Vector2i(31, 1)], ["esquilo", Vector2i(22, 4)], ["esquilo", Vector2i(37, 10)],
	["coelho", Vector2i(21, 6)], ["coelho", Vector2i(21, 14)], ["coelho", Vector2i(29, 14)],
	["passaro", Vector2i(22, 9)], ["passaro", Vector2i(16, 5)], ["passaro", Vector2i(31, 5)],
	["veado", Vector2i(30, 6)], ["veado", Vector2i(31, 13)],
	["cobra", Vector2i(33, 11)], ["cobra", Vector2i(25, 4)],
	["javali", Vector2i(30, 4)], ["javali", Vector2i(32, 14)],
	["urso", Vector2i(37, 4)],
]

const LEASH_RADIUS: float = 9.0
const WANDER_RADIUS: float = 2.5
const RESPAWN_TIME: float = 20.0
const POTION_DROP_CHANCE: float = 0.2


static func get_def(species: String) -> Dictionary:
	return SPECIES[species]


static func is_hostile(species: String) -> bool:
	return SPECIES[species]["temperament"] != Temperament.FOGE
