class_name Recipes
extends RefCounted
## Receitas e estações de produção (oficios §3.3, §3.4, §3.8) em data/oficios/*.json
## (ADR-0006). Puro: quem chama passa o estado do ofício, o inventário e a posição.

const RECIPES: String = "res://data/oficios/receitas.json"
const STATIONS: String = "res://data/oficios/estacoes.json"
## Id da bancada de campanha (acampamento; receitas "de campo").
const BENCH: String = "bancada"
const PLANTS: String = "res://data/oficios/plantas.json"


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


## Estação da vila mais perto de `pos` dentro do alcance, ou "".
static func station_near(pos: Vector3) -> String:
	var best: String = ""
	var best_d: float = float(stations_cfg().get("raio_tiles", 2.5))
	for id: String in stations_cfg().get("estacoes", {}):
		var p: Vector2 = station_point(id)
		var d: float = Vector2(pos.x, pos.z).distance_to(p)
		if p.x >= 0.0 and d <= best_d:
			best_d = d
			best = id
	return best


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


# --- Alquimia: núcleo de qualidade (oficios §3.5) ----------------------------------------

## Qualidade dominante e potência da planta ({} se não é planta de alquimia).
static func plant(def: String) -> Dictionary:
	return Catalog.load_json(PLANTS).get("plantas", {}).get(def, {})


## Plantas que servem no núcleo da receita (a mesma qualidade) e que o jogador tem.
static func core_options(id: String, have: Callable) -> Array[String]:
	var out: Array[String] = []
	var q: String = String(get_def(id).get("nucleo", {}).get("qualidade", ""))
	for def: String in Catalog.load_json(PLANTS).get("plantas", {}):
		if String(plant(def)["qualidade"]) == q and Items.exists(def) and int(have.call(def)) > 0:
			out.append(def)
	return out


## Plantas usadas no núcleo de 1 unidade: [[def, n]]. `chosen` (defs na ordem de preferência)
## vem da janela; vazio = as que o jogador tem mais. Planta de outra qualidade invalida (devolve
## [["", motivo]]); faltando planta, devolve [].
static func pick_core(id: String, have: Callable, chosen: Array = []) -> Array:
	var core: Dictionary = get_def(id).get("nucleo", {})
	if core.is_empty():
		return []
	for def: Variant in chosen:
		if String(plant(String(def)).get("qualidade", "")) != String(core["qualidade"]):
			return [["", "%s não serve neste núcleo." % Items.display_name(String(def))]]
	var order: Array = chosen.duplicate() if not chosen.is_empty() else core_options(id, have)
	if chosen.is_empty():
		order.sort_custom(func(a: String, b: String) -> bool: return int(have.call(a)) > int(have.call(b)))
	var need: int = int(core["qtd"])
	var out: Array = []
	for def: Variant in order:
		var take: int = mini(need, int(have.call(String(def))))
		if take > 0:
			out.append([String(def), take])
			need -= take
		if need <= 0:
			return out
	return []


## Bônus de material (oficios 4.6): clamp(5·(P_med − 1) + b_esp − 10·n_avar, −10, 15).
## P_med é a potência média das plantas do núcleo (1 sem núcleo); b_esp 15 com pele de urso.
static func b_mat(id: String, core: Array, avariado: bool = false) -> int:
	var cfg: Dictionary = Catalog.load_json(PLANTS)
	var bm: Dictionary = cfg.get("b_mat", {})
	var total: float = 0.0
	var n: int = 0
	for pair: Array in core:
		total += float(plant(String(pair[0])).get("potencia", 1)) * int(pair[1])
		n += int(pair[1])
	var p_med: float = total / n if n > 0 else 1.0
	var esp: int = 0
	for pair: Array in get_def(id).get("insumos", []):
		if String(pair[0]) in cfg.get("especiais", []):
			esp = int(bm.get("especial", 15))
	var v: float = float(bm.get("por_potencia", 5)) * (p_med - 1.0) + esp + (float(bm.get("avariado", -10)) if avariado else 0.0)
	return clampi(floori(v), int(bm.get("min", -10)), int(bm.get("max", 15)))


