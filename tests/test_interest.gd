extends TestCase
## Área de interesse (ADR 0003): 3 × 3 chunks para entrar, fora de 5 × 5 para sair.

var players: Node3D
var mobs: Node3D
var interest: Interest


func before_each() -> void:
	# região de grama de 256 × 256 (8 × 8 chunks), sem ligar para o mapa do jogo
	var m := MapData.new()
	m.size = Vector2i(256, 256)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(256 * 256)
	m.cells.fill(".".unicode_at(0))
	WorldLayout.use(m)
	players = Node3D.new()
	mobs = Node3D.new()
	tree.root.add_child(players)
	tree.root.add_child(mobs)
	interest = Interest.new()
	tree.root.add_child(interest)
	interest.setup([players, mobs] as Array[Node], players)


func after_each() -> void:
	for n: Node in [players, mobs, interest]:
		n.queue_free()
	WorldLayout.use(null)
	await frames(1)


func _entity(parent: Node, node_name: String, tile: Vector2) -> Node3D:
	var e := Node3D.new()
	e.name = node_name
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.public_visibility = false
	e.add_child(sync)
	e.position = Vector3(tile.x + 0.5, 0, tile.y + 0.5)
	parent.add_child(e)
	return e


func _sees(peer: int, e: Node) -> bool:
	return interest.sees(peer, e)


func test_diff_entra_em_3x3_e_sai_fora_de_5x5() -> void:
	var a := Object.new()
	var b := Object.new()
	var c := Object.new()
	var chunks := {a: Vector2i(5, 5), b: Vector2i(6, 6), c: Vector2i(7, 5)}
	var r: Array = Interest.diff(Vector2i(5, 5), {}, chunks)
	eq(r[0].size(), 2, "a e b entram (c está a 2 chunks)")
	check(not r[0].has(c), "c fica de fora")
	# c já visível a 2 chunks: continua; a 3 chunks: sai
	r = Interest.diff(Vector2i(5, 5), {c: true}, {c: Vector2i(7, 5)})
	eq(r[1].size(), 0, "histerese mantém c")
	r = Interest.diff(Vector2i(5, 5), {c: true}, {c: Vector2i(8, 5)})
	eq(r[1], [c], "c sai fora de 5 × 5")
	r = Interest.diff(Vector2i(5, 5), {c: true}, {})
	eq(r[1], [c], "entidade removida sai")
	for o: Object in [a, b, c]:
		o.free()


func test_jogador_ve_so_o_que_esta_perto() -> void:
	var p := _entity(players, "5", Vector2(40, 40))  # chunk (1, 1)
	var near := _entity(mobs, "Perto", Vector2(70, 10))  # chunk (2, 0): vizinho
	var far := _entity(mobs, "Longe", Vector2(130, 40))  # chunk (4, 1): 3 chunks
	interest.refresh()
	check(_sees(5, p), "dono vê o próprio personagem")
	check(_sees(5, near), "vê o vizinho")
	check(not _sees(5, far), "não vê o distante")
	eq(interest.visible_count(5), 1, "só o lobo perto na conta")


func test_histerese_ao_andar() -> void:
	var p := _entity(players, "5", Vector2(40, 40))  # chunk (1, 1)
	var mob := _entity(mobs, "Mob", Vector2(70, 40))  # chunk (2, 1)
	interest.refresh()
	check(_sees(5, mob), "entrou")
	p.position.x = 10.5  # chunk (0, 1): mob a 2 chunks
	interest.refresh()
	check(_sees(5, mob), "continua visível a 2 chunks")
	mob.position.x = 100.5  # chunk (3, 1): 3 chunks
	interest.refresh()
	check(not _sees(5, mob), "saiu a 3 chunks")


func test_dois_jogadores_distantes_nao_se_veem() -> void:
	var a := _entity(players, "5", Vector2(10, 10))
	var b := _entity(players, "7", Vector2(200, 200))
	interest.refresh()
	check(not _sees(5, b) and not _sees(7, a), "longe: não se veem")
	check(_sees(5, a) and _sees(7, b), "cada um vê a si")
	b.position = Vector3(40.5, 0, 10.5)
	interest.refresh()
	check(_sees(5, b) and _sees(7, a), "perto: se veem")


func test_entidade_nova_aparece_no_proximo_frame() -> void:
	_entity(players, "5", Vector2(40, 40))
	interest.refresh()
	var item := _entity(mobs, "Item", Vector2(41, 41))
	await frames(2)
	check(_sees(5, item), "item no chão visível sem esperar o ciclo de 4 Hz")


func test_indice_reverso_quem_ve() -> void:
	var a := _entity(players, "5", Vector2(40, 40))  # chunk (1, 1)
	var b := _entity(players, "6", Vector2(200, 200))  # chunk (6, 6)
	var lobo := _entity(mobs, "Lobo", Vector2(70, 10))  # perto de 5
	interest.refresh()
	eq(interest.peers_seeing(lobo), PackedInt32Array([5]), "só o 5 vê o lobo")
	eq(Array(interest.peers_seeing(b)), [6], "o dono vê o próprio personagem")
	b.position = Vector3(75, 0, 20)
	interest.refresh()
	var who: Array = Array(interest.peers_seeing(lobo))
	who.sort()
	eq(who, [5, 6], "o 6 chegou perto")
	lobo.position = Vector3(250, 0, 250)
	interest.refresh()
	interest.refresh()
	eq(interest.peers_seeing(lobo).size(), 0, "ninguém vê depois que saiu de 5 × 5")
	check(a != null)
