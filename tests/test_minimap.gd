extends TestCase
## Fonte do minimapa: cores do mapa atual e blocos sob demanda.


func test_cores_do_terreno() -> void:
	var data := MinimapData.new()
	eq(data.size(), Vector2i(WorldLayout.width(), WorldLayout.height()))
	var agua: Vector3 = WorldLayout.find_all("~")[0]
	check(data.color_at(int(agua.x), int(agua.z)).b > 0.6, "água azul")
	eq(data.color_at(-1, 0), data.void_color(), "fora do mapa")


func test_blocos_sob_demanda() -> void:
	var m := Minimap.new()
	tree.root.add_child(m)
	var bloco: ImageTexture = m._chunk(Vector2i(0, 0))
	check(bloco != null, "bloco dentro do mapa")
	eq(bloco.get_size(), Vector2(Minimap.CHUNK, Minimap.CHUNK))
	check(m._chunk(Vector2i(50, 50)) == null, "fora do mapa não gera bloco")
	eq(m._chunks.size(), 2, "só os blocos pedidos ficam em cache")
	m.queue_free()


func test_mapa_da_regiao_gera_textura_e_converte_coordenadas() -> void:
	var prev: MapData = WorldLayout.data()
	WorldLayout.use(load(WorldLayout.DEFAULT_MAP))
	var wm := WorldMapWindow.new()
	tree.root.add_child(wm)
	wm.open_window()
	check(wm.visible, "abre o mapa da região")
	check(wm._map_tex != null, "textura completa gerada")
	eq(wm._map_tex.get_size(), Vector2(320, 240), "textura 1:1 com a região")
	check(wm._zone_centers.size() == 6, "todas as 6 zonas localizadas (%d)" % wm._zone_centers.size())
	var rect: Rect2 = wm.map_rect()
	var origin: Vector2 = wm.world_to_canvas(Vector3.ZERO)
	var center: Vector2 = wm.world_to_canvas(Vector3(160.0, 0.0, 120.0))
	eq(origin, rect.position, "origem no canto da textura")
	check(center.distance_to(rect.get_center()) < 1.0, "centro do mapa bate com o centro do canvas")
	wm.update_quests({
		"missao_badges": {"guarda": "historia"},
		"marcas": [{"p": [114.5, 114.5], "t": "ir", "g": false, "n": "Toco Grande"}],
		"missoes_detalhe": [{"nome": "Teste", "tipo": "historia", "passo": "Vá", "destino": [114.5, 114.5]}],
	})
	eq(wm.quest_targets.size(), 1, "destino de missão ativo carregado")
	wm.close_window()
	wm.queue_free()
	WorldLayout.use(prev)
