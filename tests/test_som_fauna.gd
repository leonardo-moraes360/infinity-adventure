extends TestCase
## Vozes da fauna e dos pets (story som/008; som §3.4, §3.8).


func test_toda_especie_tem_aviso_dano_e_morte() -> void:
	for sp: String in Fauna.SPECIES:
		if sp == "lobo":
			continue  # o lobo já tinha a família lobo_*
		for mode: String in ["aviso", "dano", "morte"]:
			check(Sfx.has_sound(StringName("%s_%s" % [sp, mode])), "%s_%s" % [sp, mode])


func test_pets_tem_alegre_alerta_e_dor() -> void:
	for sp: String in Pets.DEFS:
		for mode: String in ["alegre", "alerta", "dor"]:
			check(Sfx.has_sound(StringName("pet_%s_%s" % [sp, mode])), "pet_%s_%s" % [sp, mode])


func test_reacoes_do_pet_pedem_os_sons_certos() -> void:
	eq(Pet.SOUNDS["saudacao"], "alegre")
	eq(Pet.SOUNDS["eriça"], "alerta")


func test_bicho_ferido_e_morto_toca_a_propria_voz() -> void:
	var a: Animal = World.AnimalScene.instantiate()
	a.species = "javali"
	var got: Array = []
	var f := func(id: StringName, _o: Dictionary) -> void: got.append(id)
	Sfx.played.connect(f)
	a._last_hp = 10
	a.hp = 5
	a._update_visuals_sound_only()
	a.hp = 0
	a._update_visuals_sound_only()
	a.warning = true
	a.hp = 5
	a._last_hp = 5
	a._update_visuals_sound_only()
	Sfx.played.disconnect(f)
	a.free()
	eq(got, [&"javali_dano", &"javali_morte", &"javali_aviso"])
