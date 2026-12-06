extends TestCase
## Cobertura da infra de retratos (RET-03 + Mestre de Classes) e polimento V13/UiAnim
## das janelas secundárias (BoardWindow, JournalWindow, PetPanel, ShopWindow, CraftWindow,
## ChestWindow, BuildWindow).


func before_each() -> void:
	UiPrefs.reset_defaults()
	UiPrefs.reduce_motion = true


func after_each() -> void:
	UiPrefs.reset_defaults()


func test_retrato_silhueta_ret03_e_mestre_de_classes() -> void:
	var sil: Texture2D = NpcDialog.portrait("npc_inexistente_para_teste")
	check(sil != null, "silhueta RET-03 carrega")
	eq(sil.get_width(), 96, "largura 96 px")
	eq(sil.get_height(), 96, "altura 96 px")
	var hud := Hud.new()
	tree.root.add_child(hud)
	var portrait_node: TextureRect = hud.dialog.find_child("MestrePortrait", true, false) as TextureRect
	check(portrait_node != null, "Mestre de Classes tem moldura de retrato")
	check(portrait_node.texture != null, "retrato do Mestre carregado")
	check(portrait_node.texture != sil, "Mestre de Classes usa retrato definitivo (não silhueta)")
	eq(portrait_node.custom_minimum_size, Vector2(96, 96), "moldura 96×96")
	hud.queue_free()


func test_retratos_definitivos_todos_os_15_npcs() -> void:
	var sil: Texture2D = NpcDialog.portrait("npc_inexistente_para_teste")
	var npcs: Array[String] = [
		"ferreiro", "curandeira", "mestre_de_classes",
		"mercador", "barbeira", "carpinteiro", "pescador", "herbolaria", "guarda",
		"coveiro", "camponesa", "viuva", "crianca", "passante", "bruxa",
	]
	var vistos: Dictionary = {}
	for kind: String in npcs:
		var tex: Texture2D = NpcDialog.portrait(kind)
		check(tex != null, "retrato carrega: " + kind)
		check(tex != sil, "retrato definitivo (não fallback): " + kind)
		eq(tex.get_width(), 96, "largura 96 px: " + kind)
		eq(tex.get_height(), 96, "altura 96 px: " + kind)
		check(not vistos.has(tex), "textura distinta: " + kind)
		vistos[tex] = kind


func test_retratos_rendicao_ret02_e_cursores_ui27() -> void:
	var sil: Texture2D = NpcDialog.portrait("npc_inexistente_para_teste")
	var esp: Texture2D = NpcDialog.portrait("rendido:espinho")
	var gob: Texture2D = NpcDialog.portrait("rendido:goblins")
	var gob_sg: Texture2D = NpcDialog.portrait("rendido:goblin")
	var orc: Texture2D = NpcDialog.portrait("rendido:orcs")
	check(esp != null and esp != sil and esp.get_size() == Vector2(96, 96), "RET-02 espinho 96×96")
	check(gob != null and gob != sil and gob.get_size() == Vector2(96, 96), "RET-02 goblins 96×96")
	eq(gob_sg, gob, "alias singular rendido:goblin resolve para rendido_goblins")
	check(orc != null and orc.get_size() == Vector2(96, 96), "rendido:orcs carrega sem erro (fallback RET-03)")
	for f: String in ["cursor_padrao.png", "cursor_interacao.png"]:
		check(ResourceLoader.exists(UiKit.ART + f), "UI-27 cursor existe: " + f)
		var ctex: Texture2D = load(UiKit.ART + f) as Texture2D
		check(ctex != null and ctex.get_size() == Vector2(32, 32), "UI-27 cursor 32×32: " + f)
	UiKit.apply_cursors()


