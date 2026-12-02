class_name Items
extends RefCounted
## Itens consumíveis. Por enquanto só as três poções.

enum Potion { VIDA, MANA, ESTAMINA }

const POTIONS: Dictionary = {
	Potion.VIDA: {"name": "Poção de vida", "restore": 50, "icon": "res://assets/art/itens/pocao_vida.png"},
	Potion.MANA: {"name": "Poção de mana", "restore": 40, "icon": "res://assets/art/itens/pocao_mana.png"},
	Potion.ESTAMINA: {"name": "Poção de estamina", "restore": 40, "icon": "res://assets/art/itens/pocao_estamina.png"},
}

## Recarga compartilhada entre as poções, em segundos.
const POTION_COOLDOWN: float = 1.0
## Quantidade de cada poção com que um personagem novo começa.
const STARTING_POTIONS: int = 3
const MAX_STACK: int = 20


static func potion_name(kind: int) -> String:
	return POTIONS[kind]["name"]
