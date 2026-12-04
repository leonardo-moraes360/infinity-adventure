class_name Economy
extends RefCounted
## Economia de ouro (design/gdd/economia.md): venda de materiais ao Otávio por lote, com
## saturação diária por material (§3.6, F4.2). Puro: quem chama passa o estado do dia.

const SALE_DATA: String = "res://data/economia/venda.json"
const VALUES_DATA: String = "res://data/itens/valores.json"


## V do item (itens §3.8); 0 se não é material do catálogo.
static func value(def: String) -> int:
	return int(Catalog.load_json(VALUES_DATA).get("V", {}).get(def, 0))


## O Otávio compra? Só material do catálogo (V18): equipamento, circuito e consumível não.
static func sellable(def: String) -> bool:
	return value(def) > 0 and not Items.is_gear(def)


## Ouro de uma venda (F4.2): floor(Σ V·(s·a + s_sat·b)) uma vez por transação. `lots` =
## {def: qtd}; `sold_today` = {def: já vendido hoje}. Devolve {gold, within, over} (por def).
static func sale(lots: Dictionary, sold_today: Dictionary) -> Dictionary:
	var c: Dictionary = Catalog.load_json(SALE_DATA)
	var quota: int = int(c.get("cota", 40))
	var total: float = 0.0
	var within: Dictionary = {}
	var over: Dictionary = {}
	for def: String in lots:
		var q: int = int(lots[def])
		var a: int = clampi(quota - int(sold_today.get(def, 0)), 0, q)
		within[def] = a
		over[def] = q - a
		total += value(def) * (float(c.get("s", 0.25)) * a + float(c.get("s_sat", 0.05)) * (q - a))
	return {"gold": floori(total + 0.000001), "within": within, "over": over}


## Dia do servidor (meia-noite local zera a cota).
static func today() -> String:
	return Time.get_date_string_from_system(false)


## Contador da cota em `story["venda"]`, zerado se o dia mudou. Devolve {def: n} de hoje.
static func sold_today(story: Dictionary, day: String) -> Dictionary:
	var v: Dictionary = story.get("venda", {})
	if String(v.get("dia", "")) != day:
		return {}
	return v.get("n", {})


## Registra a venda no contador do dia.
static func register_sale(story: Dictionary, day: String, lots: Dictionary) -> void:
	var n: Dictionary = sold_today(story, day).duplicate()
	for def: String in lots:
		n[def] = int(n.get(def, 0)) + int(lots[def])
	story["venda"] = {"dia": day, "n": n}
