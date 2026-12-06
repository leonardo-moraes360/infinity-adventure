class_name CraftWindow
extends PanelContainer
## Janela de ofício na estação (oficios §3.3; janela de papel V13): receitas que o nível permite
## e, em cinza com o motivo, as que ainda não; insumos tem/precisa, tempo, taxa e XP; Fazer 1 e
## Fazer 5; plantas do núcleo de alquimia que servem; desmontar na forja. O servidor decide
## tudo (Player.rpc_station); aqui só se mostra e se pede.

signal craft_requested(id: String, n: int, core: Array)
signal dismantle_requested(slot: int, confirm: bool)

## Quantas unidades o segundo botão faz.
const BATCH: int = 5

var _title: Label
var _info: Label
var _list: VBoxContainer
var _core_pick: Dictionary = {}  # receita -> planta escolhida para o núcleo
var _confirm_slot: int = -1


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(720, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var head: PanelContainer = UiKit.title_label("Ofício")
	box.add_child(head)
	_title = head.find_children("*", "Label", true, false)[0] as Label
	_info = Label.new()
	_info.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO)
	box.add_child(_info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var close := Button.new()
	close.text = "Fechar (Esc)"
	close.pressed.connect(close_window)
	UiKit.style_button(close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(close)
	box.add_child(row)


func close_window() -> void:
	if not visible:
		return
	Sfx.play(&"ui_fechar")
	UiAnim.fechar(self)


## Mostra a vista que o servidor mandou ({} = longe de estação: fecha).
func show_view(view: Dictionary) -> void:
	if view.is_empty():
		visible = false
		return
	var opening: bool = not visible
	if opening:
		Sfx.play(&"ui_abrir")
		UiAnim.abrir(self)
	_title.text = String(view.get("nome", "Ofício"))
	var fee: int = int(view.get("taxa", 0))
	_info.text = "Ouro: %d%s" % [int(view.get("ouro", 0)), " · taxa da estação: %d por produção" % fee if fee > 0 else ""]
	for c: Node in _list.get_children():
		c.queue_free()
	for r: Dictionary in view.get("receitas", []):
		_list.add_child(_recipe_row(r))
	var parts: Array = view.get("desmontar", [])
	if not parts.is_empty():
		var h := Label.new()
		h.text = "Desmontar (o feitio se perde)"
		h.add_theme_color_override(&"font_color", UiKit.TEXT_GOLD)
		_list.add_child(h)
		for p: Array in parts:
			_list.add_child(_dismantle_row(p))


func _recipe_row(r: Dictionary) -> Control:
	var card := VBoxContainer.new()
	card.add_theme_constant_override(&"separation", 4)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override(&"separation", 6)
	var prod: String = String(r["produto"])
	head_row.add_child(UiKit.item_icon(prod, 24))
	var head := Label.new()
	var gray: bool = bool(r.get("cinza", false))
	head.text = "%s  ·  %s %d  ·  %.0f s  ·  +%d XP" % [Items.display_name(prod),
		Crafts.NAMES.get(String(r["oficio"]), r["oficio"]), int(r["nivel"]), float(r["t"]), int(r["xp"])]
	head.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO if gray else UiKit.TEXT_GOLD)
	head_row.add_child(head)
	card.add_child(head_row)
	var need: PackedStringArray = []
	for ins: Array in r.get("insumos", []):
		need.append("%s %d/%d" % [Items.display_name(String(ins[0])), mini(int(ins[1]), int(ins[2])), int(ins[2])])
	var core: Dictionary = r.get("nucleo", {})
	if not core.is_empty():
		need.append("núcleo: %d de %s" % [int(core["qtd"]), String(core["qualidade"]).capitalize()])
	var line := Label.new()
	line.text = ", ".join(need) if not gray else "%s  (%s)" % [", ".join(need), String(r.get("motivo", ""))]
	line.add_theme_color_override(&"font_color", UiKit.TEXTO_MUDO if gray else UiKit.TEXT_LIGHT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(660, 0)
	card.add_child(line)
	if gray:
		return card
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	var id: String = String(r["id"])
	if not core.is_empty():  # só as plantas da qualidade certa aparecem (oficios §5)
		var pick := OptionButton.new()
		pick.add_item("Qualquer planta")
		for o: Array in core.get("opcoes", []):
			pick.add_item("%s (%d)" % [Items.display_name(String(o[0])), int(o[1])])
		var opts: Array = core.get("opcoes", [])
		pick.item_selected.connect(func(i: int) -> void:
			_core_pick[id] = String(opts[i - 1][0]) if i > 0 else "")
		buttons.add_child(pick)
	for n: int in [1, BATCH]:
		var b := Button.new()
		b.text = "Fazer %d" % n
		b.disabled = not bool(r.get("pode", false))
		b.pressed.connect(func() -> void:
			Sfx.play(&"ui_clique")
			var chosen: String = String(_core_pick.get(id, ""))
			craft_requested.emit(id, n, [chosen] if chosen != "" else []))
		UiKit.style_button(b, &"primary" if n == 1 else &"normal")
		buttons.add_child(b)
	card.add_child(buttons)
	return card


func _dismantle_row(p: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var name := Label.new()
	name.text = "%s → %s" % [String(p[1]), ", ".join(PackedStringArray(p[2]))]
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var b := Button.new()
	var slot: int = int(p[0])
	var confirming: bool = _confirm_slot == slot
	b.text = "Confirmar" if confirming else "Desmontar"
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_clique")
		var again: bool = _confirm_slot == slot  # Relíquia pede a segunda confirmação no servidor
		_confirm_slot = slot
		dismantle_requested.emit(slot, again))
	UiKit.style_button(b, &"danger" if confirming else &"normal")
	row.add_child(b)
	return row
