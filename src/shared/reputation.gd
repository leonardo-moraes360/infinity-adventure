class_name Reputation
extends RefCounted
## Reputação por povo (npcs §3.5, §4): começo pelo nascimento, faixas, ganho/perda da rendição
## com teto diário e o aviso de circuito perto do guarda. Puro: recebe `story` (estado
## narrativo) e o dia; quem chama grava.

const DATA: String = "res://data/npcs/reputacao.json"
const HOSTILE: Array[String] = ["espinho", "goblins", "orcs"]


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


## Reputação inicial ao nascer: Vila 100 sem Graça, 0 com Graça; Raízes e hostis 0.
static func start(story: Dictionary, has_grace: bool) -> void:
	var i: Dictionary = cfg()["inicio"]
	var rep: Dictionary = story.get("rep", {})
	rep["vila"] = int(i["vila_com_graca"] if has_grace else i["vila_sem_graca"])
	rep["raizes"] = int(i["raizes"])
	for p: String in HOSTILE:
		rep[p] = int(i["hostis"])
	story["rep"] = rep


## Faixa: Vila/Raízes estranho, conhecido, de_casa, um_dos_nossos; hostis hostil, tolerado, tregua.
static func band(povo: String, value: int) -> String:
	var rows: Array = cfg()["faixas_hostis" if povo in HOSTILE else "faixas_vila"]
	var out: String = String(rows[0][1])
	for r: Array in rows:
		if value >= int(r[0]):
			out = String(r[1])
	return out


static func _add(story: Dictionary, povo: String, delta: int) -> void:
	var rep: Dictionary = story.get("rep", {})
	rep[povo] = clampi(int(rep.get(povo, 0)) + delta, 0, int(cfg()["max"]))
	story["rep"] = rep


## Quanto do teto diário `key` já foi usado hoje (zera quando o dia muda).
static func _daily(story: Dictionary, day: String, key: String) -> int:
	var d: Dictionary = story.get("rep_dia", {})
	if String(d.get("dia", "")) != day:
		return 0
	return int(d.get(key, 0))


static func _use_daily(story: Dictionary, day: String, key: String, amount: int) -> void:
	var d: Dictionary = story.get("rep_dia", {})
	if String(d.get("dia", "")) != day:
		d = {"dia": day}
	d[key] = int(d.get(key, 0)) + amount
	story["rep_dia"] = d


## Poupar um rendido (§4): povo +p até teto_p por dia; Espinho também dá Raízes +5 no teto.
static func spare(story: Dictionary, povo: String, day: String) -> int:
	var r: Dictionary = cfg()["rendicao"]
	var gain: int = clampi(int(r["p"]), 0, int(r["teto_p"]) - _daily(story, day, povo))
	_add(story, povo, gain)
	_use_daily(story, day, povo, gain)
	if povo == "espinho" and gain > 0:
		_add(story, "raizes", int(r["raizes_espinho"]))
	return gain


## Executar (§4): povo −e sem teto; Vila +v até teto_v por dia.
static func execute(story: Dictionary, povo: String, day: String, witness: bool = true) -> int:
	var r: Dictionary = cfg()["rendicao"]
	_add(story, povo, -int(r["e"]))
	if not witness:
		return 0  # sem NPC da vila a 15 tiles, a vila não fica sabendo (V23)
	var v: int = clampi(int(r["v"]), 0, int(r["teto_v"]) - _daily(story, day, "vila"))
	_add(story, "vila", v)
	_use_daily(story, day, "vila", v)
	return v


## Circuito usado a até 10 m do guarda (§3.5): conta no dia de jogo; na 3ª, Vila −20.
## Devolve true quando a punição saiu agora.
static func circuit_near_guard(story: Dictionary, day: String) -> bool:
	var c: Dictionary = cfg()["circuito_guarda"]
	_use_daily(story, day, "circuito", 1)
	if _daily(story, day, "circuito") == int(c["vezes_dia"]):
		_add(story, "vila", int(c["vila"]))
		return true
	return false
