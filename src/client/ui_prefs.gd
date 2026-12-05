class_name UiPrefs
extends RefCounted
## Preferências locais de interface e acessibilidade (ux/interface-e-componentes §3.4, V9, F7).
## Persistidas em user://ui_prefs.cfg; em ambiente headless ou sem disco, mantém valores em memória.

const PATH: String = "user://ui_prefs.cfg"
const SECTION: String = "ui"

const SCALE_MIN: float = 0.8
const SCALE_MAX: float = 1.5
const SCALE_STEP: float = 0.1
const HOLD_MIN: float = 0.5
const HOLD_MAX: float = 1.5
const HOLD_STEP: float = 0.1

## Velocidade do texto em caracteres/s (0 = Normal 60, 1 = Rápido 120, 2 = Instantâneo).
enum TextSpeed { NORMAL = 0, RAPIDO = 1, INSTANTANEO = 2 }
const SPEED_LABELS: Array[String] = ["Normal (60/s)", "Rápido (120/s)", "Instantâneo"]
const SPEED_CPS: Array[float] = [60.0, 120.0, 0.0]

static var reduce_motion: bool = false
static var no_screen_shake: bool = false
static var ui_scale: float = 1.0
static var text_speed: int = TextSpeed.NORMAL
static var hold_seconds: float = 0.8
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	reduce_motion = bool(cfg.get_value(SECTION, "reduce_motion", false))
	no_screen_shake = bool(cfg.get_value(SECTION, "no_screen_shake", false))
	ui_scale = clampf(float(cfg.get_value(SECTION, "ui_scale", 1.0)), SCALE_MIN, SCALE_MAX)
	text_speed = clampi(int(cfg.get_value(SECTION, "text_speed", TextSpeed.NORMAL)), 0, 2)
	hold_seconds = clampf(float(cfg.get_value(SECTION, "hold_seconds", 0.8)), HOLD_MIN, HOLD_MAX)


static func save() -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "reduce_motion", reduce_motion)
	cfg.set_value(SECTION, "no_screen_shake", no_screen_shake)
	cfg.set_value(SECTION, "ui_scale", ui_scale)
	cfg.set_value(SECTION, "text_speed", text_speed)
	cfg.set_value(SECTION, "hold_seconds", hold_seconds)
	cfg.save(PATH)


## Fórmula F7: escala efetiva da interface arredondada em passos de 0,25 para manter o pixel inteiro.
static func effective_scale(window_height: float) -> float:
	ensure_loaded()
	var base: float = clampf(window_height / 720.0, 1.0, 2.0)
	var raw: float = ui_scale * base
	return maxf(0.75, roundf(raw * 4.0) / 4.0)


## Caracteres por segundo do texto em diálogo (0 = instantâneo).
static func chars_per_second() -> float:
	ensure_loaded()
	return SPEED_CPS[clampi(text_speed, 0, SPEED_CPS.size() - 1)]


## Tempo de segurar para ações irreversíveis (t_segurar; 0,5–1,5 s).
static func hold_duration() -> float:
	ensure_loaded()
	return clampf(hold_seconds, HOLD_MIN, HOLD_MAX)


## Reseta para o padrão (útil em testes).
static func reset_defaults() -> void:
	reduce_motion = false
	no_screen_shake = false
	ui_scale = 1.0
	text_speed = TextSpeed.NORMAL
	hold_seconds = 0.8
	_loaded = true
