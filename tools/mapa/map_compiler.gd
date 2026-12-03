class_name MapCompiler
extends RefCounted
## Compila as camadas PNG + entidades.json de uma região num MapData (ADR 0003).
##
## Camadas em <dir>/: chao.png, objetos.png e altura.png (obrigatórias), zonas.png e
## densidade.png (opcionais), todas do mesmo tamanho, 1 pixel = 1 tile. Paleta em
## MapPalette (documentada em assets/mapa/PALETA.md).
##
## Qualquer problema vira erro com a posição do tile; o mapa só é gerado sem erros.

const MAX_ERRORS: int = 30

var errors: PackedStringArray = []
## Avisos não impedem a compilação (ex.: bolsões de grama cercados de árvores).
var warnings: PackedStringArray = []


## Compila a região em `dir` (caminho res:// ou absoluto). Retorna null se houver erros.
func compile(dir: String) -> MapData:
	errors.clear()
	warnings.clear()
	var chao: Image = _load(dir, "chao.png", true)
	var objetos: Image = _load(dir, "objetos.png", true)
	var altura: Image = _load(dir, "altura.png", true)
	var zonas: Image = _load(dir, "zonas.png", false)
	var densidade: Image = _load(dir, "densidade.png", false)
	var marcas: Image = _load(dir, "marcas.png", false)
	var ent: Dictionary = _load_json(dir.path_join("entidades.json"))
	if not errors.is_empty():
		return null
	var size := Vector2i(chao.get_width(), chao.get_height())
	for pair: Array in [["objetos.png", objetos], ["altura.png", altura], ["zonas.png", zonas], ["densidade.png", densidade], ["marcas.png", marcas]]:
		var img: Image = pair[1]
		if img != null and img.get_size() != size:
			_err("%s tem %s, mas chao.png tem %s" % [pair[0], img.get_size(), size])
	if not errors.is_empty():
		return null

	var m := MapData.new()
	m.size = size
	var n: int = size.x * size.y
	m.cells.resize(n)
	m.heights.resize(n)
	m.zones.resize(n)
	m.density.resize(n)
	var objs := PackedStringArray()
	objs.resize(n)
	for z: int in size.y:
		for x: int in size.x:
			var i: int = m.index(x, z)
			var c: Color = chao.get_pixel(x, z)
			var g: String = MapPalette.CHAO.get(MapPalette.hex(c), "")
			if c.a8 != 255 or g == "":
				_err("chao.png (%d, %d): cor #%s fora da paleta" % [x, z, MapPalette.hex(c)])
				g = "."
			m.cells[i] = g.unicode_at(0)
			var a: Color = altura.get_pixel(x, z)
			if a.r8 != a.g8 or a.r8 != a.b8 or a.r8 % MapPalette.ALTURA_PASSO != 0 or a.r8 / MapPalette.ALTURA_PASSO > MapPalette.MAX_LEVEL:
				_err("altura.png (%d, %d): #%s não é um nível (cinza múltiplo de %d, até %d)" % [x, z, MapPalette.hex(a), MapPalette.ALTURA_PASSO, MapPalette.MAX_LEVEL])
			else:
				m.heights[i] = a.r8 / MapPalette.ALTURA_PASSO
			var o: Color = objetos.get_pixel(x, z)
			if o.a8 != 0:
				var ch: String = MapPalette.OBJETOS.get(MapPalette.hex(o), "")
				if o.a8 != 255 or ch == "":
					_err("objetos.png (%d, %d): cor #%s fora da paleta" % [x, z, MapPalette.hex(o)])
				elif g == "~":
					_err("objetos.png (%d, %d): objeto sobre a água" % [x, z])
				else:
					objs[i] = ch
			if zonas != null:
				var zc: Color = zonas.get_pixel(x, z)
				var zid: Variant = MapPalette.ZONAS.get(MapPalette.hex(zc))
				if zid == null:
					_err("zonas.png (%d, %d): cor #%s fora da paleta" % [x, z, MapPalette.hex(zc)])
				else:
					m.zones[i] = zid
			if densidade != null:
				m.density[i] = densidade.get_pixel(x, z).r8
	_place_objects(m, objs)
	var forced: Dictionary = _place_marks(m, marcas)
	_place_entities(m, ent)
	if errors.is_empty():
		var reach: Dictionary = _check_reachable(m, ent)
		m.anchors = generate_anchors(m, reach)
		var bs: Array = Biomes.blend(m.size, m.zones)  # tinta e cicatriz (só cliente; ADR-0003 adendo A)
		m.tint = bs[0]
		m.scar = bs[1]
		for i: int in forced:
			m.scar[i] = forced[i]
		_check_trenches(m)
		_check_south_walls(m)
		_check_landmarks(m)
		_check_rite(m, ent)
	return m if errors.is_empty() else null


