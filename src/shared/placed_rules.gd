class_name PlacedRules
extends RefCounted
## Regras de onde e quanto montar estruturas de acampamento (construcoes §3.6, §5, §7; ADR 0007
## decisão 2): funções puras sobre o mapa (`WorldLayout`) e um contexto injetado, testáveis
## sem cena. O servidor chama antes de começar a montagem e de novo ao concluir.

const DATA: String = "res://data/construcao/estruturas.json"
const VILLAGE_ZONE: int = 1
## Chão onde não se monta: trilha e calçamento (a trilha fica livre).
const NO_BUILD_GROUND: String = "=#"
## Ninho de lobo no mapa de caracteres.
const NEST: String = "w"


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


static func def_of(kind: String) -> Dictionary:
	return cfg().get("tipos", {}).get(kind, {})


## Tiles da pegada com canto em `origin`.
static func footprint(kind: String, origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var size: Array = def_of(kind).get("pegada", [1, 1])
	for dz: int in int(size[1]):
		for dx: int in int(size[0]):
			out.append(origin + Vector2i(dx, dz))
	return out


## Tiles que a estrutura bloqueia: tudo (fogueira, baú) ou só os cantos (postes da lona e da bancada).
static func blocked_tiles(kind: String, origin: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = footprint(kind, origin)
	var out: Array[Vector2i] = []
	if String(def_of(kind).get("bloqueia", "tudo")) == "tudo":
		return tiles
	if tiles.size() <= 2:
		return out  # 2×1: os postes ficam nas pontas e não fecham o caminho
	var size: Array = def_of(kind).get("pegada", [1, 1])
	var w: int = int(size[0]) - 1
	var h: int = int(size[1]) - 1
	out.assign([origin, origin + Vector2i(w, 0), origin + Vector2i(0, h), origin + Vector2i(w, h)])
	return out


## Contexto da regra. `placed`: [{kind, origin: Vector2i, owner}] já no mundo; `occupied`:
## tiles com jogador ou pet; `pos`: posição do jogador.
static func ctx(owner: String, pos: Vector3, in_combat: bool, craft_level: int, placed: Array, occupied: Array = []) -> Dictionary:
	return {"owner": owner, "pos": pos, "combate": in_combat, "nivel": craft_level, "placed": placed, "occupied": occupied}


## Pode montar `kind` com o canto em `origin`? Devolve "" ou o motivo (§3.6 regras 1–5, §5).
static func check(kind: String, origin: Vector2i, c: Dictionary) -> String:
	var d: Dictionary = def_of(kind)
	if d.is_empty():
		return "Estrutura desconhecida."
	var c_all: Dictionary = cfg()
	if int(c["nivel"]) < int(d.get("nivel", 1)):
		return "Precisa de Construção %d." % int(d.get("nivel", 1))
	if bool(c["combate"]):
		return "Não dá para montar em combate."
	var tiles: Array[Vector2i] = footprint(kind, origin)
	var here := Vector2(float(c["pos"].x), float(c["pos"].z))
	var reach: float = float(c_all.get("alcance_tiles", 2))
	if not tiles.any(func(t: Vector2i) -> bool: return _dist_tile(here, t) <= reach + 0.75):
		return "Chegue mais perto do lugar."
	var lvl: int = WorldLayout.level(tiles[0].x, tiles[0].y)
	for t: Vector2i in tiles:
		var why: String = _tile_reason(t, lvl, c_all)
		if why != "":
			return why
	for p: Dictionary in c["placed"]:
		for t: Vector2i in footprint(String(p["kind"]), p["origin"]):
			for mine: Vector2i in tiles:
				if maxi(absi(t.x - mine.x), absi(t.y - mine.y)) <= 1:
					return "Muito perto de outra estrutura."
	var why_limit: String = _limits(kind, origin, c, c_all)
	if why_limit != "":
		return why_limit
	return _neighbours_free(kind, origin, c)


static func _dist_tile(p: Vector2, t: Vector2i) -> float:
	return p.distance_to(Vector2(t.x + 0.5, t.y + 0.5))


## Regras do tile (zona, chão, nível, escada, rampa, ninho, coleta).
static func _tile_reason(t: Vector2i, lvl: int, c_all: Dictionary) -> String:
	if WorldLayout.zone(t.x, t.y) == VILLAGE_ZONE or _near(t, int(c_all.get("dist_vila", 12)), func(q: Vector2i) -> bool: return WorldLayout.zone(q.x, q.y) == VILLAGE_ZONE):
		return "Longe da vila: acampamento não monta tão perto dela."
	var ch: String = WorldLayout.cell(t.x, t.y)
	if ch == "" or not WorldLayout.is_walkable(WorldLayout.cell_center(t.x, t.y)):
		return "O chão não serve aqui."
	if NO_BUILD_GROUND.contains(ch):
		return "Deixe a trilha livre."
	if WorldLayout.level(t.x, t.y) != lvl or WorldLayout.is_stair(t.x, t.y) or WorldLayout.data().ramps.has(t):
		return "Precisa de chão plano, sem escada nem rampa."
	if _near(t, int(c_all.get("dist_spawn", 6)), func(q: Vector2i) -> bool: return WorldLayout.cell(q.x, q.y) == NEST) or _near_anchor(t, int(c_all.get("dist_spawn", 6))):
		return "Perto demais de um ninho."
	if _near(t, int(c_all.get("dist_coleta", 3)), func(q: Vector2i) -> bool: return not Gathering.source_at(q).is_empty()):
		return "Perto demais de um ponto de coleta."
	return ""


## Algum tile a até `r` (quadrado) de `t` cumpre `pred`?
static func _near(t: Vector2i, r: int, pred: Callable) -> bool:
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			if pred.call(t + Vector2i(dx, dz)):
				return true
	return false


static func _near_anchor(t: Vector2i, r: int) -> bool:
	var a: PackedInt32Array = WorldLayout.data().anchors
	for i: int in range(0, a.size(), 3):
		if maxi(absi(a[i] - t.x), absi(a[i + 1] - t.y)) <= r:
			return true
	return false


## Limites por dono e por área (§3.6 regra 5).
static func _limits(kind: String, origin: Vector2i, c: Dictionary, c_all: Dictionary) -> String:
	var mine: Array = (c["placed"] as Array).filter(func(p: Dictionary) -> bool: return String(p["owner"]) == String(c["owner"]))
	if mine.any(func(p: Dictionary) -> bool: return String(p["kind"]) == kind):
		return "Você já tem uma dessas montada."
	if mine.size() >= int(c_all.get("max_por_jogador", 4)):
		return "Você já tem estruturas demais montadas."
	var side: int = int(c_all.get("area_tiles", 16))
	var cell := Vector2i(floori(origin.x / float(side)), floori(origin.y / float(side)))
	var in_area: int = (c["placed"] as Array).filter(func(p: Dictionary) -> bool:
		var o: Vector2i = p["origin"]
		return Vector2i(floori(o.x / float(side)), floori(o.y / float(side))) == cell).size()
	if in_area >= int(c_all.get("max_por_area", 6)):
		return "Esta área já tem acampamento demais."
	return ""


## Ninguém (jogador ou pet) fica preso sem tile andável vizinho depois de bloquear (§5).
static func _neighbours_free(kind: String, origin: Vector2i, c: Dictionary) -> String:
	var blocked: Array[Vector2i] = blocked_tiles(kind, origin)
	for p: Dictionary in c["placed"]:
		blocked.append_array(blocked_tiles(String(p["kind"]), p["origin"]))
	for o: Variant in c["occupied"]:
		var t: Vector2i = o
		if t in blocked:
			return "Tem alguém no lugar."
		var free: bool = false
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = t + dir
			if not n in blocked and WorldLayout.is_walkable(WorldLayout.cell_center(n.x, n.y)):
				free = true
		if not free:
			return "Alguém ficaria preso aí."
	return ""


## XP da montagem (§4.3): XP_BASE · (1 + 0,02 · nível requerido).
static func xp(kind: String) -> int:
	var d: Dictionary = def_of(kind)
	return roundi(float(d.get("xp", 0)) * (1.0 + 0.02 * int(d.get("nivel", 1))))
