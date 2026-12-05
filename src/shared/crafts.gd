class_name Crafts
extends RefCounted
## Ofícios (D10): cada ação dá XP no ofício, níveis 1 a MAX_LEVEL. Coleta e pesca são livres;
## forja, alquimia e construção são de produção, com a trava do 50 (oficios §3.1): só dois
## passam do 50, e cada um só depois de escolher o ramo (D20) com o treinador.
##
## Estado por personagem: {ofício: [nível, xp dentro do nível]}, gravado como JSON.
## Números aprovados em 2026-12-03 (docs/design/sistemas-de-personagem.md D23).

const COLETA: String = "coleta"
const PESCA: String = "pesca"
const FORJA: String = "forja"
const ALQUIMIA: String = "alquimia"
const CONSTRUCAO: String = "construcao"
## Ofícios livres de coleta (ordem mostrada ao jogador).
const ALL: Array[String] = [COLETA, PESCA]
## Ofícios de produção (oficios-e-producao §3.1): gravados desde já; regra no épico ofícios.
const PRODUCTION: Array[String] = [FORJA, ALQUIMIA, CONSTRUCAO]
const NAMES: Dictionary = {COLETA: "Coleta", PESCA: "Pesca", FORJA: "Forja", ALQUIMIA: "Alquimia", CONSTRUCAO: "Construção"}
## Ramos do 50 por ofício de produção (D20; definitivo, V37).
const BRANCHES: Dictionary = {
	FORJA: ["armeiro", "ferreiro_de_armas"],
	ALQUIMIA: ["pocoes_e_elixires", "venenos_e_oleos"],
	CONSTRUCAO: ["acampamento", "bolsas_e_baus"],
}
## Chave do estado com o ramo escolhido por ofício ("" = nenhum).
const BRANCH_KEY: String = "ramo"
## Moldes de circuito aprendidos pelo ferreiro de armas (oficios §3.6): lista de ids.
const MOLDS_KEY: String = "moldes"
const MAX_LEVEL: int = 100
## Nível da trava e quantos ofícios de produção podem passar dele (D10).
const LOCK_LEVEL: int = 50
const MASTER_MAX: int = 2
## Treinador de cada ofício de produção (tipo de aldeão; oficios §3.1).
const TRAINERS: Dictionary = {FORJA: "ferreiro", ALQUIMIA: "herbolaria", CONSTRUCAO: "carpinteiro"}
const LOCK_BRANCH: String = "ramo"
const LOCK_MASTERS: String = "mestres"


## Por que o ofício não passa do 50 agora: LOCK_BRANCH, LOCK_MASTERS ou "" (livre).
static func lock_reason(state: Dictionary, id: String) -> String:
	if not id in PRODUCTION or level_of(state, id) < LOCK_LEVEL:
		return ""
	if level_of(state, id) == LOCK_LEVEL:
		var masters: int = 0
		for other: String in PRODUCTION:
			masters += int(other != id and level_of(state, other) > LOCK_LEVEL)
		if masters >= MASTER_MAX:
			return LOCK_MASTERS
		if branch_of(state, id) == "":
			return LOCK_BRANCH
	return ""


## Texto do aviso da trava (HUD).
static func lock_text(id: String, reason: String) -> String:
	if reason == LOCK_MASTERS:
		return "Já tem dois ofícios mestres."
	var who: String = String(Villager.KINDS.get(TRAINERS.get(id, ""), ["", "o treinador"])[1])
	return "Escolha o ramo com %s." % who


## Pode fazer uma receita de nível `l_rec`? Acima do 50 pede o ramo (D20). "" ou o motivo.
static func can_make(state: Dictionary, id: String, l_rec: int) -> String:
	if level_of(state, id) < l_rec:
		return "Precisa de %s %d." % [NAMES.get(id, id), l_rec]
	if l_rec > LOCK_LEVEL and branch_of(state, id) == "":
		return "Receita do ramo: escolha com %s." % String(Villager.KINDS.get(TRAINERS.get(id, ""), ["", "o treinador"])[1])
	return ""