## Âncoras de spawn (doc "Spawn e densidade de mobs"): Poisson disk por categoria sobre o
## mapa inteiro, com semente fixa (mesmo mapa, mesmas âncoras). Um ponto vira âncora se:
## o tile é andável e alcançável (`reach`; vazio = não confere), não é escada, a zona tem
## tabela com alguma espécie da categoria e passa no sorteio da densidade (0 nunca, 255
## sempre). Ninho e grande ficam a 4+ tiles de trilha.
static func generate_anchors(m: MapData, reach: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	if m.density.is_empty() or m.density.count(0) == m.density.size():
		return out
	var rect := Rect2(Vector2.ZERO, Vector2(m.size))
	for cat: int in SpawnTables.CATEGORIES:
		var zones_ok: Dictionary = {}
		for zid: int in SpawnTables.ZONES:
			for sp: String in SpawnTables.ZONES[zid]["weights"]:
				if SpawnTables.SPECIES_CAT[sp] == cat:
					zones_ok[zid] = true
		if zones_ok.is_empty():
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 * (cat + 1)
		var radius: float = SpawnTables.CATEGORIES[cat]["radius"]
		for p: Vector2 in Poisson.sample(rect, radius, 104729 * (cat + 1)):
			var t := Vector2i(p.floor())
			var i: int = m.index(t.x, t.y)
			var roll: int = rng.randi_range(1, 255)  # sempre sorteia: o resto não depende do filtro
			if not zones_ok.has(int(m.zones[i])) or roll > m.density[i]:
				continue
			if WorldLayout.BLOCKING.contains(String.chr(m.cells[i])) or m.stairs.has(t):
				continue
			if not reach.is_empty() and not reach.has(t):
				continue
			if cat >= SpawnTables.Cat.NINHO and _near_trail(m, t, 4):
				continue
			out.append_array([t.x, t.y, cat])
	return out


static func _near_trail(m: MapData, t: Vector2i, r: int) -> bool:
	for z: int in range(t.y - r, t.y + r + 1):
		for x: int in range(t.x - r, t.x + r + 1):
			if m.in_bounds(x, z) and String.chr(m.cells[m.index(x, z)]) == "=":
				return true
	return false


## Objetos por cima do chão; casas viram blocos 2×2 (H no canto, h no resto).
func _place_objects(m: MapData, objs: PackedStringArray) -> void:
	var done: Dictionary = {}
	for z: int in m.size.y:
		for x: int in m.size.x:
			var i: int = m.index(x, z)
			var ch: String = objs[i]
			if ch == "" or done.has(i):
				continue
			if ch != "H":
				m.cells[i] = ch.unicode_at(0)
				continue
			var block: Array[Vector2i] = [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1), Vector2i(x + 1, z + 1)]
			var ok: bool = true
			for c: Vector2i in block:
				var ci: int = m.index(c.x, c.y)
				if not m.in_bounds(c.x, c.y) or objs[ci] != "H" or done.has(ci) or m.heights[ci] != m.heights[i]:
					ok = false
			if not ok:
				_err("objetos.png (%d, %d): casa precisa ser um bloco 2×2 inteiro no mesmo nível" % [x, z])
				done[i] = true
				continue
			for c: Vector2i in block:
				var ci: int = m.index(c.x, c.y)
				done[ci] = true
				m.cells[ci] = ("H" if c == block[0] else "h").unicode_at(0)


