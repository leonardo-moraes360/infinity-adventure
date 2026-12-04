extends TestCase
## Qualidade de artesão, circuitos e desgaste (story itens/004; itens §3.5, §3.10, §3.11, F4.3, F4.4).


func test_q_nos_extremos_fica_em_0_100() -> void:
	for l_of: int in [1, 50, 100]:
		for l_rec: int in [1, 50, 100]:
			if l_of < l_rec:
				continue
			for b: int in [-10, 0, 15]:
				for u: int in [-15, 0, 15, 99, -99]:
					var q: int = Items.quality_q(l_of, l_rec, b, u)
					check(q >= 0 and q <= 100, "Q %d em [0,100]" % q)
					check(Items.grade_of(q) in ["Comum", "Bom", "Fino", "Obra-prima"], "nunca abaixo de Comum")


func test_exemplo_do_gdd() -> void:
	eq(Items.quality_q(32, 25, 15, 8), 87, "forja 32, receita 25, pele de urso, U = +8")
	eq(Items.grade_of(87), "Fino")
	eq(Items.quality_q(60, 25, 0, 0), 70, "diferença de nível corta em +20")


func test_grau_multiplica_atributo_e_durabilidade() -> void:
	var comum: Dictionary = Items.new_gear("machado_ferro")
	var fino: Dictionary = Items.new_gear("machado_ferro")
	fino["data"]["q"] = 90
	eq(Items.stat(fino, "attack"), roundi(int(Items.gear("machado_ferro")["attack"]) * 1.2), "Fino ×1,2")
	eq(Items.max_durability_of(fino), roundi(Items.max_durability_of(comum) * 1.2))
	eq(Items.stat(comum, "attack"), int(Items.gear("machado_ferro")["attack"]), "item que caiu, sem grau")


func test_exposicao_por_circuito_entre_025_e_1() -> void:
	eq(Circuits.exposure_per_use(), 1.0, "de trincheira = D24")
	check(is_equal_approx(Circuits.exposure_per_use(90, true), 0.45), "Fino Isolado = 0,45")
	for q: int in [-1, 0, 59, 60, 84, 85, 97, 98, 100]:
		for iso: bool in [false, true]:
			var e: float = Circuits.exposure_per_use(q, iso)
			check(e >= 0.25 and e <= 1.0, "E %.2f em [0,25; 1,0]" % e)
	var st := CharacterStats.new()
	st.circuit_quality["circuito_lamina"] = {"q": 100, "iso": true}
	st.spend_charge(0.0, "circuito_lamina")
	eq(st.exposure, 0.25, "Obra-prima Isolado soma 0,25")


func test_circuito_encaixado_guarda_o_grau_no_save() -> void:
	var st := CharacterStats.new()
	st.circuit_quality["circuito_vaso"] = {"q": 70, "iso": false}
	var back := CharacterStats.new()
	back.apply_save(st.to_save())
	eq(back.circuit_quality["circuito_vaso"], {"q": 70, "iso": false})


func test_estados_de_desgaste() -> void:
	var it: Dictionary = Items.new_gear("gibao_couro")
	var full: int = Items.max_durability_of(it)
	var cases: Array = [[full, "Novo"], [roundi(full * 0.8), "Novo"], [roundi(full * 0.5), "Gasto"], [roundi(full * 0.2), "Avariado"], [1, "Avariado"], [0, "Quebrado"]]
	for c: Array in cases:
		it["data"]["dur"] = c[0]
		eq(Items.wear_state(it), c[1], "durabilidade %d" % c[0])
