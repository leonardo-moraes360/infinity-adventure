extends TestCase
## Cobertura de arte 8-dir Síntese 5 (72 ppu) e resolução de variantes da fauna 1-15.

const ANIMAIS: Array[String] = [
	"urso", "javali", "veado", "raposa", "cobra",
	"coruja", "corvo", "galinha", "passaro", "coelho", "esquilo",
]

const MONSTROS: Array[String] = [
	"lobo", "cinzento", "lobo_alfa", "lobo_chamuscado", "lobo_jovem",
	"lobo_quebrado", "lobo_estilhacado", "lobo_cindido",
	"javali_quebrado", "javali_estilhacado", "javali_cindido",
	"corvo_quebrado", "corvo_estilhacado", "corvo_cindido",
]

const DIRS8: Array[String] = ["s", "sl", "l", "nl", "n", "no", "o", "so"]


func test_todas_25_criaturas_fauna_tem_sheet_normal_72ppu_e_8_direcoes() -> void:
	var paths: Array[String] = []
	for sp: String in ANIMAIS:
		paths.append("res://assets/art/animais/%s.png" % sp)
	for sp: String in MONSTROS:
		paths.append("res://assets/art/monstros/%s.png" % sp)
	eq(paths.size(), 25, "25 fichas ativas da fauna 1-15")
	for png: String in paths:
		check(SpriteSheet.exists(png), "%s existe" % png)
		var nrm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(nrm), "%s existe" % nrm)
		var meta: Dictionary = SpriteSheet.read_meta(png)
		eq(int(meta.get("pixelsPerUnit", 0)), 72, "%s em 72 ppu" % png.get_file())
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(n_img.get_size(), a_img.get_size(), "%s normal == albedo" % png.get_file())
		var sf: SpriteFrames = SpriteSheet.load_frames(png)
		for d: String in DIRS8:
			check(sf.has_animation("parado_" + d), "%s tem parado_%s" % [png.get_file(), d])
			check(sf.has_animation("andar_" + d), "%s tem andar_%s" % [png.get_file(), d])


func test_wolf_resolve_variantes_e_estilhaco_para_sheets_dedicadas() -> void:
	eq(Wolf.sheet_for(""), "res://assets/art/monstros/lobo.png")
	eq(Wolf.sheet_for("cinzento"), "res://assets/art/monstros/cinzento.png")
	eq(Wolf.sheet_for("lobo_alfa"), "res://assets/art/monstros/lobo_alfa.png")
	eq(Wolf.sheet_for("lobo_chamuscado"), "res://assets/art/monstros/lobo_chamuscado.png")
	eq(Wolf.sheet_for("lobo_jovem"), "res://assets/art/monstros/lobo_jovem.png")
	eq(Wolf.sheet_for("lobo_marcado"), "res://assets/art/monstros/lobo_quebrado.png")
	eq(Wolf.sheet_for("lobo_quebrado"), "res://assets/art/monstros/lobo_quebrado.png")
	eq(Wolf.sheet_for("lobo_estilhacado"), "res://assets/art/monstros/lobo_estilhacado.png")
	eq(Wolf.sheet_for("lobo_cindido"), "res://assets/art/monstros/lobo_cindido.png")
	eq(Wolf.sheet_for("", true, false), "res://assets/art/monstros/lobo_quebrado.png")
	eq(Wolf.sheet_for("", false, true), "res://assets/art/monstros/lobo_estilhacado.png")


func test_animal_galinha_e_variantes_estilhaco_javali_corvo() -> void:
	check(Fauna.SPECIES.has("galinha"), "galinha cadastrada em especies.json")
	check(Items.DROPS.has("galinha"), "galinha tem drops em drops.json")
	eq(Animal.sheet_for("galinha"), "res://assets/art/animais/galinha.png")
	eq(Animal.sheet_for("javali"), "res://assets/art/animais/javali.png")
	eq(Animal.sheet_for("javali", "javali_quebrado"), "res://assets/art/monstros/javali_quebrado.png")
	eq(Animal.sheet_for("javali", "javali_estilhacado"), "res://assets/art/monstros/javali_estilhacado.png")
	eq(Animal.sheet_for("javali", "javali_cindido"), "res://assets/art/monstros/javali_cindido.png")
	eq(Animal.sheet_for("corvo", "corvo_quebrado"), "res://assets/art/monstros/corvo_quebrado.png")
	eq(Animal.sheet_for("corvo", "corvo_estilhacado"), "res://assets/art/monstros/corvo_estilhacado.png")
	eq(Animal.sheet_for("corvo", "corvo_cindido"), "res://assets/art/monstros/corvo_cindido.png")


func test_animacoes_secundarias_fau07_fau04_fau17_pet04_fau08() -> void:
	var expected: Dictionary = {
		"res://assets/art/monstros/lobo.png": ["tranco", "tomba", "caido", "galope", "comer"],
		"res://assets/art/animais/raposa.png": ["atacar", "comer"],
		"res://assets/art/animais/urso.png": ["dormir"],
		"res://assets/art/animais/veado.png": ["dormir", "caido"],
		"res://assets/art/animais/javali.png": ["dormir", "caido"],
		"res://assets/art/animais/coelho.png": ["dormir"],
		"res://assets/art/animais/esquilo.png": ["dormir"],
	}
	for png: String in expected:
		var sf: SpriteFrames = SpriteSheet.load_frames(png)
		for act: String in expected[png]:
			for d: String in DIRS8:
				check(sf.has_animation("%s_%s" % [act, d]), "%s tem %s_%s" % [png.get_file(), act, d])
