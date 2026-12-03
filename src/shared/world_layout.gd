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


## Centro do tile (x, z) em coordenadas de mundo.
static func cell_center(x: int, z: int) -> Vector3:
	return Vector3(x + 0.5, 0.0, z + 0.5)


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


## Move `from` por `motion`, eixo a eixo, sem atravessar tiles bloqueados.
static func slide(from: Vector3, motion: Vector3, radius: float = 0.25) -> Vector3:
	var pos: Vector3 = from
	var try_x: Vector3 = pos + Vector3(motion.x, 0, 0)
	if _free(try_x, radius):
		pos = try_x
	var try_z: Vector3 = pos + Vector3(0, 0, motion.z)
	if _free(try_z, radius):
		pos = try_z
	return pos


static func _free(pos: Vector3, radius: float) -> bool:
	for offset: Vector3 in [Vector3(-radius, 0, -radius), Vector3(radius, 0, -radius), Vector3(-radius, 0, radius), Vector3(radius, 0, radius)]:
		if not is_walkable(pos + offset):
			return false
	return true
