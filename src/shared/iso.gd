class_name Iso
extends RefCounted
## Conversões da câmera isométrica fixa (olhando de +X+Z para -X-Z).

## Direção de mundo que aparece como "direita" na tela.
const SCREEN_RIGHT: Vector3 = Vector3(0.70710678, 0.0, -0.70710678)
## Direção de mundo (no chão) que aparece como "para cima" na tela.
const SCREEN_UP: Vector3 = Vector3(-0.70710678, 0.0, -0.70710678)
## Billboards verticais aparecem achatados por cos(35,26°) nesta câmera; compensamos
## esticando o sprite em Y para os pixels ficarem quadrados na tela.
const BILLBOARD_Y_SCALE: float = 1.22474487
## 64 px de arte = 1 unidade de mundo (arte em 96 px; o JSON pode trocar com pixelsPerUnit).
const PIXEL_SIZE: float = 1.0 / 64.0


## Converte entrada de tela (x para direita, y para baixo) em direção no chão.
static func screen_to_world(input: Vector2) -> Vector3:
	var dir: Vector3 = SCREEN_RIGHT * input.x - SCREEN_UP * input.y
	return dir.normalized() if dir.length() > 1.0 else dir


## Converte direção no chão em direção de tela (x para direita, y para baixo).
static func world_to_screen(dir: Vector3) -> Vector2:
	return Vector2(dir.dot(SCREEN_RIGHT), -dir.dot(SCREEN_UP))
