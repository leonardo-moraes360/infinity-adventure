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
