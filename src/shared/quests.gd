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

## Missões em dados (missoes §3.2; ADR-0006): data/missoes/<id>.json, uma cadeia por arquivo,
## com passos (objetivo, alvo, quantidade), condições e recompensa. DEFS mantém a forma antiga
## (giver, name, level, after, goal = 1º passo, reward, text, done_text) mais `steps`, `tipo` e
## `cond`, para quem já lê daqui.
const DATA_DIR: String = "res://data/missoes/"
const RULES: String = "res://data/missoes/_regras.json"
const IDS: Array[String] = ["lenha_forja", "ervas_feridos", "peixe_otavio", "galinheiro_marta",
	"rastros_cinzento", "carta_filho_marta"]
static var DEFS: Dictionary = _load_defs()


static func _load_defs() -> Dictionary:
	var out: Dictionary = {}
	for id: String in IDS:
		var raw: Dictionary = Catalog.load_json(DATA_DIR + id + ".json")
		if raw.is_empty() or (raw.get("passos", []) as Array).is_empty():
			push_error("Quests: missão %s sem dados" % id)
			continue
		var steps: Array = []
		for st: Dictionary in raw["passos"]:
			steps.append({"type": String(st["objetivo"]), "what": String(st["alvo"]), "count": int(st.get("quantidade", 1)),
				"label": String(st.get("texto_rastreador", "")), "onde": st.get("onde", {})})
		var cond: Dictionary = raw.get("condicoes", {})
		var after: Array = cond.get("missoes_feitas", [])
		var r: Dictionary = raw.get("recompensa", {})
		out[id] = {"giver": String(raw["doador"]), "name": String(raw["nome"]), "level": int(raw["nivel"]),
			"after": String(after[0]) if not after.is_empty() else "", "tipo": String(raw.get("tipo", "secundaria")),
			"cond": cond, "steps": steps, "goal": steps[0],
			"reward": {"xp": int(r.get("xp", 0)), "gold": int(r.get("ouro", 0)), "items": r.get("itens", []),
				"exposure": r.get("exposicao", null), "xp_fator": bool(r.get("xp_fator", false)),
				"ouro_fator": bool(r.get("ouro_fator", false))},
			"text": String(raw["textos"]["oferta"]), "done_text": String(raw["textos"]["entrega"]),
			"progress_text": String(raw["textos"].get("em_andamento", "")), "choices": raw.get("escolhas", {})}
		if out[id]["reward"]["exposure"] == null:
			out[id]["reward"].erase("exposure")
	return out


## Passo atual da missão para este personagem.
static func goal_of(quests: Dictionary, id: String) -> Dictionary:
	var steps: Array = DEFS[id]["steps"]
	return steps[clampi(int(quests.get(id, {}).get("passo", 0)), 0, steps.size() - 1)]


static func _last_step(quests: Dictionary, id: String) -> bool:
	return int(quests.get(id, {}).get("passo", 0)) >= (DEFS[id]["steps"] as Array).size() - 1


## Avança para o próximo passo (contagem zera). Não mexe no último.
static func _advance(quests: Dictionary, id: String) -> void:
	if not _last_step(quests, id):
		quests[id]["passo"] = int(quests[id].get("passo", 0)) + 1
		quests[id]["count"] = 0


## Recompensa final (missoes §4): fixa (as 5 do D26) ou pela fórmula do tipo e do nível, com a
## queda fora de faixa para quem está muito acima. {xp, gold}.
static func reward_for(id: String, player_level: int) -> Dictionary:
	var d: Dictionary = DEFS[id]
	var r: Dictionary = d["reward"]
	var rules: Dictionary = Catalog.load_json(RULES)
	var L: int = int(d["level"])
	var xp: int = int(r["xp"])
	var gold: int = int(r["gold"])
	if r.get("xp_fator", false):
		xp = roundi(float(rules["f_tipo"].get(d["tipo"], 0.35)) * Progression.xp_to_next(L))
	if r.get("ouro_fator", false):
		gold = roundi(float(rules["g_tipo"].get(d["tipo"], 3)) * L)
	var f: Dictionary = rules.get("fora_faixa", {})
	var over: int = player_level - L - int(f.get("folga", 4))
	if over > 0:
		xp = roundi(xp * maxf(float(f.get("piso", 0.2)), 1.0 - float(f.get("queda", 0.15)) * over))
	return {"xp": xp, "gold": gold}


static func fresh() -> Dictionary:
	return {}


static func state_of(quests: Dictionary, id: String) -> String:
	return str(quests.get(id, {}).get("state", ""))


## Missões que `giver` pode oferecer agora a quem está no nível e com essas missões.
static func available(quests: Dictionary, giver: String, level: int, story: Dictionary = {}, has_grace: Variant = null) -> Array[String]:
	var out: Array[String] = []
	for id: String in DEFS:
		var d: Dictionary = DEFS[id]
		if d["giver"] != giver or quests.has(id) or level < int(d["cond"].get("nivel_min", d["level"])):
			continue
		if not conditions_ok(d["cond"], quests, story, has_grace):
			continue
		out.append(id)
	return out


## Condições de oferta (missoes §3.2): missões feitas, flags, sem_flags, nascimento.
static func conditions_ok(cond: Dictionary, quests: Dictionary, story: Dictionary, has_grace: Variant) -> bool:
	for m: Variant in cond.get("missoes_feitas", []):
		if state_of(quests, String(m)) != DONE:
			return false
	var flags: Array = story.get("flags", [])
	for f: Variant in cond.get("flags", []):
		if not String(f) in flags:
			return false
	for f: Variant in cond.get("sem_flags", []):
		if String(f) in flags:
			return false
	if cond.has("nascimento") and has_grace != null:
		if (String(cond["nascimento"]) == "graca") != bool(has_grace):
			return false
	return true


