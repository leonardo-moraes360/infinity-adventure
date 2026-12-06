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
## Arquivos da pasta que não são missão (regras e quadro de avisos).
const NOT_QUESTS: Array[String] = ["contratos", "eventos"]
## Missões conhecidas: cada .json da pasta (menos os que começam com "_"), em ordem de nome.
## Uma missão nova é só um arquivo novo (missoes §8, critério 1).
static var IDS: Array[String] = _list_ids()
static var DEFS: Dictionary = _load_defs()


static func _list_ids() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(DATA_DIR):
		var name: String = f.trim_suffix(".remap")
		if name.ends_with(".json") and not name.begins_with("_") and not name.get_basename() in NOT_QUESTS:
			out.append(name.get_basename())
	out.sort()
	return out


static func _load_defs() -> Dictionary:
	var out: Dictionary = {}
	for id: String in IDS:
		var raw: Dictionary = Catalog.load_json(DATA_DIR + id + ".json")
		if raw.is_empty() or (raw.get("passos", []) as Array).is_empty():
			push_error("Quests: missão %s sem dados" % id)
			continue
		out[id] = parse_def(raw)
	return out


## Uma missão em dados (missoes §3.2) na forma que o código lê. Passos guardam `pontos` (tiles
## [x, z] ou nomes de lugar da vila), `noite` (oficio) e `raio` (tiles), quando houver.
static func parse_def(raw: Dictionary) -> Dictionary:
	var steps: Array = []
	for st: Dictionary in raw["passos"]:
		var pts: Array = st.get("pontos", [])
		var n: int = int(st.get("quantidade", pts.size() if String(st["objetivo"]) in ["coletar_pista", "seguir_rastro"] and not pts.is_empty() else 1))
		if String(st["objetivo"]) == "defender":  # meta = segundos no raio ou ondas vencidas
			n = int(st.get("ondas", 0)) if int(st.get("ondas", 0)) > 0 else int(st.get("segundos", 60))
		steps.append({"type": String(st["objetivo"]), "what": String(st.get("alvo", "")), "count": n,
			"label": String(st.get("texto_rastreador", "")), "onde": st.get("onde", {}), "pontos": pts,
			"noite": bool(st.get("noite", false)), "raio": float(st.get("raio", -1.0)),
			"segundos": int(st.get("segundos", 0)), "ondas": int(st.get("ondas", 0)),
			"fala": String(st.get("fala_inicio", "")), "por_onda": int(st.get("por_onda", 2))})
	var cond: Dictionary = raw.get("condicoes", {})
	var after: Array = cond.get("missoes_feitas", [])
	var r: Dictionary = raw.get("recompensa", {})
	var d: Dictionary = {"giver": String(raw["doador"]), "name": String(raw["nome"]), "level": int(raw["nivel"]),
		"after": String(after[0]) if not after.is_empty() else "", "tipo": String(raw.get("tipo", "secundaria")),
		"cond": cond, "steps": steps, "goal": steps[0],
		"reward": {"xp": int(r.get("xp", 0)), "gold": int(r.get("ouro", 0)), "items": r.get("itens", []),
			"exposure": r.get("exposicao", null), "xp_fator": bool(r.get("xp_fator", false)),
			"ouro_fator": bool(r.get("ouro_fator", false))},
		"text": String(raw["textos"]["oferta"]), "done_text": String(raw["textos"]["entrega"]),
		"progress_text": String(raw["textos"].get("em_andamento", "")), "choices": raw.get("escolhas", {}),
		"capitulo": int(raw.get("capitulo", 0)), "ouve_nome": raw.get("ouve_nome", {}),
		"flags_fim": raw.get("define_flags", []), "sonho_emprestado": bool(raw.get("sonho_emprestado", false))}
	if d["reward"]["exposure"] == null:
		d["reward"].erase("exposure")
	return d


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
		quests[id]["marcas"] = []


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
## Missões de história vêm antes das secundárias para não ficarem escondidas atrás de ofertas opcionais.
static func available(quests: Dictionary, giver: String, level: int, story: Dictionary = {}, has_grace: Variant = null) -> Array[String]:
	var story_out: Array[String] = []
	var side_out: Array[String] = []
	for id: String in DEFS:
		var d: Dictionary = DEFS[id]
		if d["giver"] != giver or quests.has(id) or level < int(d["cond"].get("nivel_min", d["level"])):
			continue
		if not conditions_ok(d["cond"], quests, story, has_grace):
			continue
		if String(d["tipo"]) == "historia":
			story_out.append(id)
		else:
			side_out.append(id)
	story_out.append_array(side_out)
	return story_out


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
		if goal["type"] in ["matar", "matar_alvo_de_passo"] and goal["what"] == species and int(quests[id]["count"]) < int(goal["count"]):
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


