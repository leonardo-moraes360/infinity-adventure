class_name Quests
extends RefCounted
## Missões (passo 4 do game brief; roteiro da região, docs/design/regiao-inicial.md §0 e §6).
## Cada missão tem quem dá (tipo de aldeão), nível mínimo, missão anterior, um objetivo e a
## recompensa. Falar (G) com quem dá aceita; falar de novo com o objetivo cumprido entrega.
##
## Objetivos: "matar" (espécie, contados a cada abate depois de aceitar) e "entregar" (item
## do inventário, conferido e tirado na entrega).
## Estado por personagem: {id: {"state": ACTIVE|DONE, "count": n}}, gravado como JSON.
## Números e textos provisórios (docs/design/sistemas-de-personagem.md D26).

const ACTIVE: String = "ativa"
const DONE: String = "feita"

## id -> {giver, name, level, after, goal: {type, what, count}, reward: {xp, gold, items, exposure}, text, done_text}
const DEFS: Dictionary = {
	"lenha_forja": {
		"giver": "ferreiro", "name": "Lenha para a forja", "level": 1, "after": "",
		"goal": {"type": "entregar", "what": "madeira", "count": 5},
		"reward": {"xp": 60, "gold": 20},
		"text": "Bruno: Sem lenha a forja esfria. Traga 5 de madeira da orla; o Otávio empresta um machado.",
		"done_text": "Bruno: Isso aquece a forja por uma semana. Tome, pelo trabalho.",
	},
	"ervas_feridos": {
		"giver": "curandeira", "name": "Ervas para os feridos", "level": 1, "after": "",
		"goal": {"type": "entregar", "what": "erva", "count": 6},
		"reward": {"xp": 80, "gold": 25, "exposure": 10},
		"text": "Ilsa: Ainda chegam feridos do Campo de Cinzas. Traga 6 ervas dos arbustos da orla.",
		"done_text": "Ilsa: Vão aliviar muita dor. Deixe eu ver você também: menos Queima nessas veias.",
	},
	"peixe_otavio": {
		"giver": "mercador", "name": "Peixe para a estrada", "level": 1, "after": "",
		"goal": {"type": "entregar", "what": "peixe_lambari", "count": 3},
		"reward": {"xp": 70, "gold": 30},
		"text": "Otávio: Sem as carroças do exército, a estrada anda vazia. Me traga 3 lambaris do lago ou do rio.",
		"done_text": "Otávio: Peixe fresco vende sozinho. Sua parte.",
	},
	"galinheiro_marta": {
		"giver": "camponesa", "name": "O galinheiro da Marta", "level": 2, "after": "",
		"goal": {"type": "matar", "what": "lobo", "count": 3},
		"reward": {"xp": 120, "gold": 30, "items": [["pocao_vida", 2]]},
		"text": "Marta: Os lobos voltaram ao galinheiro. Abata 3 deles na Floresta das Bruxas.",
		"done_text": "Marta: As galinhas agradecem, e eu também. Leve estas poções.",
	},
	"rastros_cinzento": {
		"giver": "guarda", "name": "Rastros do Cinzento", "level": 5, "after": "galinheiro_marta",
		"goal": {"type": "matar", "what": "lobo", "count": 8},
		"reward": {"xp": 300, "gold": 60, "items": [["cristal_corrente", 2]]},
		"text": "Guarda: As matilhas andam juntas demais. Dizem que algo veio do Campo de Cinzas e as comanda. Abata 8 lobos e veja o que encontra.",
		"done_text": "Guarda: Pegadas grandes demais, pelo cinza queimado... O Cinzento existe. Fique com estes cristais.",
	},
}


static func fresh() -> Dictionary:
	return {}


static func state_of(quests: Dictionary, id: String) -> String:
	return str(quests.get(id, {}).get("state", ""))


## Missões que `giver` pode oferecer agora a quem está no nível e com essas missões.
static func available(quests: Dictionary, giver: String, level: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in DEFS:
		var d: Dictionary = DEFS[id]
		if d["giver"] != giver or quests.has(id) or level < int(d["level"]):
			continue
		if d["after"] != "" and state_of(quests, d["after"]) != DONE:
			continue
		out.append(id)
	return out


## Missão ativa de `giver`, ou "".
static func active_from(quests: Dictionary, giver: String) -> String:
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id) and DEFS[id]["giver"] == giver:
			return id
	return ""


## Progresso atual (abates contados ou itens no inventário, via `have`).
static func progress(quests: Dictionary, id: String, have: Callable) -> int:
	var goal: Dictionary = DEFS[id]["goal"]
	var n: int = int(quests.get(id, {}).get("count", 0)) if goal["type"] == "matar" else int(have.call(goal["what"]))
	return mini(n, int(goal["count"]))


static func is_complete(quests: Dictionary, id: String, have: Callable) -> bool:
	return state_of(quests, id) == ACTIVE and progress(quests, id, have) >= int(DEFS[id]["goal"]["count"])


## Conta um abate da espécie nas missões ativas que pedem isso. Retorna as que avançaram.
static func on_kill(quests: Dictionary, species: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = DEFS[id]["goal"]
		if goal["type"] == "matar" and goal["what"] == species and int(quests[id]["count"]) < int(goal["count"]):
			quests[id]["count"] = int(quests[id]["count"]) + 1
			out.append(id)
	return out


## Linha do rastreador: "Lenha para a forja: Madeira 3/5".
static func tracker_line(quests: Dictionary, id: String, have: Callable) -> String:
	var d: Dictionary = DEFS[id]
	var goal: Dictionary = d["goal"]
	var what: String = Items.display_name(goal["what"]) if goal["type"] == "entregar" else ("Lobos" if goal["what"] == "lobo" else str(goal["what"]))
	return "%s: %s %d/%d" % [d["name"], what, progress(quests, id, have), int(goal["count"])]


## Corrige o que veio do banco.
static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for id: Variant in raw:
		var e: Variant = raw[id]
		if DEFS.has(str(id)) and e is Dictionary and str(e.get("state", "")) in [ACTIVE, DONE]:
			out[str(id)] = {"state": str(e["state"]), "count": maxi(0, int(e.get("count", 0)))}
	return out
