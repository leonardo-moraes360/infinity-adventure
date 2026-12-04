extends TestCase
## Dia, noite e clima no comportamento (story fauna/004; bestiário §3.2, §3.2.1).


func _b(sp: String, phase: float, w: StringName = &"limpo") -> Dictionary:
	var def: Dictionary = Fauna.WOLF if sp == "lobo" else Fauna.SPECIES[sp]
	return Fauna.behaviour(def, phase, w)


func test_horario_de_cada_diel() -> void:
	check(not _b("veado", 0.3)["asleep"], "diurno de dia acordado")
	check(_b("veado", 0.7)["asleep"], "diurno à noite dorme")
	check(_b("coelho", 0.3)["asleep"], "crepuscular de dia dorme")
	check(not _b("coelho", 0.52)["asleep"], "crepuscular ao entardecer")
	check(not _b("coelho", 0.93)["asleep"], "e ao amanhecer")
	check(not _b("lobo", 0.7)["asleep"] and not _b("lobo", 0.3)["asleep"], "lobo é sempre")


func test_dormindo_medo_e_golpe_furtivo() -> void:
	var b: Dictionary = _b("veado", 0.7)
	eq(b["fear"], 0.4, "medo a 40%")
	eq(b["sneak"], 1.5, "primeiro golpe +50%")
	eq(_b("veado", 0.3)["sneak"], 1.0)


func test_lobo_mais_ousado_a_noite() -> void:
	eq(_b("lobo", 0.6)["alert"], 1.3)
	eq(_b("lobo", 0.3)["alert"], 1.0)


func test_clima_no_comportamento() -> void:
	var rain: Dictionary = _b("veado", 0.3, &"chuva")
	check(rain["sheltered"] and not rain["asleep"], "chuva: diurno se abriga")
	eq(rain["sneak"], 1.0, "abrigado não dá golpe furtivo")
	eq(rain["alarm"], 0.5)
	eq(_b("veado", 0.3, &"garoa")["alarm"], 0.75)
	check(is_equal_approx(_b("veado", 0.3, &"vento")["fear"], 1.2), "vento: presas mais nervosas")
	check(not _b("javali", 0.3, &"chuva")["sheltered"], "quem é sempre não se abriga")


func test_animal_dormindo_leva_golpe_furtivo() -> void:
	Session.start_server(":memory:")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var deer: Animal = null
	for a: Node in tree.get_nodes_in_group("animals"):
		if a.species == "veado":
			deer = a
	if deer:
		WorldClock._fixed = 0.7  # noite: o veado dorme
		Weather.forced = &"limpo"  # chuva abriga em vez de dormir: o teste não pode depender do clima real
		deer.set_physics_process(false)
		deer._server_tick(0.016)
		check(deer._mood["asleep"], "dormindo")
		var hp0: int = deer.hp
		deer.server_take_damage(4, null)
		eq(hp0 - deer.hp, 6, "4 × 1,5")
		hp0 = deer.hp
		deer.server_take_damage(4, null)
		eq(hp0 - deer.hp, 4, "acordou: normal")
		WorldClock._fixed = 0.3
		Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()
