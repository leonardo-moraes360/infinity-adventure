class_name MapData
extends Resource
## Mapa compilado de uma região (ADR 0003): gerado por tools/mapa/compilar.gd a partir das
## camadas PNG e do entidades.json. Fica inteiro em memória no servidor e no cliente.
##
## `cells` guarda, por tile, o caractere que WorldLayout entende (mesmo do antigo mapa
## ASCII): chão, objeto por cima ou marcador (@ nascimento, M Mestre, w ninho de lobo).

@export var size: Vector2i = Vector2i.ZERO
@export var cells: PackedByteArray = PackedByteArray()
@export var heights: PackedByteArray = PackedByteArray()
@export var zones: PackedByteArray = PackedByteArray()
@export var density: PackedByteArray = PackedByteArray()
## Vector2i → "n" | "s" | "l" | "o" (lado para onde a escada sobe).
@export var stairs: Dictionary = {}
## Vector2i (canto H) → lado da fachada.
@export var house_facing: Dictionary = {}
## [tipo, casa: Vector2i, rota: Array[Vector2i]]
@export var villagers: Array = []
## Animais de ponto fixo: [espécie, tile: Vector2i]. O mapa novo usa o diretor de spawn;
## ficam para o mapa de teste e para casos especiais (chefes).
@export var animals: Array = []
## Âncoras do diretor de spawn, em triplas (x, z, categoria SpawnTables.Cat). Geradas pelo
## compilador (Poisson disk por categoria) a partir de zonas.png e densidade.png.
@export var anchors: PackedInt32Array = PackedInt32Array()
## Só cliente (ADR-0003 adendo A): tinta do chão misturada por bioma (RGB8, 3 B por tile) e
## cicatriz da guerra (0–255 = 0–1). O servidor não usa para regra.
@export var tint: PackedByteArray = PackedByteArray()
## Marca do tile (marcas.png): 0 = nada, senão índice + 1 em MapPalette.MARCA_TIPOS.
@export var marks: PackedByteArray = PackedByteArray()
## Rampas de terra (entidades.json "rampas"): Vector2i → lado; contam como escadas na altura.
@export var ramps: Dictionary = {}
@export var scar: PackedByteArray = PackedByteArray()


## Cicatriz do tile em [0, 1] (0 sem dado).
func scar_at(x: int, z: int) -> float:
	return scar[index(x, z)] / 255.0 if not scar.is_empty() and in_bounds(x, z) else 0.0


## Tinta do chão do tile (branco sem dado).
func tint_at(x: int, z: int) -> Color:
	if tint.is_empty() or not in_bounds(x, z):
		return Color.WHITE
	var i: int = index(x, z) * 3
	return Color8(tint[i], tint[i + 1], tint[i + 2])


func index(x: int, z: int) -> int:
	return z * size.x + x


func in_bounds(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < size.x and z < size.y


## Mesmo conteúdo (para o --check do compilador: o .res versionado está atualizado?).
func same_as(other: MapData) -> bool:
	return (size == other.size and cells == other.cells and heights == other.heights
		and zones == other.zones and density == other.density and stairs == other.stairs
		and house_facing == other.house_facing and var_to_str(villagers) == var_to_str(other.villagers)
		and var_to_str(animals) == var_to_str(other.animals) and anchors == other.anchors
		and tint == other.tint and scar == other.scar and marks == other.marks and ramps == other.ramps)


func anchor_count() -> int:
	return anchors.size() / 3


func anchor_tile(i: int) -> Vector2i:
	return Vector2i(anchors[i * 3], anchors[i * 3 + 1])


func anchor_cat(i: int) -> int:
	return anchors[i * 3 + 2]


## Tipo de marca do tile ("" se nenhuma).
func mark_at(x: int, z: int) -> String:
	if marks.is_empty() or not in_bounds(x, z):
		return ""
	var v: int = marks[index(x, z)]
	return MapPalette.MARCA_TIPOS[v - 1] if v > 0 else ""
