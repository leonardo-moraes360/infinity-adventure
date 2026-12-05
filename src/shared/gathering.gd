class_name Gathering
extends RefCounted
## Coleta e pesca (D10, D11): o que cada tile do mapa dá, com qual ferramenta, em quanto
## tempo e quanta XP de ofício. Os pontos são compartilhados entre os jogadores: cada um
## tem CHARGES cargas e volta a ficar cheio RESPAWN segundos depois de esgotar.
##
## As fontes vêm dos objetos já pintados no mapa (árvores, arbustos) e da água; pedra e
## minério esperam objetos novos no mapa. A parte com estado (cargas por tile) é uma
## instância desta classe, mantida pelo World no servidor.
## Números aprovados em 2026-12-03 (docs/design/sistemas-de-personagem.md D23).

const CHARGES: int = 3
const RESPAWN: float = 90.0
## Distância máxima do centro do personagem ao centro do tile de origem.
const REACH: float = 1.6

## Caractere do tile (WorldLayout.cell) -> fonte. "item" "" = depende da zona (peixes).
const SOURCES: Dictionary = {
	"O": {"name": "carvalho", "craft": Crafts.COLETA, "tool": "machado_lenhador", "item": "madeira", "time": 2.0, "xp": 10},
	"T": {"name": "pinheiro", "craft": Crafts.COLETA, "tool": "machado_lenhador", "item": "madeira", "time": 2.0, "xp": 10},
	"b": {"name": "arbusto", "craft": Crafts.COLETA, "tool": "foice", "item": "erva", "time": 2.0, "xp": 8},
	"B": {"name": "arbusto frutífero", "craft": Crafts.COLETA, "tool": "foice", "item": "fruta_silvestre", "time": 2.0, "xp": 8},
	"F": {"name": "árvore frutífera", "craft": Crafts.COLETA, "tool": "foice", "item": "maca", "time": 2.0, "xp": 8},
	"~": {"name": "água", "craft": Crafts.PESCA, "tool": "vara_pesca", "item": "", "time": 4.0, "xp": 12},
}

## Peixe por zona (MapPalette.ZONAS); zonas fora da tabela dão FISH_DEFAULT.
const FISH_BY_ZONE: Dictionary = {2: "peixe_truta", 3: "peixe_truta", 4: "peixe_truta"}
const FISH_DEFAULT: String = "peixe_lambari"

## Ferramentas de coleta (itens de inventário; basta carregar).
const TOOLS: Array[String] = ["machado_lenhador", "foice", "vara_pesca"]

## Variação leve da coleta e da pesca (oficios §3.2, §4.2–4.5) em data/oficios/coleta.json.
const DATA: String = "res://data/oficios/coleta.json"


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


## Duração da ação (4.2): t_base × (1 − 0,3 · L/100) × (1 − r_ferr).
static func duration(t_base: float, level: int, tool_grade: String = "Comum") -> float:
	var c: Dictionary = cfg()
	var r: float = float(c.get("ferramenta_grau", {}).get(tool_grade, 0.0))
	return t_base * (1.0 - float(c.get("tempo_queda_nivel", 0.3)) * clampi(level, 1, 100) / 100.0) * (1.0 - r)


## Itens por carga (4.3): 1 + Bernoulli(L / 200).
static func roll_yield(level: int, rng: RandomNumberGenerator) -> int:
	return 1 + int(rng.randf() < float(level) / float(cfg().get("rendimento_div", 200)))


## Secundário da fonte (bolota do carvalho, resina do pinheiro da zona 4), ou "".
static func roll_secondary(src: Dictionary, zone: int, rng: RandomNumberGenerator) -> String:
	var s: Dictionary = cfg().get("secundarios", {}).get(String(src.get("name", "")), {})
	if s.is_empty() or zone < int(s.get("zona_min", 0)):
		return ""
	return String(s["item"]) if rng.randf() < float(s["chance"]) else ""


## Chance de achado (4.4): 0,02 + 0,0003 · L.
static func find_chance(level: int) -> float:
	var a: Dictionary = cfg().get("achado", {})
	return float(a.get("base", 0.02)) + float(a.get("por_nivel", 0.0003)) * level


## Achado ao fim da ação (4.4), ou {}: {item, qtd, texto} (pena, sucata) ou, na água, peixe
## graúdo {graudo: true, qtd_mult, xp_mult, texto}. A fisgada certa triplica o graúdo.
static func roll_find(src: Dictionary, zone: int, level: int, hooked: bool, rng: RandomNumberGenerator) -> Dictionary:
	var a: Dictionary = cfg().get("achado", {})
	var p: float = find_chance(level)
	if src.get("craft") == Crafts.PESCA:
		if hooked:
			p *= float(cfg().get("fisgada", {}).get("graudo_mult", 3))
		if rng.randf() >= p:
			return {}
		var w: Dictionary = a.get("agua", {})
		return {"graudo": true, "qtd_mult": int(w.get("qtd_mult", 2)), "xp_mult": float(w.get("xp_mult", 2)), "texto": String(w.get("texto", ""))}
	if rng.randf() >= p:
		return {}
	var z4: Dictionary = a.get("zona4", {})
	var tree: bool = String(src.get("tool", "")) == "machado_lenhador"
	var f: Dictionary = z4 if tree and zone >= int(z4.get("zona_min", 4)) else a.get("planta", {})
	return {"item": String(f["item"]), "qtd": int(f.get("qtd", 1)), "texto": String(f.get("texto", ""))}


