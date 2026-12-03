class_name SkillBarView
extends RefCounted
## Mostra a barra de skills (D8) nos slots Q/E/R/F do HUD (Hud.skill_slots, visual da arte).
## Só põe o ícone (ou as iniciais) como primeiro filho de cada slot e escurece na recarga.
## Com Shift apertado mostra a segunda página (slots 5 a 8).

var _slots: Array[PanelContainer] = []
var _icons: Array[TextureRect] = []
var _names: Array[Label] = []
var _cds: Array[Label] = []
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
		var name := Label.new()  # sem ícone ainda: iniciais
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.add_theme_font_size_override(&"font_size", 15)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(name)
		panel.move_child(name, 1)
		_names.append(name)
		var cd := Label.new()
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cd.add_theme_font_size_override(&"font_size", 12)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(cd)
		_cds.append(cd)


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
		_cds[i].text = String.num(cd, 1) if cd > 0.0 else ""
		_slots[i].modulate = Color(1, 1, 1, 0.45) if cd > 0.0 else Color.WHITE
		_slots[i].tooltip_text = "%s%s" % [Skills.display_name(id), " (Shift)" if shift else ""] if id != "" \
			else "Vazio: ponha uma skill pelo livro de skills (K)."


static func _initials(name: String) -> String:
	var out: String = ""
	for p: String in name.split(" ", false):
		if p.length() > 2:
			out += p[0].to_upper()
	return out.substr(0, 2)
