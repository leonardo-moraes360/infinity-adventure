class_name Contracts
extends RefCounted
## Quadro de avisos (missoes §3.5): cada personagem vê 3 contratos sorteados pela faixa de
## nível, trocados às 06:00 do servidor; até 3 entregas por dia; 1 troca grátis por dia, as
## outras custam ouro. Estado em `story["contratos"]`: {dia, oferta[], ativos{id: count},
## feitos[], entregas, trocas}. Puro: quem chama passa o dia e grava.

const DATA: String = "res://data/missoes/contratos.json"


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


static func template(id: String) -> Dictionary:
	for t: Dictionary in cfg().get("contratos", []):
		if String(t["id"]) == id:
			return t
	return {}


## Dia do quadro: vira às 06:00 do servidor (horário local).
static func board_day(unix: float = -1.0) -> String:
	var t: float = unix if unix >= 0.0 else Time.get_unix_time_from_system()
	var shift: float = float(cfg().get("virada_hora", 6)) * 3600.0
	return Time.get_date_string_from_unix_time(int(t - shift + Time.get_time_zone_from_system()["bias"] * 60))


## Estado do dia (refeito se o dia virou): sorteia 3 da faixa, semente = quem + dia.
static func state(story: Dictionary, who: String, level: int, day: String) -> Dictionary:
	var c: Dictionary = story.get("contratos", {})
	if String(c.get("dia", "")) == day:
		return c
	var pool: Array = []
	for t: Dictionary in cfg().get("contratos", []):
		if level >= int(t["nivel"][0]) and level <= int(t["nivel"][1]):
			pool.append(String(t["id"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(who + "|" + day)
	var offer: Array = []
	while offer.size() < int(cfg().get("ofertas", 3)) and not pool.is_empty():
		offer.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	c = {"dia": day, "oferta": offer, "ativos": {}, "feitos": [], "entregas": 0, "trocas": 0}
	story["contratos"] = c
	return c


## Texto do aviso (uma das 3 variantes, fixa no dia).
static func text(id: String, day: String) -> String:
	var t: Dictionary = template(id)
	var tx: Array = t.get("textos", [""])
	return String(tx[abs(hash(id + day)) % tx.size()])


static func accept(c: Dictionary, id: String) -> String:
	if not id in c["oferta"] or c["ativos"].has(id) or id in c["feitos"]:
		return "Esse aviso não está disponível."
	c["ativos"][id] = 0
	return ""


## Conta um abate (contratos de caça, com zona; 0 = qualquer).
static func on_kill(c: Dictionary, species: String, zone: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in c.get("ativos", {}):
		var t: Dictionary = template(id)
		if String(t.get("objetivo", "")) != "matar" or String(t["alvo"]) != species:
			continue
		if int(t.get("zona", 0)) != 0 and int(t["zona"]) != zone:
			continue
		if int(c["ativos"][id]) < int(t["quantidade"]):
			c["ativos"][id] = int(c["ativos"][id]) + 1
			out.append(id)
	return out


## Pronto para entregar? (caça: contagem; coleta/pesca: itens via `have`).
static func ready(c: Dictionary, id: String, have: Callable) -> bool:
	if not c.get("ativos", {}).has(id):
		return false
	var t: Dictionary = template(id)
	var n: int = int(have.call(String(t["alvo"]))) if String(t["objetivo"]) == "entregar" else int(c["ativos"][id])
	return n >= int(t["quantidade"])


## Recompensa (missoes §3.5, §4): XP 0,1 × xp_to_next(L), ouro 5 × L, Vila +10; L = nível do
## jogador limitado à faixa do contrato.
static func reward(id: String, level: int) -> Dictionary:
	var t: Dictionary = template(id)
	var L: int = clampi(level, int(t["nivel"][0]), int(t["nivel"][1]))
	return {"xp": roundi(float(cfg()["f_xp"]) * Progression.xp_to_next(L)), "gold": int(cfg()["g_ouro"]) * L,
		"vila": int(cfg()["rep_vila"])}


static func can_turn_in(c: Dictionary) -> bool:
	return int(c.get("entregas", 0)) < int(cfg().get("entregas_dia", 3))


static func turn_in(c: Dictionary, id: String) -> void:
	c["ativos"].erase(id)
	c["feitos"].append(id)
	c["entregas"] = int(c.get("entregas", 0)) + 1


## Custo da próxima troca (a 1ª do dia é grátis).
static func swap_cost(c: Dictionary) -> int:
	return 0 if int(c.get("trocas", 0)) < int(cfg().get("trocas_gratis", 1)) else int(cfg().get("troca_ouro", 10))


## Troca um aviso não aceito por outro da faixa que não está no quadro hoje.
static func swap(c: Dictionary, id: String, level: int, rng: RandomNumberGenerator) -> String:
	if not id in c["oferta"] or c["ativos"].has(id) or id in c["feitos"]:
		return ""
	var pool: Array = []
	for t: Dictionary in cfg().get("contratos", []):
		var tid: String = String(t["id"])
		if level >= int(t["nivel"][0]) and level <= int(t["nivel"][1]) and not tid in c["oferta"] and not tid in c["feitos"]:
			pool.append(tid)
	if pool.is_empty():
		return ""
	var new_id: String = pool[rng.randi_range(0, pool.size() - 1)]
	c["oferta"][c["oferta"].find(id)] = new_id
	c["trocas"] = int(c.get("trocas", 0)) + 1
	return new_id
