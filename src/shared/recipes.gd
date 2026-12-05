class_name Recipes
extends RefCounted
## Receitas e estações de produção (oficios §3.3, §3.4, §3.8) em data/oficios/*.json
## (ADR-0006). Puro: quem chama passa o estado do ofício, o inventário e a posição.

const RECIPES: String = "res://data/oficios/receitas.json"
const STATIONS: String = "res://data/oficios/estacoes.json"
## Id da bancada de campanha (acampamento; receitas "de campo").
const BENCH: String = "bancada"


static func all() -> Dictionary:
	return Catalog.load_json(RECIPES).get("receitas", {})


static func get_def(id: String) -> Dictionary:
	return all().get(id, {})


static func stations_cfg() -> Dictionary:
	return Catalog.load_json(STATIONS)


## Taxa de estação da vila por produção (desmontar também; §3.8).
static func village_fee() -> int:
	return int(stations_cfg().get("taxa_vila", 3))


## Posição (x, z, centro do tile) de uma estação da vila, ou Vector2(-1, -1).
static func station_point(id: String) -> Vector2:
	var s: Dictionary = stations_cfg().get("estacoes", {}).get(id, {})
	if s.has("pontos"):
		return Vector2(float(s["pontos"][0]) + 0.5, float(s["pontos"][1]) + 0.5)
	if s.has("lugar"):
		var t: Variant = Catalog.load_json(Villager.PLACES).get("lugares", {}).get(String(s["lugar"]))
		if t is Array:
			return Vector2(float(t[0]) + 0.5, float(t[1]) + 0.5)
	return Vector2(-1, -1)


## Estação da vila ao alcance de `pos`, ou "".
static func station_near(pos: Vector3) -> String:
	var r: float = float(stations_cfg().get("raio_tiles", 2.5))
	for id: String in stations_cfg().get("estacoes", {}):
		var p: Vector2 = station_point(id)
		if p.x >= 0.0 and Vector2(pos.x, pos.z).distance_to(p) <= r:
			return id
	return ""


## A estação é da vila (cobra taxa)?
static func is_village(station: String) -> bool:
	if station == BENCH:
		return bool(stations_cfg().get("bancada", {}).get("vila", false))
	return bool(stations_cfg().get("estacoes", {}).get(station, {}).get("vila", false))


## Receitas que a estação faz (as da bancada são só as "de campo").
static func at_station(station: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in all():
		var r: Dictionary = all()[id]
		if station in r.get("estacoes", []) and (station != BENCH or bool(r.get("de_campo", false))):
			out.append(id)
	return out


## Insumos que faltam para 1 unidade: [[def, falta]] (vazio = tem tudo).
static func missing(id: String, have: Callable) -> Array:
	var out: Array = []
	for pair: Array in get_def(id).get("insumos", []):
		var gap: int = int(pair[1]) - int(have.call(String(pair[0])))
		if gap > 0:
			out.append([String(pair[0]), gap])
	return out


## Pode começar a receita nesta estação? "" ou o motivo (servidor valida tudo).
static func check(id: String, station: String, crafts: Dictionary, have: Callable, gold: int) -> String:
	var r: Dictionary = get_def(id)
	if r.is_empty():
		return "Receita desconhecida."
	if not id in at_station(station):
		return "Não se faz isso aqui."
	var why: String = Crafts.can_make(crafts, String(r["oficio"]), int(r["nivel"]))
	if why != "":
		return why
	var gap: Array = missing(id, have)
	if not gap.is_empty():
		return "Falta %d × %s." % [int(gap[0][1]), Items.display_name(String(gap[0][0]))]
	if is_village(station) and gold < village_fee():
		return "A estação cobra %d de ouro." % village_fee()
	return ""


## XP de uma unidade para quem tem `level` no ofício (oficios 4.1).
static func xp_for(id: String, level: int) -> int:
	var r: Dictionary = get_def(id)
	return Crafts.production_xp(int(r.get("xp", 0)), int(r.get("nivel", 1)), level)
