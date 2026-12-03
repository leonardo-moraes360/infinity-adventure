class_name WorldLayout
extends RefCounted
## Mapa da primeira área: a vila de Pedravale (oeste) e a Mata dos Lobos (leste).
##
## Cada caractere é um tile de 1×1 unidade (32 px de arte). O eixo X cresce para a
## direita do texto e o eixo Z para baixo. Servidor e cliente leem o mesmo mapa:
## o servidor para colisão e spawns, o cliente para desenhar.
##
## Legenda:
##   .  grama            ,  chão da floresta   =  trilha de terra   #  calçamento
##   ~  água (bloqueia)  O  carvalho (bloqueia)  T  pinheiro (bloqueia)
##   H  casa 2×2 (canto superior esquerdo; h marca o resto da casa, bloqueia)
##   P  poço (bloqueia)  M  Mestre de Classes (bloqueia)  @  ponto de nascimento
##   w  ninho de lobo (chão da floresta)
##   F  árvore frutífera (bloqueia)  b  arbusto  B  arbusto frutífero (não bloqueiam)

const MAP: Array[String] = [
	"OO.O..O.O..O..O.O.....TTTT,TTTTT,TTTTTTT",
	"O...F..........F........T,,,,,T,,,,,,,TT",
	"..Hh......Hh......Hh.....,,w,,,,,T,,w,,T",
	"..hh......hh......hh....T,,,,,,,,,,,,,,T",
	"O......bB..............T,,,,T,,,,w,,,,,T",
	"O.........#####.....b...,,,,,,,,,,,,T,,T",
	"..........#####........T,,w,,,,T,,,,,,,T",
	"O.....#############=====,,,,,,,,,,,w,,,T",
	"......#####P##M####======,,T,,,,,,,,,,,T",
	"O.....######@######.....=,,,,,,,w,,,,,,T",
	"......#############.....=====,,,,,,,,,TT",
	"O.........#####......B..T,,,===,,,T,,,,T",
	"...F......#####........T,,,w,,=,,,,,w,,T",
	"..Hh......Hh......Hh....T,,,,,=,,,,,,,,T",
	"..hh......hh......hh....,,,,,,,,,T,,,,,T",
	"O........~~~~..........T,,w,,,,,,,,,,,,T",
	"O.......~~~~~~..B.b....T,,,,,,,T,,,w,,,T",
	"OO.O..O..~~~~.O..O..O..TTTTTTTTTTTTTTTTT",
]

## Nível de altura de cada tile (0, 1, 2...), mesmo tamanho de MAP. Entre níveis
## diferentes há um paredão que bloqueia a passagem; só se troca de nível por escada.
## A vila de cima (norte) e a Mata dos Lobos ficam no nível 1; praça e vila de baixo no 0.
const HEIGHTS: Array[String] = [
	"1111111111111111111111111111111111111111",
	"1111111111111111111111111111111111111111",
	"1111111111111111111111111111111111111111",
	"1111111111111111111111111111111111111111",
	"1111111111100011111111111111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000011111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
	"0000000000000000000000000111111111111111",
]

## Altura em unidades de mundo de um nível.
const LEVEL_HEIGHT: float = 1.0

## Escadas: tile → lado para onde ela SOBE ("n" = -Z, "s" = +Z, "l" = +X, "o" = -X).
## O tile fica no nível de baixo (HEIGHTS) e sobe um nível ao longo do próprio tile.
const STAIRS: Dictionary = {
	Vector2i(11, 4): "n", Vector2i(12, 4): "n", Vector2i(13, 4): "n",
	Vector2i(25, 10): "l",
}

## Maior diferença de altura que um passo pode vencer (degraus, rampa da escada).
const MAX_STEP: float = 0.35

const STAIR_DIRS: Dictionary = {
	"n": Vector2(0, -1), "s": Vector2(0, 1), "l": Vector2(1, 0), "o": Vector2(-1, 0),
}

const BLOCKING: String = "~OTFHhPM"

enum Ground { GRAMA, FLORESTA, TRILHA, PEDRA, AGUA }

