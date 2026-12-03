extends TestCase
## F1–F3 de habilidades §4 com os exemplos do próprio GDD (valores de fronteira).


func test_f1_variacao_e_sem_critico() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var base: float = 52.0 * 2.5
	var lo: int = 9999
	var hi: int = 0
	for i: int in 2000:
		var d: int = Combat.damage(52.0, 1.0, 2.5, 1.0, 1.0, rng)
		lo = mini(lo, d)
		hi = maxi(hi, d)
	check(lo >= roundi(base * 0.92) and hi <= roundi(base * 1.08), "faixa [%d, %d]" % [lo, hi])
	check(hi - lo > 10, "varia de verdade")
	check(hi <= roundi(base * 1.08), "sem crítico aleatório acima de +8%")


func test_f1_exemplo_e_brecha() -> void:
	eq(Combat.damage(52.0, 1.0, 2.5, 1.0, 1.0, null, true), 156, "Guerreiro 20, Golpe esmagador, Desequilibrado")
	eq(Combat.damage(52.0, 1.0, 2.5, 1.0, 1.0), 130)
	eq(Combat.damage(0.1, 1.0, 1.0, 1.0, 1.0), 1, "mínimo 1")
	check(is_equal_approx(Combat.weapon_factor(1.3), 1.12), "machado ×1,12 (classes F2)")


func test_f2_hitstop() -> void:
	eq(Combat.hitstop_ms(1.0, 1.4, &"medio"), 70, "fecho do básico")
	eq(Combat.hitstop_ms(2.5, 1.0, &"pesado"), 100, "Golpe esmagador rank 1")
	eq(Combat.hitstop_ms(3.5, 1.0, &"pesado"), 115, "rank 5")
	eq(Combat.hitstop_ms(9.0, 1.0, &"pesado"), 140, "teto")
	eq(Combat.hitstop_ms(1.0, 1.0, &"leve"), 40, "piso / leve fixo")


func test_f3_empurrao() -> void:
	check(is_equal_approx(Combat.knockback(0.8, Combat.weapon_knockback_k("machado"), 1.0), 1.12), "fecho de machado no lobo")
	check(absf(Combat.knockback(0.8, 1.4, 3.0) - 0.373) < 0.001, "no urso ≈ 0,37")
	check(is_equal_approx(Combat.knockback(0.8, 1.4, 1.0, true), 0.56), "controlado: metade")
	eq(Combat.weapon_knockback_k("arco"), Combat.PROJECTILE_K)
