class_name Quests
extends RefCounted
## Missões (passo 4 do game brief; roteiro da região, docs/design/regiao-inicial.md §0 e §6).
## Cada missão tem quem dá (tipo de aldeão), nível mínimo, missão anterior, um objetivo e a
## recompensa. Falar (G) com quem dá aceita; falar de novo com o objetivo cumprido entrega.
##
## Objetivos: "matar" (espécie, contados a cada abate depois de aceitar) e "entregar" (item
## do inventário, conferido e tirado na entrega).
## Estado por personagem: {id: {"state": ACTIVE|DONE, "count": n}}, gravado como JSON.
## Aprovado em 2026-12-03 (docs/design/sistemas-de-personagem.md D26).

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


## Corrige o estado por missão que veio do banco: {id: {state, passo, count, escolhas}}
## (missoes.md §3.2). O formato antigo {state, count} vira passo 0.
static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for id: Variant in raw:
		var e: Variant = raw[id]
		if DEFS.has(str(id)) and e is Dictionary and str(e.get("state", "")) in [ACTIVE, DONE]:
			var choices: Dictionary = {}
			var raw_choices: Variant = e.get("escolhas", {})
			if raw_choices is Dictionary:
				for k: Variant in raw_choices:  # passo -> índice da opção escolhida
					choices[str(k)] = int(raw_choices[k])
			out[str(id)] = {"state": str(e["state"]), "passo": maxi(0, int(e.get("passo", 0))),
				"count": maxi(0, int(e.get("count", 0))), "escolhas": choices}
	return out


# --- Estado narrativo por personagem (historia-e-progressao §3.9; npcs §3.5) -----------

## Povos com reputação (npcs.md §3.5, §4).
const PEOPLES: Array[String] = ["vila", "raizes", "espinho", "goblins", "orcs"]
const CHAPTER_MAX: int = 4
## Desfechos do Cinzento: exclusivos entre si (história §3.5, §3.9).
const EXCLUSIVE_FLAGS: Array[String] = ["coracao_mestre", "coracao_raizes", "cinzento_acalmado"]


## Estado narrativo vazio.
static func fresh_story() -> Dictionary:
	var rep: Dictionary = {}
	for p: String in PEOPLES:
		rep[p] = 0
	return {"flags": [], "rep": rep, "codex": [], "dreams": [], "chapter": 0}


## Lê `quests_json`: {quests, flags, rep, codex, dreams, chapter}. O formato antigo (as
## missões direto na raiz) vira `quests` com o estado narrativo vazio.
static func sanitize_state(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {"quests": {}, "story": fresh_story()}
	if not (raw as Dictionary).has("quests"):
		return {"quests": sanitize(raw), "story": fresh_story()}
	var story: Dictionary = fresh_story()
	var flags: Array = _strings(raw.get("flags", []))
	var ending: String = ""
	for f: String in flags.duplicate():
		if f in EXCLUSIVE_FLAGS:
			if ending == "":
				ending = f
			else:
				flags.erase(f)  # só o primeiro desfecho gravado fica
	story["flags"] = flags
	var rep: Variant = raw.get("rep", {})
	if rep is Dictionary:
		for p: String in PEOPLES:
			story["rep"][p] = int(rep.get(p, 0))
	story["codex"] = _strings(raw.get("codex", []))
	story["dreams"] = _strings(raw.get("dreams", []))
	story["chapter"] = clampi(int(raw.get("chapter", 0)), 0, CHAPTER_MAX)
	var venda: Variant = raw.get("venda", {})  # cota diária de venda ao Otávio (economia §3.6)
	if venda is Dictionary and venda.get("n") is Dictionary:
		var n: Dictionary = {}
		for def: Variant in venda["n"]:
			n[str(def)] = maxi(0, int(venda["n"][def]))
		story["venda"] = {"dia": str(venda.get("dia", "")), "n": n}
	var rd: Variant = raw.get("rep_dia", {})  # tetos diários de reputação (npcs §4)
	if rd is Dictionary and not (rd as Dictionary).is_empty():
		story["rep_dia"] = (rd as Dictionary).duplicate()
	var tools: Variant = raw.get("ferramentas", [])  # 1ª ferramenta de cada tipo já dada (economia §3.3)
	if tools is Array and not (tools as Array).is_empty():
		story["ferramentas"] = _strings(tools)
	return {"quests": sanitize(raw["quests"]), "story": story}


## Unidades de `def` reservadas por missões "entregar" ativas (economia §5: não se vendem).
static func reserved(quests: Dictionary, def: String) -> int:
	var n: int = 0
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id):
			var goal: Dictionary = DEFS[id]["goal"]
			if goal["type"] == "entregar" and goal["what"] == def:
				n += int(goal["count"])
	return n


## Junta missões e estado narrativo no formato gravado.
static func pack_state(quests: Dictionary, story: Dictionary) -> Dictionary:
	var out: Dictionary = story.duplicate(true)
	out["quests"] = quests.duplicate(true)
	return out


static func _strings(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for v: Variant in raw:
			var s: String = str(v)
			if s != "" and not s in out:
				out.append(s)
	return out
