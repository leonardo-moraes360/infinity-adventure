extends TestCase
## Clima determinístico (story mapa-dados/002; ADR-0005; cenario §3.7, §4.4, §8.10, §8.11).


func after_each() -> void:
	Weather.forced = &""


func test_fnv_estavel() -> void:
	eq(Weather.fnv1a([]), Weather.FNV_OFFSET)
	eq(Weather.fnv1a([1, 2, 3]), Weather.fnv1a([1, 2, 3]), "determinístico")
	check(Weather.fnv1a([1, 2, 3]) != Weather.fnv1a([1, 2, 4]))
	check(Weather.fnv1a([123456, 3, 20261203]) < 4294967296, "32 bits")


func test_frequencias_em_10000_janelas_e_teto() -> void:
	var d: Dictionary = Weather.data()
	var states: Array = d["estados"]
	for zone_key: String in d["pesos"]:
		var zone: int = int(zone_key)
		var w: Array = d["pesos"][zone_key]
		var count: Dictionary = {}
		var run_state: StringName = &""
		var run: int = 0
		var max_run: int = 0
		for win: int in 10000:
			var s: StringName = Weather.state_in_window(zone, 50000 + win)
			count[s] = int(count.get(s, 0)) + 1
			if s == run_state:
				run += 1
			else:
				run_state = s
				run = 1
			if String(s) in d["com_teto"]:
				max_run = maxi(max_run, run)
		check(max_run <= 2, "zona %d: nunca 3 janelas seguidas de chuva/neblina (%d)" % [zone, max_run])
		# Esperado depois do teto: p·(1 − p²) para os estados com teto; o resto vai para nublado.
		var expected: Dictionary = {}
		var moved: float = 0.0
		for i: int in states.size():
			var p: float = float(w[i])
			if String(states[i]) in d["com_teto"]:
				expected[states[i]] = p * (1.0 - p * p)
				moved += p * p * p
			else:
				expected[states[i]] = p
		expected["nublado"] = float(expected["nublado"]) + moved
		for st: String in states:
			var got: float = float(count.get(StringName(st), 0)) / 10000.0
			check(absf(got - float(expected[st])) <= 0.02, "zona %d %s: %.3f vs %.3f" % [zone, st, got, expected[st]])


func test_mesmo_now_mesmo_estado_e_virada() -> void:
	var t: float = 1_800_000_123.0
	eq(Weather.state_at(3, t), Weather.state_at(3, t))
	eq(Weather.next_change(t), (floorf(t / 900.0) + 1.0) * 900.0)
	eq(Weather.state_at(3, Weather.next_change(t) - 0.5), Weather.state_at(3, t), "só muda na virada")


func test_percepcao_no_servidor_por_entidade() -> void:
	Weather.forced = &"neblina"
	var x: int = -1
	var z: int = -1
	for zz: int in WorldLayout.height():  # um tile fora da vila no mapa de teste
		for xx: int in WorldLayout.width():
			if WorldLayout.zone(xx, zz) >= 2 and x < 0:
				x = xx
				z = zz
	if x < 0:
		return  # mapa de teste sem zona de mata
	var pos := Vector3(x + 0.5, 0, z + 0.5)
	eq(Weather.perception_factor(pos), 0.75, "neblina: ×0,75 para lobo e jogador no tile")
	Weather.forced = &"limpo"
	eq(Weather.perception_factor(pos), 1.0, "limpo: nenhum")
	Weather.forced = &"neblina"
	var vila := Vector3(-1, 0, -1)
	for zz: int in WorldLayout.height():
		for xx: int in WorldLayout.width():
			if WorldLayout.zone(xx, zz) == 1:
				vila = Vector3(xx + 0.5, 0, zz + 0.5)
	if vila.x >= 0:
		eq(Weather.perception_factor(vila), 1.0, "vila: só visual")
