class_name SpriteMotion
extends Node
## Camada A da animação cartum no motor (personagens-e-animacao.md §3.2, §4): respiração,
## ritmo do passo, squash & stretch com mola, avanço do golpe, preparo segurado,
## hit-stop, vibração, flash, recuo e morte. Só cliente: filho do AnimatedSprite3D, mexe
## na escala (ancorada nos pés), no deslocamento (em px inteiros de arte), no
## speed_scale e na cor do sprite. Nunca muda tempo de regra.

## Emitido quando a sequência de morte termina (a entidade pode sumir).
signal death_finished

var profile: MotionProfile = MotionProfile.new()
## Cor de repouso do sprite (tinta de estado do bicho); o flash volta para ela.
var rest_modulate: Color = Color.WHITE

var _sprite: AnimatedSprite3D
var _base_scale: Vector3 = Vector3.ONE
var _t: float = 0.0
var _phase: float = 0.0
var _speed_jitter: float = 1.0
## Mola do envelope de squash/stretch: valor k (−1..1 da faixa), velocidade, faixa ativa.
var _k: float = 0.0
var _kv: float = 0.0
var _band: int = 0
## Rampas: k vai até `_ramp_to` em `_ramp_left` s (antecipação, golpe); depois a mola volta.
var _ramp_from: float = 0.0
var _ramp_to: float = 0.0
var _ramp_left: float = 0.0
var _ramp_total: float = 0.0
var _hold: bool = false
## Deslocamento (m no plano do sprite) por mola: recuo e avanço.
var _off: Vector3 = Vector3.ZERO
var _off_v: Vector3 = Vector3.ZERO
var _off_target: Vector3 = Vector3.ZERO
var _off_hold_left: float = 0.0
## Passo máximo do integrador da mola (s) e teto de delta por frame (evita explosão ao perder foco).
const SPRING_MAX_STEP: float = 1.0 / 120.0
const MAX_FRAME_DELTA: float = 0.1
## Hit-stop e vibração.
var _hitstop_left: float = 0.0
var _shake_px: float = 0.0
var _pending_recoil: Vector3 = Vector3.ZERO
var _pending_recoil_band: int = 1
## Flash.
var _flash_left: float = 0.0
## Golpe agendado depois do preparo/antecipação.
var _strike_in: float = -1.0
var _strike_dir: Vector3 = Vector3.ZERO
## Morte: tempo desde o início (−1 = vivo).
var _death_t: float = -1.0
var _death_wait: float = 0.0
## Ritmo do passo.
var walk_factor: float = 1.0
## Hit-stop já aplicado por (atacante, action_seq) -> ms (um por ação, o maior).
var _seen_hits: Dictionary = {}
## Teste/medição: maior squash e stretch aplicados (fração).
var max_squash_seen: float = 0.0
var max_stretch_seen: float = 0.0


func _ready() -> void:
	_sprite = get_parent() as AnimatedSprite3D
	if _sprite:
		_base_scale = _sprite.scale
	_phase = randf() * TAU  # dessincroniza
	_speed_jitter = 1.0 + randf_range(-profile.idle_speed_jitter, profile.idle_speed_jitter)


## Fração de escala de `px` de corpo (para a respiração em px).
func _px_frac(px: float) -> float:
	return px / maxf(profile.body_px, 1.0)


## Metro em px inteiro de arte (§3.1 regra 7).
func snap(v: float) -> float:
	var ps: float = _sprite.pixel_size if _sprite else 1.0 / 32.0
	return roundf(v / ps) * ps


func px(n: float) -> float:
	return n * (_sprite.pixel_size if _sprite else 1.0 / 32.0)


# --- Eventos ---------------------------------------------------------------------

## Preparo segurado: o squash cresce até o golpe, que sai em `seconds` (tempo de regra).
func windup(seconds: float, _dir: Vector3 = Vector3.ZERO) -> void:
	_set_ramp(-1.0, seconds, 1)
	_hold = true  # quem chama dispara strike() no fim do preparo (tempo da regra)