## Pode começar a receita nesta estação? "" ou o motivo (servidor valida tudo).
static func check(id: String, station: String, crafts: Dictionary, have: Callable, gold: int, chosen: Array = []) -> String:
	var r: Dictionary = get_def(id)
	if r.is_empty():
		return "Receita desconhecida."
	if not id in at_station(station):
		return "Não se faz isso aqui."
	var why: String = Crafts.can_make(crafts, String(r["oficio"]), int(r["nivel"]))
	if why != "":
		return why
	if r.has("ramo") and Crafts.branch_of(crafts, String(r["oficio"])) != String(r["ramo"]):
		return "Só o %s faz isso." % String(r["ramo"]).replace("_", " ")
	if bool(r.get("molde", false)) and not String(r["produto"]) in Crafts.molds(crafts):
		return "Falta o molde: estude um circuito desse tipo."
	var gap: Array = missing(id, have)
	if not gap.is_empty():
		return "Falta %d × %s." % [int(gap[0][1]), Items.display_name(String(gap[0][0]))]
	if r.has("nucleo"):
		var core: Array = pick_core(id, have, chosen)
		if core.is_empty():
			return "Faltam plantas de %s para o núcleo." % String(r["nucleo"]["qualidade"]).capitalize()
		if String(core[0][0]) == "":
			return String(core[0][1])
	if is_village(station) and gold < village_fee():
		return "A estação cobra %d de ouro." % village_fee()
	return ""


## XP de uma unidade para quem tem `level` no ofício (oficios 4.1).
static func xp_for(id: String, level: int) -> int:
	var r: Dictionary = get_def(id)
	return Crafts.production_xp(int(r.get("xp", 0)), int(r.get("nivel", 1)), level)


# --- Desmonte (oficios §3.4, §4.8) ------------------------------------------------------

static func dismantle_cfg() -> Dictionary:
	return Catalog.load_json(RECIPES).get("desmonte", {})


## Receita que faz `def`, ou "".
static func recipe_for(def: String) -> String:
	for id: String in all():
		if String(all()[id]["produto"]) == def:
			return id
	return ""


## O que o desmonte devolve (4.8): n_ret = max(1, floor(r_d · n_ins)), r_d 0,5 com
## durabilidade ≥ 40% (Novo, Gasto), senão 0,25; começa pelos insumos de maior V. Drop sem
## receita: sucata por slot × tier. [[def, n]].
static func dismantle_return(instance: Dictionary) -> Array:
	var c: Dictionary = dismantle_cfg()
	var def: String = String(instance["def"])
	var units: Array = []  # um insumo por unidade, do mais valioso ao menos
	var rid: String = recipe_for(def)
	if rid != "":
		for pair: Array in get_def(rid)["insumos"]:
			for i: int in int(pair[1]):
				units.append(String(pair[0]))
	else:
		var g: Dictionary = Items.gear(def)
		var slot: String = ["arma", "cabeca", "corpo"][int(g.get("slot", 0))]
		var n: int = int(c.get("sem_receita", {}).get("por_slot", {}).get(slot, 2)) * maxi(1, int(g.get("tier", 1)))
		for i: int in n:
			units.append(String(c.get("sem_receita", {}).get("material", "sucata_trincheira")))
	units.sort_custom(func(a: String, b: String) -> bool: return Economy.value(a) > Economy.value(b))
	var dur: float = float(instance.get("data", {}).get("dur", 0)) / maxf(1.0, float(Items.max_durability_of(instance)))
	var r_d: float = float(c.get("r_bom", 0.5)) if dur >= float(c.get("dur_corte", 0.4)) else float(c.get("r_ruim", 0.25))
	var n_ret: int = maxi(1, floori(r_d * units.size()))
	var out: Dictionary = {}
	for i: int in mini(n_ret, units.size()):
		out[units[i]] = int(out.get(units[i], 0)) + 1
	var rows: Array = []
	for k: String in out:
		rows.append([k, out[k]])
	return rows


# --- Circuitos na forja (oficios §3.6, §4.7) --------------------------------------------

static func circuit_cfg() -> Dictionary:
	return Catalog.load_json(RECIPES).get("circuitos", {})


## É ferreiro de armas acima do 50 (desencaixa sem taxa, estuda e monta)?
static func is_weaponsmith(crafts: Dictionary) -> bool:
	return Crafts.branch_of(crafts, Crafts.FORJA) == String(circuit_cfg().get("ramo", "ferreiro_de_armas")) \
		and Crafts.level_of(crafts, Crafts.FORJA) > Crafts.LOCK_LEVEL


## Chance de o circuito partir ao desencaixar (4.7): 0,10 no serviço; o ferreiro de armas
## tira 0,001 por nível acima do 50.
static func p_break(crafts: Dictionary) -> float:
	var c: Dictionary = circuit_cfg()
	var p: float = float(c.get("p_quebra", 0.10))
	if is_weaponsmith(crafts):
		p -= float(c.get("p_quebra_por_nivel", 0.001)) * (Crafts.level_of(crafts, Crafts.FORJA) - Crafts.LOCK_LEVEL)
	return p
