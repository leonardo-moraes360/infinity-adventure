extends TestCase
## Cobertura da Onda 2 (V13 "Ofício de Guerra" + V14 tipografia + HUD/Feedback F5/F6).


func test_fontes_v14_e_tema_global_carregam() -> void:
	check(UiKit.font_body() != null, "PixelOperator.ttf carregada")
	check(UiKit.font_body_bold() != null, "PixelOperator-Bold.ttf carregada")
	check(UiKit.font_title() != null, "PixelOperatorHB.ttf carregada")
	check(UiKit.font_title_medium() != null, "PixelOperator-Bold (título médio) carregada")
	for f: Font in [UiKit.font_body(), UiKit.font_body_bold(), UiKit.font_title()]:
		if f is FontFile:
			var ff := f as FontFile
			eq(ff.antialiasing, TextServer.FONT_ANTIALIASING_NONE, "fonte pixel sem antialiasing")
			eq(ff.subpixel_positioning, TextServer.SUBPIXEL_POSITIONING_DISABLED, "fonte pixel sem subpixel")
	var t: Theme = UiKit.theme()
	check(t != null and t.default_font != null, "Theme global com default_font")
	eq(t.default_font_size, UiKit.FS_CORPO, "corpo padrão 16 px (grade 1x)")
	var paper_box: StyleBox = UiKit.paper()
	if paper_box is StyleBoxTexture:
		eq((paper_box as StyleBoxTexture).axis_stretch_horizontal, StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "papel repete pixel 1:1 (TILE)")
		eq((paper_box as StyleBoxTexture).axis_stretch_vertical, StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "papel repete vertical 1:1 (TILE)")
	var flat_box: StyleBoxFlat = UiKit._flat(UiKit.COURO_900, UiKit.LATAO_500)
	check(not flat_box.anti_aliasing, "caixas flat sem anti-aliasing suave")
	check(t.has_stylebox(&"panel", &"TooltipPanel"), "TooltipPanel em papel de ofício")
	check(t.has_stylebox(&"focus", &"Button"), "Botão com aro de foco Corrente")
	check(t.has_stylebox(&"focus", &"LineEdit"), "LineEdit com foco Corrente")
	check(t.has_stylebox(&"panel", &"PopupMenu"), "PopupMenu estilizado (sem tema cru Godot)")


func test_pecas_v13_e_barras_novas_carregam() -> void:
	for f: String in [
		"kit_painel.png", "kit_papel.png", "kit_titulo.png",
		"kit_slot.png", "kit_slot_equip.png",
		"kit_botao.png", "kit_botao_pri.png", "kit_botao_perigo.png",
		"ic_cadeado.png", "ic_quebrado.png", "ic_aviso.png", "ic_clima.png",
	]:
		check(ResourceLoader.exists(UiKit.ART + f), "existe " + f)
	for kind: String in ["vida", "mana", "estamina", "xp", "fantasma", "peso", "peso_pesado", "peso_travado"]:
		check(not Hud._art_bar_styles(kind).is_empty(), "barra_%s carrega" % kind)


func test_hud_sem_graca_vida_baixa_e_clima() -> void:
	var hud := Hud.new()
	tree.root.add_child(hud)
	var st: Dictionary = {
		"class_id": 0, "level": 7, "graca": false,
		"hp": 100, "max_hp": 100, "mana": 0, "max_mana": 0,
		"stamina": 50, "max_stamina": 60, "xp": 40, "xp_next": 100,
		"carga": 75, "max_carga": 100, "exposicao": 64, "queimado": false,
		"missoes": ["Rastro da Corrente (3/5)"], "status": 0,
	}
	hud.update_state(st)
	check(hud._sem_graca_box.visible, "mostradores Sem Graça visíveis")
	eq(hud._level_label.text, "7", "medalhão mostra nível 7")
	check(hud._quest_panel.visible, "rastreador de papel visível com missão")
	check(not hud._hp_low_active, "vida cheia sem aviso")
	# F6: queda abaixo de 25% liga aviso; 28% mantém (histerese); 35% desliga
	st["hp"] = 20
	hud.update_state(st)
	check(hud._hp_low_active and hud._hp_warn_icon.visible, "vida <25% liga aviso")
	st["hp"] = 28
	hud.update_state(st)
	check(hud._hp_low_active, "histerese mantém aviso em 28%")
	st["hp"] = 35
	hud.update_state(st)
	check(not hud._hp_low_active, "acima de 30% desliga aviso")
	# Com Graça oculta Carga/Exposição
	st["graca"] = true
	hud.update_state(st)
	check(not hud._sem_graca_box.visible, "Com Graça oculta mostradores Sem Graça")
	# Plaquinha de clima V12
	hud.set_weather({"estado": "neblina", "texto": "Neblina: visão reduzida.", "proximo": ""})
	check(hud._weather_panel.visible and hud._weather_stamp.visible, "neblina acende carimbo EFEITO")
	hud.set_weather({"estado": "limpo", "texto": "Limpo.", "proximo": ""})
	check(not hud._weather_stamp.visible, "limpo não mostra carimbo EFEITO")
	hud.queue_free()


func test_skill_bar_varredura_de_recarga() -> void:
	var hud := Hud.new()
	tree.root.add_child(hud)
	var view := SkillBarView.new(hud.skill_slots)
	view.update({"bar": ["centelha", "", "", ""], "skill_cd": {"centelha": 2.4}}, false)
	check(view._sweeps[0].visible and view._cd_bars[0].visible, "varredura e rodapé ativos na recarga")
	eq(view._cds[0].text, "2.4", "mostra segundos no rodapé")
	view.update({"bar": ["centelha", "", "", ""], "skill_cd": {}}, false)
	check(not view._sweeps[0].visible and view._cds[0].text == "", "limpa varredura quando pronto")
	hud.queue_free()
