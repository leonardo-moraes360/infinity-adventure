extends TestCase
## Foley de passos (story som/005; som §3.7, §4 Cadência).


func test_cinco_superficies_cinco_ids_com_4_arquivos() -> void:
	var ids: Dictionary = {}
	for g: int in Footsteps.BY_GROUND:
		var id: StringName = Footsteps.BY_GROUND[g]
		ids[id] = true
		check(Sfx.has_sound(id), String(id))
		check(Sfx.def_of(id).get("streams", Sfx.def_of(id).get("arquivos", [])).size() >= 4, "%s com 4+ arquivos" % id)
	eq(ids.size(), 5, "um id por superfície")


func test_cadencia_pela_velocidade() -> void:
	eq(snappedf(Footsteps.interval(5.0, 4.0), 0.001), 0.425, "exemplo de §4")
	eq(snappedf(Footsteps.interval(5.0, 4.0, 0.9), 0.001), 0.489, "pesado: ×1,15")
	eq(Footsteps.interval(5.0, 50.0), Footsteps.MIN_S, "piso")
	eq(Footsteps.interval(5.0, 0.0), Footsteps.MAX_S, "teto")


func test_armadura_por_corpo() -> void:
	eq(Footsteps.armor_sound(false), &"foley_placa")
	eq(Footsteps.armor_sound(true), &"foley_tecido")
	check(Sfx.has_sound(&"foley_placa") and Sfx.has_sound(&"foley_tecido"))


func test_nenhum_passo_emprestado() -> void:
	check(not Sfx.has_sound(&"passo_trilha"), "o id antigo saiu")
