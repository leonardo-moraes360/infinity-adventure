extends TestCase
## Diretor de spawn por chunk (ADR 0003, etapa 4): âncoras do compilador e regras do diretor,
## num mapa sintético (o pedravale atual tem densidade 0 e não gera âncoras).

const SIZE: int = 128  # 4 × 4 chunks

var players: Node3D
var mobs: Node3D
var director: SpawnDirector


func _map(zone: int = 2, density: int = 255) -> MapData:
	var m := MapData.new()
	m.size = Vector2i(SIZE, SIZE)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(SIZE * SIZE)
	m.cells.fill(",".unicode_at(0))
	m.zones.fill(zone)
	m.density.fill(density)
	return m


func _director(m: MapData) -> SpawnDirector:
	m.anchors = MapCompiler.generate_anchors(m, {})
	WorldLayout.use(m)
	players = Node3D.new()
	mobs = Node3D.new()
	tree.root.add_child(players)
	tree.root.add_child(mobs)
	director = SpawnDirector.new()
	director.rng.seed = 42
	director.phase_override = 0.25  # dia
	director.spawn_fn = func(sp: String, pos: Vector3, home: Vector3) -> Node3D:
		var n := Node3D.new()
		n.add_user_signal("died")
		n.set_meta("species", sp)
		n.set_meta("home", home)
		n.position = pos
		mobs.add_child(n)
		return n
	director.setup(players, mobs, m)
	tree.root.add_child(director)
	director.set_physics_process(false)  # o teste avança o tempo
	return director


func _player(tile: Vector2) -> Node3D:
	var p := Node3D.new()
	p.position = Vector3(tile.x, 0, tile.y)
	players.add_child(p)
	return p


func _run(seconds: float) -> void:
	for _i: int in int(seconds * SpawnTables.TICK_HZ):
		director.tick(1.0 / SpawnTables.TICK_HZ)


func after_each() -> void:
	for n: Node in [players, mobs, director]:
		if is_instance_valid(n):
			n.queue_free()
	WorldLayout.use(null)
	await frames(1)


# --- Poisson e âncoras -----------------------------------------------------------

func test_poisson_deterministico_e_espacado() -> void:
	var rect := Rect2(0, 0, 100, 80)
	var a: PackedVector2Array = Poisson.sample(rect, 6.0, 7)
	eq(a, Poisson.sample(rect, 6.0, 7), "mesma semente, mesmos pontos")
	check(a != Poisson.sample(rect, 6.0, 8), "outra semente, outros pontos")
	check(a.size() > 100, "cobre a área (%d pontos)" % a.size())
	for i: int in a.size():
		check(rect.has_point(a[i]), "dentro do retângulo")
		for j: int in range(i + 1, a.size()):
			if a[i].distance_to(a[j]) < 6.0:
				check(false, "pontos %s e %s mais perto que o raio" % [a[i], a[j]])
				return


func test_ancoras_respeitam_zona_densidade_e_bloqueio() -> void:
	var m := _map()
	# metade oeste sem zona; faixa de árvores; canto sem densidade
	for z: int in SIZE:
		for x: int in SIZE:
			var i: int = m.index(x, z)
			if x < 32:
				m.zones[i] = 0
			if z >= 100:
				m.density[i] = 0
			if x == 64:
				m.cells[i] = "O".unicode_at(0)
	var anchors: PackedInt32Array = MapCompiler.generate_anchors(m, {})
	eq(anchors, MapCompiler.generate_anchors(m, {}), "determinístico")
	check(m.anchors.is_empty() and anchors.size() > 0, "gera âncoras")
	m.anchors = anchors
	var cats: Dictionary = {}
	for i: int in m.anchor_count():
		var t: Vector2i = m.anchor_tile(i)
		check(t.x >= 32, "nada na zona 0: %s" % t)
		check(t.y < 100, "nada com densidade 0: %s" % t)
		check(t.x != 64, "nada em árvore: %s" % t)
		cats[m.anchor_cat(i)] = true
	# Orla só tem espécies pequenas e médias
	eq(cats.keys().size(), 2, "categorias da Orla: %s" % [cats.keys()])
	check(not cats.has(SpawnTables.Cat.NINHO) and not cats.has(SpawnTables.Cat.GRANDE), "sem ninho nem grande")


