extends TestCase
## Biomas e cicatriz no compilador (story mapa-dados/003; cenario §3.1, §4.1, §4.2, §8.2).


func test_formula_da_cicatriz() -> void:
	eq(Biomes.scar_base(300), 0.0, "a oeste de X0: 0")
	check(absf(Biomes.scar_base(440) - 0.3536) < 0.001, "x 440 → 0,5^1,5 ≈ 0,35")
	eq(Biomes.scar_base(700), 1.0, "a leste de X1: 1")
	eq(float(Biomes.of_zone(4)["cicatriz_min"]), 0.55, "pinheiral: mínimo 0,55")
	eq(Biomes.of_zone(99), Biomes.of_zone(0), "zona desconhecida usa a padrão")


func test_mistura_na_fronteira() -> void:
	# 13 × 13 = 169 tiles; o centro vê 120 da zona 3 e 49 da zona 4 (exemplo de 4.1).
	var size := Vector2i(13, 13)
	var zones := PackedByteArray()
	zones.resize(169)
	for i: int in 169:
		zones[i] = 3 if i < 120 else 4
	var out: Array = Biomes.blend(size, zones)
	var tint: PackedByteArray = out[0]
	var c3 := Color(String(Biomes.of_zone(3)["tinta_chao"]))
	var c4 := Color(String(Biomes.of_zone(4)["tinta_chao"]))
	var want: Color = c3 * (120.0 / 169.0) + c4 * (49.0 / 169.0)
	var i: int = (6 * 13 + 6) * 3
	check(absi(tint[i] - roundi(want.r * 255.0)) <= 1 and absi(tint[i + 1] - roundi(want.g * 255.0)) <= 1,
		"tinta = 0,71·bruxas + 0,29·pinheiral")
	var scar: PackedByteArray = out[1]
	check(absf(scar[6 * 13 + 6] / 255.0 - (0.1 * 120.0 / 169.0 + 0.55 * 49.0 / 169.0)) < 0.01, "cicatriz mínima misturada")


func test_cicatriz_cresce_pela_trilha_central() -> void:
	var m: MapData = load("res://data/mapa/pedravale.res")
	var best_z: int = 0
	var best: int = 0
	for z: int in m.size.y:
		var c: int = 0
		for x: int in range(80, 580):
			if String.chr(m.cells[m.index(x, z)]) == "=":
				c += 1
		if c > best:
			best = c
			best_z = z
	var last: float = -1.0
	for x: int in range(80, 581):
		var v: float = m.scar_at(x, best_z)
		check(v >= last - 0.001, "monotônica em x %d (%.3f < %.3f)" % [x, v, last])
		last = v
	check(m.scar_at(80, best_z) < 0.05 and m.scar_at(580, best_z) > 0.8, "da vila ao front")
	eq(m.tint.size(), m.size.x * m.size.y * 3, "tinta por tile no MapData")


func test_sem_limiar_fixo_de_coluna() -> void:
	for path: String in ["res://src/client/client_main.gd", "res://src/world/world_visuals.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		check(not src.contains(">= 23") and not src.contains("FOREST_START_X"), "%s sem x >= 23" % path)
	eq(Biomes.tree_for(4, 0) in ["pinheiro", "seca", "queimada"], true, "pinheiral só tem pinheiro, seca ou queimada")
