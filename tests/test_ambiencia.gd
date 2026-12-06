extends TestCase
## Ambiência em camadas (story musica/003; som §3.1, §3.3, §4).


func test_cama_por_zona_e_periodo_existe() -> void:
	var m: Dictionary = Catalog.load_json(Sfx.MANIFEST)["amb"]
	for z: int in Ambience.BEDS:
		for per: StringName in [&"manha", &"noite"]:
			var id: StringName = Ambience.bed(z, per)
			check(m.has(String(id)), "zona %d %s: %s" % [z, per, id])
	eq(Ambience.bed(1, &"madrugada"), &"amb_vila_noite")
	eq(Ambience.bed(3, &"tarde"), &"amb_floresta")
	check(m.has("amb_guerra"), "camada de guerra")


func test_eventos_soltos_existem_e_nao_repetem() -> void:
	for z: int in Ambience.EVENTS:
		for e: StringName in Ambience.EVENTS[z]:
			check(Sfx.has_sound(e), String(e))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var last: StringName = &""
	for i: int in 200:
		var e: StringName = Ambience.pick_event(4, last, rng)
		check(e != last, "sem o mesmo evento duas vezes seguidas")
		last = e


func test_intervalo_e_distancia_dos_eventos() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 100:
		var g: float = Ambience.next_gap(rng)
		check(g >= 6.0 and g <= 18.0)
		var p: Vector3 = Ambience.event_position(Vector3.ZERO, rng)
		check(p.length() >= 8.0 - 0.001 and p.length() <= 20.0 + 0.001)


func test_dose_de_guerra() -> void:
	eq(snappedf(Ambience.war_mix(3, 0.1), 0.001), 0.45, "exemplo de §4: Floresta, cicatriz 0,1")
	eq(snappedf(Ambience.war_db(3, 0.1), 0.01), -18.6)
	eq(Ambience.war_mix(4, 1.0), 0.8, "teto 0,8")
	eq(snappedf(Ambience.war_mix(1, 0.0), 0.001), 0.1, "vila: só a sucata")