## Chegou a um lugar (duas vezes por segundo): cumpre passos "ir" (até R tiles de um lugar),
## a próxima marca de "seguir_rastro" (até o raio do rastro; cada uma revela a seguinte e o
## progresso fica onde parou) e "estar_a_noite" (até R tiles, só na noite de regra).
static func on_reach(quests: Dictionary, pos: Vector3, night: bool = false) -> Array[String]:
	var out: Array[String] = []
	var rules: Dictionary = Catalog.load_json(RULES)
	var r: float = float(rules.get("ir_raio_tiles", 6))
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		var here := Vector2(pos.x, pos.z)
		match String(goal["type"]):
			"ir", "estar_a_noite":
				if goal["type"] == "estar_a_noite" and not night:
					continue
				var pts: Array = step_points(goal) if not (goal["pontos"] as Array).is_empty() else _place_points(String(goal["what"]))
				var rad: float = float(goal["raio"]) if float(goal["raio"]) > 0.0 else r
				if _any_within(pts, here, rad) and int(quests[id]["count"]) < 1:
					quests[id]["count"] = 1
					_advance(quests, id)
					out.append(id)
			"seguir_rastro":
				var pts: Array = step_points(goal)
				var i: int = int(quests[id]["count"])
				var rad: float = float(goal["raio"]) if float(goal["raio"]) > 0.0 else float(rules.get("rastro_raio_tiles", 1.5))
				if i < pts.size() and i < int(goal["count"]) and (pts[i] as Vector2).distance_to(here) <= rad:
					quests[id]["count"] = i + 1
					if i + 1 >= int(goal["count"]):
						_advance(quests, id)
					out.append(id)
	return out


## Pontos do passo, em coordenadas do mundo (x, z) no centro do tile. Cada ponto é um tile
## [x, z] ou o nome de um lugar da vila (data/npcs/lugares.json).
static func step_points(goal: Dictionary) -> Array:
	var out: Array = []
	for p: Variant in goal.get("pontos", []):
		if p is Array and (p as Array).size() >= 2:
			out.append(Vector2(float(p[0]) + 0.5, float(p[1]) + 0.5))
		elif p is String:
			out.append_array(_place_points(String(p)))
	return out


static func _place_points(place: String) -> Array:
	var places: Dictionary = Catalog.load_json(Villager.PLACES).get("lugares", {})
	if not places.has(place):
		return []
	var t: Array = places[place]
	return [Vector2(float(t[0]) + 0.5, float(t[1]) + 0.5)]


static func _any_within(pts: Array, here: Vector2, r: float) -> bool:
	for p: Vector2 in pts:
		if p.distance_to(here) <= r:
			return true
	return false


## Marca de missão ao alcance do G (missoes §3.3): pista ainda não coletada ou alvo de
## "usar_em" ({..., item, quantidade, falta}: quanto falta do item, por `have`). {} se nenhuma.
static func mark_at(quests: Dictionary, pos: Vector3, reach: float, have: Callable) -> Dictionary:
	var here := Vector2(pos.x, pos.z)
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		var pts: Array = step_points(goal)
		match String(goal["type"]):
			"coletar_pista":
				var got: Array = quests[id].get("marcas", [])
				for i: int in pts.size():
					if not i in got and (pts[i] as Vector2).distance_to(here) <= reach:
						return {"id": id, "tipo": "coletar_pista", "indice": i}
			"usar_em":
				if int(quests[id]["count"]) < 1 and _any_within(pts, here, reach):
					return {"id": id, "tipo": "usar_em", "indice": 0, "item": String(goal["what"]), "quantidade": int(goal["count"]),
						"falta": maxi(0, int(goal["count"]) - int(have.call(goal["what"])))}
	return {}


