extends TestCase
## Tocador de música: regra (story musica/002; som §3.2, §4, §8 itens 4, 5 e 12).


func _d() -> MusicDirector:
	var d := MusicDirector.new(42)
	d.available = {"floresta_bruxas_noite": true}
	return d


func _in(zone: int, period: StringName = &"tarde", extra: Dictionary = {}) -> Dictionary:
	var i: Dictionary = {"zone": zone, "period": period}
	i.merge(extra, true)
	return i


func test_comeca_pela_zona_e_periodo() -> void:
	var d := _d()
	var a: Array = d.tick(0.1, 0.0, _in(1))
	eq(a[0]["play"], "vila_dia")
	eq(a[0]["loop"], false, "exploração toca uma volta")


func test_22h_na_vila_toca_a_noite() -> void:
	var d := _d()
	eq(d.tick(0.1, 0.0, _in(1, &"noite"))[0]["play"], "vila_noite", "critério 5")
	var f := _d()
	eq(f.tick(0.1, 0.0, _in(3, &"noite"))[0]["play"], "floresta_bruxas_noite", "variante _noite quando existe")
	var o := _d()
	eq(o.tick(0.1, 0.0, _in(2, &"noite"))[0]["play"], "orla_raizes", "sem variante, a do dia")


func test_silencio_entre_voltas_de_60_a_150_s() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(1))
	for i: int in 50:
		var s: float = d.on_track_ended(100.0)
		check(s >= 60.0 and s <= 150.0, "critério 12: %.1f s" % s)
	eq(d.tick(0.1, 100.0 + 59.0, _in(1)), [], "ainda em silêncio")
	var a: Array = d.tick(0.1, d.silence_until + 0.1, _in(1))
	eq(a[0]["play"], "vila_dia", "acabou o silêncio: toca de novo")


func test_histerese_de_zona_no_zigue_zague() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(1))
	var plays: int = 0
	var t: float = 0.0
	for i: int in 100:  # 10 s pulando de zona a cada 0,5 s
		t += 0.1
		var z: int = 1 if int(t / 0.5) % 2 == 0 else 2
		plays += d.tick(0.1, t, _in(z, &"tarde", {"moved_m": 0.5})).size()
	check(plays <= 1, "critério 4: no máximo uma troca (%d)" % plays)


func test_troca_de_zona_em_ate_4_5_s() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(1))
	var t: float = 0.0
	var got: String = ""
	while t < 4.5 and got == "":
		t += 0.1
		var a: Array = d.tick(0.1, t, _in(2))
		if not a.is_empty():
			got = a[0]["play"]
	eq(got, "orla_raizes")
	check(t <= 4.5, "trocou em %.1f s" % t)


func test_combate_entra_com_aggro_de_1_5_s_e_sai_6_s_depois() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(2))
	var t: float = 0.0
	for i: int in 14:
		t += 0.1
		eq(d.tick(0.1, t, _in(2, &"tarde", {"aggro": true})), [], "antes de 1,5 s, nada")
	var a: Array = d.tick(0.1, t + 0.1, _in(2, &"tarde", {"aggro": true}))
	eq(a[0]["play"], "combate_campos")
	eq(a[0]["loop"], true, "combate é contínuo")
	eq(a[0]["fade"], MusicDirector.FADE_COMBAT_IN_S)
	t += 0.1
	eq(d.tick(0.1, t + 5.0, _in(2)), [], "ainda em combate até 6 s")
	var b: Array = d.tick(0.1, t + 6.1, _in(2))
	eq(b[0]["play"], "orla_raizes")
	eq(b[0]["fade"], MusicDirector.FADE_COMBAT_OUT_S)


func test_dano_entra_em_combate_na_hora_e_leste_e_pesado() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(4))
	eq(d.tick(0.1, 0.2, _in(4, &"tarde", {"hurt": true}))[0]["play"], "combate_leste")


func test_chefe_tem_prioridade() -> void:
	var d := _d()
	d.tick(0.1, 0.0, _in(4))
	eq(d.tick(0.1, 0.1, _in(4, &"tarde", {"hurt": true, "boss": true}))[0]["play"], "chefe_cinzento")


func test_manifesto_musica_carrega_todas_as_faixas() -> void:
	check(FileAccess.file_exists(Musica.MANIFEST), "musica_manifest.json existe")
	var m: Dictionary = Catalog.load_json(Musica.MANIFEST)
	var tracks: Dictionary = m.get("musica", {})
	check(tracks.size() >= 17, "17 faixas no manifesto (%d)" % tracks.size())
	for id: String in tracks:
		var path: String = String(tracks[id].get("arquivo", ""))
		check(ResourceLoader.exists(path), "faixa '%s' importada em %s" % [id, path])
