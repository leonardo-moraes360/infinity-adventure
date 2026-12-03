extends TestCase


## O mapa compilado das camadas PNG é idêntico ao antigo mapa ASCII (tests/fixtures).
func test_mapa_igual_ao_ascii_antigo() -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string("res://tests/fixtures/pedravale_ascii.txt").split("\n")
	var blank: int = lines.find("")
	var rows: PackedStringArray = lines.slice(0, blank)
	var heights: PackedStringArray = lines.slice(blank + 1, blank + 1 + rows.size())
	eq(WorldLayout.height(), rows.size(), "linhas")
	eq(WorldLayout.width(), rows[0].length(), "colunas")
	for z: int in rows.size():
		var got: String = ""
		var got_h: String = ""
		for x: int in WorldLayout.width():
			got += WorldLayout.cell(x, z)
			got_h += str(WorldLayout.level(x, z))
		eq(got, rows[z], "linha %d" % z)
		eq(got_h, heights[z], "altura da linha %d" % z)


func test_marcos_unicos() -> void:
	eq(WorldLayout.find_all("@").size(), 1, "nascimentos")
	eq(WorldLayout.find_all("M").size(), 1, "mestres")
	check(WorldLayout.wolf_dens().size() >= 8, "lobos suficientes")


func test_casas_completas() -> void:
	for h: Vector3 in WorldLayout.find_all("H"):
		var x: int = floori(h.x)
		var z: int = floori(h.z)
		eq(WorldLayout.cell(x + 1, z) + WorldLayout.cell(x, z + 1) + WorldLayout.cell(x + 1, z + 1), "hhh", "casa em %d,%d" % [x, z])


func test_nascimento_e_ninhos_andaveis() -> void:
	check(WorldLayout.is_walkable(WorldLayout.spawn_point()), "nascimento")
	for den: Vector3 in WorldLayout.wolf_dens():
		check(WorldLayout.is_walkable(den), "ninho %s" % den)
		eq(WorldLayout.ground("w"), WorldLayout.Ground.FLORESTA)


func test_aldeoes_em_lugar_andavel() -> void:
	for spec: Array in WorldLayout.villagers():
		check(Villager.KINDS.has(spec[0]), "tipo %s" % spec[0])
		for c: Vector2i in [spec[1]] + spec[2]:
			check(WorldLayout.is_walkable(WorldLayout.cell_center(c.x, c.y)), "%s em %s" % [spec[0], c])


func test_animais_em_lugar_andavel() -> void:
	check(not WorldLayout.animals().is_empty(), "mapa de teste tem animais fixos")
	for spot: Array in WorldLayout.animals():
		check(Fauna.SPECIES.has(spot[0]), "espécie %s" % spot[0])
		check(WorldLayout.is_walkable(WorldLayout.cell_center(spot[1].x, spot[1].y)), "%s em %s" % spot)
	for sp: String in ["esquilo", "veado", "passaro", "coelho", "cobra", "javali", "urso"]:
		check(Fauna.SPECIES.has(sp), "tem %s" % sp)


func test_floresta_alcancavel_a_pe() -> void:
	# busca em largura pelos tiles andáveis a partir do nascimento
	var start := Vector2i(floori(WorldLayout.spawn_point().x), floori(WorldLayout.spawn_point().z))
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not seen.has(n) and WorldLayout.is_walkable(WorldLayout.cell_center(n.x, n.y)) and WorldLayout.can_step(c, n):
				seen[n] = true
				queue.append(n)
	for den: Vector3 in WorldLayout.wolf_dens():
		check(seen.has(Vector2i(floori(den.x), floori(den.z))), "ninho %s inalcançável" % den)
	var mestre: Vector3 = WorldLayout.mestre_position()
	var adjacent: bool = false
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		adjacent = adjacent or seen.has(Vector2i(floori(mestre.x), floori(mestre.z)) + d)
	check(adjacent, "mestre inalcançável")


func test_slide_nao_atravessa_agua() -> void:
	var water: Vector3 = WorldLayout.find_all("~")[0]
	var from: Vector3 = water + Vector3(0, 0, -2)
	var pos: Vector3 = from
	for i: int in 40:
		pos = WorldLayout.slide(pos, Vector3(0, 0, 0.1))
	check(WorldLayout.is_walkable(pos), "terminou em tile andável")
	check(pos.z < water.z, "não entrou na água")


func test_iso_direcoes() -> void:
	var right: Vector3 = Iso.screen_to_world(Vector2.RIGHT)
	check(right.is_equal_approx(Iso.SCREEN_RIGHT), "direita")
	var back: Vector2 = Iso.world_to_screen(Iso.screen_to_world(Vector2(0.3, -0.8)))
	check(back.is_equal_approx(Vector2(0.3, -0.8)), "ida e volta %s" % back)


func test_alturas_do_mapa() -> void:
	for cell: Vector2i in WorldLayout.stairs():
		var up: Vector2 = WorldLayout.STAIR_DIRS[WorldLayout.stairs()[cell]]
		var top := cell + Vector2i(up)
		var bottom := cell - Vector2i(up)
		eq(WorldLayout.level(top.x, top.y), WorldLayout.level(cell.x, cell.y) + 1, "topo da escada %s" % cell)
		eq(WorldLayout.level(bottom.x, bottom.y), WorldLayout.level(cell.x, cell.y), "pé da escada %s" % cell)


func test_paredao_bloqueia_e_escada_passa() -> void:
	# praça (nível 0) logo abaixo do paredão da vila de cima: andar para o norte trava
	var pos := Vector3(8.5, 0, 5.5)
	for i: int in 30:
		pos = WorldLayout.slide(pos, Vector3(0, 0, -0.1))
	check(pos.z > 5.0, "não subiu o paredão: %s" % pos)
	eq(pos.y, 0.0, "continua no nível 0")
	# pela escada (11..13, 4) sobe até o nível 1
	pos = Vector3(12.5, 0, 5.5)
	for i: int in 30:
		pos = WorldLayout.slide(pos, Vector3(0, 0, -0.1))
	check(pos.z < 4.0, "subiu a escada: %s" % pos)
	check(is_equal_approx(pos.y, WorldLayout.LEVEL_HEIGHT), "chegou no nível 1: %s" % pos)
