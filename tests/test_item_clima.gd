extends TestCase
## Proteção de clima e feitio Velada (story itens/005; itens §3.14, §4.6, §4.7).


func _g(def: String, feitios: Array = []) -> Dictionary:
	return Items.new_gear(def, {}, feitios)


func test_pecas_novas_trocam_defesa_por_protecao() -> void:
	check(Items.is_gear("capa_encerada") and Items.is_gear("capuz_pele_lobo"), "itens novos")
	eq(Items.gear("capa_encerada")["defense"], roundi(Items.gear("gibao_couro")["defense"] * 0.7), "capa: −30% de defesa")
	eq(Items.gear("capuz_pele_lobo")["defense"], floori(Items.gear("elmo_ferro")["defense"] * 0.7), "capuz: −30% de defesa")
	eq(Items.weather_protection([_g("capa_encerada")], "garoa"), 0.5)
	eq(Items.weather_protection([_g("capuz_pele_lobo")], "vento"), 0.4)
	eq(Items.weather_protection([_g("gibao_couro")], "chuva"), 0.25)
	eq(Items.weather_protection([_g("capa_encerada")], "neblina"), 0.0, "neblina sem proteção de item")


func test_exemplo_do_gdd_e_teto() -> void:
	var capa: Dictionary = _g("capa_encerada")
	var capuz: Dictionary = _g("capuz_pele_lobo")
	check(is_equal_approx(Items.weather_protection([null, capuz, capa], "garoa"), 0.65), "capa 0,5 + capuz 0,15")
	var capuz_enc: Dictionary = _g("capuz_pele_lobo", [{"id": "encerada", "v": 25}])
	eq(Items.weather_protection([null, capuz_enc, capa], "garoa"), 0.75, "0,9 cai no teto")


func test_penalidade_nunca_abaixo_de_um_quarto() -> void:
	var heads: Array = [null, _g("capuz_pele_lobo"), _g("capuz_pele_lobo", [{"id": "encerada", "v": 25}]), _g("elmo_ferro", [{"id": "encerada", "v": 25}])]
	var bodies: Array = [null, _g("capa_encerada"), _g("gibao_couro"), _g("capa_encerada", [{"id": "encerada", "v": 25}]), _g("gibao_couro", [{"id": "encerada", "v": 25}])]
	for h: Variant in heads:
		for b: Variant in bodies:
			for state: String in ["garoa", "chuva", "vento", "neblina", "cinza"]:
				var p: float = Items.weather_protection([null, h, b], state)
				var pen: float = 1.0 - Items.protected_factor(0.8, p)  # penalidade de 20%
				check(pen >= 0.25 * 0.2 - 0.0001, "%s: Pen_ef %.3f ≥ 0,25·Pen" % [state, pen])


func test_protecao_no_recurso() -> void:
	var f: Dictionary = Weather.protected_resource({"estamina": 0.9, "calm_delay": 0.5}, 0.5)
	check(is_equal_approx(f["estamina"], 0.95), "regen ×0,9 vira ×0,95")
	check(is_equal_approx(f["calm_delay"], 0.25), "+0,5 s vira +0,25 s")
	eq(Weather.protected_resource({"estamina": 0.9}, 0.0), {"estamina": 0.9}, "sem proteção, igual")


func test_velada() -> void:
	var b: float = 1.0
	eq(Items.automaton_weight(10.0, b, true, false), 20.0, "com Graça ×2")
	eq(Items.automaton_weight(10.0, b, true, true), 15.0, "com Velada: W·(1 + 0,5·b_G)")
	eq(Items.automaton_weight(10.0, b, false, true), 10.0, "sem Graça com Velada = W_base")
	var two: Dictionary = Items.gear_bonus([_g("elmo_ferro", [{"id": "velada", "v": 1}]), _g("gibao_couro", [{"id": "velada", "v": 1}])], true)
	eq(Items.automaton_weight(10.0, b, true, two.has("velada")), 15.0, "duas Veladas = uma")