## Cumpre a marca devolvida por `mark_at` (o item de "usar_em" já saiu do inventário).
static func apply_mark(quests: Dictionary, mark: Dictionary) -> void:
	var id: String = mark["id"]
	var goal: Dictionary = goal_of(quests, id)
	if mark["tipo"] == "coletar_pista":
		var got: Array = quests[id].get("marcas", [])
		if not int(mark["indice"]) in got:
			got.append(int(mark["indice"]))
		quests[id]["marcas"] = got
		quests[id]["count"] = got.size()
	else:  # usar_em: a quantidade é do item, gasto de uma vez
		quests[id]["count"] = int(goal["count"])
	if int(quests[id]["count"]) >= int(goal["count"]):
		_advance(quests, id)


## Pescou ou coletou `item` (D23): conta nos passos "oficio" com esse alvo (e à noite, se o
## passo pedir). Devolve as missões que avançaram.
static func on_craft(quests: Dictionary, item: String, night: bool) -> Array[String]:
	var out: Array[String] = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		if goal["type"] != "oficio" or goal["what"] != item or (bool(goal["noite"]) and not night):
			continue
		if int(quests[id]["count"]) < int(goal["count"]):
			quests[id]["count"] = int(quests[id]["count"]) + 1
			if int(quests[id]["count"]) >= int(goal["count"]):
				_advance(quests, id)
			out.append(id)
	return out


## Missão ativa cujo passo atual é "escolher" com o aldeão `kind` (no meio da cadeia ou na
## entrega), ou "".
static func choice_from(quests: Dictionary, kind: String) -> String:
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id):
			var goal: Dictionary = goal_of(quests, id)
			if goal["type"] == "escolher" and goal["what"] == kind and not choices_of(quests, id).is_empty():
				return id
	return ""


## Passo "escolher" respondido: avança, ou fica pronto para a entrega se for o último.
static func after_choice(quests: Dictionary, id: String) -> void:
	quests[id]["count"] = 1
	_advance(quests, id)


## Marcas que este personagem vê agora (só com o passo ativo; pistas coletadas somem; do
## rastro, só a próxima). [{p: [x, z], t: objetivo, g: precisa de G, n: texto}].
static func visible_marks(quests: Dictionary) -> Array:
	var out: Array = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var goal: Dictionary = goal_of(quests, id)
		var pts: Array = step_points(goal)
		var t: String = goal["type"]
		match t:
			"coletar_pista":
				var got: Array = quests[id].get("marcas", [])
				for i: int in pts.size():
					if not i in got:
						out.append({"p": [pts[i].x, pts[i].y], "t": t, "g": true, "n": String(goal["label"])})
			"seguir_rastro":
				var i: int = int(quests[id]["count"])
				if i < pts.size():
					out.append({"p": [pts[i].x, pts[i].y], "t": t, "g": false, "n": String(goal["label"])})
			"defender", "guiar":
				for p: Vector2 in pts.slice(0, 1):
					out.append({"p": [p.x, p.y], "t": t, "g": false, "n": String(goal["label"])})
			"escoltar":
				if not pts.is_empty():  # o destino da escolta
					out.append({"p": [pts[-1].x, pts[-1].y], "t": t, "g": false, "n": String(goal["label"])})
			"ir":
				var dest: Array = pts if not pts.is_empty() else _place_points(String(goal["what"]))
				if int(quests[id]["count"]) < 1:
					for p: Vector2 in dest:
						out.append({"p": [p.x, p.y], "t": t, "g": false, "n": String(goal["label"])})
			"usar_em", "estar_a_noite":
				if int(quests[id]["count"]) < 1:
					for p: Vector2 in pts:
						out.append({"p": [p.x, p.y], "t": t, "g": t == "usar_em", "n": String(goal["label"])})
	return out