## marcas.png (adendo A): tipo por tile; marca que bloqueia vira célula "X". Devolve
## {índice: cicatriz 0–255} dos tiles com cicatriz forçada.
func _place_marks(m: MapData, marcas: Image) -> Dictionary:
	var forced: Dictionary = {}
	if marcas == null:
		return forced
	m.marks.resize(m.size.x * m.size.y)
	for z: int in m.size.y:
		for x: int in m.size.x:
			var c: Color = marcas.get_pixel(x, z)
			if c.a8 == 0:
				continue
			var i: int = m.index(x, z)
			if c.a8 == 255 and c.r8 == MapPalette.FORCA_CICATRIZ_RG[0] and c.g8 == MapPalette.FORCA_CICATRIZ_RG[1]:
				forced[i] = c.b8
				continue
			var def: Variant = MapPalette.MARCAS.get(MapPalette.hex(c))
			if c.a8 != 255 or def == null:
				_err("marcas.png (%d, %d): cor #%s fora da paleta" % [x, z, MapPalette.hex(c)])
				continue
			m.marks[i] = MapPalette.MARCA_TIPOS.find(def[0]) + 1
			if def[1]:
				if String.chr(m.cells[i]) == "~":
					_err("marcas.png (%d, %d): marca que bloqueia sobre a água" % [x, z])
				m.cells[i] = MapPalette.MARCA_BLOQUEIA.unicode_at(0)
	return forced


## Trincheira (§3.5, §8.8): toda célula a ≤ MAX_TRENCH_TO_RAMP passos (pela trincheira) de
## uma rampa encostada nela.
const MAX_TRENCH_TO_RAMP: int = 20


func _check_trenches(m: MapData) -> void:
	if m.marks.is_empty():
		return
	var trench: Dictionary = {}
	for z: int in m.size.y:
		for x: int in m.size.x:
			if m.mark_at(x, z) == "trincheira":
				trench[Vector2i(x, z)] = true
	if trench.is_empty():
		return
	var dist: Dictionary = {}
	var queue: Array[Vector2i] = []
	for r: Vector2i in m.ramps:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			var t: Vector2i = r + d
			if trench.has(t) and not dist.has(t):
				dist[t] = 0
				queue.append(t)
	while not queue.is_empty():
		var t: Vector2i = queue.pop_front()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if trench.has(n) and not dist.has(n):
				dist[n] = int(dist[t]) + 1
				queue.append(n)
	for t: Vector2i in trench:
		if not dist.has(t) or int(dist[t]) > MAX_TRENCH_TO_RAMP:
			_err("trincheira %s: a mais de %d tiles de uma rampa" % [t, MAX_TRENCH_TO_RAMP])
			return


## Paredão de 2+ níveis não pode ter a face para o sul (+Z): esconde o jogador (§3.5, §8.9).
func _check_south_walls(m: MapData) -> void:
	for z: int in m.size.y - 1:
		for x: int in m.size.x:
			if int(m.heights[m.index(x, z)]) - int(m.heights[m.index(x, z + 1)]) >= 2:
				_err("paredão (%d, %d): 2+ níveis com a face para o sul" % [x, z])
				return


## Marcos (§3.3, §8.3): aviso se algum tile andável fora da vila fica a mais de
## DIST_MARCO de um elemento alto.
const DIST_MARCO: int = 30


