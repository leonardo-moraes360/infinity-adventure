class_name MusicDirector
extends RefCounted
## Decide a música (som §3.2, §4): estado `(zona, período, modo)`. Exploração toca uma volta e
## silencia U(60, 150) s (V11); combate e chefe são contínuos. Troca de zona com histerese
## (1,5 s dentro ou 2 m além da fronteira). Regra pura: o tocador (`Musica`) executa as ações.

const SILENCE_MIN_S: float = 60.0
const SILENCE_MAX_S: float = 150.0
const ZONE_HOLD_S: float = 1.5
const ZONE_HOLD_M: float = 2.0
const COMBAT_ENTER_S: float = 1.5
const COMBAT_LEAVE_S: float = 6.0
const FADE_ZONE_S: float = 3.0
const FADE_COMBAT_IN_S: float = 1.0
const FADE_COMBAT_OUT_S: float = 3.0
const STINGER_DUCK_DB: float = -8.0

## Zona (MapPalette.ZONAS) -> base do id da faixa (som §3.10).
const ZONE_TRACK: Dictionary = {1: "vila", 2: "orla_raizes", 3: "floresta_bruxas", 4: "pinheiral_cinzas",
	5: "campos_rio", 6: "colinas_mirante"}
## Zonas do leste: combate pesado.
const EAST: Array[int] = [3, 4]
const NIGHT: Array[StringName] = [&"noite", &"madrugada"]

var zone: int = -1
var period: StringName = &""
var mode: String = "explora"
var track: String = ""
## Relógio (s) em que o silêncio acaba; < 0 = tocando ou parado por outro motivo.
var silence_until: float = -1.0
var _cand_zone: int = -1
var _cand_since: float = 0.0
var _aggro_s: float = 0.0
var _last_threat: float = -1000.0
var _rng := RandomNumberGenerator.new()
## Faixas que existem no manifesto (sem elas, a regra escolhe e o tocador fica mudo).
var available: Dictionary = {}


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## Id da faixa para zona, período e modo.
func track_for(z: int, p: StringName, m: String) -> String:
	if m == "chefe":
		return "chefe_cinzento"
	if m == "combate":
		return "combate_leste" if z in EAST else "combate_campos"
	var base: String = String(ZONE_TRACK.get(z, "vila"))
	if base == "vila":
		return "vila_noite" if p in NIGHT else "vila_dia"
	if p in NIGHT and available.has(base + "_noite"):
		return base + "_noite"
	return base


## Um passo. `inp`: {zone, moved_m (desde que entrou na zona candidata), period, aggro (há
## inimigo em aggro com você agora), hurt (levou dano de inimigo neste passo), boss}.
## Devolve ações: [{"play": id, "fade": s, "loop": bool}] ou [{"stop": fade_s}] ou [].
func tick(dt: float, now: float, inp: Dictionary) -> Array:
	var out: Array = []
	# Zona com histerese.
	var z: int = int(inp.get("zone", zone))
	if zone < 0:
		zone = z
	if z != zone:
		if z != _cand_zone:
			_cand_zone = z
			_cand_since = now
		if now - _cand_since >= ZONE_HOLD_S or float(inp.get("moved_m", 0.0)) >= ZONE_HOLD_M:
			zone = z
			_cand_zone = -1
	else:
		_cand_zone = -1
	# Combate.
	_aggro_s = _aggro_s + dt if bool(inp.get("aggro", false)) else 0.0
	if _aggro_s >= COMBAT_ENTER_S or bool(inp.get("hurt", false)):
		_last_threat = now
	var want_mode: String = "explora"
	if bool(inp.get("boss", false)):
		want_mode = "chefe"
	elif now - _last_threat < COMBAT_LEAVE_S:
		want_mode = "combate"
	var p: StringName = StringName(inp.get("period", period))
	var want: String = track_for(zone, p, want_mode)
	var changed: bool = want != track or want_mode != mode or p != period and want_mode == "explora"
	if changed:
		var fade: float = FADE_ZONE_S
		if want_mode != "explora" and mode == "explora":
			fade = FADE_COMBAT_IN_S
		elif want_mode == "explora" and mode != "explora":
			fade = FADE_COMBAT_OUT_S
		mode = want_mode
		period = p
		if want != track or silence_until < 0.0 or mode != "explora":
			track = want
			silence_until = -1.0
			out.append({"play": track, "fade": fade, "loop": mode != "explora"})
		return out
	if mode == "explora" and silence_until >= 0.0 and now >= silence_until:
		silence_until = -1.0
		out.append({"play": track, "fade": FADE_ZONE_S, "loop": false})
	return out


## O tocador avisa que a volta de exploração acabou: silêncio de 60 a 150 s (V11).
func on_track_ended(now: float) -> float:
	if mode != "explora":
		return 0.0
	var s: float = _rng.randf_range(SILENCE_MIN_S, SILENCE_MAX_S)
	silence_until = now + s
	return s
