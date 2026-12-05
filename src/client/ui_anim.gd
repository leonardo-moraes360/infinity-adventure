class_name UiAnim
extends RefCounted
## Ajudante de movimento em estilo cartum (ux/interface-e-componentes §3.1, V9).
##
## Regras:
## - Só molduras, ícones e slots amassam e esticam (`apertar`); texto NUNCA deforma (escala sempre uniforme).
## - Um tween ativo por controle: abrir durante fechamento cancela o anterior sem piscar.
## - Com `UiPrefs.reduce_motion`, escalas, amassa-estica, batidas, subidas e tremores viram só alfa.

const T_HOVER: float = 0.08
const T_PRESS_DOWN: float = 0.05
const T_PRESS_UP: float = 0.14
const T_ABRIR: float = 0.18
const T_FECHAR: float = 0.10
const T_BALAO: float = 0.16
const T_BATIDA: float = 0.14
const T_NUMERO: float = 0.25
const T_PULSO: float = 0.60
const T_TREMOR: float = 0.20

const META_TWEEN: StringName = &"_ui_anim_tween"
const META_BASE_POS: StringName = &"_ui_anim_base_pos"


static func _kill_prev(c: Control) -> void:
	if c.has_meta(META_TWEEN):
		var old: Variant = c.get_meta(META_TWEEN)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		c.remove_meta(META_TWEEN)


static func _center_pivot(c: Control) -> void:
	if c.size.x > 0.0 and c.size.y > 0.0:
		c.pivot_offset = c.size * 0.5


## Abre uma janela: antecipação curta + escala uniforme 0,90→1,04→1 + subida 12 px (ou só alfa se reduce_motion).
static func abrir(c: Control) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	c.visible = true
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	if UiPrefs.reduce_motion:
		c.scale = Vector2.ONE
		c.modulate.a = 0.0
		tw.tween_property(c, "modulate:a", 1.0, T_ABRIR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		return tw
	c.modulate.a = 0.0
	c.scale = Vector2(0.96, 0.96)
	# Antecipação (0,03 s) -> entrada expressiva com sobra uniforme (texto nunca deforma x != y)
	tw.tween_property(c, "scale", Vector2(0.90, 0.90), 0.03)
	tw.set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, T_ABRIR * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, T_ABRIR - 0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


## Fecha uma janela em 0,10 s sem sobra (ou só alfa se reduce_motion).
static func fechar(c: Control, on_done: Callable = Callable()) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	if not c.visible:
		if on_done.is_valid():
			on_done.call()
		return null
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	if UiPrefs.reduce_motion:
		tw.tween_property(c, "modulate:a", 0.0, T_FECHAR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tw.set_parallel(true)
		tw.tween_property(c, "modulate:a", 0.0, T_FECHAR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "scale", Vector2(0.94, 0.94), T_FECHAR).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.set_parallel(false)
	tw.tween_callback(func() -> void:
		if is_instance_valid(c):
			c.visible = false
			c.modulate.a = 1.0
			c.scale = Vector2.ONE
		if on_done.is_valid():
			on_done.call())
	return tw


## Amassa e estica de clique/slot (usar só em molduras/ícones/slots sem deformar texto).
static func apertar(c: Control) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	if UiPrefs.reduce_motion:
		c.scale = Vector2.ONE
		return null
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	tw.tween_property(c, "scale", Vector2(1.06, 0.90), T_PRESS_DOWN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2(0.98, 1.04), T_PRESS_UP * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, T_PRESS_UP * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tw


## Batida de carimbo ou mudança de clima (1,4 → 0,92 → 1,0 em 0,14 s; só alfa em reduce_motion).
static func batida(c: Control) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	_center_pivot(c)
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	if UiPrefs.reduce_motion:
		c.scale = Vector2.ONE
		c.modulate.a = 0.0
		tw.tween_property(c, "modulate:a", 1.0, T_BATIDA)
		return tw
	c.scale = Vector2(1.35, 1.35)
	c.modulate.a = 0.2
	tw.set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, T_BATIDA * 0.4)
	tw.tween_property(c, "scale", Vector2(0.92, 0.92), T_BATIDA * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_property(c, "scale", Vector2.ONE, T_BATIDA * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


## Tremor horizontal de recusa ("não pode": 3 oscilações amortecidas em 0,20 s).
static func tremer(c: Control) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	if UiPrefs.reduce_motion:
		return null
	var base: Vector2 = c.get_meta(META_BASE_POS) if c.has_meta(META_BASE_POS) else c.position
	c.set_meta(META_BASE_POS, base)
	var step: float = T_TREMOR / 6.0
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	for dx: float in [6.0, -5.0, 4.0, -3.0, 1.5, 0.0]:
		tw.tween_property(c, "position:x", base.x + dx, step)
	tw.tween_callback(func() -> void:
		if is_instance_valid(c):
			c.position.x = base.x
			c.remove_meta(META_BASE_POS))
	return tw


## Pulso único de realce ("pronto" / "novo").
static func pulsar(c: Control) -> Tween:
	if c == null or not is_instance_valid(c):
		return null
	UiPrefs.ensure_loaded()
	_kill_prev(c)
	var tw: Tween = c.create_tween()
	c.set_meta(META_TWEEN, tw)
	if UiPrefs.reduce_motion:
		c.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return tw
	tw.tween_property(c, "modulate", Color(1.18, 1.25, 1.24, 1.0), T_PULSO * 0.4)
	tw.tween_property(c, "modulate", Color.WHITE, T_PULSO * 0.6)
	return tw


## Contador animado de número (ouro, XP, objetivo) em 0,25 s.
static func contar(label: Label, de: int, para: int, prefixo: String = "", sufixo: String = "") -> Tween:
	if label == null or not is_instance_valid(label):
		return null
	UiPrefs.ensure_loaded()
	if UiPrefs.reduce_motion or de == para:
		label.text = "%s%d%s" % [prefixo, para, sufixo]
		return null
	var tw: Tween = label.create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(label):
			label.text = "%s%d%s" % [prefixo, roundi(v), sufixo], float(de), float(para), T_NUMERO)
	return tw
