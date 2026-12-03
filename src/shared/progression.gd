class_name Progression
extends RefCounted
## Curva de experiência e regra de evolução de classe.

const MAX_LEVEL: int = 50
## Nível em que a classe de partida (Vagante, com ou sem Graça) escolhe a classe definitiva
## com o Mestre de Classes (design/game-brief.md: nível 15).
const EVOLUTION_LEVEL: int = 15
## Ouro pago ao Mestre para evoluir (classes §3.5, V33; valor de economia.md §4.8).
const EVOLUTION_PRICE: int = 500


## XP necessária para sair de `level` e chegar ao próximo.
static func xp_to_next(level: int) -> int:
	return 100 * level


## XP total acumulada para chegar ao início de `level`.
static func total_xp_for_level(level: int) -> int:
	return 50 * level * (level - 1)