## XP de uma unidade feita (oficios 4.1): round(X_base · (1 + 0,02·L_rec) · f_dif), com
## f_dif = clamp(1 − 0,05·(L_of − L_rec − 10), 0, 1).
static func production_xp(x_base: int, l_rec: int, l_of: int) -> int:
	var f_dif: float = clampf(1.0 - 0.05 * (l_of - l_rec - 10), 0.0, 1.0)
	return roundi(x_base * (1.0 + 0.02 * l_rec) * f_dif)


## XP para sair de `level` e chegar ao próximo.
static func xp_to_next(level: int) -> int:
	return 50 * level


## Estado inicial: todos os ofícios no nível 1.
static func fresh() -> Dictionary:
	var out: Dictionary = {}
	for id: String in ALL + PRODUCTION:
		out[id] = [1, 0]
	var branch: Dictionary = {}
	for id: String in PRODUCTION:
		branch[id] = ""
	out[BRANCH_KEY] = branch
	return out


## Ramo escolhido no ofício ("" se nenhum).
static func branch_of(state: Dictionary, id: String) -> String:
	return str(state.get(BRANCH_KEY, {}).get(id, ""))


## Escolhe o ramo do ofício. Definitivo: recusa se já há um ou se o ramo não existe.
## Retorna "" ou o motivo.
static func choose_branch(state: Dictionary, id: String, branch: String) -> String:
	if not BRANCHES.has(id) or not branch in BRANCHES[id]:
		return "Ramo inválido."
	if branch_of(state, id) != "":
		return "O ramo de %s já foi escolhido." % NAMES[id]
	if not state.has(BRANCH_KEY):
		state[BRANCH_KEY] = {}
	state[BRANCH_KEY][id] = branch
	return ""


## Moldes aprendidos (oficios §3.6).
static func molds(state: Dictionary) -> Array:
	return state.get(MOLDS_KEY, [])


static func level_of(state: Dictionary, id: String) -> int:
	return int(state.get(id, [1, 0])[0])


## Soma XP no ofício; sobe quantos níveis couberem. Retorna quantos níveis subiu. Na trava
## do 50 (lock_reason), o ofício fica no 50 com XP 0 e o resto se perde (oficios §5).
static func add_xp(state: Dictionary, id: String, amount: int) -> int:
	var entry: Array = state.get(id, [1, 0])
	var level: int = int(entry[0])
	var xp: int = int(entry[1]) + maxi(0, amount)
	var gained: int = 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		if level == LOCK_LEVEL:
			state[id] = [level, xp]
			if lock_reason(state, id) != "":
				xp = 0
				break
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	if level >= MAX_LEVEL or (level == LOCK_LEVEL and lock_reason_at(state, id, level) != ""):
		xp = 0
	state[id] = [level, xp]
	return gained


static func lock_reason_at(state: Dictionary, id: String, level: int) -> String:
	var keep: Variant = state.get(id)
	state[id] = [level, 0]
	var r: String = lock_reason(state, id)
	state[id] = keep
	return r


## Corrige o que veio do banco: ofícios conhecidos, nível 1..MAX, xp dentro do nível.
static func sanitize(raw: Variant) -> Dictionary:
	var out: Dictionary = fresh()
	if not raw is Dictionary:
		return out
	for id: String in ALL + PRODUCTION:
		var e: Variant = raw.get(id)
		if e is Array and e.size() == 2:
			var level: int = clampi(int(e[0]), 1, MAX_LEVEL)
			var xp: int = 0 if level >= MAX_LEVEL else clampi(int(e[1]), 0, xp_to_next(level) - 1)
			out[id] = [level, xp]
	var molds: Variant = raw.get(MOLDS_KEY, [])
	if molds is Array and not (molds as Array).is_empty():
		var ok: Array = []
		for m: Variant in molds:
			if Circuits.is_circuit(String(m)) and not String(m) in ok:
				ok.append(String(m))
		out[MOLDS_KEY] = ok
	var branch: Variant = raw.get(BRANCH_KEY, {})
	if branch is Dictionary:
		for id: String in PRODUCTION:
			var b: String = str(branch.get(id, ""))
			out[BRANCH_KEY][id] = b if b in BRANCHES[id] else ""
	return out