func test_ninho_longe_da_trilha() -> void:
	var m := _map(3)
	for z: int in SIZE:
		m.cells[m.index(60, z)] = "=".unicode_at(0)
	m.anchors = MapCompiler.generate_anchors(m, {})
	var ninhos: int = 0
	for i: int in m.anchor_count():
		if m.anchor_cat(i) == SpawnTables.Cat.NINHO:
			ninhos += 1
			check(absi(m.anchor_tile(i).x - 60) > 4, "ninho a 4+ tiles da trilha: %s" % m.anchor_tile(i))
	check(ninhos > 0, "a Mata tem ninhos")


func test_densidade_zero_sem_ancoras() -> void:
	eq(MapCompiler.generate_anchors(_map(2, 0), {}).size(), 0)
	eq(WorldLayout.data().anchor_count(), 0, "pedravale atual não tem âncoras (etapa 5 pinta a densidade)")


# --- Diretor ------------------------------------------------------------------------

func test_preenche_o_orcamento_fora_da_vista() -> void:
	_director(_map())
	var p := _player(Vector2(48, 48))  # chunk (1, 1): ativa (0..2, 0..2)
	_run(120)
	var c := Vector2i(2, 2)
	var budget: int = roundi(director.chunk_budget(c))
	eq(budget, 8, "Orla cheia: 8 por chunk")
	eq(director.chunk_mobs(c).size(), budget, "chunk (2, 2) chega ao orçamento")
	eq(director.chunk_mobs(Vector2i(3, 3)).size(), 0, "fora do 3 × 3 não nasce nada")
	for n: Node3D in mobs.get_children():
		var home: Vector3 = n.get_meta("home")
		var d := Vector2(home.x - p.position.x, home.z - p.position.z)
		check(d.length() >= SpawnTables.MIN_PLAYER_DIST, "longe do jogador: %s" % home)
		check(absf(d.x) > SpawnTables.VIEW_HALF.x or absf(d.y) > SpawnTables.VIEW_HALF.y, "fora da tela: %s" % home)


func test_um_spawn_por_chunk_a_cada_intervalo() -> void:
	_director(_map())
	_player(Vector2(48, 48))
	_run(SpawnTables.SPAWN_GAP - 0.5)
	for c: Vector2i in director.active_chunks():
		check(director.chunk_mobs(c).size() <= 1, "no máximo 1 spawn em %s antes do intervalo" % c)


func test_mais_jogadores_mais_orcamento() -> void:
	_director(_map())
	_player(Vector2(48, 48))
	_player(Vector2(50, 48))
	_run(150)
	eq(director.chunk_mobs(Vector2i(2, 2)).size(), roundi(8 * SpawnTables.budget_factor(2)), "2 jogadores: ×1,4")


func test_noite_sem_passaros() -> void:
	_director(_map())
	director.phase_override = 0.7
	_player(Vector2(48, 48))
	_run(150)
	check(mobs.get_child_count() > 0, "nasceu algo")
	for n: Node3D in mobs.get_children():
		check(n.get_meta("species") != "passaro", "pássaro não nasce à noite")


func test_bando_de_lobos_e_limite_de_urso() -> void:
	_director(_map(4))
	_player(Vector2(48, 48))
	_run(400)
	var ursos: int = 0
	for n: Node3D in director.chunk_mobs(Vector2i(2, 2)):
		if n.get_meta("species") == "urso":
			ursos += 1
	check(ursos <= 1, "no máximo um urso por chunk (%d)" % ursos)
	var lobos: int = 0
	for n: Node3D in mobs.get_children():
		if n.get_meta("species") == "lobo":
			lobos += 1
	check(lobos >= 3, "lobos nascem em bando (%d)" % lobos)