## Para que lado cada casa está virada (casa_<lado>.png), pelo tile "H".
## Casas sem entrada aqui usam "s" (fachada para baixo na tela).
const HOUSE_FACING: Dictionary = {
	Vector2i(2, 2): "s", Vector2i(10, 2): "s", Vector2i(18, 2): "l",
	Vector2i(2, 13): "l", Vector2i(10, 13): "n", Vector2i(18, 13): "o",
}

## Raio em que o jogador pode falar com o Mestre de Classes.
const INTERACT_RADIUS: float = 2.2
const VILLAGER_TALK_RADIUS: float = 1.6

## Aldeões: [tipo, célula de casa, rota de patrulha (células; vazia = passeio perto de casa)].
const VILLAGERS: Array = [
	["ferreiro", Vector2i(4, 5), []],
	["camponesa", Vector2i(6, 3), []],
	["mercador", Vector2i(16, 9), []],
	["barbeira", Vector2i(8, 11), []],
	["crianca", Vector2i(12, 11), []],
	["guarda", Vector2i(18, 8), [Vector2i(18, 8), Vector2i(23, 8), Vector2i(23, 7), Vector2i(18, 7)]],
]


static func width() -> int:
	return MAP[0].length()


static func height() -> int:
	return MAP.size()


static func cell(x: int, z: int) -> String:
	if z < 0 or z >= MAP.size() or x < 0 or x >= MAP[z].length():
		return ""
	return MAP[z][x]


static func ground(ch: String) -> Ground:
	match ch:
		",", "T", "w":
			return Ground.FLORESTA
		"=":
			return Ground.TRILHA
		"#", "P", "M", "@":
			return Ground.PEDRA
		"~":
			return Ground.AGUA
	return Ground.GRAMA


static func house_facing(x: int, z: int) -> String:
	return HOUSE_FACING.get(Vector2i(x, z), "s")


## Centro do tile (x, z) em coordenadas de mundo, na altura do chão.
static func cell_center(x: int, z: int) -> Vector3:
	var c := Vector3(x + 0.5, 0.0, z + 0.5)
	c.y = height_at(c)
	return c


## Nível do tile (x, z). Fora do mapa, o do tile mais próximo da borda.
static func level(x: int, z: int) -> int:
	var cz: int = clampi(z, 0, HEIGHTS.size() - 1)
	var cx: int = clampi(x, 0, HEIGHTS[cz].length() - 1)
	return HEIGHTS[cz].unicode_at(cx) - 48


static func is_stair(x: int, z: int) -> bool:
	return STAIRS.has(Vector2i(x, z))


## Altura do chão em `pos` (x, z do mundo). Na escada, sobe em rampa ao longo do tile.
static func height_at(pos: Vector3) -> float:
	var x: int = floori(pos.x)
	var z: int = floori(pos.z)
	var base: float = level(x, z) * LEVEL_HEIGHT
	var stair: Variant = STAIRS.get(Vector2i(x, z))
	if stair == null:
		return base
	var dir: Vector2 = STAIR_DIRS[stair]
	var local := Vector2(pos.x - x - 0.5, pos.z - z - 0.5)
	var t: float = clampf(local.dot(dir) + 0.5, 0.0, 1.0)
	return base + t * LEVEL_HEIGHT


## Dá para andar do tile a para o vizinho b sem atravessar paredão?
static func can_step(a: Vector2i, b: Vector2i) -> bool:
	var edge := Vector3((a.x + b.x) * 0.5 + 0.5, 0, (a.y + b.y) * 0.5 + 0.5)
	var from_a := edge + Vector3(a.x - b.x, 0, a.y - b.y) * 0.01
	var from_b := edge + Vector3(b.x - a.x, 0, b.y - a.y) * 0.01
	return absf(height_at(from_a) - height_at(from_b)) <= MAX_STEP


static func is_walkable(pos: Vector3) -> bool:
	var ch: String = cell(floori(pos.x), floori(pos.z))
	return ch != "" and not BLOCKING.contains(ch)


