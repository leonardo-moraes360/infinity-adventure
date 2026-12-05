extends TestCase
## Mix: vida baixa e ducking (story som/006; som §3.8, §4 Vida baixa).


func after_each() -> void:
	Sfx._low_active = false


func test_histerese_25_30() -> void:
	check(not LowHealth.next_active(false, 0.27), "entre 25% e 30% não entra")
	check(LowHealth.next_active(false, 0.24), "abaixo de 25% entra")
	check(LowHealth.next_active(true, 0.29), "abaixo de 30% continua")
	check(not LowHealth.next_active(true, 0.31), "acima de 30% sai")
	check(not LowHealth.next_active(true, 0.0), "caído: o som da morte manda")


func test_corte_pela_formula() -> void:
	eq(LowHealth.cutoff(0.15), 10600.0, "exemplo de §4")
	eq(LowHealth.cutoff(0.5), LowHealth.MAX_HZ, "aberto")
	eq(LowHealth.cutoff(0.01), lerpf(1200.0, 20000.0, 0.01 / 0.3))


func test_batimento_a_cada_0_9_s() -> void:
	var got: Array = []
	var f := func(id: StringName, _o: Dictionary) -> void:
		if id == &"vida_baixa_pulso":
			got.append(id)
	Sfx.played.connect(f)
	Sfx.update_low_health(0.2, 0.1)  # entrou: pulsa já
	for i: int in 21:  # 2,1 s: passa dos 1,8 com folga de arredondamento
		Sfx.update_low_health(0.2, 0.1)
	Sfx.played.disconnect(f)
	eq(got.size(), 3, "agora, aos 0,9 s e aos 1,8 s")
	check(Sfx.has_sound(&"vida_baixa_pulso"))


func test_ducking_da_prioridade_0() -> void:
	eq(Sfx.DUCK_DB, -4.0)
	eq(Sfx.DUCK_TIME, 0.5)
