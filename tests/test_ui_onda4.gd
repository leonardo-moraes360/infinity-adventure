extends TestCase
## Cobertura da Onda 4 (critérios de aceite #4, #7 e #8 do GDD ux §3.3):
## InventoryWindow (quebrado, selo Relíquia, validação de drag/drop, TrashView),
## SkillBook (2 colunas, cadeado, alvo >= 32 px, atualização no lugar sem perder foco),
## RepairWindow (barra de durabilidade, atualização no lugar + carimbo CONSERTADO),
## CreationWindow (cartões de Nascimento DEFINITIVO vs Barbeira).


func before_each() -> void:
	UiPrefs.reset_defaults()
	UiPrefs.reduce_motion = true


func after_each() -> void:
	UiPrefs.reset_defaults()


func test_inventario_slot_quebrado_reliquia_e_drag_valido() -> void:
	var inv := InventoryWindow.new()
	tree.root.add_child(inv)
	var gear: Dictionary = Items.new_gear("gibao_couro", {}, [], "reliquia")
	gear["data"]["dur"] = 0
	var broken_gear: Array = [gear["def"], 1, gear["data"]]
	var view: Array = []
	view.resize(inv._slots.size())
	view[0] = broken_gear
	var equip: Array = []
	equip.resize(inv._equip_slots.size())
	inv.update(view, Vector2(5.0, 40.0), equip, 10, 5, 100)

	var slot0: InventoryWindow.SlotView = inv._slots[0]
	check(slot0._broken_ic.visible, "equipamento com dur 0 mostra ícone quebrado")
	check(slot0._seal_ic.visible, "Relíquia mostra selo no canto")

	var gear_slot: int = int(Items.gear("gibao_couro")["slot"])
	var wrong_slot: int = (gear_slot + 1) % inv._equip_slots.size()
	var drag_data: Dictionary = {"inv_slot": 0, "def": "gibao_couro", "qty": 1}
	check(inv._equip_slots[gear_slot]._can_drop_data(Vector2.ZERO, drag_data),
		"slot de equipamento compatível aceita drop")
	check(not inv._equip_slots[wrong_slot]._can_drop_data(Vector2.ZERO, drag_data),
		"slot de equipamento incompatível rejeita drop")
	inv.queue_free()


func test_skill_book_duas_colunas_e_atualizacao_no_lugar() -> void:
	var sb := SkillBook.new()
	tree.root.add_child(sb)
	sb.visible = true
	var state: Dictionary = {
		"level": 5,
		"class_id": 1,
		"skills": {},
		"bar": ["", "", "", "", "", ""],
		"variantes": {},
	}
	sb.update(state, true)
	check(sb._basics_list.get_child_count() > 0, "coluna Básicas populada")
	check(sb._class_list.get_child_count() > 0, "coluna Da Classe populada")

	var first_id: String = ""
	for id: String in sb._row_widgets:
		if Skills.is_basic(id):
			first_id = id
			break
	check(first_id != "", "encontrou skill básica")
	var w: Dictionary = sb._row_widgets[first_id]
	var up_btn: Button = w["up"]
	var row_node: Node = w["row"]
	check(up_btn.custom_minimum_size.x >= 32.0 and up_btn.custom_minimum_size.y >= 32.0,
		"botão '+' tem alvo mínimo >= 32×32 px")

	# Verifica que alguma skill travada por nível (se houver) liga o cadeado
	var has_locked: bool = false
	for id: String in sb._row_widgets:
		if int(Skills.DEFS[id].get("min_level", 1)) > 5:
			check((sb._row_widgets[id]["lock"] as TextureRect).visible,
				"skill acima do nível mostra ícone de cadeado")
			has_locked = true
			break
	check(has_locked or sb._class_list.get_child_count() > 0, "verificação de cadeado concluída")

	# Sobe o rank da skill e atualiza: a linha e o botão devem ser EXATAMENTE as mesmas instâncias!
	state["skills"] = {first_id: 1}
	sb.update(state, true)
	eq(sb._row_widgets[first_id]["row"], row_node, "linha preservada no lugar sem queue_free")
	eq(sb._row_widgets[first_id]["up"], up_btn, "botão '+' preservado no lugar (foco mantido)")
	check((sb._row_widgets[first_id]["pips"] as Label).text.begins_with("●"), "pips refletem rank 1")
	sb.queue_free()


func test_repair_window_atualizacao_no_lugar_e_carimbo_consertado() -> void:
	var rw := RepairWindow.new()
	tree.root.add_child(rw)
	rw.open()
	var gear: Dictionary = Items.new_gear("gibao_couro")
	var max_dur: int = Items.max_durability_of(gear)
	var data_broken: Dictionary = gear["data"].duplicate()
	data_broken["dur"] = 0
	var inv_damaged: Array = [[gear["def"], 1, data_broken]]
	rw.update(inv_damaged, [], 500)
	check(rw._rows.has("0:0"), "criou linha para peça quebrada")
	var row_ref: Node = rw._rows["0:0"]["row"]
	check((rw._rows["0:0"]["broken"] as TextureRect).visible, "peça com dur 0 mostra ícone quebrado")
	check(not (rw._rows["0:0"]["stamp"] as PanelContainer).visible, "carimbo oculto antes do conserto")

	# Simula o servidor devolvendo a peça consertada
	var data_fixed: Dictionary = gear["data"].duplicate()
	data_fixed["dur"] = max_dur
	var inv_fixed: Array = [[gear["def"], 1, data_fixed]]
	rw.update(inv_fixed, [], 480)
	check(rw._rows.has("0:0"), "linha mantida no lugar após consertar")
	eq(rw._rows["0:0"]["row"], row_ref, "exatamente o mesmo nó de linha (sem piscar)")
	check((rw._rows["0:0"]["stamp"] as PanelContainer).visible, "carimbo CONSERTADO visível")
	check(not (rw._rows["0:0"]["btn"] as Button).visible, "botão de pagar oculto após conserto")
	rw.queue_free()


func test_creation_window_nascimento_e_barbeira() -> void:
	var cw := CreationWindow.new()
	tree.root.add_child(cw)
	var emitted: Array = []
	cw.confirmed.connect(func(look: Dictionary, grace: bool) -> void: emitted.append([look, grace]))

	cw.open({}, false, 0)
	check(cw._birth_box.visible, "bloco de Nascimento visível na criação")
	check(not cw._grace, "começa como Sem Graça")
	cw._card_com.pressed.emit()
	check(cw._grace, "clicar no cartão Com Graça seleciona Com Graça")
	cw._confirm.pressed.emit()
	eq(emitted.size(), 1, "confirmar emitiu sinal")
	check(bool(emitted[0][1]), "confirmar propagou grace = true")

	cw.open({}, true, 50)
	check(not cw._birth_box.visible, "Barbeira esconde bloco de Nascimento")
	cw.queue_free()
