extends TestCase
## Clima no som (story musica/004; som §3.11, §4, §8 item 17).


func after_each() -> void:
	Weather.forced = &""
	Sfx.weather_state = &""


func test_camadas_e_avisos_existem() -> void:
	var m: Dictionary = Catalog.load_json(Sfx.MANIFEST)
	for st: StringName in WeatherSound.LAYERS:
		check((m["amb"] as Dictionary).has(String(WeatherSound.LAYERS[st])), String(st))
	for st: StringName in WeatherSound.WARNINGS:
		check(Sfx.has_sound(WeatherSound.WARNINGS[st]), String(WeatherSound.WARNINGS[st]))
	check(Sfx.has_sound(&"trovao"))


## Acha uma virada de janela na zona 3 onde o próximo estado é `want` e diferente do atual.
func _find_turn(want: StringName) -> float:
	var jan: float = float(Weather.data()["janela_s"])
	for w: int in range(1000, 20000):
		var a: StringName = Weather.state_at(3, (w - 1) * jan + 1.0)
		var b: StringName = Weather.state_at(3, w * jan + 1.0)
		if b == want and a != b:
			return w * jan
	return -1.0


func test_aviso_60_s_antes_de_chuva_e_neblina() -> void:
	var aviso: float = float(Weather.data()["aviso_s"])
	for st: StringName in [&"chuva", &"neblina"]:
		var turn: float = _find_turn(st)
		check(turn > 0.0, "achou uma virada para %s" % st)
		eq(WeatherSound.warning(3, turn - aviso - 1.0, -1), &"", "antes de T_AVISO, nada")
		eq(WeatherSound.warning(3, turn - aviso + 0.5, -1), WeatherSound.WARNINGS[st], "critério 17: %s com T_AVISO ± 1 s" % st)
		var win: int = Weather.window_of(turn + 1.0)
		eq(WeatherSound.warning(3, turn - 10.0, win), &"", "um aviso por janela")


func test_virada_para_limpo_nao_avisa() -> void:
	var turn: float = _find_turn(&"limpo")
	check(turn > 0.0)
	eq(WeatherSound.warning(3, turn - 30.0, -1), &"")


func test_legibilidade() -> void:
	eq(WeatherSound.mix_for(&"chuva", true, false, 15.0), Vector2(-4.0, 1.0), "golpe alheio a 15 m cai 4 dB")
	eq(WeatherSound.mix_for(&"chuva", true, false, 10.0), Vector2(0.0, 1.0), "a 10 m, nada")
	eq(WeatherSound.mix_for(&"chuva", false, false, 30.0), Vector2(0.0, 1.0), "o seu, nunca")
	eq(WeatherSound.mix_for(&"neblina", false, true, 20.0), Vector2(3.0, 1.25), "alerta na neblina")
	eq(WeatherSound.music_cutoff(&"chuva"), 8000.0)
	eq(WeatherSound.music_cutoff(&"limpo"), LowHealth.MAX_HZ)


func test_trovao_so_na_chuva_e_regra_de_prioridade() -> void:
	var got: Array = []
	var f := func(id: StringName, _o: Dictionary) -> void: got.append(id)
	Sfx.played.connect(f)
	Sfx._thunder_in = 0.0
	Sfx.update_weather(&"limpo", Vector3.ZERO, 0.1)
	eq(got, [], "sem chuva, sem trovão")
	Sfx.update_weather(&"chuva", Vector3.ZERO, 0.1)
	Sfx.played.disconnect(f)
	eq(got, [&"trovao"])
	check(Sfx._thunder_in >= 20.0 and Sfx._thunder_in <= 60.0, "próximo em U(20, 60) s")
