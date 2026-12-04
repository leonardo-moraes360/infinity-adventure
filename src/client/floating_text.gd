class_name FloatingText
extends Label3D
## Texto flutuante por tipo (ux/interface-e-componentes §3.3, F2, F3, §5): dano causado,
## dano recebido, Brecha/Trinca, cura, errou. Cores, tamanhos e tempos vêm do UiKit.
## Número de dano só nasce de acerto confirmado (CombatFeed); "errou" vem do cue de erro.

enum Kind { DANO, RECEBIDO, FORTE, CURA, ERROU, RESISTE }

## Números vivos, do mais velho ao mais novo (limite FLOAT_MAX_ALIVE).
static var _alive: Array = []
## Empilhamento por alvo (instance id): {t: s do primeiro, n, sum, labels}.
static var _stacks: Dictionary = {}


## F2: tamanho pelo peso do golpe no alvo; Brecha/Trinca ×1,3.
static func size_for(damage: float, max_hp: float, strong: bool = false) -> float:
	var fs: float = UiKit.FLOAT_FS_BASE * (1.0 + UiKit.FLOAT_FS_GAIN * clampf(damage / maxf(max_hp, 1.0), 0.0, 1.0))
	return fs * UiKit.FLOAT_STRONG_MULT if strong else fs


## F3: deslocamento do n-ésimo número (1, 2, ...) no mesmo alvo: (lado, altura) em m.
static func stack_offset(n: int) -> Vector2:
	var side: float = UiKit.FLOAT_STACK_SIDE * (1.0 if n % 2 == 1 else -1.0)
	return Vector2(side, n * UiKit.FLOAT_STACK_STEP)


## F3: registra um número no alvo no instante `now` (s). Devolve {n, merge, sum}: `merge`
## quando passa de FLOAT_STACK_MAX e todos viram um só "−N".
static func stack_push(key: int, value: int, now: float) -> Dictionary:
	var st: Dictionary = _stacks.get(key, {})
	if st.is_empty() or now - float(st["t"]) > UiKit.FLOAT_STACK_WINDOW:
		st = {"t": now, "n": 0, "sum": 0, "labels": []}
		_stacks[key] = st
	st["n"] = int(st["n"]) + 1
	st["sum"] = int(st["sum"]) + value
	return {"n": st["n"], "merge": int(st["n"]) > UiKit.FLOAT_STACK_MAX, "sum": st["sum"]}


static func reset_stacks() -> void:
	_stacks.clear()


## Cor de cada tipo (tokens; nunca rar_reliquia).
static func color_of(kind: Kind) -> Color:
	match kind:
		Kind.RECEBIDO:
			return UiKit.VIDA
		Kind.CURA:
			return UiKit.ESTAMINA
		Kind.ERROU, Kind.RESISTE:
			return UiKit.TEXTO_MUDO
		Kind.FORTE:
			return UiKit.TEXT_GOLD
	return UiKit.LATAO_300


## Texto de cada tipo.
static func text_of(kind: Kind, value: int) -> String:
	match kind:
		Kind.CURA:
			return "+%d" % value
		Kind.ERROU:
			return "errou"
		Kind.RESISTE:
			return "Resiste"
		Kind.FORTE:
			return "-%d!" % value
	return "-%d" % value


## Mostra um número sobre `owner_node` (ou solto em `at` sob `parent`, se o nó não existe).
static func pop(kind: Kind, value: int, max_hp: float, owner_node: Node3D, parent: Node = null, at: Vector3 = Vector3.ZERO) -> void:
	var base_parent: Node = owner_node.get_parent() if owner_node else parent
	var base_pos: Vector3 = owner_node.position if owner_node else at
	if base_parent == null:
		return
	var key: int = owner_node.get_instance_id() if owner_node else hash(Vector3i(at.round()))
	var now: float = Time.get_ticks_msec() / 1000.0
	var fs: float = size_for(value, max_hp, kind == Kind.FORTE)
	var text: String = text_of(kind, value)
	var off: Vector2 = Vector2.ZERO
	if kind != Kind.ERROU and kind != Kind.CURA and kind != Kind.RESISTE:
		var st: Dictionary = stack_push(key, value, now)
		var stack: Dictionary = _stacks[key]
		if st["merge"]:  # passou de 4: funde todos num "−N"
			for old: Variant in stack["labels"]:
				if is_instance_valid(old):
					(old as Node).queue_free()
			stack["labels"] = []
			text = "-%d" % int(st["sum"])
			fs = size_for(int(st["sum"]), max_hp, kind == Kind.FORTE)
		else:
			off = stack_offset(int(st["n"]))
	var label: FloatingText = _make(text, color_of(kind), fs)
	label.position = base_pos + Vector3(off.x, UiKit.FLOAT_HEIGHT + off.y, 0)
	base_parent.add_child(label)
	if _stacks.has(key):
		(_stacks[key]["labels"] as Array).append(label)
	_track(label)
	_animate(label, off.x)


## Compatível com o caminho antigo (texto pronto e cor): usa o tipo DANO com o tamanho base.
static func spawn(owner_node: Node3D, text: String, color: Color) -> void:
	var label: FloatingText = _make(text, color, UiKit.FLOAT_FS_BASE)
	label.position = owner_node.position + Vector3(0, UiKit.FLOAT_HEIGHT, 0)
	owner_node.get_parent().add_child(label)
	_track(label)
	_animate(label, 0.0)


static func _make(text: String, color: Color, fs: float) -> FloatingText:
	var label := FloatingText.new()
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = UiKit.FLOAT_PIXEL
	label.font_size = roundi(fs)
	label.outline_size = UiKit.FLOAT_OUTLINE
	return label


## Limite de vivos: os mais velhos somem primeiro (ux §5).
static func _track(label: FloatingText) -> void:
	_alive = _alive.filter(func(l: Variant) -> bool: return is_instance_valid(l) and not (l as Node).is_queued_for_deletion())
	_alive.append(label)
	while _alive.size() > UiKit.FLOAT_MAX_ALIVE:
		var old: Node = _alive.pop_front()
		old.queue_free()


static func alive_count() -> int:
	_alive = _alive.filter(func(l: Variant) -> bool: return is_instance_valid(l) and not (l as Node).is_queued_for_deletion())
	return _alive.size()


## Estalo (1,25 → 1 em 0,08 s), sobe sem balançar, leve arco para o lado, some.
static func _animate(label: FloatingText, side: float) -> void:
	label.scale = Vector3.ONE * UiKit.FLOAT_POP_SCALE
	var tw: Tween = label.create_tween()
	tw.tween_property(label, "scale", Vector3.ONE, UiKit.FLOAT_POP_TIME)
	var rise: Tween = label.create_tween().set_parallel(true)
	rise.tween_property(label, "position:y", label.position.y + UiKit.FLOAT_RISE, UiKit.FLOAT_LIFE) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	rise.tween_property(label, "position:x", label.position.x + (UiKit.FLOAT_ARC if side >= 0.0 else -UiKit.FLOAT_ARC),
		UiKit.FLOAT_LIFE)
	rise.tween_property(label, "modulate:a", 0.0, UiKit.FLOAT_LIFE).set_delay(UiKit.FLOAT_FADE_DELAY)
	rise.chain().tween_callback(label.queue_free)