func test_minimapa_aro_circular_clima_status_e_tooltip() -> void:
	for f: String in ["minimapa_aro_inferior.png", "minimapa_medalhao.png", "clima_icones.png"]:
		check(ResourceLoader.exists(Minimap.ART + f), "pixel art do aro existe: " + f)
	var hud := Hud.new()
	tree.root.add_child(hud)
	var mm: Minimap = hud.minimap
	check(mm != null and mm.weather_slot != null and mm.status_holder != null and mm.hover_tip != null,
		"minimapa constrói aro, medalhão de clima, holder de status e tooltip")
	check(not mm.hover_tip.visible, "tooltip começa oculto")
	# Clima com efeito acende marcador e mostra tooltip ao passar mouse
	hud.set_weather({"estado": "chuva", "texto": "Chuva: fogo mais fraco.", "proximo": "limpo", "em_s": 42})
	check(mm.weather_slot.visible and mm.weather_effect_marker.visible, "chuva acende efeito no aro")
	mm.weather_slot.mouse_entered.emit()
	check(mm.hover_tip.visible, "hover no clima abre tooltip Papel de Ofício")
	eq(mm._tip_title.text, "Chuva", "título do tooltip mostra o clima")
	eq(mm._tip_badge_label.text, "EFEITO", "selo EFEITO no tooltip de clima ativo")
	check(mm._tip_footer.visible and "42" in mm._tip_footer.text, "rodapé mostra previsão do próximo clima")
	mm.weather_slot.mouse_exited.emit()
	check(not mm.hover_tip.visible, "sair do hover oculta tooltip")
	# Clima neutro apaga marcador de efeito
	hud.set_weather({"estado": "nublado", "texto": "Nublado.", "proximo": ""})
	check(mm.weather_slot.visible and not mm.weather_effect_marker.visible, "nublado sem marcador de efeito")
	# Medalhões de status no aro circular
	var mask: int = int(StatusEffects.BIT[StatusEffects.Kind.DEFESA]) | int(StatusEffects.BIT[StatusEffects.Kind.LENTO])
	hud.set_status(mask)
	eq(mm.status_holder.get_child_count(), 2, "2 medalhões de status no aro inferior")
	var first_slot: Control = mm.status_holder.get_child(0) as Control
	first_slot.mouse_entered.emit()
	check(mm.hover_tip.visible, "hover em medalhão de status abre tooltip")
	check(mm._tip_body.text != "", "tooltip de status explica o efeito")
	first_slot.mouse_exited.emit()
	check(not mm.hover_tip.visible, "sair do medalhão oculta tooltip")
	hud.queue_free()


func test_board_window_cartoes_de_papel_e_carimbos() -> void:
	var bw := BoardWindow.new()
	tree.root.add_child(bw)
	bw.show_view({
		"entregas": 1,
		"max": 3,
		"troca": 0,
		"avisos": [
			{"id": "a1", "remetente": "Marta", "progresso": "0/3", "texto": "Caçar lobos.", "estado": "livre", "recompensa": {"xp": 20, "gold": 10, "vila": 5}},
			{"id": "a2", "remetente": "Bruno", "progresso": "3/3", "texto": "Trazer ferro.", "estado": "feito", "recompensa": {"xp": 30, "gold": 15, "vila": 10}},
		],
	})
	check(bw.visible, "BoardWindow abriu")
	eq(bw._list.get_child_count(), 2, "2 cartões de papel")
	check(bw._list.get_child(0) is PanelContainer, "aviso em folha de papel (PanelContainer)")
	bw.close_window()
	bw.queue_free()


func test_pet_panel_barra_de_segurar_para_soltar() -> void:
	var pp := PetPanel.new()
	tree.root.add_child(pp)
	var released: Array[bool] = []
	pp.release_requested.connect(func() -> void: released.append(true))
	pp.show_pet({"nome": "Cinza", "nivel": 3, "especie": "Lobo", "vida": 40, "vida_max": 50, "fome": 80, "dieta": "carne", "vinculo": "Fiel"})
	check(pp.visible, "PetPanel abriu")
	check(pp._hold_bar != null, "tem barra de segurar")
	# Toque curto não solta o pet
	pp._release.button_down.emit()
	pp._process(0.2)
	check(pp._hold_bar.value > 0.0 and pp._hold_bar.value < 100.0, "barra avança enquanto segura")
	pp._release.button_up.emit()
	eq(pp._hold_bar.value, 0.0, "barra zera ao soltar antes da hora")
	eq(released.size(), 0, "toque curto não solta")
	# Segurar tempo completo confirma
	pp._release.button_down.emit()
	pp._process(Pets.RELEASE_HOLD_S + 0.05)
	eq(released.size(), 1, "segurar completo confirma soltar")
	pp.queue_free()


func test_janelas_secundarias_abrem_e_fecham_limpo() -> void:
	var jw := JournalWindow.new()
	var sw := ShopWindow.new()
	var cw := CraftWindow.new()
	var ch := ChestWindow.new()
	var bw := BuildWindow.new()
	for w: Control in [jw, sw, cw, ch, bw]:
		tree.root.add_child(w)
	jw.show_journal({"capitulo": 1, "capitulo_nome": "A Chegada", "nomes": [["???", "Desconhecido"]], "sonhos": ["Sonho teste"], "titulos": []})
	check(jw.visible, "JournalWindow abriu")
	sw.open()
	check(sw.visible, "ShopWindow abriu")
	cw.show_view({"nome": "Forja", "ouro": 50, "taxa": 2, "receitas": [], "desmontar": []})
	check(cw.visible, "CraftWindow abriu")
	ch.show_chest([])
	check(ch.visible, "ChestWindow abriu")
	bw.open(1)
	check(bw.visible, "BuildWindow abriu")
	for w: Control in [jw, sw, cw, ch, bw]:
		w.call("close_window")
		w.queue_free()
