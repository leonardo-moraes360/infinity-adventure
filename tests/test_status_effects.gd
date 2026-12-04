extends TestCase
## Estados (story estados/001; habilidades §3.5, F4, F5).

const WolfScene: PackedScene = preload("res://scenes/entities/wolf.tscn")


func _run(st: StatusEffects, seconds: float, step: float = 0.05) -> int:
	var dmg: int = 0
	for i: int in roundi(seconds / step):
		dmg += st.tick(step)
	return dmg


func test_segundo_atordoar_dura_metade_e_terceiro_resiste() -> void:
	var st := StatusEffects.new()
	eq(st.apply(StatusEffects.Kind.ATORDOADO, 1.0), 1.0, "1º inteiro")
	_run(st, 1.05)
	check(not st.has(StatusEffects.Kind.ATORDOADO), "acabou")
	check(st.resisting(), "fica em Resistência")
	eq(st.apply(StatusEffects.Kind.ATORDOADO, 1.0), 0.5, "2º em 4 s dura metade")
	_run(st, 0.55)
	eq(st.apply(StatusEffects.Kind.PRESO, 1.0), 0.0, "3º não aplica (Preso conta igual)")
	check(not st.has(StatusEffects.Kind.PRESO), "não pegou")


func test_resistencia_acaba_e_controle_volta_inteiro() -> void:
	var st := StatusEffects.new()
	st.apply(StatusEffects.Kind.ATORDOADO, 0.5)
	_run(st, 0.55)
	_run(st, 4.1)
	check(not st.resisting(), "Resistência de 4 s acabou")
	eq(st.apply(StatusEffects.Kind.ATORDOADO, 1.0), 1.0, "inteiro de novo")


func test_lento_e_desequilibrado_nao_contam() -> void:
	var st := StatusEffects.new()
	st.apply(StatusEffects.Kind.LENTO, 0.5, 0.3)
	st.apply(StatusEffects.Kind.DESEQUILIBRADO, 0.5)
	_run(st, 0.55)
	check(not st.resisting(), "controle leve não abre Resistência")
	st.apply(StatusEffects.Kind.ATORDOADO, 0.2)
	_run(st, 0.25)
	eq(st.apply(StatusEffects.Kind.LENTO, 1.0, 0.3), 1.0, "Lento em Resistência pega inteiro")


func test_em_brasa_queima_15_por_cento_por_3_s() -> void:
	var st := StatusEffects.new()
	st.ignite(null, 20.0)  # 3 de dano por s
	var total: int = _run(st, 3.2)
	eq(total, 9, "3 pulsos de 3")
	check(not st.has(StatusEffects.Kind.EM_BRASA), "apagou")


func test_em_brasa_reaplicado_so_renova_o_tempo() -> void:
	var st := StatusEffects.new()
	var a := Node.new()
	var b := Node.new()
	st.ignite(a, 20.0)
	_run(st, 2.0)
	st.ignite(b, 100.0)
	eq(st.burn_author, a, "autor não troca")
	eq(st.power(StatusEffects.Kind.EM_BRASA), 3.0, "força não troca")
	check(is_equal_approx(st.left(StatusEffects.Kind.EM_BRASA), 3.0), "tempo renovado")
	a.free()
	b.free()


func test_em_brasa_na_garoa_dura_menos() -> void:
	var st := StatusEffects.new()
	st.ignite(null, 20.0, 0.75)
	check(is_equal_approx(st.left(StatusEffects.Kind.EM_BRASA), 2.25), "3 s × 0,75")


func test_purificar_tira_brasa_e_da_imunidade() -> void:
	var st := StatusEffects.new()
	st.ignite(null, 20.0)
	st.purify()
	check(not st.has(StatusEffects.Kind.EM_BRASA), "tirou Em brasa")
	eq(st.apply(StatusEffects.Kind.ATORDOADO, 1.0), 0.0, "imune a controle duro")
	_run(st, 2.05)
	eq(st.apply(StatusEffects.Kind.ATORDOADO, 1.0), 1.0, "imunidade de 2 s acabou")


func test_prioridade_de_leitura() -> void:
	var st := StatusEffects.new()
	st.apply(StatusEffects.Kind.LENTO, 2.0, 0.3)
	st.ignite(null, 10.0)
	st.apply(StatusEffects.Kind.PRESA, 2.0)
	eq(StatusEffects.top_of_mask(st.mask()), StatusEffects.Kind.EM_BRASA, "Em brasa > Lento")
	st.apply(StatusEffects.Kind.ATORDOADO, 1.0)
	eq(StatusEffects.top_of_mask(st.mask()), StatusEffects.Kind.ATORDOADO, "Atordoado no topo")
	check(st.mask() & StatusEffects.BIT[StatusEffects.Kind.PRESA] != 0, "Presa vai na máscara")
	eq(StatusEffects.top_of_mask(0), -1)


func test_brasa_no_lobo_tira_vida_pelo_servidor() -> void:
	Session.start_server(":memory:")
	var w: Wolf = WolfScene.instantiate()
	tree.root.add_child(w)
	w.set_physics_process(false)
	var before: int = w.hp
	w.status.ignite(null, 20.0)
	for i: int in 70:
		w._server_tick(1.0 / 20.0)
	eq(before - w.hp, 9, "queimou 9 sem autor")
	w.queue_free()
	await frames(1)
	Session.stop_server()
