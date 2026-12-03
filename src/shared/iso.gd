class_name Iso
extends RefCounted
## Câmera do jogo e conversões entre tela e mundo.
##
## Câmera frontal em perspectiva (estilo HD-2D): olha para -Z, inclinada CAMERA_PITCH_DEG
## para baixo, sem giro. Assim "direita" na tela é +X do mundo e "para cima" é -Z,
## como nas linhas do mapa (X para a direita, Z para baixo).

## Direção de mundo que aparece como "direita" na tela.
const SCREEN_RIGHT: Vector3 = Vector3(1.0, 0.0, 0.0)
## Direção de mundo (no chão) que aparece como "para cima" na tela.
const SCREEN_UP: Vector3 = Vector3(0.0, 0.0, -1.0)

## Inclinação da câmera para baixo, em graus.
const CAMERA_PITCH_DEG: float = 35.0
## Campo de visão vertical, em graus. Estreito, para a perspectiva ser leve.
const CAMERA_FOV_DEG: float = 30.0
## Densidade de pixel: altura de mundo (em unidades) que cabe na tela, medida no plano
## do jogador. É o "zoom" do jogo; a distância da câmera sai daqui.
const CAMERA_VIEW_HEIGHT: float = 8.4375

## Billboards verticais aparecem achatados por cos(inclinação); compensamos esticando o
## sprite em Y para os pixels ficarem quadrados na tela. 1 / cos(35°).
const BILLBOARD_Y_SCALE: float = 1.2207746
## 64 px de arte = 1 unidade de mundo (arte em 96 px; o JSON pode trocar com pixelsPerUnit).
const PIXEL_SIZE: float = 1.0 / 64.0


## Distância da câmera ao ponto que ela segue (o jogador).
static func camera_distance() -> float:
	return CAMERA_VIEW_HEIGHT / (2.0 * tan(deg_to_rad(CAMERA_FOV_DEG) * 0.5))


## Posição da câmera em relação ao ponto seguido.
static func camera_offset() -> Vector3:
	var pitch: float = deg_to_rad(CAMERA_PITCH_DEG)
	return Vector3(0.0, sin(pitch), cos(pitch)) * camera_distance()


## Configura projeção, FOV e rotação de uma Camera3D para o rig do jogo.
static func setup_camera(cam: Camera3D) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = CAMERA_FOV_DEG
	cam.near = 0.5
	cam.far = 120.0
	cam.rotation = Vector3(-deg_to_rad(CAMERA_PITCH_DEG), 0.0, 0.0)


## Pixels de tela por unidade de mundo a uma distância `depth` da câmera.
static func px_per_unit(cam: Camera3D, viewport_height: float, depth: float) -> float:
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return viewport_height / cam.size
	return viewport_height / (2.0 * maxf(depth, 0.01) * tan(deg_to_rad(cam.fov) * 0.5))


## Converte entrada de tela (x para direita, y para baixo) em direção no chão.
static func screen_to_world(input: Vector2) -> Vector3:
	var dir: Vector3 = SCREEN_RIGHT * input.x - SCREEN_UP * input.y
	return dir.normalized() if dir.length() > 1.0 else dir


## Converte direção no chão em direção de tela (x para direita, y para baixo).
static func world_to_screen(dir: Vector3) -> Vector2:
	return Vector2(dir.dot(SCREEN_RIGHT), -dir.dot(SCREEN_UP))
