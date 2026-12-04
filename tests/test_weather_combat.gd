extends TestCase
## Clima no combate (story estados/004; habilidades §3.8, F5, F6).

var pos: Vector3 = Vector3(-1, 0, -1)


func before_each() -> void:
	for zz: int in WorldLayout.height():  # um tile de mata no mapa do jogo
		for xx: int in WorldLayout.width():
			if WorldLayout.zone(xx, zz) >= 2 and pos.x < 0:
				pos = Vector3(xx + 0.5, 0, zz + 0.5)


func after_each() -> void:
	Weather.forced = &""


func test_multiplicadores_dentro_do_teto() -> void:
	var d: Dictionary = Weather.data()
	var lo: float = float(d["tetos"]["min"])
	var hi: float = float(d["tetos"]["max"])
	eq([lo, hi], [0.75, 1.2], "teto do GDD")
	for block: String in ["percepcao", "combate", "recurso"]:
		for state: String in d.get(block, {}):
			var v: Variant = d[block][state]
			var axes: Dictionary = v if v is Dictionary else {"_": v}
			for axis: String in axes:
				var x: float = float(axes[axis])
				if axis == "calm_delay":
					check(x <= float(d["tetos"]["aditivo_max_s"]), "aditivo %s.%s ≤ 0,5 s" % [state, axis])
				else:
					check(x >= lo and x <= hi, "%s.%s.%s = %.2f no teto" % [block, state, axis, x])
				check(not axis in ["windup", "custo", "recarga", "cooldown", "cost"], "clima não mexe em %s" % axis)


func test_projeteis_na_neblina_e_no_vento() -> void:
	if pos.x < 0:
		return
	Weather.forced = &"neblina"
	eq(Weather.combat_factor(pos, "alcance_projetil"), 0.9, "neblina: alcance ×0,9")
	eq(Weather.combat_factor(pos, "velocidade_projetil"), 1.0)
	Weather.forced = &"vento"
	eq(Weather.combat_factor(pos, "velocidade_projetil"), 0.9, "vento: velocidade ×0,9")
	Weather.forced = &"limpo"
	eq(Weather.combat_factor(pos, "alcance_projetil"), 1.0)


func test_em_brasa_na_chuva_e_na_garoa() -> void:
	if pos.x < 0:
		return
	var st := StatusEffects.new()
	Weather.forced = &"chuva"
	st.ignite(null, 20.0, Weather.combat_factor(pos, "brasa"))
	check(is_equal_approx(st.left(StatusEffects.Kind.EM_BRASA), 3.0), "chuva: 3 s (igual ao limpo)")
	eq(Weather.perception_factor(pos), 0.8, "chuva: percepção ×0,8")
	st = StatusEffects.new()
	Weather.forced = &"garoa"
	st.ignite(null, 20.0, Weather.combat_factor(pos, "brasa"))
	check(is_equal_approx(st.left(StatusEffects.Kind.EM_BRASA), 2.25), "garoa: 2,25 s")


func test_brasa_ativa_nao_muda_com_o_clima() -> void:
	var st := StatusEffects.new()
	st.ignite(null, 20.0, 1.0)
	st.tick(1.0)
	st.ignite(null, 20.0, 0.75)  # clima virou garoa: reaplicar só renova até o novo tempo
	check(st.left(StatusEffects.Kind.EM_BRASA) >= 2.0, "tempo restante não é recalculado para baixo")


func test_cinza_reforca_circuitos() -> void:
	if pos.x < 0:
		return
	Weather.forced = &"cinza"
	eq(Weather.combat_factor(pos, "circuito_efeito"), 1.1)
	eq(Weather.perception_factor(pos), 0.85, "cinza: percepção de inimigo ×0,85")


func test_nomes_so_ate_8_m_na_neblina() -> void:
	if pos.x < 0:
		return
	Weather.forced = &"neblina"
	check(Weather.names_visible(pos, pos + Vector3(7.5, 0, 0)), "perto aparece")
	check(not Weather.names_visible(pos, pos + Vector3(9.0, 0, 0)), "longe some")
	Weather.forced = &"limpo"
	check(Weather.names_visible(pos, pos + Vector3(30.0, 0, 0)), "sem neblina, sempre")
