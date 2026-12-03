class_name Ticks
extends RefCounted
## Conversão entre segundos dos dados (GDD) e ticks do servidor (ADR-0004 decisão 1).
## Os tempos de regra ficam em segundos em Skills.DEFS / Combat.PATTERNS / espécies e
## viram ticks uma vez, aqui. O "agora" do servidor é Engine.get_physics_frames().


## Segundos para ticks (arredonda; nunca negativo).
static func from_s(s: float) -> int:
	return maxi(0, roundi(s * NetConfig.TICK_HZ))


## Ticks para segundos.
static func to_s(t: int) -> float:
	return float(t) / NetConfig.TICK_HZ


## Tick atual do servidor (função padrão de "agora"; testes passam o tick direto).
static func now() -> int:
	return Engine.get_physics_frames()
