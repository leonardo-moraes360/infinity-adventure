extends TestCase
## Sons próprios de UI e eventos (story som/007; som §3.9, §8 critério 3).

const IDS: Array[StringName] = [&"ui_missao_concluida", &"ui_livro_lido", &"ui_pet_domado", &"ui_moeda",
	&"ui_equipar_metal", &"ui_equipar_couro", &"ui_equipar_tecido"]


func test_ids_com_variantes_e_pitch_var() -> void:
	var m: Dictionary = Catalog.load_json(Sfx.MANIFEST)["sfx"]
	for id: StringName in IDS:
		check(m.has(String(id)), String(id))
		check((m[String(id)]["arquivos"] as Array).size() >= 2, "%s com 2+ variantes" % id)
		eq(float(m[String(id)]["pitch_var"]), 0.03, "%s pitch_var 0,03" % id)


func test_equipar_pelo_material() -> void:
	eq(UiSounds.equip("espada_ferro"), &"ui_equipar_metal")
	eq(UiSounds.equip("cota_malha"), &"ui_equipar_metal")
	eq(UiSounds.equip("gibao_couro"), &"ui_equipar_couro")
	eq(UiSounds.equip("capuz_pele_lobo"), &"ui_equipar_couro")
	eq(UiSounds.equip("chapeu_mago"), &"ui_equipar_tecido")
	eq(UiSounds.equip("cajado_carvalho"), &"ui_equipar_tecido")
	for def: String in Items.GEAR:
		check(Sfx.has_sound(UiSounds.equip(def)), def)


func test_eventos_nao_emprestam_level_up() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/entities/player.gd")
	for fn: String in ["func _finish_quest", "func server_read_book", "func server_study_circuit"]:
		var start: int = src.find(fn)
		var body: String = src.substr(start, src.find("\nfunc ", start + 5) - start)
		check(not body.contains("cue(&\"level_up\")"), "%s sem level_up emprestado" % fn)
