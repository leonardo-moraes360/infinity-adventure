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
	eq(portrait_node.custom_minimum_size, Vector2(96, 96), "moldura 96×96")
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
