extends TestCase
## Cobertura da Onda 3: UiPrefs (F7), UiAnim (V9 + reduzir movimento), SpeechLog (V31),
## Nameplates (balões V15 + F4/F8/F9), NpcDialog (papel + rendição V5) e OptionsWindow.


func before_each() -> void:
	UiPrefs.reset_defaults()
	SpeechLog.clear_all()


func after_each() -> void:
	UiPrefs.reset_defaults()
	SpeechLog.clear_all()


func test_ui_prefs_escala_f7_e_defaults() -> void:
	eq(UiPrefs.effective_scale(720.0), 1.0, "720p a 100% = 1,0")
	eq(UiPrefs.effective_scale(900.0), 1.25, "900p arredonda a 0,25 -> 1,25")
	eq(UiPrefs.effective_scale(1600.0), 2.0, "1600p limitado a 2,0")
	UiPrefs.ui_scale = 1.2
	eq(UiPrefs.effective_scale(720.0), 1.25, "120% em 720p arredonda a 1,25")
	eq(UiPrefs.chars_per_second(), 60.0, "velocidade padrão 60 car/s")
	UiPrefs.text_speed = UiPrefs.TextSpeed.INSTANTANEO
	eq(UiPrefs.chars_per_second(), 0.0, "instantâneo = 0")


func test_ui_anim_respeita_reduzir_movimento_e_escala_uniforme() -> void:
	var p := PanelContainer.new()
	p.size = Vector2(200, 100)
	tree.root.add_child(p)
	# Movimento normal: escala uniforme (x == y), nunca deforma texto
	UiPrefs.reduce_motion = false
	UiAnim.abrir(p)
	check(p.visible, "abrir torna visível")
	eq(p.scale.x, p.scale.y, "escala uniforme na abertura (texto nunca deforma)")
	# Reduzir movimento: escala trava em 1:1 e tremer não altera posição
	UiPrefs.reduce_motion = true
	p.position = Vector2(50, 50)
	UiAnim.abrir(p)
	eq(p.scale, Vector2.ONE, "reduce_motion mantém escala 1:1")
	UiAnim.tremer(p)
	eq(p.position, Vector2(50, 50), "reduce_motion desativa tremor")
	UiAnim.apertar(p)
	eq(p.scale, Vector2.ONE, "reduce_motion desativa amassa-estica")
	p.queue_free()


func test_balao_f4_f8_e_empilhamento_f9() -> void:
	# F4 distância
	eq(Nameplates.distance_alpha(5.0, 1.0), 1.0, "até 8 m = alfa 1")
	check(absf(Nameplates.distance_alpha(11.0, 1.0) - 0.5) < 0.01, "11 m = 0,5")
	eq(Nameplates.distance_alpha(15.0, 1.0), 0.0, "acima de 14 m = 0")
	# F8 duração
	eq(Nameplates.bubble_duration("Oi"), 2.5, "piso 2,5 s")
	check(absf(Nameplates.bubble_duration("a".repeat(60)) - 4.5) < 0.01, "60 car = 4,5 s")
	eq(Nameplates.bubble_duration("a".repeat(300)), 7.0, "teto 7,0 s")
	# F9 empilhamento: 2 balões iguais -> 2º sobe sem sobrepor; 4º no mesmo ponto recua
	var same: Array[Rect2] = [
		Rect2(100, 200, 180, 40),
		Rect2(100, 200, 180, 40),
		Rect2(100, 200, 180, 40),
		Rect2(100, 200, 180, 40),
	]
	var out: Array[Dictionary] = Nameplates.stack_bubbles(same)
	eq(out.size(), 4, "4 resultados")
	check(not bool(out[0]["receded"]), "1º fica na âncora")
	check(not bool(out[1]["receded"]) and not (out[1]["rect"] as Rect2).intersects(out[0]["rect"] as Rect2),
		"2º sobe e não sobrepõe o 1º")
	check(bool(out[3]["receded"]), "4º além do teto 2×altura recua (alfa 60%)")


func test_registro_de_falas_v31_limite_50() -> void:
	SpeechLog.record("Marta", "Bom dia, soldado.")
	SpeechLog.record("Marta", "Bom dia, soldado.")  # duplicata consecutiva ignorada
	eq(SpeechLog.entries.size(), 1, "duplicata consecutiva ignorada")
	for i: int in 60:
		SpeechLog.record("Guarda", "Fala %d" % i)
	eq(SpeechLog.entries.size(), SpeechLog.MAX_LINES, "limite exato de 50 linhas")
	eq(String(SpeechLog.entries[-1]["text"]), "Fala 59", "mantém as mais recentes")


func test_rendicao_segurar_nao_confirma_em_toque_curto() -> void:
	var dlg := NpcDialog.new()
	tree.root.add_child(dlg)
	var chosen: Array[String] = []
	dlg.option_chosen.connect(func(_k: String, opt: String) -> void: chosen.append(opt))
	dlg.open("rendido:goblin", "Goblin", "Não me mate!", [
		["poupar", "Vá embora.", false, false],
		["executar", "Não.", true, true],
	])
	check(dlg._stamp.visible, "carimbo RENDIDO visível na rendição")
	eq(SpeechLog.entries.size(), 1, "fala da rendição registrada no SpeechLog")
	# Simula 10 toques curtos de 0,1 s no botão Matar -> zero confirmações
	var hold_box: Node = dlg._options.get_child(2)  # [0]=warn, [1]=Poupar, [2]=VBox(Matar + bar)
	var kill_btn: Button = hold_box.get_child(0) as Button
	for _i: int in 10:
		kill_btn.button_down.emit()
		dlg._process(0.1)
		kill_btn.button_up.emit()
	eq(chosen.size(), 0, "10 toques curtos: zero mortes")
	# Agora segura por t_segurar completo (0,8 s) -> confirma exatamente uma vez
	kill_btn.button_down.emit()
	dlg._process(0.85)
	eq(chosen, ["executar"], "segurar >= 0,8 s confirma executar")
	dlg.queue_free()


func test_options_window_altera_prefs() -> void:
	var opt := OptionsWindow.new()
	tree.root.add_child(opt)
	opt.open_window()
	check(opt.visible, "opções abre")
	opt._motion_btn.pressed.emit()
	check(UiPrefs.reduce_motion, "botão liga reduce_motion")
	eq(opt._motion_btn.text, "Ativado", "rótulo reflete estado")
	opt.queue_free()