## Golpe sem preparo de regra: antecipação visual comprimida (≤ 40 ms) e golpe.
func quick_strike(dir: Vector3 = Vector3.ZERO) -> void:
	_set_ramp(-0.75, profile.quick_anticipation_s, 1)
	_hold = true
	_strike_in = profile.quick_anticipation_s
	_strike_dir = dir


## Golpe: stretch na direção, avança `lunge_m` e volta por mola.
func strike(dir: Vector3 = Vector3.ZERO) -> void:
	_hold = false
	_strike_in = -1.0
	_set_ramp(1.0, profile.strike_in_s, 1)
	if dir.length() > 0.01:
		var d := Vector3(dir.x, 0, dir.z).normalized() * profile.lunge_m
		_off_target = d
		_off_hold_left = profile.strike_in_s + 0.06


## Cancelou (flag ou recusa): corta a pose na hora.
func cancel() -> void:
	_hold = false
	_strike_in = -1.0
	_ramp_left = 0.0
	_k = 0.0
	_kv = 0.0
	_off_target = Vector3.ZERO
	_off_hold_left = 0.0


## Acerto confirmado neste personagem como atacante: congela pelo hit-stop.
func hit_as_attacker(hitstop_s: float, key: String = "") -> void:
	if not _new_hit(key, hitstop_s):
		return
	_hitstop_left = maxf(_hitstop_left, hitstop_s)


## Acerto confirmado como alvo: congela, vibra, clareia; depois recua `weight` (0 leve,
## 1 médio, 2 pesado) para longe de `from_dir` e achata na direção do golpe.
func hit_as_target(hitstop_s: float, weight: int, from_dir: Vector3, key: String = "") -> void:
	var first: bool = _new_hit(key, hitstop_s)
	_hitstop_left = maxf(_hitstop_left, hitstop_s)
	_shake_px = profile.hit_shake_px.y if weight >= 2 else profile.hit_shake_px.x
	_flash_left = profile.flash_ms / 1000.0
	if not first:
		return
	_k = -1.0 if weight >= 2 else -0.75  # squash no alvo durante o hit-stop (pose de pico)
	_band = 2 if weight >= 2 else 1
	_kv = 0.0
	var away := Vector3(from_dir.x, 0, from_dir.z)
	away = away.normalized() if away.length() > 0.01 else Vector3.ZERO
	var r: float = [profile.hit_recoil_px.x, profile.hit_recoil_px.y, profile.hit_recoil_px.z][clampi(weight, 0, 2)]
	_pending_recoil = away * px(r)
	_pending_recoil_band = _band


## Pulso leve de confirmação ao coletar um item (micro-squash ~5%, volta por mola).
func pickup_pulse() -> void:
	if _death_t >= 0.0 or _hitstop_left > 0.0 or _hold:
		return
	_set_ramp(-0.62, 0.05, 1)


## Pulso de conjuração/skill (stretch breve para cima em curas, buffs, invocações e fôlego).
func cast_pulse() -> void:
	if _death_t >= 0.0 or _hitstop_left > 0.0:
		return
	_hold = false
	_set_ramp(0.85, 0.07, 1)


## O próprio Rolamento encerra o hit-stop deste personagem na hora (habilidades §3.1 r6).
func end_hitstop() -> void:
	_hitstop_left = 0.0
	_shake_px = 0.0


## Começa a morte: (hit-stop) → arremesso → queda → rebote → segura → dissolve.
func die() -> void:
	if _death_t >= 0.0:
		return
	_death_t = 0.0
	_death_wait = _hitstop_left
	_hold = false
	_strike_in = -1.0


func dying() -> bool:
	return _death_t >= 0.0 and _death_t < death_length()


## Duração da morte depois do hit-stop (s): 80 + 100 + 120 + hold + dissolve ms.
func death_length() -> float:
	return (80.0 + 100.0 + 120.0 + profile.death_hold_ms + profile.death_dissolve_ms) / 1000.0


func reset_alive() -> void:
	_death_t = -1.0
	if _sprite:
		_sprite.modulate.a = 1.0


