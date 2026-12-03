class_name Items
extends RefCounted
## Definições de item (dados estáticos, iguais no cliente e no servidor).
##
## Uma *instância* de item é um Dictionary {uid, def, qty, data}: `uid` é gerado pelo
## servidor (id da linha no banco, 0 enquanto não gravado), `def` é a chave em DEFS,
## `data` guarda o que for rolado por instância (durabilidade, bônus, artesão...).

enum Kind { CONSUMIVEL, MATERIAL }

## id -> {name, kind, weight (kg), stack (máximo por slot), icon (opcional)}
const DEFS: Dictionary = {
	"pocao_vida": {"name": "Poção de vida", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_vida.png"},
	"pocao_mana": {"name": "Poção de mana", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_mana.png"},
	"pocao_estamina": {"name": "Poção de estamina", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_estamina.png"},
	"carne": {"name": "Carne crua", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 10,
		"icon": "res://assets/art/itens/carne.png"},
	"couro": {"name": "Couro", "kind": Kind.MATERIAL, "weight": 1.5, "stack": 10,
		"icon": "res://assets/art/itens/couro.png"},
	"pele_lobo": {"name": "Pele de lobo", "kind": Kind.MATERIAL, "weight": 2.5, "stack": 10,
		"icon": "res://assets/art/itens/pele_lobo.png"},
	"pele_urso": {"name": "Pele de urso", "kind": Kind.MATERIAL, "weight": 6.0, "stack": 5,
		"icon": "res://assets/art/itens/pele_urso.png"},
	"pena": {"name": "Pena", "kind": Kind.MATERIAL, "weight": 0.05, "stack": 50,
		"icon": "res://assets/art/itens/pena.png"},
}

## O que cada criatura pode soltar: [item, quantidade, chance]. Por enquanto vai direto
## para o inventário de quem matou; o drop no chão com reserva (D3) vem no próximo sistema.
const DROPS: Dictionary = {
	"lobo": [["pele_lobo", 1, 0.7], ["carne", 1, 0.5]],
	"coelho": [["carne", 1, 0.6]],
	"esquilo": [["carne", 1, 0.3]],
	"passaro": [["pena", 2, 0.8]],
	"veado": [["couro", 1, 0.8], ["carne", 2, 0.8]],
	"cobra": [["couro", 1, 0.4]],
	"javali": [["couro", 1, 0.8], ["carne", 2, 0.9]],
	"urso": [["pele_urso", 1, 1.0], ["carne", 3, 1.0]],
}

enum Potion { VIDA, MANA, ESTAMINA }

## Efeito das poções, por tipo (as teclas 1/2/3 usam o tipo).
const POTIONS: Dictionary = {
	Potion.VIDA: {"def": "pocao_vida", "restore": 50},
	Potion.MANA: {"def": "pocao_mana", "restore": 40},
	Potion.ESTAMINA: {"def": "pocao_estamina", "restore": 40},
}

## Recarga compartilhada entre as poções, em segundos.
const POTION_COOLDOWN: float = 1.0
## Quantidade de cada poção com que um personagem novo começa.
const STARTING_POTIONS: int = 3


static func exists(def: String) -> bool:
	return DEFS.has(def)


static func display_name(def: String) -> String:
	return DEFS[def]["name"] if DEFS.has(def) else def


static func weight(def: String) -> float:
	return float(DEFS[def]["weight"]) if DEFS.has(def) else 0.0


static func max_stack(def: String) -> int:
	return int(DEFS[def]["stack"]) if DEFS.has(def) else 1


## Ícone do item, ou null se a arte ainda não existe (a UI desenha um substituto).
static func icon(def: String) -> Texture2D:
	var path: String = DEFS[def].get("icon", "") if DEFS.has(def) else ""
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


static func potion_def(kind: int) -> String:
	return POTIONS[kind]["def"]


static func potion_name(kind: int) -> String:
	return display_name(potion_def(kind))


## Tipo de poção de um item, ou -1 se não for poção.
static func potion_kind(def: String) -> int:
	for kind: int in POTIONS:
		if POTIONS[kind]["def"] == def:
			return kind
	return -1


static func new_instance(def: String, qty: int, data: Dictionary = {}) -> Dictionary:
	return {"uid": 0, "def": def, "qty": qty, "data": data.duplicate(true)}


## Inventário inicial de um personagem novo: [def, qty].
static func starting_items() -> Array:
	var out: Array = []
	for kind: int in POTIONS:
		out.append([potion_def(kind), STARTING_POTIONS])
	return out