## Missão ativa de `giver`, ou "".
static func active_from(quests: Dictionary, giver: String) -> String:
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id) and DEFS[id]["giver"] == giver:
			return id
	return ""


## Progresso atual (abates contados ou itens no inventário, via `have`).
static func progress(quests: Dictionary, id: String, have: Callable) -> int:
	var goal: Dictionary = goal_of(quests, id)
	var n: int = int(have.call(goal["what"])) if goal["type"] == "entregar" else int(quests.get(id, {}).get("count", 0))
	return mini(n, int(goal["count"]))


## Pronta para entregar ao doador: último passo e objetivo cumprido. Um último passo "falar"
## com o próprio doador se cumpre na entrega.
static func is_complete(quests: Dictionary, id: String, have: Callable) -> bool:
	if state_of(quests, id) != ACTIVE or not _last_step(quests, id):
		return false
	var goal: Dictionary = goal_of(quests, id)
	if goal["type"] in ["falar", "escolher"] and goal["what"] == DEFS[id]["giver"]:
		return true
	return progress(quests, id, have) >= int(goal["count"])


## Conta um abate da espécie nas missões ativas que pedem isso. Retorna as que avançaram.
static func on_kill(quests: Dictionary, species: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		if goal["type"] == "matar" and goal["what"] == species and int(quests[id]["count"]) < int(goal["count"]):
			quests[id]["count"] = int(quests[id]["count"]) + 1
			if int(quests[id]["count"]) >= int(goal["count"]):
				_advance(quests, id)  # passo do meio cumprido: segue para o próximo
			out.append(id)
	return out


## Falou com um aldeão `kind`: cumpre passos "falar" com ele (menos o último com o doador, que é
## a entrega). Devolve as missões que avançaram.
static func on_talk(quests: Dictionary, kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		if goal["type"] == "falar" and goal["what"] == kind and not (_last_step(quests, id) and kind == DEFS[id]["giver"]):
			quests[id]["count"] = 1
			_advance(quests, id)
			out.append(id)
	return out


## Chegou a um lugar: cumpre passos "ir" cujo alvo (lugar nomeado da vila) está a até R tiles.
static func on_reach(quests: Dictionary, pos: Vector3) -> Array[String]:
	var out: Array[String] = []
	var r: float = float(Catalog.load_json(RULES).get("ir_raio_tiles", 6))
	var places: Dictionary = Catalog.load_json(Villager.PLACES).get("lugares", {})
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		if goal["type"] != "ir" or not places.has(goal["what"]):
			continue
		var t: Array = places[goal["what"]]
		if Vector2(pos.x - (float(t[0]) + 0.5), pos.z - (float(t[1]) + 0.5)).length() <= r:
			quests[id]["count"] = 1
			_advance(quests, id)
			out.append(id)
	return out


## Linha do rastreador: "Lenha para a forja: Madeira 3/5".
static func tracker_line(quests: Dictionary, id: String, have: Callable) -> String:
	var d: Dictionary = DEFS[id]
	var goal: Dictionary = goal_of(quests, id)
	if goal["type"] in ["falar", "ir", "escolher"]:
		return "%s: %s" % [d["name"], goal["label"]]
	var what: String = String(goal["label"]) if String(goal["label"]) != "" else Items.display_name(goal["what"])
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
	var ct: Variant = raw.get("contratos", {})  # quadro de avisos do dia (missoes §3.5)
	if ct is Dictionary and ct.get("ativos") is Dictionary and ct.get("oferta") is Array:
		story["contratos"] = {"dia": str(ct.get("dia", "")), "oferta": _strings(ct["oferta"]),
			"ativos": (ct["ativos"] as Dictionary).duplicate(), "feitos": _strings(ct.get("feitos", [])),
			"entregas": maxi(0, int(ct.get("entregas", 0))), "trocas": maxi(0, int(ct.get("trocas", 0)))}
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
			goal = goal_of(quests, id)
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


## Respostas do passo atual (missoes §3.4): [{texto, tipo: escolha|sabor, define_flags, rep, fala}].
static func choices_of(quests: Dictionary, id: String) -> Array:
	return DEFS[id].get("choices", {}).get(str(int(quests.get(id, {}).get("passo", 0))), [])


## Aplica a escolha `i` do passo atual: grava flags, reputação e a escolha (sem volta).
## Devolve a resposta escolhida.
static func choose(quests: Dictionary, story: Dictionary, id: String, i: int) -> Dictionary:
	var opts: Array = choices_of(quests, id)
	if i < 0 or i >= opts.size():
		return {}
	var c: Dictionary = opts[i]
	if String(c.get("tipo", "escolha")) == "escolha":
		var flags: Array = story.get("flags", [])
		for f: Variant in c.get("define_flags", []):
			if not String(f) in flags:
				flags.append(String(f))
		story["flags"] = flags
		var rep: Dictionary = story.get("rep", {})
		for povo: String in c.get("rep", {}):
			rep[povo] = clampi(int(rep.get(povo, 0)) + int(c["rep"][povo]), 0, 1000)
		story["rep"] = rep
		quests[id]["escolhas"][str(int(quests[id].get("passo", 0)))] = i
	return c