func in_hitstop() -> bool:
	return _hitstop_left > 0.0


func _new_hit(key: String, hitstop_s: float) -> bool:
	if key == "":
		return true
	var prev: float = float(_seen_hits.get(key, -1.0))
	_seen_hits[key] = maxf(prev, hitstop_s)
	if _seen_hits.size() > 32:
		_seen_hits.erase(_seen_hits.keys()[0])
	return prev < 0.0


func _set_ramp(to: float, seconds: float, band: int) -> void:
	_ramp_from = _k
	_ramp_to = to
	_ramp_total = maxf(seconds, 0.001)
	_ramp_left = _ramp_total
	_band = band


# --- Quadro a quadro -----------------------------------------------------------------

func _process(delta: float) -> void:
	step(minf(maxf(delta, 0.0), MAX_FRAME_DELTA))


## Avança `delta` s (separado para os testes). Subpassos garantem estabilidade da mola
## mesmo em picos de delta (ex.: janela sem foco ou travamento do compositor).
func step(delta: float) -> void:
	if _sprite == null or delta < 0.0:
		return
	_t += delta
	if _death_t >= 0.0:
		_step_death(delta)
		return
	if _hitstop_left > 0.0:  # tudo congelado na pose de pico; só a vibração
		_hitstop_left -= delta
		_sprite.speed_scale = 0.0
		var shake: float = px(_shake_px) * signf(sin(TAU * profile.hit_shake_hz * _t))
		_apply(Vector3(shake, 0, 0))
		_tick_flash(delta)
		if _hitstop_left <= 0.0:
			_shake_px = 0.0
			if _pending_recoil != Vector3.ZERO:  # recuo e stretch ao começar o empurrão
				_off = _pending_recoil
				_k = 0.5
				_band = _pending_recoil_band
				_pending_recoil = Vector3.ZERO
		return
	_sprite.speed_scale = clampf(walk_factor, profile.walk_speed_scale_min, profile.walk_speed_scale_max) * _speed_jitter
	if _strike_in >= 0.0:
		_strike_in -= delta
		if _strike_in < 0.0:
			strike(_strike_dir)
	if _off_hold_left > 0.0:
		_off_hold_left -= delta
		if _off_hold_left <= 0.0:
			_off_hold_left = 0.0
			_off_target = Vector3.ZERO
	if _ramp_left > 0.0:
		_ramp_left -= delta
		var f: float = 1.0 - clampf(_ramp_left / _ramp_total, 0.0, 1.0)
		_k = lerpf(_ramp_from, _ramp_to, f)
		_kv = 0.0
		_step_off_spring(delta)
	else:
		_step_springs(delta, not _hold)
	_tick_flash(delta)
	_apply(Vector3.ZERO)


func _step_springs(delta: float, step_k: bool) -> void:
	var rem: float = delta
	var w2: float = profile.env_omega * profile.env_omega
	var damp: float = 2.0 * profile.env_zeta * profile.env_omega
	var max_off: float = maxf(maxf(profile.lunge_m, px(profile.hit_recoil_px.z)) * 2.5, 0.5)
	while rem > 0.000001:
		var dt: float = minf(rem, SPRING_MAX_STEP)
		rem -= dt
		if step_k:
			_kv += (-w2 * _k - damp * _kv) * dt
			_k += _kv * dt
		_off_v += (w2 * (_off_target - _off) - damp * _off_v) * dt
		_off += _off_v * dt
	if step_k:
		if not is_finite(_k) or not is_finite(_kv) or (absf(_k) < 0.002 and absf(_kv) < 0.01):
			_k = 0.0
			_kv = 0.0
			_band = 0
		else:
			_k = clampf(_k, -2.0, 2.0)
	_clamp_off(max_off)


func _step_off_spring(delta: float) -> void:
	var rem: float = delta
	var w2: float = profile.env_omega * profile.env_omega
	var damp: float = 2.0 * profile.env_zeta * profile.env_omega
	var max_off: float = maxf(maxf(profile.lunge_m, px(profile.hit_recoil_px.z)) * 2.5, 0.5)
	while rem > 0.000001:
		var dt: float = minf(rem, SPRING_MAX_STEP)
		rem -= dt
		_off_v += (w2 * (_off_target - _off) - damp * _off_v) * dt
		_off += _off_v * dt
	_clamp_off(max_off)


