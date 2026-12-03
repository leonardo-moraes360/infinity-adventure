class_name DayClock
extends RefCounted
## Contas do relógio de dia e noite (o desenho fica na faixa do céu do Minimap).
##
## Fase do ciclo (Atmosphere.day_phase): 0 = nascer do sol (06:00), 0,25 = meio-dia,
## 0,5 = pôr do sol (18:00), 0,75 = meia-noite.

## Fase de referência de cada céu da sheet minimapa_ceu.png (mesma ordem dos frames).
const SKY_PHASES: Array[float] = [0.94, 0.02, 0.10, 0.25, 0.40, 0.49, 0.56, 0.75]


## Índice do céu de referência mais próximo (distância circular).
static func nearest_sky(phase: float) -> int:
	var best: int = 0
	var best_d: float = 2.0
	for i: int in SKY_PHASES.size():
		var d: float = absf(phase - SKY_PHASES[i])
		d = minf(d, 1.0 - d)
		if d < best_d:
			best_d = d
			best = i
	return best


## Ângulo do sol (de dia) ou da lua (de noite) no arco: PI no nascer, 0 no pôr.
static func body_angle(phase: float) -> float:
	var t: float = (phase if phase < 0.5 else phase - 0.5) / 0.5
	return PI * (1.0 - t)


static func is_day(phase: float) -> bool:
	return phase < 0.5


## Hora do relógio (fase 0 = 06:00).
static func clock_text(phase: float) -> String:
	var minutes: int = int(fposmod(6.0 + phase * 24.0, 24.0) * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


static func period_name(phase: float) -> String:
	var h: float = fposmod(6.0 + phase * 24.0, 24.0)
	if h < 6.0:
		return "Madrugada"
	if h < 12.0:
		return "Manhã"
	if h < 18.0:
		return "Tarde"
	return "Noite"
