class_name Tribute
extends RefCounted
## Tributo de povo poupado (economia §4.6, V5/V22; itens §3.13): o rendido poupado entrega 1
## material do povo garantido + ouro, no valor de τ × o valor esperado do corpo. Nunca entrega
## equipamento nem Relíquia. Puro: a rendição (bestiário novo) chama quando existir.

const DATA: String = "res://data/economia/tributo.json"


## Valor esperado do corpo: ouro médio (já com k_ouro_abate) + chance de equipamento × V médio
## do equipamento + Σ chance × V de cada material.
static func ev_body(gold_mean: float, eq_chance: float, eq_value: float, materials: Array) -> float:
	var ev: float = gold_mean + eq_chance * eq_value
	for m: Array in materials:  # [chance, V]
		ev += float(m[0]) * float(m[1])
	return ev


## Ouro do tributo: max(0, round(τ · EV_corpo) − V_mat), meio para cima.
static func gold(ev: float, material_value: int) -> int:
	var tau: float = float(Catalog.load_json(DATA).get("tau", 0.8))
	return maxi(0, floori(tau * ev + 0.5) - material_value)


## Tributo entregue: o material garantido do povo e o ouro (sem equipamento, sem Relíquia).
static func roll(ev: float, material: String, material_value: int) -> Array:
	return [[material, 1], [Items.GOLD, gold(ev, material_value)]]
