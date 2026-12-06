class_name Footsteps
extends RefCounted
## Foley de passos (som §3.7, §4 Cadência): um id por superfície, a camada de armadura por
## corpo e o intervalo entre passos pela velocidade real. Regra pura; o cliente toca.

## Superfície do chão -> id do passo.
const BY_GROUND: Dictionary = {
	WorldLayout.Ground.GRAMA: &"passo_grama",
	WorldLayout.Ground.FLORESTA: &"passo_folhas",
	WorldLayout.Ground.TRILHA: &"passo_terra",
	WorldLayout.Ground.PEDRA: &"passo_pedra",
	WorldLayout.Ground.AGUA: &"passo_agua",
}
const BASE_S: float = 0.34
const MIN_S: float = 0.22
const MAX_S: float = 0.6
## Carga acima disto arrasta o passo (×DRAG).
const HEAVY: float = 0.8
const DRAG: float = 1.15
## A camada de armadura toca a cada N passos.
const ARMOR_EVERY: int = 2
## Passos de outros jogadores: mais baixos e de prioridade mínima.
const OTHERS_DB: float = -6.0
const OTHERS_PRIORITY: int = 4


## Id do passo no tile.
static func sound_at(pos: Vector3) -> StringName:
	return BY_GROUND.get(WorldLayout.ground(WorldLayout.cell(floori(pos.x), floori(pos.z))), &"passo_grama")


## Intervalo entre passos: `0,34 · vel_base / max(vel, 0,1)` em [0,22; 0,6] s, ×1,15 pesado.
static func interval(base_speed: float, speed: float, load_ratio: float = 0.0) -> float:
	var t: float = clampf(BASE_S * base_speed / maxf(speed, 0.1), MIN_S, MAX_S)
	return t * (DRAG if load_ratio > HEAVY else 1.0)


## Camada de armadura: placas e fivelas sem Graça, tecido com Graça.
static func armor_sound(has_grace: bool) -> StringName:
	return &"foley_tecido" if has_grace else &"foley_placa"
