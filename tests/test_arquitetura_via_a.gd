extends TestCase
## Verifica os ativos e a integração 3D + 2.5D da Arquitetura Via A (Síntese 5, 72 ppu):
## 10 texturas arquitetônicas 144×144 (+ normal maps), 11 props 2.5D 72 ppu (+ normal
## maps e JSON canônico), construtores de Stations3D e spawn no World em Pedravale.

const ARCH_TEXTURES: Array[String] = [
	"pedra",
	"pedra_lavrada",
	"pedra_seca",
	"reboco",
	"madeira",
	"telha",
	"ardosia",
	"chapa_ferro",
	"metal_pinho",
	"lona",
	"vidro_estufa",
]

const VIA_A_PROPS: Array[String] = [
	"forja_fornalha",
	"forja_bigorna",
	"oficina_maquina_corrente",
	"estufa_bancada_ervas",
	"serraria_serra_toras",
	"serraria_guarda_volumes",
	"quadro_avisos",
	"poco_praca",
	"poco",
	"portao_manivela",
	"portao_sino",
	"guarita_sacos_areia",
]


func test_texturas_arquitetonicas_72_ppu() -> void:
	for mat_name: String in ARCH_TEXTURES:
		var path: String = PixelTextures.ART_DIR + mat_name + ".png"
		var norm_path: String = PixelTextures.ART_DIR + mat_name + "_n.png"
		check(ResourceLoader.exists(path), "textura ausente: %s" % path)
		check(ResourceLoader.exists(norm_path), "normal map ausente: %s" % norm_path)
		var tex: Texture2D = PixelTextures.get_texture(mat_name)
		var norm: Texture2D = PixelTextures.get_normal(mat_name)
		check(tex != null and norm != null, "falha ao carregar %s" % mat_name)
		if tex and norm:
			eq(tex.get_size(), Vector2(144, 144), "%s deve ser 144x144 (2x2u @ 72 ppu)" % mat_name)
			eq(norm.get_size(), tex.get_size(), "normal map de %s com tamanho diferente" % mat_name)
		eq(PixelTextures.px_per_unit(mat_name), 72.0, "%s deve operar a 72 ppu" % mat_name)
		var mat: StandardMaterial3D = PixelTextures.material(mat_name)
		check(mat.normal_enabled and mat.normal_texture != null, "material %s sem normal map" % mat_name)
		check(is_equal_approx(mat.uv1_scale.x, 0.5), "uv1_scale de %s deve ser 72/144 = 0.5" % mat_name)
	# ART_PX_PER_UNIT base permanece 64.0 para eventual fallback não migrado; relevo (paredao/beirada) agora opera a 72 ppu (Seção 4)
	check(PixelTextures.ART_PX_PER_UNIT == 64.0, "ART_PX_PER_UNIT base deve permanecer 64.0")
	eq(PixelTextures.px_per_unit("paredao"), 72.0, "paredao migrado para 72 ppu (Seção 4)")


func test_props_via_a_72_ppu_com_normal_e_json() -> void:
	for prop_name: String in VIA_A_PROPS:
		var png: String = Stations3D.PROPS + prop_name + ".png"
		var norm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(png), "prop ausente: %s" % png)
		check(SpriteSheet.exists(norm), "normal map do prop ausente: %s" % norm)
		var meta: Dictionary = SpriteSheet.read_meta(png)
		eq(int(meta.get("pixelsPerUnit", 0)), 72, "%s deve declarar pixelsPerUnit=72" % prop_name)
		var pivot: Variant = meta.get("pivot")
		check(pivot is Dictionary and (pivot as Dictionary).has("x") and (pivot as Dictionary).has("y"), "%s pivot deve ser {x, y}" % prop_name)
		var tex: Texture2D = load(png)
		var ntex: Texture2D = load(norm)
		if tex and ntex:
			eq(ntex.get_size(), tex.get_size(), "normal map de %s com tamanho diferente" % prop_name)
		var sprite: Sprite3D = SpriteSheet.make_billboard(png)
		check(sprite != null and sprite.material_override != null, "billboard iluminado falhou para %s" % prop_name)
		sprite.free()


func test_stations3d_constroi_todas_as_7_estacoes() -> void:
	for id: String in Stations3D.STATION_IDS:
		var node: Node3D = Stations3D.build(id)
		check(node != null, "Stations3D.build('%s') retornou null" % id)
		if node == null:
			continue
		var meshes: int = 0
		var sprites: int = 0
		for child: Node in node.get_children():
			if child is MeshInstance3D:
				meshes += 1
			elif child is Sprite3D:
				sprites += 1
		check(meshes >= 3, "estação '%s' deve ter geometria 3D (>= 3 meshes), obteve %d" % [id, meshes])
		check(sprites >= 1, "estação '%s' deve ter ao menos 1 prop 2.5D, obteve %d" % [id, sprites])
		node.free()
	check(Stations3D.build("inexistente") == null, "id desconhecido deve retornar null")


func test_world_spawna_estacoes_e_quadro_em_pedravale() -> void:
	var prev_force: bool = World.force_visuals
	var prev_map: MapData = WorldLayout.data()
	World.force_visuals = true
	WorldLayout.use(load(WorldLayout.DEFAULT_MAP))
	var world_scene: PackedScene = load("res://scenes/world/world.tscn")
	check(world_scene != null, "scenes/world/world.tscn não carregou")
	if world_scene == null:
		WorldLayout.use(prev_map)
		World.force_visuals = prev_force
		return
	var world: World = world_scene.instantiate()
	tree.root.add_child(world)
	await frames(2)
	var board: Node = world.get_node_or_null("QuadroDeAvisos")
	check(board != null, "QuadroDeAvisos não foi criado no World")
	if board:
		check(board.get_node_or_null("quadro_avisos") is Sprite3D, "QuadroDeAvisos deve usar prop 2.5D")
	var stations: Node = world.get_node_or_null("Estacoes")
	check(stations != null, "container Estacoes não foi criado no World")
	if stations:
		for expected_name: String in ["EstacaoForja", "EstacaoOficina", "EstacaoEstufa", "EstacaoSerraria", "PortaoLeste"]:
			check(stations.get_node_or_null(expected_name) != null, "estação '%s' ausente em World/Estacoes" % expected_name)
	world.queue_free()
	await frames(2)
	WorldLayout.use(prev_map)
	World.force_visuals = prev_force
