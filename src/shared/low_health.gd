class_name LowHealth
extends RefCounted
## Vida baixa no som (som §3.8, §4; limiar de UX F6, revisão C33): entra abaixo de 25% e sai
## acima de 30% (histerese); enquanto ativa, passa-baixa em `Ambiente` e `Musica` com
## `corte = lerp(1200, 20000, hp/0,3)` e um batimento a cada 0,9 s. Regra pura.

const ENTER: float = 0.25
const LEAVE: float = 0.30
const MIN_HZ: float = 1200.0
const MAX_HZ: float = 20000.0
const PULSE_S: float = 0.9


## Novo estado (ativa ou não) a partir do anterior e da fração de vida.
static func next_active(was: bool, hp_ratio: float) -> bool:
	if hp_ratio <= 0.0:
		return false  # caído: o som da morte manda
	return hp_ratio < LEAVE if was else hp_ratio < ENTER


## Corte do passa-baixa para a fração de vida (20 000 = aberto).
static func cutoff(hp_ratio: float) -> float:
	if hp_ratio >= LEAVE:
		return MAX_HZ
	return lerpf(MIN_HZ, MAX_HZ, clampf(hp_ratio / LEAVE, 0.0, 1.0))