# --- Clareza de progressão (sinalização de NPC, rastreador rico e próximo passo) ---------

## Ordem canônica da cadeia principal do arco do Cinzento.
const MAIN_ARC: Array[String] = [
	"galinheiro_marta",
	"pelo_chamuscado",
	"rastros_cinzento",
	"as_raizes",
	"clareira_da_lua",
	"o_despacho",
	"cinza_nos_pinheiros",
	"preparar_o_rito",
	"o_eco_do_campo",
]

const NPC_WHERE_HINT: Dictionary = {
	"ferreiro": "Rua do Ofício",
	"camponesa": "Campos (saída sul)",
	"mercador": "Praça do Poço",
	"barbeira": "Praça do Poço",
	"curandeira": "Enfermaria (oeste da praça)",
	"crianca": "Praça do Poço",
	"guarda": "Portão Leste",
	"herbolaria": "Rua do Ofício",
	"pescador": "Lagoa / Rio Claro",
	"carpinteiro": "Rua do Ofício",
	"viuva": "Mercado (sul-leste)",
	"coveiro": "Portão Leste",
	"passante": "Praça / Taverna",
	"bruxa": "Clareira da Lua (somente à noite)",
}


static func npc_display_name(kind: String) -> String:
	return String(Villager.KINDS.get(kind, ["", kind.capitalize()])[1])


## Mapa kind -> status ("entrega", "historia", "secundaria") para sinalizar ! e ? sobre os NPCs
## e no minimapa. Inclui entrega pronta, escolha pendente e passos intermediários "falar".
static func npc_quest_badges(quests: Dictionary, level: int, story: Dictionary, has_grace: Variant, have: Callable) -> Dictionary:
	var out: Dictionary = {}
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		if is_complete(quests, id, have):
			out[String(DEFS[id]["giver"])] = "entrega"
		var g: Dictionary = goal_of(quests, id)
		var t: String = String(g["type"])
		if t == "falar" and String(g["what"]) != "":
			out[String(g["what"])] = "entrega"
		elif t == "escolher" and not choices_of(quests, id).is_empty():
			out[String(g["what"])] = "entrega"
	for kind: String in Villager.KIND_IDS:
		if out.has(kind):
			continue
		var avail: Array[String] = available(quests, kind, level, story, has_grace)
		if avail.is_empty():
			continue
		var has_story: bool = avail.any(func(qid: String) -> bool: return String(DEFS[qid]["tipo"]) == "historia")
		out[kind] = "historia" if has_story else "secundaria"
	return out


## Ponto principal [x, z] do objetivo atual da missão (para a seta do minimapa), ou [].
static func step_target_point(quests: Dictionary, id: String, have: Callable) -> Array:
	if not DEFS.has(id) or state_of(quests, id) != ACTIVE:
		return []
	var d: Dictionary = DEFS[id]
	if is_complete(quests, id, have):
		return _npc_hint_point(String(d["giver"]))
	var goal: Dictionary = goal_of(quests, id)
	var t: String = String(goal["type"])
	var pts: Array = step_points(goal)
	match t:
		"coletar_pista":
			var got: Array = quests[id].get("marcas", [])
			for i: int in pts.size():
				if not i in got:
					return [pts[i].x, pts[i].y]
		"seguir_rastro":
			var i: int = int(quests[id]["count"])
			if i < pts.size():
				return [pts[i].x, pts[i].y]
		"ir", "estar_a_noite":
			var dest: Array = pts if not pts.is_empty() else _place_points(String(goal["what"]))
			if not dest.is_empty():
				return [dest[0].x, dest[0].y]
		"usar_em", "defender", "guiar":
			if not pts.is_empty():
				return [pts[0].x, pts[0].y]
		"escoltar":
			if not pts.is_empty():
				return [pts[-1].x, pts[-1].y]
		"falar", "escolher":
			return _npc_hint_point(String(goal["what"]))
	return []


