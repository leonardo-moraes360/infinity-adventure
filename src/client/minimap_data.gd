class_name MinimapData
extends RefCounted
## Fonte do terreno do minimapa: cor de cada tile.
##
## Esta implementação lê WorldLayout (o mapa atual). Para a região grande em chunks,
## estenda esta classe e sobrescreva size() e color_at(); o Minimap só pede os tiles
## dos blocos perto do jogador.

const GROUND_COLORS: Dictionary = {
	WorldLayout.Ground.GRAMA: Color("#74a84a"),
	WorldLayout.Ground.FLORESTA: Color("#3e6630"),
	WorldLayout.Ground.TRILHA: Color("#c8a064"),
	WorldLayout.Ground.PEDRA: Color("#b8b4a8"),
	WorldLayout.Ground.AGUA: Color("#4a86c8"),
}
## Objetos que aparecem por cima do chão.
const OBJECT_COLORS: Dictionary = {
	"H": Color("#b04a36"), "h": Color("#b04a36"),
	"O": Color("#2e5a2a"), "T": Color("#1e4a2a"), "F": Color("#4e7a2a"),
	"P": Color("#5a86c8"),
}


func size() -> Vector2i:
	return Vector2i(WorldLayout.width(), WorldLayout.height())


## Cor de fora do mapa.
func void_color() -> Color:
	return Color("#1e1824")


func color_at(x: int, z: int) -> Color:
	var s: Vector2i = size()
	if x < 0 or z < 0 or x >= s.x or z >= s.y:
		return void_color()
	var ch: String = WorldLayout.cell(x, z)
	var color: Color = OBJECT_COLORS.get(ch, GROUND_COLORS[WorldLayout.ground(ch)])
	var lv: int = WorldLayout.level(x, z)
	color = color.lightened(0.08 * lv)  # níveis mais altos, mais claros
	# borda de paredão: o tile de cima, ao lado de um mais baixo, ganha uma linha escura
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var nz: int = z + d.y
		if nx >= 0 and nz >= 0 and nx < s.x and nz < s.y and WorldLayout.level(nx, nz) < lv and not WorldLayout.is_stair(nx, nz):
			return color.darkened(0.35)
	return color
