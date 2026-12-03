extends TestCase
## Relógio do mundo e tabela de fases (story mapa-dados/001; ADR-0005; cenario §3.6).


func after_each() -> void:
	WorldClock.offset = 0.0


func test_tabela_unica_de_fases() -> void:
	eq(WorldClock.period(0.0), &"manha")
	eq(WorldClock.period(0.2499), &"manha")
	eq(WorldClock.period(0.25), &"tarde")
	eq(WorldClock.period(0.50), &"crepusculo")
	eq(WorldClock.period(0.55), &"noite")
	eq(WorldClock.period(0.75), &"madrugada")
	eq(WorldClock.period(0.95), &"crepusculo")
	check(not WorldClock.is_rule_night(0.5499) and WorldClock.is_rule_night(0.55), "noite de regra começa em 0,55")
	check(WorldClock.is_rule_night(0.9499) and not WorldClock.is_rule_night(0.95), "e acaba em 0,95")
	eq(SpawnTables.is_night(0.6), true, "SpawnTables lê a mesma tabela")


func test_cliente_com_relogio_errado_ve_a_hora_do_servidor() -> void:
	var server_unix: float = 1_800_000_000.0
	var client_local: float = server_unix - 3600.0  # relógio 1 h atrasado
	check(WorldClock.set_offset(server_unix, 80.0, client_local), "corrige")
	check(absf(WorldClock.now(client_local) - (server_unix + 0.04)) < 0.001, "agora = servidor + meio RTT")
	eq(WorldClock.day_phase(WorldClock.now(client_local)), WorldClock.day_phase(server_unix + 0.04), "mesma fase")
	check(not WorldClock.set_offset(server_unix + 1.0, 80.0, client_local + 0.5), "correção < 2 s é ignorada")


func test_fase_vem_do_relogio_do_mundo() -> void:
	eq(WorldClock.day_phase(300.0), 0.25, "300 s de 1200 = meio-dia")
	eq(Atmosphere.DAY_LENGTH, WorldClock.DAY_LENGTH)