static func _npc_hint_point(kind: String) -> Array:
	if kind == "bruxa":
		var cp: Array = _place_points("clareira")
		return [cp[0].x, cp[0].y] if not cp.is_empty() else []
	for spec: Array in WorldLayout.villagers():
		if String(spec[0]) == kind:
			var c: Vector2i = spec[1]
			return [float(c.x) + 0.5, float(c.y) + 0.5]
	return []


## Resumo estruturado das missões ativas (História primeiro) para HUD, Diário e seta do minimapa.
static func active_summary(quests: Dictionary, have: Callable) -> Array:
	var story_list: Array = []
	var side_list: Array = []
	for id: String in quests:
		if state_of(quests, id) != ACTIVE or not DEFS.has(id):
			continue
		var d: Dictionary = DEFS[id]
		var goal: Dictionary = goal_of(quests, id)
		var ready: bool = is_complete(quests, id, have)
		var giver: String = String(d["giver"])
		var giver_name: String = npc_display_name(giver)
		var step_text: String = ""
		if ready:
			step_text = "Volte a %s para entregar" % giver_name
			if giver == "bruxa":
				step_text += " (Clareira da Lua, à noite)"
		elif String(goal["type"]) in ["falar", "ir", "escolher", "usar_em", "estar_a_noite", "escoltar", "guiar"]:
			step_text = String(goal["label"])
		else:
			var what: String = String(goal["label"]) if String(goal["label"]) != "" else Items.display_name(goal["what"])
			step_text = "%s (%d/%d)" % [what, progress(quests, id, have), int(goal["count"])]
		var entry: Dictionary = {
			"id": id,
			"nome": String(d["name"]),
			"tipo": String(d["tipo"]),
			"capitulo": int(d["capitulo"]),
			"nivel": int(d["level"]),
			"doador": giver,
			"doador_nome": giver_name,
			"pronta": ready,
			"passo": step_text,
			"destino": step_target_point(quests, id, have),
		}
		if String(d["tipo"]) == "historia":
			story_list.append(entry)
		else:
			side_list.append(entry)
	story_list.append_array(side_list)
	return story_list


## Lista resumida de missões concluídas para o Diário.
static func done_summary(quests: Dictionary) -> Array:
	var out: Array = []
	for id: String in quests:
		if state_of(quests, id) == DONE and DEFS.has(id):
			var d: Dictionary = DEFS[id]
			out.append({"id": id, "nome": String(d["name"]), "tipo": String(d["tipo"]), "capitulo": int(d["capitulo"])})
	return out


## Próximo passo sugerido do arco principal quando o jogador não tem uma missão de história ativa.
static func next_story_hint(quests: Dictionary, level: int, story: Dictionary, has_grace: Variant) -> Dictionary:
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id) and String(DEFS[id]["tipo"]) == "historia":
			return {}
	# Antes do nível 2, sugere as 3 tarefas iniciais da vila caso ainda não tenham sido feitas
	if level < 2:
		var starters: Array[String] = []
		for sid: String in ["lenha_forja", "ervas_feridos", "peixe_otavio"]:
			if state_of(quests, sid) != DONE and DEFS.has(sid):
				starters.append(npc_display_name(String(DEFS[sid]["giver"])))
		if not starters.is_empty():
			return {"titulo": "Primeiros passos na vila", "texto": "Fale com %s para se preparar e alcançar o nível 2." % ", ".join(starters), "destino": []}
	for id: String in MAIN_ARC:
		if not DEFS.has(id) or state_of(quests, id) == DONE:
			continue
		if id == "o_eco_do_campo":
			if Story.ending(story).is_empty():
				var p_uivo: Array = _place_points("pedra_do_uivo")
				return {
					"titulo": "Desfecho: A Pedra do Uivo",
					"texto": "Vá à Pedra do Uivo (extremo leste do Pinheiral): enfrente o Cinzento em grupo ou use o Amuleto de seiva à noite para o rito.",
					"destino": [p_uivo[0].x, p_uivo[0].y] if not p_uivo.is_empty() else [],
				}
			if not "evoluiu" in story.get("flags", []):
				var m: Vector3 = WorldLayout.mestre_position()
				return {
					"titulo": "Evolução de classe (Nv 15)",
					"texto": "Alcance o nível 15 e fale com o Mestre de Classes na Praça do Poço para evoluir." if level < Progression.EVOLUTION_LEVEL else "Fale com o Mestre de Classes na Praça do Poço para escolher sua classe definitiva.",
					"destino": [m.x, m.z],
				}
		var d: Dictionary = DEFS[id]
		var giver: String = String(d["giver"])
		var giver_name: String = npc_display_name(giver)
		var where: String = String(NPC_WHERE_HINT.get(giver, "Vila de Pedravale"))
		var min_lv: int = int(d["cond"].get("nivel_min", d["level"]))
		if level < min_lv:
			return {
				"titulo": "Próxima história: %s (Nv %d)" % [String(d["name"]), min_lv],
				"texto": "Suba até o nível %d (contratos no quadro da praça ou caça) e fale com %s em %s." % [min_lv, giver_name, where],
				"destino": [],
			}
		if conditions_ok(d["cond"], quests, story, has_grace):
			return {
				"titulo": "História disponível: %s" % String(d["name"]),
				"texto": "Fale com %s em %s." % [giver_name, where],
				"destino": _npc_hint_point(giver),
			}
	return {}


