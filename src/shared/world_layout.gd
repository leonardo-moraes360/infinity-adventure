class_name WorldLayout
extends RefCounted
## Mapa da região: fachada sobre o MapData compilado (ADR 0003).
##
## O mapa é pintado em camadas PNG (assets/mapa/<regiao>/, paleta em assets/mapa/PALETA.md)
## e compilado por tools/mapa/compilar.gd para data/mapa/<regiao>.res. Servidor e cliente
## carregam o mapa inteiro em memória: o servidor para colisão e spawns, o cliente para
## desenhar. Cada tile é 1×1 unidade; X cresce para leste e Z para o sul.
##
## Caracteres de cell() (os mesmos do antigo mapa ASCII):
##   .  grama            ,  chão da floresta   =  trilha de terra   #  calçamento
##   ~  água (bloqueia)  O  carvalho (bloqueia)  T  pinheiro (bloqueia)
##   H  casa 2×2 (canto superior esquerdo; h marca o resto da casa, bloqueia)
##   P  poço (bloqueia)  M  Mestre de Classes (bloqueia)  @  ponto de nascimento
##   w  ninho de lobo (chão da floresta)
##   F  árvore frutífera (bloqueia)  b  arbusto  B  arbusto frutífero (não bloqueiam)

const DEFAULT_MAP: String = "res://data/mapa/pedravale.res"
## Mapa carregado quando nenhum foi escolhido com use(). Os testes trocam pelo mapa
## pequeno de tests/fixtures/mapas.
static var default_path: String = DEFAULT_MAP

## Lado do chunk em tiles: unidade de visual, simulação e rede (não de arquivo).
const CHUNK: int = 32

## Altura em unidades de mundo de um nível.
const LEVEL_HEIGHT: float = 1.0

## Maior diferença de altura que um passo pode vencer (degraus, rampa da escada).
const MAX_STEP: float = 0.35

const STAIR_DIRS: Dictionary = {
	"n": Vector2(0, -1), "s": Vector2(0, 1), "l": Vector2(1, 0), "o": Vector2(-1, 0),
}

const BLOCKING: String = "~OTFHhPMX"

enum Ground { GRAMA, FLORESTA, TRILHA, PEDRA, AGUA }

## Raio em que o jogador pode falar com o Mestre de Classes.
const INTERACT_RADIUS: float = 2.2
const VILLAGER_TALK_RADIUS: float = 1.6

static var _map: MapData


## Mapa em uso (carrega o padrão na primeira chamada).
static func data() -> MapData:
	if _map == null:
		_map = load(default_path) as MapData
	return _map


## Troca o mapa em uso (testes e compilador). null volta ao padrão.
static func use(map: MapData) -> void:
	_map = map


## Escadas: tile → lado para onde ela SOBE ("n" = -Z, "s" = +Z, "l" = +X, "o" = -X).
## O tile fica no nível de baixo e sobe um nível ao longo do próprio tile.
static func stairs() -> Dictionary:
	return data().stairs


## Aldeões: [tipo, célula de casa, rota de patrulha (células; vazia = passeio perto de casa)].
static func villagers() -> Array:
	return data().villagers


## Animais de ponto fixo: [espécie, tile].
static func animals() -> Array:
	return data().animals


static func width() -> int:
	return data().size.x


static func height() -> int:
	return data().size.y


static func cell(x: int, z: int) -> String:
	var m: MapData = data()
	if not m.in_bounds(x, z):
		return ""
	return String.chr(m.cells[m.index(x, z)])


## Zona do tile (id de MapPalette.ZONAS; 0 = nenhuma).
static func zone(x: int, z: int) -> int:
	var m: MapData = data()
	return m.zones[m.index(x, z)] if m.in_bounds(x, z) else 0


## Chunk que contém a posição de mundo.
static func chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))


## Tiles cobertos pelo chunk (o último de cada eixo pode ser menor).
static func chunk_rect(c: Vector2i) -> Rect2i:
	var r := Rect2i(c * CHUNK, Vector2i(CHUNK, CHUNK))
	return r.intersection(Rect2i(Vector2i.ZERO, data().size))


## Quantos chunks a região tem em cada eixo.
static func chunk_count() -> Vector2i:
	var s: Vector2i = data().size
	return Vector2i(ceili(s.x / float(CHUNK)), ceili(s.y / float(CHUNK)))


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
	return data().house_facing.get(Vector2i(x, z), "s")


## Centro do tile (x, z) em coordenadas de mundo, na altura do chão.
static func cell_center(x: int, z: int) -> Vector3:
	var c := Vector3(x + 0.5, 0.0, z + 0.5)
	c.y = height_at(c)
	return c


## Nível do tile (x, z). Fora do mapa, o do tile mais próximo da borda.
static func level(x: int, z: int) -> int:
	var m: MapData = data()
	return m.heights[m.index(clampi(x, 0, m.size.x - 1), clampi(z, 0, m.size.y - 1))]


static func is_stair(x: int, z: int) -> bool:
	return data().stairs.has(Vector2i(x, z))


## Altura do chão em `pos` (x, z do mundo). Na escada, sobe em rampa ao longo do tile.
static func height_at(pos: Vector3) -> float:
	var x: int = floori(pos.x)
	var z: int = floori(pos.z)
	var base: float = level(x, z) * LEVEL_HEIGHT
	var stair: Variant = data().stairs.get(Vector2i(x, z))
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
	return ch != "" and not BLOCKING.contains(ch) and not _dynamic.has(Vector2i(floori(pos.x), floori(pos.z)))


## Camada dinâmica de bloqueio (ADR 0007 decisão 3): tiles tomados por estruturas montadas.
## Tile -> quantas estruturas o bloqueiam.
static var _dynamic: Dictionary = {}


## Bloqueia o tile (servidor e cliente, ao nascer a estrutura).
static func block(t: Vector2i) -> void:
	_dynamic[t] = int(_dynamic.get(t, 0)) + 1


## Libera o tile (a estrutura saiu).
static func unblock(t: Vector2i) -> void:
	var n: int = int(_dynamic.get(t, 0)) - 1
	if n <= 0:
		_dynamic.erase(t)
	else:
		_dynamic[t] = n


static func is_blocked(t: Vector2i) -> bool:
	return _dynamic.has(t)


## Posições (centro do tile) de todos os tiles com o caractere `ch`.
static func find_all(ch: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var m: MapData = data()
	var code: int = ch.unicode_at(0)
	for i: int in m.cells.size():
		if m.cells[i] == code:
			out.append(cell_center(i % m.size.x, floori(i / float(m.size.x))))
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