## Instante da fisgada (4.5), sorteado no servidor entre min_s e max_s depois do lançamento.
static func roll_bite(rng: RandomNumberGenerator) -> float:
	var f: Dictionary = cfg().get("fisgada", {})
	return rng.randf_range(float(f.get("min_s", 1.5)), float(f.get("max_s", 3.5)))


## A fisgada vale (4.5): t_f ≤ t_g ≤ t_f + J + min(RTT/2, 0,25).
static func hook_ok(t_f: float, t_g: float, rtt_ms: float) -> bool:
	var f: Dictionary = cfg().get("fisgada", {})
	var tol: float = minf(maxf(rtt_ms, 0.0) / 2000.0, float(f.get("tolerancia_max_s", 0.25)))
	return t_g >= t_f and t_g <= t_f + float(f.get("janela_s", 0.6)) + tol + 0.000001


## Tile -> [cargas restantes, instante em que enche de novo]. Só tiles já usados.
var _used: Dictionary = {}


## Item que a fonte no tile dá.
static func item_at(tile: Vector2i) -> String:
	var src: Dictionary = source_at(tile)
	if src.is_empty():
		return ""
	if src["item"] != "":
		return src["item"]
	return FISH_BY_ZONE.get(WorldLayout.zone(tile.x, tile.y), FISH_DEFAULT)


static func source_at(tile: Vector2i) -> Dictionary:
	var node: Dictionary = node_at(tile)
	if not node.is_empty():
		return node
	return SOURCES.get(WorldLayout.cell(tile.x, tile.y), {})


## Nós de flora fora do mapa de caracteres (bestiário §3.10): data/oficios/nos.json.
const NODES_DATA: String = "res://data/oficios/nos.json"
static var _nodes: Dictionary = {}


## Fonte do nó no tile ({} se não há): no formato de SOURCES (+ "noite" se só abre à noite).
static func node_at(tile: Vector2i) -> Dictionary:
	if _nodes.is_empty():
		for n: Dictionary in Catalog.load_json(NODES_DATA).get("nos", []):
			_nodes[Vector2i(int(n["tile"][0]), int(n["tile"][1]))] = {"name": String(n["nome"]), "craft": Crafts.COLETA,
				"tool": String(n.get("ferramenta", "foice")), "item": String(n["item"]), "time": float(n.get("tempo", 2.0)),
				"xp": int(n.get("xp", 10)), "noite": bool(n.get("noite", false))}
		_nodes[Vector2i(-99, -99)] = {}  # marca de carregado
	return _nodes.get(tile, {})


## Todos os nós (tile -> fonte), para desenhar e testar.
static func nodes() -> Dictionary:
	node_at(Vector2i(-99, -99))
	var out: Dictionary = _nodes.duplicate()
	out.erase(Vector2i(-99, -99))
	return out


## Tile de fonte mais perto de `pos` ao alcance (desempate pela direção `facing`), ou
## Vector2i(-1, -1) se não houver.
static func find_target(pos: Vector3, facing: Vector3 = Vector3.ZERO) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score: float = INF
	var c := Vector2i(floori(pos.x), floori(pos.z))
	for dz: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var t := Vector2i(c.x + dx, c.y + dz)
			if source_at(t).is_empty():
				continue
			var center := Vector3(t.x + 0.5, pos.y, t.y + 0.5)
			var d: float = Vector2(center.x - pos.x, center.z - pos.z).length()
			if d > REACH:
				continue
			var score: float = d
			if facing != Vector3.ZERO:
				score -= 0.3 * facing.normalized().dot((center - pos).normalized())
			if score < best_score:
				best_score = score
				best = t
	return best


## Cargas restantes no tile no instante `now` (segundos).
func charges(tile: Vector2i, now: float) -> int:
	if not _used.has(tile):
		return CHARGES
	var e: Array = _used[tile]
	if now >= float(e[1]):
		_used.erase(tile)
		return CHARGES
	return int(e[0])


## Gasta uma carga. Retorna false se o ponto estava esgotado. A recarga começa no primeiro uso.
func take(tile: Vector2i, now: float) -> bool:
	var left: int = charges(tile, now)
	if left <= 0:
		return false
	if not _used.has(tile):
		_used[tile] = [left - 1, now + RESPAWN]
	else:
		_used[tile][0] = left - 1
	return true


## Segundos até o ponto encher de novo (0 se está cheio).
func respawn_in(tile: Vector2i, now: float) -> float:
	if charges(tile, now) >= CHARGES:
		return 0.0
	return maxf(0.0, float(_used[tile][1]) - now)
