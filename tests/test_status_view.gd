extends TestCase
## Leitura de estados e clima no HUD (story estados/005; habilidades §3.5, §3.8 regra 4).


func after_each() -> void:
	Weather.forced = &""


func test_icone_de_cada_estado() -> void:
	for k: int in StatusEffects.Kind.values():
		check(StatusView.ICONS.has(k) and StatusView.COLORS.has(k), "ícone de %s" % StatusEffects.Kind.keys()[k])
		var tex: Texture2D = StatusView.icon(k)
		eq(tex.get_size(), Vector2(16, 16), "16×16 em PNG (status_*.png)")


func test_ordem_de_leitura_e_cor() -> void:
	var st := StatusEffects.new()
	st.apply(StatusEffects.Kind.LENTO, 2.0, 0.3)
	st.ignite(null, 10.0)
	st.apply(StatusEffects.Kind.DEFESA, 2.0, 5.0)
	var order: Array = StatusView.ordered(st.mask())
	eq(order[0], StatusEffects.Kind.EM_BRASA, "Em brasa antes de Lento")
	eq(order[-1], StatusEffects.Kind.DEFESA, "buff por último")
	eq(StatusView.tint(st.mask()), StatusView.TINT[StatusEffects.Kind.EM_BRASA], "sprite laranja")
	eq(StatusView.buff_color(st.mask()), StatusView.COLORS[StatusEffects.Kind.DEFESA][1], "contorno da Defesa")
	eq(StatusView.buff_color(0).a, 0.0, "sem buff, sem contorno")


func test_linha_do_clima_no_hud() -> void:
	for s: Variant in Weather.data()["estados"]:
		check(String(Weather.data()["textos"].get(String(s), "")) != "", "texto de %s" % s)
	var pos := Vector3(-1, 0, -1)
	for zz: int in WorldLayout.height():
		for xx: int in WorldLayout.width():
			if WorldLayout.zone(xx, zz) >= 2 and pos.x < 0:
				pos = Vector3(xx + 0.5, 0, zz + 0.5)
	if pos.x < 0:
		return
	Weather.forced = &"neblina"
	var line: Dictionary = Weather.hud_line(pos)
	eq(line["estado"], "neblina")
	check(String(line["texto"]).begins_with("Neblina"), "efeito em uma linha")
	eq(line["proximo"], "", "clima forçado não avisa troca")