func _clamp_off(max_off: float) -> void:
	if not _off.is_finite() or not _off_v.is_finite():
		_off = _off_target
		_off_v = Vector3.ZERO
		return
	if (_off - _off_target).length_squared() < 0.000004 and _off_v.length_squared() < 0.0001:
		_off = _off_target
		_off_v = Vector3.ZERO
		return
	if _off.length() > max_off:
		_off = _off.normalized() * max_off
		_off_v = Vector3.ZERO


func _tick_flash(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		var a: float = clampf(_flash_left / (profile.flash_ms / 1000.0), 0.0, 1.0)
		var c: Color = profile.flash_color
		# clareia (soma em direção ao branco quente), nunca escurece nem avermelha
		_sprite.modulate = Color(rest_modulate.r + c.r * 0.9 * a, rest_modulate.g + c.g * 0.9 * a,
			rest_modulate.b + c.b * 0.9 * a, _sprite.modulate.a)
		if _flash_left <= 0.0:
			_sprite.modulate = Color(rest_modulate, _sprite.modulate.a)


## Escala ancorada nos pés: respiração (sustentada) + envelope, cortados na faixa.
func _apply(extra: Vector3) -> void:
	var breath: float = _px_frac(profile.breath_px) * sin(TAU * _t / profile.breath_period * _speed_jitter + _phase)
	var squash_lim: float = [profile.squash_max.x, profile.squash_max.y, profile.squash_max.z][_band]
	var stretch_lim: float = [profile.stretch_max.x, profile.stretch_max.y, profile.stretch_max.z][_band]
	var e: float = _k * (squash_lim if _k < 0.0 else stretch_lim)
	if _band == 0:
		e = 0.0
	e = clampf(e + clampf(breath, -profile.squash_max.x, profile.stretch_max.x), -profile.squash_max.z, profile.stretch_max.z)
	max_squash_seen = maxf(max_squash_seen, -e)
	max_stretch_seen = maxf(max_stretch_seen, e)
	var p: float = clampf(1.0 / sqrt(1.0 + e), profile.volume_comp_min, profile.volume_comp_max)
	_sprite.scale = Vector3(_base_scale.x * p, _base_scale.y * (1.0 + e), _base_scale.z)
	var o: Vector3 = _off + extra
	_sprite.position = Vector3(snap(o.x), snap(o.y), snap(o.z))


func _step_death(delta: float) -> void:
	if _death_wait > 0.0:  # hit-stop do golpe final primeiro
		_death_wait -= delta
		_hitstop_left = 0.0
		return
	_death_t += delta
	var ms: float = _death_t * 1000.0
	var hold_end: float = 300.0 + profile.death_hold_ms
	var y: float = 0.0
	if ms < 80.0:  # arremesso com stretch
		_k = 1.0
		_band = 2
		y = px(profile.death_toss_px) * (ms / 80.0)
	elif ms < 180.0:  # bate no chão com squash de pico
		_k = -1.0
		_band = 2
		y = px(profile.death_toss_px) * (1.0 - (ms - 80.0) / 100.0)
	elif ms < 300.0:  # um rebote de 2 px
		_k = -0.3
		_band = 2
		y = px(2.0) * sin(PI * (ms - 180.0) / 120.0)
	else:
		_k = 0.0
		_band = 0
	_off = Vector3(0, y, 0)
	_apply(Vector3.ZERO)
	if ms > hold_end:  # dissolve (alfa em degraus; Bayer no shader é pendência)
		var f: float = clampf((ms - hold_end) / profile.death_dissolve_ms, 0.0, 1.0)
		_sprite.modulate.a = 1.0 - snappedf(f, 0.25)
	if _death_t >= death_length():
		_sprite.modulate.a = 0.0
		death_finished.emit()
		_death_t = death_length() + 1.0  # para de emitir
