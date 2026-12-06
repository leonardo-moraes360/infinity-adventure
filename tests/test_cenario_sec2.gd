extends TestCase
## Regressão dos 8 Marcos de Guerra não-botânicos da Seção 2 em Síntese 5 (72 ppu).

const MARKS: Array[String] = [
	"marca_torre_vigia",
	"marca_estandarte",
	"marca_carroca",
	"marca_carroca_garras",
	"marca_cerca_espinho",
	"marca_estaca",
	"marca_cratera",
	"marca_amuleto_galho",
]


func test_marcos_sec2_em_72_ppu_e_normal_map_valido() -> void:
	for name: String in MARKS:
		var png: String = "res://assets/art/props/%s.png" % name
		var nrm: String = SpriteSheet.normal_map_path(png)
		var jsn: String = "res://assets/art/props/%s.json" % name
		check(SpriteSheet.exists(png), "albedo existe: %s" % png)
		check(SpriteSheet.exists(nrm), "normal map existe: %s" % nrm)
		check(FileAccess.file_exists(jsn), "json existe: %s" % jsn)
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(jsn))
		eq(int(data.get("pixelsPerUnit", 0)), 72, "%s em 72 ppu" % name)
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(n_img.get_size(), a_img.get_size(), "%s tamanho albedo == normal" % name)
		var non_flat: int = 0
		var bad_z: int = 0
		for y: int in range(0, a_img.get_height(), 2):
			for x: int in range(0, a_img.get_width(), 2):
				if a_img.get_pixel(x, y).a > 0.5:
					var c: Color = n_img.get_pixel(x, y)
					if c.b <= 0.5:
						bad_z += 1
					if absf(c.r - 0.5) > 0.03 or absf(c.g - 0.5) > 0.03:
						non_flat += 1
		eq(bad_z, 0, "%s sem Z inválido no normal map" % name)
		check(non_flat > 15, "%s normal map volumétrico (%d amostras)" % [name, non_flat])
		var sp: Sprite3D = SpriteSheet.make_billboard(png)
		check(sp != null, "%s monta billboard 3D" % name)
		check(sp.material_override != null, "%s ativa normal map no material" % name)
		check(absf(sp.pixel_size - (1.0 / 72.0)) < 0.0005, "%s pixel_size == 1/72" % name)
		sp.free()


func test_world_visuals_mapeia_todos_marcos_sec2() -> void:
	for key: String in ["estaca", "carroca", "carroca_garras", "cerca_espinho", "cratera", "estandarte", "torre_vigia", "amuleto"]:
		check(WorldVisuals.MARK_SPRITES.has(key), "MARK_SPRITES mapeia '%s'" % key)
		var rel: String = String(WorldVisuals.MARK_SPRITES[key])
		check(SpriteSheet.exists("res://assets/art/" + rel), "MARK_SPRITES['%s'] aponta para sprite existente" % key)
