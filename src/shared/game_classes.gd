class_name GameClasses
extends RefCounted
## Definição das classes jogáveis: recursos usados, atributos e evolução.
##
## Regra de recursos: classes físicas (Vagante, Guerreiro, Arqueiro) usam estamina;
## classes arcanas (Mago, Curador, Invocador) usam mana. Nenhuma usa as duas.

enum Id { VAGANTE, GUERREIRO, MAGO, ARQUEIRO, CURADOR, INVOCADOR }
enum ResourceKind { STAMINA, MANA }

## Classes que o Vagante pode escolher ao evoluir, na ordem mostrada ao jogador.
const EVOLUTIONS: Array[Id] = [Id.GUERREIRO, Id.MAGO, Id.ARQUEIRO, Id.CURADOR, Id.INVOCADOR]

## Atributos por classe. Valores de nível 1; *_per_level soma a cada nível acima do 1.
const DEFS: Dictionary = {
	Id.VAGANTE: {
		"name": "Vagante",
		"description": "Andarilho sem ofício. Luta com uma adaga e usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 100, "hp_per_level": 10,
		"max_resource": 60, "resource_per_level": 4,
		"attack": 8, "attack_per_level": 1,
		"range": 1.6, "cooldown": 0.6, "cost": 6,
		"speed": 4.0,
	},
	Id.GUERREIRO: {
		"name": "Guerreiro",
		"description": "Corpo a corpo, muita vida e golpes fortes. Usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 150, "hp_per_level": 15,
		"max_resource": 80, "resource_per_level": 5,
		"attack": 14, "attack_per_level": 2,
		"range": 1.8, "cooldown": 0.7, "cost": 8,
		"speed": 4.0,
	},
	Id.MAGO: {
		"name": "Mago",
		"description": "Ataca de longe com magia de alto dano. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 90, "hp_per_level": 8,
		"max_resource": 100, "resource_per_level": 8,
		"attack": 16, "attack_per_level": 2,
		"range": 6.0, "cooldown": 1.0, "cost": 10,
		"speed": 3.8,
	},
	Id.ARQUEIRO: {
		"name": "Arqueiro",
		"description": "Flechas de longa distância e boa mobilidade. Usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 110, "hp_per_level": 10,
		"max_resource": 90, "resource_per_level": 5,
		"attack": 11, "attack_per_level": 1,
		"range": 7.0, "cooldown": 0.8, "cost": 7,
		"speed": 4.4,
	},
	Id.CURADOR: {
		"name": "Curador",
		"description": "Dano baixo, mas cada ataque cura a si mesmo. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 100, "hp_per_level": 9,
		"max_resource": 110, "resource_per_level": 9,
		"attack": 8, "attack_per_level": 1,
		"range": 5.0, "cooldown": 0.8, "cost": 8,
		"speed": 3.8,
		"heal_on_attack": 6,
	},
	Id.INVOCADOR: {
		"name": "Invocador",
		"description": "Conjura espíritos para ferir à distância. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 95, "hp_per_level": 8,
		"max_resource": 100, "resource_per_level": 8,
		"attack": 12, "attack_per_level": 2,
		"range": 6.0, "cooldown": 0.9, "cost": 9,
		"speed": 3.8,
	},
}

## Tipos de arma que cada classe pode usar (D15). Cada tipo tem a camada
## personagens/arma/<tipo>_<m|f>.png.
const WEAPONS: Dictionary = {
	Id.VAGANTE: ["porrete", "adagas"],
	Id.GUERREIRO: ["espada_escudo", "machado", "lanca", "porrete"],
	Id.MAGO: ["cajado", "orbe"],
	Id.ARQUEIRO: ["arco", "besta", "adagas"],
	Id.CURADOR: ["cajado_folha", "cajado", "livro"],
	Id.INVOCADOR: ["livro", "orbe"],
}


static func can_use_weapon(id: int, weapon_type: String) -> bool:
	return weapon_type in WEAPONS.get(id, [])


## Regeneração por segundo.
const HP_REGEN: float = 1.0
const MANA_REGEN: float = 3.0
const STAMINA_REGEN: float = 10.0


static func get_def(id: int) -> Dictionary:
	return DEFS[id]


static func display_name(id: int) -> String:
	return DEFS[id]["name"]


static func uses_mana(id: int) -> bool:
	return DEFS[id]["resource"] == ResourceKind.MANA


static func uses_stamina(id: int) -> bool:
	return DEFS[id]["resource"] == ResourceKind.STAMINA


static func max_hp(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return d["max_hp"] + d["hp_per_level"] * (level - 1)


static func max_resource(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return d["max_resource"] + d["resource_per_level"] * (level - 1)


static func attack(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return d["attack"] + d["attack_per_level"] * (level - 1)


static func is_evolution(id: int) -> bool:
	return id in EVOLUTIONS
