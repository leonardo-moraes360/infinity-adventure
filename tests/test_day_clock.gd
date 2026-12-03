extends TestCase
## Marcador de hora do HUD: hora, período e céu escolhido pela fase do ciclo.


func test_hora_do_relogio() -> void:
	eq(DayClock.clock_text(0.0), "06:00", "nascer do sol")
	eq(DayClock.clock_text(0.25), "12:00", "meio-dia")
	eq(DayClock.clock_text(0.5), "18:00", "pôr do sol")
	eq(DayClock.clock_text(0.75), "00:00", "meia-noite")


func test_periodo() -> void:
	eq(DayClock.period_name(0.1), "Manhã")
	eq(DayClock.period_name(0.3), "Tarde")
	eq(DayClock.period_name(0.6), "Noite")
	eq(DayClock.period_name(0.9), "Madrugada")


func test_sol_e_lua_cruzam_o_arco() -> void:
	check(DayClock.is_day(0.1) and not DayClock.is_day(0.6), "dia e noite")
	eq(DayClock.body_angle(0.0), PI, "nasce à esquerda")
	check(absf(DayClock.body_angle(0.25) - PI / 2.0) < 0.001, "meio-dia no alto")
	check(absf(DayClock.body_angle(0.75) - PI / 2.0) < 0.001, "lua no alto à meia-noite")


func test_ceu_mais_proximo() -> void:
	eq(DayClock.SKY_PHASES[DayClock.nearest_sky(0.26)], 0.25, "meio-dia")
	eq(DayClock.SKY_PHASES[DayClock.nearest_sky(0.99)], 0.02, "volta pelo zero")
	eq(DayClock.SKY_PHASES[DayClock.nearest_sky(0.7)], 0.75, "noite")