func test_abate_vira_pressao_e_cooldown_maior() -> void:
	_director(_map())
	_player(Vector2(48, 48))
	_run(60)
	var c := Vector2i(2, 2)
	var victims: Array = director.chunk_mobs(c)
	check(victims.size() >= 3, "tem mobs para caçar")
	for n: Node3D in victims.slice(0, 3):
		n.emit_signal("died")
	eq(director.chunk_mobs(c).size(), victims.size() - 3, "mortos saem da conta")
	check(absf(director.chunk_pressure(c) - 3.0) < 0.01, "pressão 3")
	_run(60)
	var p: float = director.chunk_pressure(c)
	check(p < 3.0 * 0.91 and p > 3.0 * 0.89, "decai 10%% em 1 min (%.3f)" % p)
	eq(SpawnTables.pressure_factor(30.0), 3.0, "teto ×3")


func test_chunk_dorme_e_acorda() -> void:
	_director(_map())
	var p := _player(Vector2(48, 48))
	_run(90)
	var c := Vector2i(2, 2)
	var n: int = director.chunk_mobs(c).size()
	check(n > 0, "chunk povoado")
	p.position = Vector3(1000, 0, 1000)  # longe de tudo
	_run(SpawnTables.SLEEP_AFTER - 1.0)
	eq(director.chunk_mobs(c).size(), n, "ainda acordado")
	_run(2.0)
	eq(director.chunk_mobs(c).size(), 0, "dormiu: mobs saem do mundo")
	eq(director.chunk_sleeping(c), n, "fica a contagem")
	p.position = Vector3(48, 0, 48)
	_run(0.5)
	eq(director.chunk_mobs(c).size(), n, "acordou com os mesmos mobs")
	eq(director.chunk_sleeping(c), 0)


func test_lobo_do_diretor_nao_renasce() -> void:
	var wolf: Wolf = World.WolfScene.instantiate()
	wolf.respawns = false
	tree.root.add_child(wolf)
	var died: Array = [0]
	wolf.died.connect(func() -> void: died[0] += 1)
	check(wolf.server_take_damage(Wolf.MAX_HP, null), "morreu")
	eq(died[0], 1, "avisou a morte")
	wolf._server_tick(Wolf.RESPAWN_TIME + 1.0)
	check(wolf.is_dead(), "continua morto")
	wolf.free()


func test_spawn_padrao_cria_mobs_reais_e_remove_o_morto() -> void:
	var m := _map(3)
	m.anchors = MapCompiler.generate_anchors(m, {})
	WorldLayout.use(m)
	players = Node3D.new()
	mobs = Node3D.new()
	tree.root.add_child(players)
	tree.root.add_child(mobs)
	director = SpawnDirector.new()
	director.phase_override = 0.25
	director.setup(players, mobs, m)
	tree.root.add_child(director)
	director.set_physics_process(false)
	_player(Vector2(48, 48))
	_run(60)
	check(mobs.get_child_count() > 0, "nasceram mobs")
	var victim: Node3D = null
	for n: Node3D in mobs.get_children():
		check(n is Wolf or n is Animal, "lobo ou animal: %s" % n.name)
		check(not n.respawns, "%s não renasce sozinho" % n.name)
		check(WorldLayout.is_walkable(n.position), "%s em tile andável" % n.name)
		victim = n
	var hp: int = victim.MAX_HP if victim is Wolf else victim.max_hp()
	check(victim.server_take_damage(hp, null), "morreu")
	await tree.create_timer(SpawnDirector.CORPSE_TIME + 0.2).timeout
	check(not is_instance_valid(victim), "o corpo saiu do mundo")
