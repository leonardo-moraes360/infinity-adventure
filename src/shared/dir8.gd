class_name Dir8
extends RefCounted
## Oito direções relativas à TELA (não ao mundo), como os sprites são desenhados.
##
## s = para baixo na tela, l = direita, n = para cima, o = esquerda; sl, nl, no, so
## são as diagonais. O índice cresce no sentido horário a partir de s.

enum { S, SO, O, NO, N, NL, L, SL }

const NAMES: PackedStringArray = ["s", "so", "o", "no", "n", "nl", "l", "sl"]


## Direção de tela (x para direita, y para baixo) para índice 0..7.
static func from_screen(v: Vector2) -> int:
	if v.length_squared() < 0.000001:
		return S
	# ângulo medido a partir de "baixo" (0, 1), no sentido horário na tela
	var angle: float = atan2(-v.x, v.y)
	return posmod(roundi(angle / (TAU / 8.0)), 8)


static func from_world(dir: Vector3) -> int:
	return from_screen(Iso.world_to_screen(dir))


static func name_of(index: int) -> String:
	return NAMES[posmod(index, 8)]


## Lado da tela para sprites legados de 2 lados: true se olha para a esquerda.
static func faces_left(index: int) -> bool:
	return index in [SO, O, NO]
