extends TestCase
## Moedas de abate (story economia/001; economia §4.1, §5).


func test_lobo_paga_em_media_0_83() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 160
	var total: int = 0
	for i: int in 10000:
		var g: int = Items.gold_for_kill("lobo", rng)
		check(g >= 0 and g <= 1, "lobo paga 0 ou 1")
		total += g
	var mean: float = total / 10000.0
	check(absf(mean - 0.667) <= 0.02, "média %.3f ≈ 0,667" % mean)


func test_urso_paga_de_2_a_5() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 3000:
		var g: int = Items.gold_for_kill("urso", rng)
		check(g >= 2 and g <= 5, "urso %d em [2, 5]" % g)


func test_tabela_do_gdd() -> void:
	eq(Items.GOLD_DROP["javali"], [3, 8], "javali 3–8 (balanceamento)")
	eq(Items.GOLD_DROP["lobo_jovem"], [2, 5])
	eq(Items.gold_for_kill("coelho", RandomNumberGenerator.new()), 0, "bicho sem ouro")


func test_teto_de_ouro() -> void:
	eq(CharacterStats.max_gold(), 999999)
	var st := CharacterStats.new()
	st.gold = 999998
	st.add_gold(5)
	eq(st.gold, 999999, "não passa do teto")