## Linha legível das recompensas de uma missão para exibir na janela de oferta.
static func reward_summary(id: String, player_level: int, has_grace: bool) -> String:
	if not DEFS.has(id):
		return ""
	var r: Dictionary = DEFS[id]["reward"].duplicate()
	r.merge(reward_for(id, player_level), true)
	r = birth_reward(r, has_grace)
	var parts: Array[String] = []
	if int(r.get("xp", 0)) > 0:
		parts.append("+%d XP" % int(r["xp"]))
	if int(r.get("gold", 0)) > 0:
		parts.append("+%d ouro" % int(r["gold"]))
	for pair: Array in r.get("items", []):
		parts.append("%d× %s" % [int(pair[1]), Items.display_name(String(pair[0]))])
	if r.has("exposure"):
		parts.append("-%d Exposição" % roundi(float(r["exposure"])))
	return ", ".join(parts)


# --- Recompensa por nascimento (missoes §3.7) --------------------------------------------

## Troca o que só serve a um nascimento pelo par: com Graça, Cristal de Corrente vira poção de
## mana do mesmo valor em ouro e "-N de Exposição" vira +N × 5 de ouro. Sem Graça, igual.
static func birth_reward(reward: Dictionary, has_grace: bool) -> Dictionary:
	var out: Dictionary = reward.duplicate(true)
	if not has_grace:
		return out
	var cfg: Dictionary = Catalog.load_json(RULES).get("por_nascimento", {})
	var swap: Dictionary = cfg.get("com_graca", {})
	var items: Array = []
	for pair: Variant in out.get("items", []):
		var def: String = String(pair[0])
		var n: int = int(pair[1])
		if swap.has(def):
			var to: String = String(swap[def])
			var price: int = Economy.shop_value(to)
			var qty: int = maxi(1, roundi(float(n * Economy.value(def)) / price)) if price > 0 and Economy.value(def) > 0 else n
			items.append([to, qty])
		else:
			items.append([def, n])
	out["items"] = items
	if out.has("exposure"):
		out["gold"] = int(out.get("gold", 0)) + roundi(float(out["exposure"])) * int(cfg.get("exposicao_ouro_por_ponto", 5))
		out.erase("exposure")
	return out


# --- Passos ao vivo: escoltar, defender, guiar (missoes §3.3, §5) ------------------------

## Objetivos que só existem enquanto o jogador está no jogo: desconectar no meio volta o passo
## ao início (missoes §5).
const LIVE_TYPES: Array[String] = ["escoltar", "defender", "guiar"]


## Regras de um objetivo ao vivo em data/missoes/_regras.json ("escolta", "defender", "guiar").
static func live_rules(key: String) -> Dictionary:
	return Catalog.load_json(RULES).get(key, {})


