class_name Pets
extends RefCounted
## Pets (D17): obtidos só por doma, um ativo por vez, seguem e lutam junto, sobem de nível
## e sentem fome. Dados e regras puras; a entidade é Pet (src/entities/pet.gd).
##
## Estado por personagem: {species, level, xp, hunger} (vazio = sem pet), gravado em JSON.
## Números provisórios (docs/design/sistemas-de-personagem.md D25).

enum Diet { CARNIVORO, HERBIVORO, ONIVORO }
const DIET_NAMES: Dictionary = {Diet.CARNIVORO: "carnívoro", Diet.HERBIVORO: "herbívoro", Diet.ONIVORO: "onívoro"}
## Comida -> fome recuperada, por grupo. Onívoro come dos dois.
const MEAT: Dictionary = {"carne": 40.0, "peixe_truta": 35.0, "peixe_lambari": 25.0}
const PLANTS: Dictionary = {"maca": 30.0, "fruta_silvestre": 20.0, "erva": 10.0}

## Espécies domáveis: dieta, dano base e por nível, velocidade, alcance e recarga do ataque.
const DEFS: Dictionary = {
	"lobo": {"name": "Lobo", "art": "res://assets/art/monstros/lobo.png", "diet": Diet.CARNIVORO,
		"damage": 5, "damage_per_level": 1, "speed": 4.4, "range": 1.2, "cooldown": 1.2},
	"javali": {"name": "Javali", "art": "res://assets/art/animais/javali.png", "diet": Diet.ONIVORO,
		"damage": 6, "damage_per_level": 1, "speed": 4.0, "range": 1.1, "cooldown": 1.5},
	"veado": {"name": "Veado", "art": "res://assets/art/animais/veado.png", "diet": Diet.HERBIVORO,
		"damage": 4, "damage_per_level": 1, "speed": 4.8, "range": 1.2, "cooldown": 1.1},
}
## Só se doma com a vida do animal até esta fração do máximo.
const TAME_HP_RATIO: float = 0.3
const TAME_CHANCE: float = 0.6
const TAME_RANGE: float = 2.5
const MAX_LEVEL: int = 20
const HUNGER_MAX: float = 100.0
## Cai de cheio a vazio em 30 min de jogo.
const HUNGER_PER_SECOND: float = HUNGER_MAX / 1800.0
## Abaixo disto, o pet bate com metade do dano.
const HUNGRY_BELOW: float = 30.0
## Toda comida conhecida (carne, peixe e plantas).
static var FOOD: Dictionary = MEAT.merged(PLANTS)
## Peso máximo a mais com um pet (D17: utilidade).
const CARRY_BONUS: float = 5.0


## Se a espécie come o item. A mesma comida serve de isca para domar.
static func eats(species: String, item: String) -> bool:
	if not DEFS.has(species):
		return false
	match int(DEFS[species]["diet"]):
		Diet.CARNIVORO:
			return MEAT.has(item)
		Diet.HERBIVORO:
			return PLANTS.has(item)
	return FOOD.has(item)


static func diet_name(species: String) -> String:
	return DIET_NAMES[int(DEFS[species]["diet"])]


static func xp_to_next(level: int) -> int:
	return 60 * level


static func new_pet(species: String) -> Dictionary:
	return {"species": species, "level": 1, "xp": 0, "hunger": HUNGER_MAX}


static func display_name(pet: Dictionary) -> String:
	return DEFS[pet["species"]]["name"] if DEFS.has(pet.get("species", "")) else ""


## Dano do pet no nível, pela metade se está com fome.
static func damage(pet: Dictionary) -> int:
	var d: Dictionary = DEFS[pet["species"]]
	var dmg: float = d["damage"] + d["damage_per_level"] * (int(pet["level"]) - 1)
	if float(pet["hunger"]) < HUNGRY_BELOW:
		dmg *= 0.5
	return maxi(1, roundi(dmg))


## Soma XP ao pet. Retorna quantos níveis subiu.
static func add_xp(pet: Dictionary, amount: int) -> int:
	var level: int = int(pet["level"])
	var xp: int = int(pet["xp"]) + maxi(0, amount)
	var gained: int = 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	pet["level"] = level
	pet["xp"] = 0 if level >= MAX_LEVEL else xp
	return gained


## Espécie domável de um alvo (lobo ou Animal), ou "".
static func species_of(target: Node) -> String:
	var sp: String = "lobo" if target is Wolf else str(target.get("species"))
	return sp if DEFS.has(sp) else ""


## Corrige o que veio do banco (vazio se inválido).
static func sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not DEFS.has(str(raw.get("species", ""))):
		return {}
	var level: int = clampi(int(raw.get("level", 1)), 1, MAX_LEVEL)
	return {"species": str(raw["species"]), "level": level,
		"xp": 0 if level >= MAX_LEVEL else clampi(int(raw.get("xp", 0)), 0, xp_to_next(level) - 1),
		"hunger": clampf(float(raw.get("hunger", HUNGER_MAX)), 0.0, HUNGER_MAX)}
