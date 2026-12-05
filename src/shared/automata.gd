class_name Automata
extends RefCounted
## Restos da guerra que leem Graça (bestiário §3.6, V6; §4). Regras puras de percepção e alvo;
## a entidade é Automaton. Dados em data/fauna/automatos.json.
##
## Percepção: com Graça a aggro_base (+3 com núcleo quente, Graça usada há ≤ 5 s); sem Graça a
## aggro_base × 0,7, sem termo de Carga (as máquinas leem Graça, não Corrente conduzida).
## Prioridade: com Graça mais próximo; senão sem Graça que o feriu há ≤ 4 s; senão sem Graça mais
## próximo. Teto: no máximo 2 autômatos de controle no mesmo alvo.

const DATA: String = "res://data/fauna/automatos.json"


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


static func def(kind: String) -> Dictionary:
	return cfg().get(kind, {})


static func rules() -> Dictionary:
	return cfg().get("regras", {})


## Raio em que o autômato `kind` percebe um alvo (§4, etapa 1). `fog` = fator de percepção do clima.
static func perception(kind: String, grace: bool, hot: bool, fog: float = 1.0) -> float:
	var base: float = float(def(kind).get("aggro_base", 7.0))
	var r: Dictionary = rules()
	var p: float = base * float(r.get("sem_graca_k", 0.7))
	if grace:
		p = base + (float(r.get("nucleo_bonus", 3.0)) if hot else 0.0)
	return p * fog


## Escolhe o alvo (§3.6 regra 2 e 5). `cands` = [{id, dist, grace, hot, hit_ago}] (hit_ago: s
## desde o último golpe dele neste autômato; INF se nunca); `taken` = {id: autômatos de
## controle já mirando}; `control` = este é de controle. Devolve o id ou -1.
static func pick_target(kind: String, cands: Array, taken: Dictionary, control: bool, fog: float = 1.0) -> int:
	var cap: int = int(rules().get("teto_controle", 2))
	var mem: float = float(rules().get("lembra_dano_s", 4.0))
	var best: Array = [INF, INF, INF]  # distância por faixa de prioridade
	var pick: Array = [-1, -1, -1]
	for c: Dictionary in cands:
		var id: int = int(c["id"])
		if control and int(taken.get(id, 0)) >= cap:
			continue  # já há 2 de controle nele: passa ao próximo da lista
		var d: float = float(c["dist"])
		var seen: bool = d <= perception(kind, bool(c["grace"]), bool(c.get("hot", false)), fog)
		var tier: int = -1
		if bool(c["grace"]) and seen:
			tier = 0
		elif not bool(c["grace"]) and float(c.get("hit_ago", INF)) <= mem:
			tier = 1
		elif not bool(c["grace"]) and seen:
			tier = 2
		if tier >= 0 and d < best[tier]:
			best[tier] = d
			pick[tier] = id
	for t: int in 3:
		if pick[t] >= 0:
			return pick[t]
	return -1
