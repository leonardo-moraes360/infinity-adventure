extends TestCase
## Visual do mapa por chunk (ADR 0003): monta 5 × 5 em volta do foco e descarta fora de 7 × 7.

var streamer: ChunkStreamer
var focus: Node3D


func before_each() -> void:
	var m := MapData.new()
	m.size = Vector2i(320, 256)  # 10 × 8 chunks de grama
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(m.size.x * m.size.y)
	m.cells.fill(".".unicode_at(0))
	m.cells[m.index(5, 5)] = "@".unicode_at(0)
	WorldLayout.use(m)
	focus = Node3D.new()
	focus.position = Vector3(5.5, 0, 5.5)
	tree.root.add_child(focus)
	streamer = ChunkStreamer.new()
	streamer.threaded = false  # um por update, previsível
	streamer.focus = focus
	tree.root.add_child(streamer)


func after_each() -> void:
	streamer.queue_free()
	focus.queue_free()
	WorldLayout.use(null)
	await frames(1)


func test_faixa_inclui_o_anel_de_fora() -> void:
	# anel: 17 tiles nos lados, 18 ao norte, 9 ao sul -> chunks de -1 a 10 em X e -1 a 8 em Z
	eq(WorldVisuals.chunk_range(), Rect2i(-1, -1, 12, 10))
	eq(WorldVisuals.chunk_tiles(Vector2i(-1, -1)), Rect2i(-17, -18, 17, 18), "canto do anel")
	check(not WorldVisuals.chunk_tiles(Vector2i(-2, 0)).has_area(), "fora do anel não desenha")


func test_monta_5x5_em_volta_do_foco() -> void:
	# foco no chunk (0, 0): de -2 a 2, recortado na faixa (que começa em -1): 4 × 4
	eq(streamer.loaded_chunks().size(), 16, "5 × 5 recortado no canto")
	focus.position = Vector3(160.5, 0, 128.5)  # chunk (5, 4): salto, monta tudo de uma vez
	streamer.update(false)
	await frames(1)
	var loaded: Array = streamer.loaded_chunks()
	# 5 × 5 novos + (2, 1) e (2, 2), antigos a 3 chunks do novo centro (histerese)
	eq(loaded.size(), 27, "5 × 5 + 2 antigos dentro de 7 × 7")
	check(not loaded.has(Vector2i(0, 0)), "descartou o canto distante")
	check(loaded.has(Vector2i(3, 2)) and loaded.has(Vector2i(7, 6)), "bordas do 5 × 5")


func test_descarta_so_fora_de_7x7_e_monta_um_por_frame() -> void:
	focus.position = Vector3(160.5, 0, 128.5)  # chunk (5, 4)
	streamer.update(false)
	focus.position.x += 32.0  # chunk (6, 4): um passo, monta aos poucos
	streamer.update(false)
	var loaded: Array = streamer.loaded_chunks()
	check(loaded.has(Vector2i(3, 4)), "chunk a 3 do novo centro continua (histerese)")
	eq(loaded.size(), 26, "só um chunk novo neste frame")
	for i: int in 6:
		streamer.update(false)
	eq(streamer.loaded_chunks().size(), 30, "5 colunas de 5 + a coluna antiga a 3")
	check(streamer.get_child_count() >= 30, "nós na árvore")


func test_monta_em_thread_sem_travar() -> void:
	streamer.threaded = true
	focus.position = Vector3(160.5, 0, 128.5)  # chunk (5, 4)
	streamer.update(false)
	focus.position.x += 32.0  # um passo: o chunk novo vai para a thread
	streamer.update(false)
	# (2, 1) e (2, 2) saíram (a 4 do novo centro); a coluna 8 ainda está na thread
	eq(streamer.loaded_chunks().size(), 25, "nada novo ainda na árvore")
	for i: int in 300:
		if streamer.loaded_chunks().size() == 30:
			break
		streamer.update(false)
		await frames(1)
	eq(streamer.loaded_chunks().size(), 30, "os 5 chunks novos chegaram (25 + 5)")
	check(streamer.loaded_chunks().has(Vector2i(8, 6)), "canto novo montado")


func test_chunk_tem_chao_e_capim() -> void:
	var node: Node3D = WorldVisuals.build_chunk(Vector2i(1, 1))
	check(node.has_node("Ground") and node.has_node("Props"), "partes do chunk")
	var tiles := 0
	for mmi: MultiMeshInstance3D in node.get_node("Ground").get_children():
		tiles += mmi.multimesh.instance_count
	eq(tiles, 32 * 32, "um quadrado de chão por tile")
	node.free()