func _check_landmarks(m: MapData) -> void:
	if m.marks.is_empty():
		return
	var dist := PackedInt32Array()
	dist.resize(m.size.x * m.size.y)
	dist.fill(-1)
	var queue: Array[Vector2i] = []
	for z: int in m.size.y:
		for x: int in m.size.x:
			var v: int = m.marks[m.index(x, z)]
			if v > 0 and MapPalette.MARCAS.values().any(func(d: Array) -> bool: return d[0] == MapPalette.MARCA_TIPOS[v - 1] and d[2]):
				dist[m.index(x, z)] = 0
				queue.append(Vector2i(x, z))
	var far: int = 0
	var example: Vector2i = Vector2i(-1, -1)
	if queue.is_empty():
		warnings.append("nenhum elemento alto em marcas.png (§3.3)")
		return
	var head: int = 0
	while head < queue.size():
		var t: Vector2i = queue[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
				Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:  # distância em linha de visão (Chebyshev)
			var n: Vector2i = t + d
			if m.in_bounds(n.x, n.y) and dist[m.index(n.x, n.y)] < 0:
				dist[m.index(n.x, n.y)] = dist[m.index(t.x, t.y)] + 1
				queue.append(n)
	for z: int in m.size.y:
		for x: int in m.size.x:
			var i: int = m.index(x, z)
			if int(m.zones[i]) != 1 and _walkable(m, Vector2i(x, z)) and dist[i] > DIST_MARCO:
				far += 1
				if example.x < 0:
					example = Vector2i(x, z)
	if far > 0:
		warnings.append("%d tiles andáveis a mais de %d de um elemento alto, ex.: %s" % [far, DIST_MARCO, example])


## Pedra do Uivo (§3.8, §8.14): Círculo do Rito a ≥ 20 tiles da borda da arena e ≥ 12 de
## qualquer âncora de spawn, sem trincheira dentro.
const RITE_FROM_ARENA: int = 20
const RITE_FROM_ANCHOR: int = 12


func _check_rite(m: MapData, ent: Dictionary) -> void:
	var p: Variant = ent.get("pedra_uivo")
	if not p is Dictionary:
		return
	var arena: Vector2i = _tile(p.get("arena"), "arena da Pedra do Uivo")
	var circle: Vector2i = _tile(p.get("circulo"), "Círculo do Rito")
	var radius: float = float(p.get("raio", 7))
	if Vector2(circle - arena).length() - radius < RITE_FROM_ARENA:
		_err("Círculo do Rito %s: a menos de %d tiles da borda da arena" % [circle, RITE_FROM_ARENA])
	for i: int in m.anchor_count():
		if Vector2(m.anchor_tile(i) - circle).length() < RITE_FROM_ANCHOR:
			_err("Círculo do Rito %s: âncora de spawn %s a menos de %d tiles" % [circle, m.anchor_tile(i), RITE_FROM_ANCHOR])
			break
	for z: int in range(circle.y - 6, circle.y + 7):
		for x: int in range(circle.x - 6, circle.x + 7):
			if m.mark_at(x, z) == "trincheira":
				_err("Círculo do Rito %s: trincheira dentro dele" % circle)
				return


func _place_entities(m: MapData, ent: Dictionary) -> void:
	var spawn: Vector2i = _tile(ent.get("nascimento"), "nascimento")
	_mark(m, spawn, "@", "#", "nascimento")
	_mark(m, _tile(ent.get("mestre"), "mestre"), "M", "#", "mestre")
	for t: Variant in ent.get("ninhos_lobo", []):
		_mark(m, _tile(t, "ninho de lobo"), "w", ",", "ninho de lobo")
	for e: Variant in ent.get("escadas", []):
		var t: Vector2i = _tile(e.get("tile"), "escada")
		var side: String = e.get("sobe", "")
		if not WorldLayout.STAIR_DIRS.has(side):
			_err("escada %s: \"sobe\" deve ser n, s, l ou o" % t)
			continue
		var up := t + Vector2i(WorldLayout.STAIR_DIRS[side])
		var down := t - Vector2i(WorldLayout.STAIR_DIRS[side])
		if not m.in_bounds(up.x, up.y) or not m.in_bounds(down.x, down.y):
			_err("escada %s: topo ou pé fora do mapa" % t)
			continue
		var lv: int = m.heights[m.index(t.x, t.y)]
		if m.heights[m.index(up.x, up.y)] != lv + 1 or m.heights[m.index(down.x, down.y)] != lv:
			_err("escada %s: o topo (%s) deve estar 1 nível acima e o pé (%s) no mesmo nível" % [t, up, down])
		m.stairs[t] = side
	for e: Variant in ent.get("rampas", []):  # rampa de terra: mesma conta da escada (§3.5)
		var t: Vector2i = _tile(e.get("tile"), "rampa")
		var side: String = e.get("sobe", "")
		if not WorldLayout.STAIR_DIRS.has(side):
			_err("rampa %s: \"sobe\" deve ser n, s, l ou o" % t)
			continue
		var up := t + Vector2i(WorldLayout.STAIR_DIRS[side])
		var down := t - Vector2i(WorldLayout.STAIR_DIRS[side])
		if not m.in_bounds(up.x, up.y) or not m.in_bounds(down.x, down.y):
			_err("rampa %s: topo ou pé fora do mapa" % t)
			continue
		var lv: int = m.heights[m.index(t.x, t.y)]
		if m.heights[m.index(up.x, up.y)] != lv + 1 or m.heights[m.index(down.x, down.y)] != lv:
			_err("rampa %s: o topo (%s) deve estar 1 nível acima e o pé (%s) no mesmo nível" % [t, up, down])
		m.stairs[t] = side
		m.ramps[t] = side
	for e: Variant in ent.get("casas", []):
		var t: Vector2i = _tile(e.get("tile"), "casa")
		if m.in_bounds(t.x, t.y) and String.chr(m.cells[m.index(t.x, t.y)]) != "H":
			_err("casa %s em entidades.json não é o canto de uma casa em objetos.png" % t)
		m.house_facing[t] = e.get("fachada", "s")
	for e: Variant in ent.get("aldeoes", []):
		var home: Vector2i = _tile(e.get("casa"), "aldeão")
		var route: Array = []
		for p: Variant in e.get("rota", []):
			route.append(_tile(p, "rota de aldeão"))
		for c: Vector2i in [home] + route:
			if not _walkable(m, c):
				_err("aldeão %s: tile %s não é andável" % [e.get("tipo", "?"), c])
		m.villagers.append([e.get("tipo", ""), home, route])
	for e: Variant in ent.get("animais", []):
		var t: Vector2i = _tile(e.get("tile"), "animal")
		var sp: String = e.get("especie", "")
		if not Fauna.SPECIES.has(sp):
			_err("animal %s: espécie \"%s\" desconhecida" % [t, sp])
		elif not _walkable(m, t):
			_err("animal %s %s: tile não é andável" % [sp, t])
		m.animals.append([sp, t])


## Ninhos, aldeões e o Mestre precisam ser alcançáveis a pé a partir do nascimento (erro).
## Outros tiles andáveis isolados (bolsões cercados) só geram aviso.
## Devolve os tiles alcançáveis (tile -> true).
func _check_reachable(m: MapData, ent: Dictionary) -> Dictionary:
	var previous: MapData = WorldLayout._map
	WorldLayout.use(m)
	var start: Vector2i = _tile(ent.get("nascimento"), "nascimento")
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nb: Vector2i = c + d
			if not seen.has(nb) and _walkable(m, nb) and WorldLayout.can_step(c, nb):
				seen[nb] = true
				queue.append(nb)
	WorldLayout.use(previous)
	for t: Variant in ent.get("ninhos_lobo", []):
		if not seen.has(_tile(t, "ninho")):
			_err("ninho de lobo %s inalcançável a partir do nascimento" % [_tile(t, "ninho")])
	for v: Array in m.villagers:
		for c: Vector2i in [v[1]] + v[2]:
			if not seen.has(c):
				_err("aldeão %s: tile %s inalcançável a partir do nascimento" % [v[0], c])
	var mestre: Vector2i = _tile(ent.get("mestre"), "mestre")
	if not [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool: return seen.has(mestre + d)):
		_err("mestre %s sem tile vizinho alcançável" % mestre)
	var lost: Array[Vector2i] = []
	for z: int in m.size.y:
		for x: int in m.size.x:
			if _walkable(m, Vector2i(x, z)) and not seen.has(Vector2i(x, z)):
				lost.append(Vector2i(x, z))
	if not lost.is_empty():
		warnings.append("%d tiles andáveis isolados (inalcançáveis a pé), ex.: %s" % [lost.size(), lost.slice(0, 5)])
	return seen


func _walkable(m: MapData, c: Vector2i) -> bool:
	return m.in_bounds(c.x, c.y) and not WorldLayout.BLOCKING.contains(String.chr(m.cells[m.index(c.x, c.y)]))


func _mark(m: MapData, t: Vector2i, ch: String, ground: String, what: String) -> void:
	if not m.in_bounds(t.x, t.y):
		_err("%s %s fora do mapa" % [what, t])
		return
	var cur: String = String.chr(m.cells[m.index(t.x, t.y)])
	if cur != ground:
		_err("%s %s precisa estar em '%s' sem objeto (está em '%s')" % [what, t, ground, cur])
		return
	m.cells[m.index(t.x, t.y)] = ch.unicode_at(0)


func _tile(v: Variant, what: String) -> Vector2i:
	if v is Array and v.size() == 2:
		return Vector2i(int(v[0]), int(v[1]))
	_err("%s: esperado [x, z], veio %s" % [what, v])
	return Vector2i(-1, -1)


func _load(dir: String, file: String, required: bool) -> Image:
	var path: String = ProjectSettings.globalize_path(dir.path_join(file))
	if not FileAccess.file_exists(path):
		if required:
			_err("falta %s" % file)
		return null
	var img := Image.load_from_file(path)
	if img == null:
		_err("não consegui ler %s" % file)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


func _load_json(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path(path))
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		_err("entidades.json ausente ou inválido")
		return {}
	return parsed


func _err(msg: String) -> void:
	if errors.size() < MAX_ERRORS:
		errors.append(msg)
	elif errors.size() == MAX_ERRORS:
		errors.append("... (mais erros omitidos)")
