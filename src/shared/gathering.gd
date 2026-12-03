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

## Tile -> [cargas restantes, instante em que enche de novo]. Só tiles já usados.
var _used: Dictionary = {}


## Item que a fonte no tile dá.
static func item_at(tile: Vector2i) -> String:
	var src: Dictionary = SOURCES.get(WorldLayout.cell(tile.x, tile.y), {})
	if src.is_empty():
		return ""
	if src["item"] != "":
		return src["item"]
	return FISH_BY_ZONE.get(WorldLayout.zone(tile.x, tile.y), FISH_DEFAULT)


static func source_at(tile: Vector2i) -> Dictionary:
	return SOURCES.get(WorldLayout.cell(tile.x, tile.y), {})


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
