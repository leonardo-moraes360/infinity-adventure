extends TestCase
## Tributo de povo poupado (story economia/006; economia §4.6; itens §3.13, §8 critério 15).


func test_exemplo_do_orc() -> void:
	var ev: float = Tribute.ev_body(12.0, 0.10, 45.0, [[0.6, 8]])
	check(is_equal_approx(ev, 21.3), "EV_corpo 21,3")
	eq(Tribute.gold(ev, 8), 9, "9 de ouro + 1 material")


func test_piso_zero() -> void:
	eq(Tribute.gold(5.0, 16), 0, "material garantido já cobre τ·EV")


func test_nunca_equipamento_nem_reliquia() -> void:
	for pair: Array in Tribute.roll(40.0, "pele_lobo", 6):
		check(not Items.is_gear(String(pair[0])), "%s não é equipamento" % pair[0])


func test_valor_medio_perto_de_tau_ev() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var total: float = 0.0
	var tau_ev: float = 0.0
	var n: int = 10000
	for i: int in n:
		var ev: float = rng.randf_range(15.0, 60.0)  # corpos de povos diferentes
		var v_mat: int = rng.randi_range(2, 12)
		total += Tribute.gold(ev, v_mat) + v_mat  # ouro + material, somados por V
		tau_ev += 0.8 * ev
	check(absf(total / tau_ev - 1.0) <= 0.05, "média a ±5%% de τ·EV (%.3f)" % (total / tau_ev))