## Posições (centro do tile) de todos os tiles com o caractere `ch`.
static func find_all(ch: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z: int in MAP.size():
		for x: int in MAP[z].length():
			if MAP[z][x] == ch:
				out.append(cell_center(x, z))
	return out


static func spawn_point() -> Vector3:
	return find_all("@")[0]


static func mestre_position() -> Vector3:
	return find_all("M")[0]


static func wolf_dens() -> Array[Vector3]:
	return find_all("w")


## Move `from` por `motion`, eixo a eixo, sem atravessar tiles bloqueados nem
## paredões. O resultado já vem na altura do chão (y).
static func slide(from: Vector3, motion: Vector3, radius: float = 0.25) -> Vector3:
	var pos: Vector3 = from
	var h: float = height_at(from)
	var try_x: Vector3 = pos + Vector3(motion.x, 0, 0)
	if _free(try_x, radius, h):
		pos = try_x
	var try_z: Vector3 = pos + Vector3(0, 0, motion.z)
	if _free(try_z, radius, height_at(pos)):
		pos = try_z
	pos.y = height_at(pos)
	return pos


static func _free(pos: Vector3, radius: float, from_h: float) -> bool:
	for offset: Vector3 in [Vector3(-radius, 0, -radius), Vector3(radius, 0, -radius), Vector3(-radius, 0, radius), Vector3(radius, 0, radius)]:
		var p: Vector3 = pos + offset
		if not is_walkable(p) or absf(height_at(p) - from_h) > MAX_STEP + radius:
			return false
	return true


# --- Navegação dos bichos -----------------------------------------------------

const _NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func _tile_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x), floori(pos.z))


static func _tile_free(t: Vector2i) -> bool:
	return is_walkable(Vector3(t.x + 0.5, 0.0, t.y + 0.5))


## Caminho em tiles (4 vizinhos, sem atravessar bloqueios nem paredões) do tile de
## `from` ao de `to`, incluindo os dois. Vazio se não houver caminho com até
## `max_len` passos.
static func find_path(from: Vector3, to: Vector3, max_len: int = 24) -> Array[Vector2i]:
	var start: Vector2i = _tile_of(from)
	var goal: Vector2i = _tile_of(to)
	var none: Array[Vector2i] = []
	if start == goal:
		var same: Array[Vector2i] = [start]
		return same
	if not _tile_free(goal):
		return none
	var came: Dictionary = {start: start}
	var frontier: Array[Vector2i] = [start]
	for _step: int in max_len:
		var next_frontier: Array[Vector2i] = []
		for t: Vector2i in frontier:
			for d: Vector2i in _NEIGHBORS:
				var n: Vector2i = t + d
				if came.has(n) or not _tile_free(n) or not can_step(t, n):
					continue
				came[n] = t
				if n == goal:
					var path: Array[Vector2i] = [n]
					while path[0] != start:
						path.push_front(came[path[0]])
					return path
				next_frontier.append(n)
		if next_frontier.is_empty():
			break
		frontier = next_frontier
	return none


## Dá para ir de `from` a `to` em linha reta (com `slide`) sem ser barrado?
static func clear_line(from: Vector3, to: Vector3, radius: float = 0.25) -> bool:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var dist: float = flat.length()
	if dist < 0.001:
		return true
	var steps: int = ceili(dist / 0.2)
	var step: Vector3 = flat / steps
	var pos: Vector3 = from
	for _i: int in steps:
		var next: Vector3 = slide(pos, step, radius)
		if absf(next.x - pos.x - step.x) > 0.001 or absf(next.z - pos.z - step.z) > 0.001:
			return false
		pos = next
	return true


## Próximo ponto para um bicho em `from` chegar a `to` andando (contorna paredões
## pela escada). null se `to` não for alcançável em até `max_len` tiles.
static func next_waypoint(from: Vector3, to: Vector3, max_len: int = 24, radius: float = 0.25) -> Variant:
	var path: Array[Vector2i] = find_path(from, to, max_len)
	if path.is_empty():
		return null
	if path.size() == 1 or clear_line(from, to, radius):
		return to
	# o ponto mais adiante do caminho que se alcança em linha reta
	for i: int in range(mini(path.size() - 1, 4), 0, -1):
		var c: Vector3 = cell_center(path[i].x, path[i].y)
		if clear_line(from, c, radius):
			return c
	return cell_center(path[1].x, path[1].y)
