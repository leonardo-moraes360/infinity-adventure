class_name UiSounds
extends RefCounted
## Sons próprios de interface e eventos (som §3.9): nenhum `level_up` ou `ui_notificacao`
## emprestado. Equipar soa pelo material da peça.

const QUEST_DONE: StringName = &"ui_missao_concluida"
const BOOK_READ: StringName = &"ui_livro_lido"
const PET_TAMED: StringName = &"ui_pet_domado"
const COIN: StringName = &"ui_moeda"

## Trechos do id da peça que dizem o material (o resto é metal).
const LEATHER: Array[String] = ["couro", "pele", "gibao", "capuz_cacador", "arco", "besta"]
const CLOTH: Array[String] = ["tecido", "chapeu", "capuz_sombrio", "capa", "cajado", "grimorio", "orbe", "corpo_academia"]


## Som de equipar a peça `def`: metal, couro ou tecido.
static func equip(def: String) -> StringName:
	for k: String in CLOTH:
		if def.contains(k):
			return &"ui_equipar_tecido"
	for k: String in LEATHER:
		if def.contains(k):
			return &"ui_equipar_couro"
	return &"ui_equipar_metal"
