class_name WorldClock
extends RefCounted
## Hora do mundo (ADR-0005 decisão 1): `unix` do servidor. No servidor o desvio é 0; o
## cliente recebe `server_unix` no login (e a cada 60 s) e corrige o próprio relógio.
## Fase do dia e tabela única de períodos (cenario-e-mapa.md §3.6).

const DAY_LENGTH: float = 1200.0
## Tabela única fase → período (§3.6): [início da fase, período, noite de regra?].
const PERIODS: Array = [
	[0.0, &"manha", false], [0.25, &"tarde", false], [0.50, &"crepusculo", false],
	[0.55, &"noite", true], [0.75, &"madrugada", true], [0.95, &"crepusculo", false],
]
## Correção menor que isto é ruído de rede: ignorada (s).
const MIN_CORRECTION_S: float = 2.0
## O servidor reenvia a hora a cada tanto (s).
const RESEND_S: float = 60.0

## Desvio do relógio local para o do servidor (s). 0 no servidor.
static var offset: float = 0.0
## Fase fixa por --hora= (-1 = ler; -2 = sem flag).
static var _fixed: float = -1.0


## Hora do mundo (s, unix). `local_unix` injetável nos testes.
static func now(local_unix: float = -1.0) -> float:
	var t: float = local_unix if local_unix >= 0.0 else Time.get_unix_time_from_system()
	return t + offset


## Cliente: recebeu a hora do servidor. Devolve true se corrigiu.
static func set_offset(server_unix: float, rtt_ms: float, local_unix: float = -1.0) -> bool:
	var t: float = local_unix if local_unix >= 0.0 else Time.get_unix_time_from_system()
	var new_offset: float = server_unix + rtt_ms / 2000.0 - t
	if absf(new_offset - offset) < MIN_CORRECTION_S:
		return false
	offset = new_offset
	return true


## Fase do dia em [0, 1): 0 = nascer do sol, 0,25 = meio-dia, 0,5 = pôr, 0,75 = meia-noite.
## `--hora=F` fixa a fase (testes e capturas).
static func day_phase(t: float = -1.0) -> float:
	if _fixed == -1.0:
		_fixed = -2.0
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--hora="):
				_fixed = fposmod(arg.get_slice("=", 1).to_float(), 1.0)
	if _fixed >= 0.0 and t < 0.0:
		return _fixed
	return fposmod((t if t >= 0.0 else now()) / DAY_LENGTH, 1.0)


## Período da tabela única.
static func period(phase: float) -> StringName:
	return _row(phase)[1]


## Noite de regra (spawn, fauna): Noite + Madrugada.
static func is_rule_night(phase: float) -> bool:
	return _row(phase)[2]


static func _row(phase: float) -> Array:
	var p: float = fposmod(phase, 1.0)
	var out: Array = PERIODS[0]
	for row: Array in PERIODS:
		if p >= float(row[0]):
			out = row
	return out
