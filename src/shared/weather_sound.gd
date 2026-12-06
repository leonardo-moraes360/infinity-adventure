class_name WeatherSound
extends RefCounted
## Clima no som (som §3.11, §4; V12): a camada de cada estado, o aviso diegético antes de uma
## virada que pesa na luta e as regras de legibilidade (chuva cobre outros longe; neblina
## realça os alertas). Regra pura; o clima vem do `Weather` (ADR-0005, determinístico).

## Estado -> camada em loop (sub-barramento Clima). Limpo e nublado não têm.
const LAYERS: Dictionary = {&"garoa": &"amb_clima_garoa", &"chuva": &"amb_clima_chuva",
	&"vento": &"amb_clima_vento", &"neblina": &"amb_clima_neblina", &"cinza": &"amb_clima_cinza"}
## Estado que vai entrar -> aviso (chuva e garoa = trovão longe).
const WARNINGS: Dictionary = {&"garoa": &"clima_aviso_chuva", &"chuva": &"clima_aviso_chuva",
	&"neblina": &"clima_aviso_neblina", &"vento": &"clima_aviso_vento", &"cinza": &"clima_aviso_cinza"}
const THUNDER_MIN_S: float = 20.0
const THUNDER_MAX_S: float = 60.0
## Chuva: sons de outros a mais disto caem RAIN_FAR_DB.
const RAIN_FAR_M: float = 12.0
const RAIN_FAR_DB: float = -4.0
## Neblina: alertas de inimigo sobem e vão mais longe.
const FOG_ALERT_DB: float = 3.0
const FOG_RANGE_K: float = 1.25
## Música de exploração sob chuva e neblina.
const MUSIC_LOWPASS_HZ: float = 8000.0
const DUCK_DB: float = -6.0
const DUCK_S: float = 0.3


## O estado tem efeito de jogo (combate, recurso ou percepção; habilidades §3.8)?
static func has_effect(state: StringName) -> bool:
	var d: Dictionary = Weather.data()
	for k: String in ["combate", "recurso", "percepcao"]:
		if d.get(k, {}).has(String(state)):
			return true
	return false


## Aviso a tocar agora, ou &"": o próximo estado (na virada da janela) tem efeito, é outro e
## falta até `aviso_s` para a virada. `warned` é a janela que já avisou (um por janela).
static func warning(zone: int, now: float, warned: int) -> StringName:
	var turn: float = Weather.next_change(now)
	if turn - now > float(Weather.data().get("aviso_s", 60)):
		return &""
	var next_window: int = Weather.window_of(turn + 1.0)
	if next_window == warned:
		return &""
	var cur: StringName = Weather.state_at(zone, now)
	var nxt: StringName = Weather.state_at(zone, turn + 1.0)
	if nxt == cur or nxt == &"limpo" or not has_effect(nxt):
		return &""
	return WARNINGS.get(nxt, &"")


## Ajuste de volume (dB) e de alcance (×) de um som pelo clima de quem ouve.
## `others`: veio de outro jogador; `alert`: aviso de inimigo; `dist`: distância (m).
static func mix_for(state: StringName, others: bool, alert: bool, dist: float) -> Vector2:
	var db: float = 0.0
	var reach: float = 1.0
	if state == &"chuva" and others and dist > RAIN_FAR_M:
		db += RAIN_FAR_DB
	if state == &"neblina" and alert:
		db += FOG_ALERT_DB
		reach = FOG_RANGE_K
	return Vector2(db, reach)


## Corte do passa-baixa da música pelo clima (20 000 = aberto).
static func music_cutoff(state: StringName) -> float:
	return MUSIC_LOWPASS_HZ if state == &"chuva" or state == &"neblina" else LowHealth.MAX_HZ