## Passo ao vivo atual de cada missão ativa: {id: goal}.
static func live_steps(quests: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: String in quests:
		if state_of(quests, id) == ACTIVE and DEFS.has(id):
			var goal: Dictionary = goal_of(quests, id)
			if String(goal["type"]) in LIVE_TYPES:
				out[id] = goal
	return out


## Ao entrar: passos ao vivo voltam ao início (contagem zero). Devolve as missões mexidas.
static func reset_live_steps(quests: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in live_steps(quests):
		if int(quests[id].get("count", 0)) != 0:
			quests[id]["count"] = 0
			out.append(id)
	return out


## Soma `n` ao passo (segundos ou ondas de "defender", chegada de escolta/guia); avança ao
## cumprir. Devolve true se o passo foi cumprido agora.
static func add_progress(quests: Dictionary, id: String, n: int) -> bool:
	var goal: Dictionary = goal_of(quests, id)
	var before: int = int(quests[id].get("count", 0))
	if before >= int(goal["count"]):
		return false
	quests[id]["count"] = mini(before + n, int(goal["count"]))
	if int(quests[id]["count"]) >= int(goal["count"]):
		_advance(quests, id)
		return true
	return false


## Falhou o passo ao vivo: volta ao início do passo (missoes §3.3, "refaz do início do passo").
static func fail_step(quests: Dictionary, id: String) -> void:
	quests[id]["count"] = 0


## Chave do passo "defender" compartilhado por quem tem o mesmo passo no mesmo lugar.
static func defense_key(id: String, quests: Dictionary) -> String:
	return "%s:%d" % [id, int(quests[id].get("passo", 0))]


## Linha do rastreador: "Lenha para a forja: Madeira 3/5".
static func tracker_line(quests: Dictionary, id: String, have: Callable) -> String:
	var d: Dictionary = DEFS[id]
	var goal: Dictionary = goal_of(quests, id)
	if goal["type"] in ["falar", "ir", "escolher", "usar_em", "estar_a_noite", "escoltar", "guiar"]:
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
			var marks: Array = []  # pistas coletadas no passo atual (missoes §3.3)
			var raw_marks: Variant = e.get("marcas", [])
			if raw_marks is Array:
				for m: Variant in raw_marks:
					if not int(m) in marks:
						marks.append(int(m))
			out[str(id)] = {"state": str(e["state"]), "passo": maxi(0, int(e.get("passo", 0))),
				"count": maxi(0, int(e.get("count", 0))), "escolhas": choices}
			if not marks.is_empty():
				out[str(id)]["marcas"] = marks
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
		var old_qs: Dictionary = sanitize(raw)
		var st: Dictionary = fresh_story()
		Story.migrate(old_qs, st)
		return {"quests": old_qs, "story": st}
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
	var solto: Variant = raw.get("pet_solto", {})  # último pet solto (pets §3.9): espera da mesma espécie
	if solto is Dictionary and (solto as Dictionary).has("species"):
		story["pet_solto"] = {"species": str(solto["species"]), "at": float(solto.get("at", 0.0))}
	var tools: Variant = raw.get("ferramentas", [])  # 1ª ferramenta de cada tipo já dada (economia §3.3)
	if tools is Array and not (tools as Array).is_empty():
		story["ferramentas"] = _strings(tools)
	var qs: Dictionary = sanitize(raw["quests"])
	Story.migrate(qs, story)
	return {"quests": qs, "story": story}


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
		story["flags"] = flags
		for f: Variant in c.get("define_flags", []):
			Story.add_flag(story, String(f))  # desfechos são exclusivos (história §3.9)
		if c.has("ouve_nome"):
			Story.hear(story, String(c["ouve_nome"]))
		var rep: Dictionary = story.get("rep", {})
		for povo: String in c.get("rep", {}):
			rep[povo] = clampi(int(rep.get(povo, 0)) + int(c["rep"][povo]), 0, 1000)
		story["rep"] = rep
		quests[id]["escolhas"][str(int(quests[id].get("passo", 0)))] = i
	return c

