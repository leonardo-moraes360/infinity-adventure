extends TestCase
## Ticks (ADR-0004 decisão 1): taxa fixa e conversão s <-> ticks.


func test_taxa_fixa_em_60() -> void:
	eq(NetConfig.TICK_HZ, 60)
	eq(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")), NetConfig.TICK_HZ, "project.godot igual ao NetConfig")


func test_conversao_e_ida_e_volta() -> void:
	eq(Ticks.from_s(0.2), 12, "buffer 0,2 s")
	eq(Ticks.from_s(0.18), 11, "ativo do deslocamento")
	eq(Ticks.from_s(0.12), 7, "fecho / empurrão")
	eq(Ticks.from_s(0.45), 27, "preparo do lobo")
	eq(Ticks.from_s(0.0), 0)
	eq(Ticks.from_s(-1.0), 0, "nunca negativo")
	for t: int in [0, 1, 7, 12, 27, 60, 600]:
		eq(Ticks.from_s(Ticks.to_s(t)), t, "ida e volta %d" % t)
	check(absf(Ticks.to_s(Ticks.from_s(0.45)) - 0.45) <= 0.5 / NetConfig.TICK_HZ, "erro ≤ meio tick")
