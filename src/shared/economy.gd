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


# --- Loja do Otávio (economia §3.3, §4.5; itens §3.12) ----------------------------------

const SHOP_DATA: String = "res://data/economia/loja.json"


## Desconto pela reputação com a Vila (npcs §4): 0/0/5/10%.
static func discount(rep_vila: int) -> float:
	var d: float = 0.0
	for row: Array in Catalog.load_json(SHOP_DATA).get("desconto_vila", []):
		if rep_vila >= int(row[0]):
			d = float(row[1])
	return d


## Preço de tabela V do item na loja; 0 se não está à venda (tier 2, circuito, Relíquia,
## material, Unguento ficam de fora).
static func shop_value(def: String) -> int:
	var c: Dictionary = Catalog.load_json(SHOP_DATA)
	if c.get("itens", {}).has(def):
		return int(c["itens"][def])
	if Items.is_gear(def) and int(Items.gear(def).get("tier", 2)) == 1:
		var slot: int = int(Items.gear(def)["slot"])
		return int(c["tier1"][["arma", "cabeca", "corpo"][slot]])
	return 0


## Lista à venda, na ordem: poções, ferramentas, armas, cabeça, corpo.
static func shop_list() -> Array[String]:
	var out: Array[String] = []
	for def: String in Catalog.load_json(SHOP_DATA).get("itens", {}):
		out.append(def)
	for slot: int in [Items.Slot.ARMA, Items.Slot.CABECA, Items.Slot.CORPO]:
		for def: String in Items.GEAR:
			if int(Items.GEAR[def]["tier"]) == 1 and int(Items.GEAR[def]["slot"]) == slot:
				out.append(def)
	return out


## Preço final (F4.5): round(V·(1 − d)), meio para cima; a 1ª ferramenta de cada tipo é 0.
static func shop_price(def: String, rep_vila: int, tools_given: Array = []) -> int:
	if def in Catalog.load_json(SHOP_DATA).get("ferramentas_1a_gratis", []) and not def in tools_given:
		return 0
	return floori(shop_value(def) * (1.0 - discount(rep_vila)) + 0.5)

