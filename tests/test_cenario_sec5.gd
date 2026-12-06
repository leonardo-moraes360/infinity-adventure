extends TestCase
## Regressão da Seção 5 do Cenário (Fundos Parallax & Atmosfera · Síntese 5):
## 1) 4 camadas panorâmicas em `assets/art/fundo/`: `fundo_serra`, `fundo_mata`, `fundo_nuvens`, `fundo_front`.
## 2) Alfa estritamente binário (0/255), base inferior sólida nas camadas de relevo/orla, zero chroma magenta residual.
## 3) `Atmosphere` instancia todas as 4 camadas (com deriva de nuvens e camada do Front Leste) e
##    modula a tonalidade do horizonte dinamicamente entre dia, pôr do sol e noite.

const EXPECTED_LAYERS := {
	"fundo_serra.png": [Vector2i(320, 120), true],
	"fundo_mata.png": [Vector2i(320, 104), true],
	"fundo_nuvens.png": [Vector2i(320, 84), false],
	"fundo_front.png": [Vector2i(320, 112), true],
}


func test_camadas_parallax_existem_com_alfa_binario_e_sem_chroma() -> void:
	for fname: String in EXPECTED_LAYERS:
		var path: String = Atmosphere.FUNDO + fname
		check(ResourceLoader.exists(path), "existe %s" % path)
		var tex: Texture2D = load(path)
		var img: Image = tex.get_image()
		var spec: Array = EXPECTED_LAYERS[fname]
		eq(img.get_size(), spec[0], "%s tem tamanho esperado" % fname)
		var solid_bottom: bool = bool(spec[1])
		var partial_alpha: int = 0
		var magenta_px: int = 0
		var opaque_px: int = 0
		var bottom_holes: int = 0
		var w: int = img.get_width()
		var h: int = img.get_height()
		for y: int in range(h):
			for x: int in range(w):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.01 and c.a < 0.99:
					partial_alpha += 1
				if c.a >= 0.99:
					opaque_px += 1
					if minf(c.r, c.b) - c.g > 0.22 and c.r > 0.45 and c.b > 0.45:
						magenta_px += 1
				elif solid_bottom and y == h - 1:
					bottom_holes += 1
		eq(partial_alpha, 0, "%s tem alfa estritamente binário" % fname)
		eq(magenta_px, 0, "%s sem resíduos magenta chroma" % fname)
		eq(bottom_holes, 0, "%s tem base inferior sólida" % fname)
		check(opaque_px > 5000, "%s possui conteúdo visível (%d px)" % [fname, opaque_px])


func test_atmosphere_monta_4_camadas_e_ciclo_dia_noite() -> void:
	var atmo := Atmosphere.new()
	tree.root.add_child(atmo)
	eq(atmo._layers.size(), 4, "Atmosphere carrega as 4 camadas parallax (nuvens, serra, mata, front)")
	check(not atmo._mata_layer.is_empty(), "camada mata registrada")
	check(not atmo._front_layer.is_empty(), "camada front leste registrada")
	var day_tint: Color = Atmosphere.horizon_tint_for_phase(0.25)
	var dusk_tint: Color = Atmosphere.horizon_tint_for_phase(0.50)
	var night_tint: Color = Atmosphere.horizon_tint_for_phase(0.75)
	check(day_tint.r > 0.95 and day_tint.g > 0.95 and day_tint.b > 0.95, "dia mantém horizonte neutro claro")
	check(dusk_tint.r > dusk_tint.b + 0.10, "pôr do sol aquece o horizonte para âmbar")
	check(night_tint.b > night_tint.r + 0.15 and night_tint.r < 0.50, "noite esfria e escurece horizonte p/ índigo")
	atmo.queue_free()
