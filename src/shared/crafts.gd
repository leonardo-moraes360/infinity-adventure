class_name Crafts
extends RefCounted
## Ofícios (D10): cada ação dá XP no ofício, níveis 1 a MAX_LEVEL. Por enquanto só os de
## coleta (coleta e pesca, livres e sem limite); forja, alquimia e construção vêm depois.
##
## Estado por personagem: {ofício: [nível, xp dentro do nível]}, gravado como JSON.
## Números aprovados em 2026-12-03 (docs/design/sistemas-de-personagem.md D23).

const COLETA: String = "coleta"
const PESCA: String = "pesca"
## Ordem mostrada ao jogador.
const ALL: Array[String] = [COLETA, PESCA]
const NAMES: Dictionary = {COLETA: "Coleta", PESCA: "Pesca"}
const MAX_LEVEL: int = 100


## XP para sair de `level` e chegar ao próximo.
static func xp_to_next(level: int) -> int:
	return 50 * level


## Estado inicial: todos os ofícios no nível 1.
static func fresh() -> Dictionary:
	var out: Dictionary = {}
	for id: String in ALL:
		out[id] = [1, 0]
	return out


static func level_of(state: Dictionary, id: String) -> int:
	return int(state.get(id, [1, 0])[0])


## Soma XP no ofício; sobe quantos níveis couberem. Retorna quantos níveis subiu.
static func add_xp(state: Dictionary, id: String, amount: int) -> int:
	var entry: Array = state.get(id, [1, 0])
	var level: int = int(entry[0])
	var xp: int = int(entry[1]) + maxi(0, amount)
	var gained: int = 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	state[id] = [level, xp]
	return gained


## Corrige o que veio do banco: ofícios conhecidos, nível 1..MAX, xp dentro do nível.
static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = fresh()
	if not raw is Dictionary:
		return out
	for id: String in ALL:
		var e: Variant = raw.get(id)
		if e is Array and e.size() == 2:
			var level: int = clampi(int(e[0]), 1, MAX_LEVEL)
			var xp: int = 0 if level >= MAX_LEVEL else clampi(int(e[1]), 0, xp_to_next(level) - 1)
			out[id] = [level, xp]
	return out
