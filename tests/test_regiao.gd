extends TestCase
## Região de verdade (data/mapa/pedravale.res, 600 × 480), não o mapa pequeno dos testes de
## jogo: vila com o centro antigo, trilhas alcançáveis e âncoras de spawn só na floresta.

## Onde o centro antigo (x 0..22 do mapa de teste) foi posto (tools/mapa/gerar_pedravale.py).
const CORE := Vector2i(70, 205)
const GATE := Vector2i(158, 212)
## Fim das três trilhas, as duas pontes do rio e as clareiras do Pinheiral.
const DESTINOS: Array[Vector2i] = [Vector2i(558, 222), Vector2i(533, 150), Vector2i(528, 296),
	Vector2i(112, 446), Vector2i(400, 446), Vector2i(566, 222), Vector2i(545, 150)]

var region: MapData


func before_each() -> void:
	region = load(WorldLayout.DEFAULT_MAP)
	WorldLayout.use(region)


func after_each() -> void:
	WorldLayout.use(null)


func test_tamanho_e_nascimento_na_vila() -> void:
	eq(region.size, Vector2i(600, 480))
	var spawn: Vector3 = WorldLayout.spawn_point()
	eq(WorldLayout.zone(floori(spawn.x), floori(spawn.z)), 1, "nasce na Vila de Pedravale")


func test_centro_da_vila_igual_ao_mapa_antigo() -> void:
	var old: MapData = load(WorldLayout.default_path)
	check(old != region, "mapa de teste separado")
	for z: int in 18:
		for x: int in 23:
			var i: int = old.index(x, z)
			var j: int = region.index(x + CORE.x, z + CORE.y)
			var ch: String = String.chr(old.cells[i])
			if ch == "w":
				continue  # ninho fixo do mapa antigo: fora do centro da vila
			eq(String.chr(region.cells[j]), ch, "tile (%d, %d)" % [x, z])
			eq(region.heights[j], old.heights[i], "altura (%d, %d)" % [x, z])


func test_portao_trilhas_e_pontes_alcancaveis() -> void:
	var start: Vector3 = WorldLayout.spawn_point()
	var seen: Dictionary = _reach(Vector2i(floori(start.x), floori(start.z)))
	check(seen.has(GATE), "Portão Leste")
	for d: Vector2i in DESTINOS:
		check(seen.has(d), "%s alcançável a pé" % d)
	# quase toda a região andável se alcança (bolsões isolados são aviso do compilador)
	var walkable: int = 0
	for z: int in region.size.y:
		for x: int in region.size.x:
			if not WorldLayout.BLOCKING.contains(String.chr(region.cells[region.index(x, z)])):
				walkable += 1
	check(seen.size() > walkable * 0.99, "%d de %d tiles andáveis alcançáveis" % [seen.size(), walkable])


func test_sem_pontos_fixos_de_mob() -> void:
	eq(WorldLayout.wolf_dens().size(), 0, "lobos vêm do diretor de spawn")
	eq(WorldLayout.animals().size(), 0, "animais vêm do diretor de spawn")


func test_ancoras_so_na_floresta() -> void:
	var per_zone: Dictionary = {}
	for i: int in region.anchor_count():
		var t: Vector2i = region.anchor_tile(i)
		var zone: int = WorldLayout.zone(t.x, t.y)
		per_zone[zone] = int(per_zone.get(zone, 0)) + 1
		check(WorldLayout.is_walkable(WorldLayout.cell_center(t.x, t.y)), "âncora %s andável" % t)
	eq(per_zone.keys().size(), 3, "só Orla, Mata e Pinheiral: %s" % [per_zone])
	for zone: int in [2, 3, 4]:
		check(int(per_zone.get(zone, 0)) > 100, "zona %d com âncoras (%d)" % [zone, per_zone.get(zone, 0)])
	var vila_dens: int = 0
	for i: int in region.zones.size():
		if region.zones[i] == 1:
			vila_dens = maxi(vila_dens, region.density[i])
	eq(vila_dens, 0, "vila sem densidade de spawn")


func test_lobos_e_urso_tem_ancora() -> void:
	var cats: Dictionary = {}
	for i: int in region.anchor_count():
		cats[region.anchor_cat(i)] = true
	for cat: int in [SpawnTables.Cat.PEQUENO, SpawnTables.Cat.MEDIO, SpawnTables.Cat.NINHO, SpawnTables.Cat.GRANDE]:
		check(cats.has(cat), "categoria %d presente" % cat)


func _reach(start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not seen.has(n) and region.in_bounds(n.x, n.y) \
					and not WorldLayout.BLOCKING.contains(String.chr(region.cells[region.index(n.x, n.y)])) \
					and WorldLayout.can_step(c, n):
				seen[n] = true
				queue.append(n)
	return seen


func test_mundo_real_povoa_a_floresta_pelo_diretor() -> void:
	Session.start_server(":memory:")
	var world: World = preload("res://scenes/world/world.tscn").instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	var player: Player = world.get_player(1)
	eq(tree.get_nodes_in_group("wolves").size() + tree.get_nodes_in_group("animals").size(), 0,
		"sem pontos fixos: ninguém nasce longe dos jogadores")
	var director: SpawnDirector = world.spawn_director
	director.set_physics_process(false)
	director.rng.seed = 20261203  # sorteio fixo: sem semente, às vezes nenhum ninho de lobo abria em 2 min
	director.phase_override = 0.3
	player.position = WorldLayout.cell_center(240, 216)  # Orla
	for _i: int in 240:  # 2 min de jogo
		director.tick(0.5)
	var orla: int = world.monsters.get_child_count()
	check(orla >= 20, "a Orla em volta do jogador se povoa (%d)" % orla)
	for m: Node3D in world.monsters.get_children():
		check(m is Animal and not Fauna.is_hostile(m.species), "na Orla só bicho manso: %s" % m.name)
	player.position = WorldLayout.cell_center(400, 230)  # Floresta das Bruxas
	for _i: int in 240:
		director.tick(0.5)
	check(tree.get_nodes_in_group("wolves").size() > 0, "a Mata tem lobos")
	world.queue_free()
	await frames(1)
	Session.stop_server()
