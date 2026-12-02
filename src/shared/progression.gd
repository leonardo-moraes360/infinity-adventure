class_name Progression
extends RefCounted
## Curva de experiência e regra de evolução de classe.

const MAX_LEVEL: int = 50
## Nível em que o Vagante pode escolher uma nova classe com o Mestre de Classes.
const EVOLUTION_LEVEL: int = 10


## XP necessária para sair de `level` e chegar ao próximo.
static func xp_to_next(level: int) -> int:
	return 100 * level


## XP total acumulada para chegar ao início de `level`.
static func total_xp_for_level(level: int) -> int:
	return 50 * level * (level - 1)
