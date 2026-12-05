class_name SkillBarView
extends RefCounted
## Mostra a barra de skills (D8) nos slots Q/E/R/F do HUD (Hud.skill_slots, visual V13).
## Recarga usa varredura vertical escura + contador no rodapé (sem cobrir o ícone/iniciais);
## ao terminar a recarga, dispara pulso curto em Corrente (#7ef0e0).

var _slots: Array[PanelContainer] = []
var _icons: Array[TextureRect] = []
var _names: Array[Label] = []
var _sweeps: Array[ColorRect] = []
var _cd_bars: Array[ColorRect] = []
var _cds: Array[Label] = []
var _ready_rings: Array[Panel] = []
var _prev_cd: Array[float] = []
var _max_cd: Array[float] = []
var _last: String = ""


func _init(slots: Array[PanelContainer]) -> void:
	_slots = slots
	for panel: PanelContainer in slots:
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)
		panel.move_child(icon, 0)
		_icons.append(icon)

		var name := Label.new()
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.add_theme_font_size_override(&"font_size", UiKit.FS_CORPO)
		name.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(name)
		panel.move_child(name, 1)
		_names.append(name)

		# Overlay de varredura escura + rodapé dedicado de recarga
		var overlay := Control.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.z_index = 1
		panel.add_child(overlay)

		var sweep := ColorRect.new()
		sweep.color = Color(0.09, 0.06, 0.06, 0.68)
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sweep.visible = false
		overlay.add_child(sweep)
		_sweeps.append(sweep)

		var cd_bar := ColorRect.new()
		cd_bar.color = Color(0.16, 0.11, 0.09, 0.92)
		cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_bar.visible = false
		overlay.add_child(cd_bar)
		_cd_bars.append(cd_bar)

		var cd := Label.new()
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cd.add_theme_font_size_override(&"font_size", UiKit.FS_LEGENDA)
		cd.add_theme_color_override(&"font_color", UiKit.TEXT_LIGHT)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd.z_index = 2
		panel.add_child(cd)
		_cds.append(cd)

		# Aro de pulso "Pronto!" em Corrente (#7ef0e0)
		var ring := Panel.new()
		ring.add_theme_stylebox_override(&"panel", UiKit.focus_box(Color(0.49, 0.94, 0.88, 0.14), 0.0))
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.modulate.a = 0.0
		ring.z_index = 3
		panel.add_child(ring)
		_ready_rings.append(ring)

		_prev_cd.append(0.0)
		_max_cd.append(1.0)


## state = Player.state do jogador local; shift = página 2.
func update(state: Dictionary, shift: bool) -> void:
	var bar: Array = state.get("bar", [])
	var cds: Dictionary = state.get("skill_cd", {})
	var key: String = "%s|%s|%s" % [bar, cds, shift]
	if key == _last:
		return
	_last = key
	var offset: int = 4 if shift else 0
	for i: int in _slots.size():
		var id: String = str(bar[i + offset]) if i + offset < bar.size() else ""
		var tex: Texture2D = Skills.icon(id) if id != "" else null
		_icons[i].texture = tex
		_names[i].text = _initials(Skills.display_name(id)) if id != "" and tex == null else ""
		var cd: float = float(cds.get(id, 0.0))
		var was_cd: float = _prev_cd[i]
		if cd > _max_cd[i] or (was_cd <= 0.0 and cd > 0.0):
			_max_cd[i] = maxf(0.1, cd)
		_prev_cd[i] = cd
		var on_cd: bool = cd > 0.0
		_sweeps[i].visible = on_cd
		_cd_bars[i].visible = on_cd
		if on_cd:
			var frac: float = clampf(cd / maxf(0.1, _max_cd[i]), 0.0, 1.0)
			var inner_w: float = maxf(40.0, _slots[i].size.x - 8.0)
			var inner_h: float = maxf(40.0, _slots[i].size.y - 8.0)
			_sweeps[i].position = Vector2.ZERO
			_sweeps[i].size = Vector2(inner_w, inner_h * frac)
			_cd_bars[i].position = Vector2(0, inner_h - 16.0)
			_cd_bars[i].size = Vector2(inner_w, 16.0)
			_cds[i].text = "%ds" % ceili(cd) if cd >= 3.0 else String.num(cd, 1)
		else:
			_cds[i].text = ""
			if was_cd > 0.0 and id != "":
				_pulse_ready(i)
		_slots[i].tooltip_text = "%s%s" % [Skills.display_name(id), " (Shift)" if shift else ""] if id != "" \
			else "Vazio: ponha uma skill pelo livro de skills (K)."


func _pulse_ready(i: int) -> void:
	var ring: Panel = _ready_rings[i]
	if not is_instance_valid(ring):
		return
	ring.modulate.a = 1.0
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "modulate:a", 0.0, UiKit.T_PULSO).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _initials(name: String) -> String:
	var out: String = ""
	for p: String in name.split(" ", false):
		if p.length() > 2:
			out += p[0].to_upper()
	return out.substr(0, 2)
