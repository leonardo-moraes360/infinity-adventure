class_name Circuits
extends RefCounted
## Circuitos e Carga de quem nasceu sem Graça (design/game-brief.md, passo 4; roteiro
## Magicless §1.3). Quem não gera Corrente a absorve: a Carga (0 a MAX_CHARGE) enche ao
## abater criaturas e com cristais, e não se recupera sozinha. Circuitos são peças que o
## personagem encaixa (item usado do inventário) e que viram ações na barra: gastam Carga em
## vez de estamina e, como conduzir a Corrente sem teia cobra seu preço, cada uso soma
## EXPOSURE_PER_USE de Exposição.
##
## Números aprovados em 2026-12-03 (docs/design/sistemas-de-personagem.md D24).

const MAX_CHARGE: float = 100.0
## Carga ganha por abate.
const KILL_CHARGE: float = 5.0
## Item que recarrega e quanto.
const CRYSTAL: String = "cristal_corrente"
const CRYSTAL_CHARGE: float = 25.0
## Exposição somada a cada circuito usado.
const EXPOSURE_PER_USE: float = 1.0
## Nível em que abre o segundo encaixe.
const SECOND_SLOT_LEVEL: int = 15


## Exposição por uso (itens F4.4): E = 1,0 · g(grau) − 0,25 se Isolado, em [0,25; 1,0].
## Sem `q` (circuito que caiu, "de trincheira") = Comum, 1,0.
static func exposure_per_use(q: int = -1, isolado: bool = false) -> float:
	var c: Dictionary = Catalog.load_json(Items.QUALITY_DATA)["circuito"]
	var g: float = 1.0 if q < 0 else float(c["g"].get(Items.grade_of(q), 1.0))
	var e: float = EXPOSURE_PER_USE * g - (float(c["isolado"]) if isolado else 0.0)
	return clampf(e, float(c["min"]), float(c["max"]))


## Encaixes de circuito no nível.
static func slots(level: int) -> int:
	return 2 if level >= SECOND_SLOT_LEVEL else 1


## Se a skill é a ação de um circuito.
static func is_circuit(skill_id: String) -> bool:
	return Skills.DEFS.has(skill_id) and Skills.DEFS[skill_id].get("circuit", false)


## Circuitos encaixados (skills de circuito conhecidas).
static func fitted(ranks: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in ranks:
		if is_circuit(id) and int(ranks[id]) > 0:
			out.append(id)
	return out
