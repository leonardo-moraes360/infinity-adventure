extends TestCase
## Validação dos 36 ativos de Flora Síntese 5 (Rodadas 1 e 2 · 72 ppu), seus normal maps OpenGL
## e a integração em biomas, variações, beiras, tufos secos, nós botânicos e estados pós-colheita (COL-01).

const FLORA_PROPS: Array[String] = [
	# Rodada 1 — 11 props base
	"res://assets/art/props/arvore_carvalho.png",
	"res://assets/art/props/arvore_pinheiro.png",
	"res://assets/art/props/arvore_frutifera.png",
	"res://assets/art/props/arvore_seca.png",
	"res://assets/art/props/arvore_queimada.png",
	"res://assets/art/props/arvore_salgueiro.png",
	"res://assets/art/props/arbusto.png",
	"res://assets/art/props/arbusto_frutifero.png",
	"res://assets/art/props/no_raiz_de_bruxa.png",
	"res://assets/art/props/no_flor_da_lua.png",
	"res://assets/art/props/no_musgo_de_veio.png",
	# Rodada 2 — 8 novos props e estados pós-colheita
	"res://assets/art/props/marca_pinheiro_gigante.png",
	"res://assets/art/props/arvore_frutifera_esgotado.png",
	"res://assets/art/props/moita_fechada.png",
	"res://assets/art/props/toco_cortado.png",
	"res://assets/art/props/arbusto_esgotado.png",
	"res://assets/art/props/arbusto_frutifero_esgotado.png",
	"res://assets/art/props/beira_raizes.png",
	"res://assets/art/props/beira_pedras.png",
	# Rodada 2 — 14 variações _2/_3 (3/3 por espécie)
	"res://assets/art/props/arvore_carvalho_2.png",
	"res://assets/art/props/arvore_carvalho_3.png",
	"res://assets/art/props/arvore_pinheiro_2.png",
	"res://assets/art/props/arvore_pinheiro_3.png",
	"res://assets/art/props/arvore_frutifera_2.png",
	"res://assets/art/props/arvore_frutifera_3.png",
	"res://assets/art/props/arvore_seca_2.png",
	"res://assets/art/props/arvore_seca_3.png",
	"res://assets/art/props/arvore_queimada_2.png",
	"res://assets/art/props/arvore_queimada_3.png",
	"res://assets/art/props/arvore_salgueiro_2.png",
	"res://assets/art/props/arvore_salgueiro_3.png",
	"res://assets/art/props/arbusto_2.png",
	"res://assets/art/props/arbusto_3.png",
	# Rodada 2B — 3 nós botânicos opcionais (vila + COL-03)
	"res://assets/art/props/no_trigo.png",
	"res://assets/art/props/no_cardo_cinza.png",
	"res://assets/art/props/no_junco.png",
]


func test_props_de_flora_existem_a_72_ppu_com_normal_volumetrico() -> void:
	for png: String in FLORA_PROPS:
		check(SpriteSheet.exists(png), "sprite de flora existe: %s" % png)
		var meta: Dictionary = SpriteSheet.read_meta(png)
		eq(int(meta.get("pixelsPerUnit", 0)), 72, "%s usa 72 ppu" % png)
		check(meta.has("pivot"), "%s declara pivô no JSON" % png)
		var nrm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(nrm), "normal map existe: %s" % nrm)
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(n_img.get_size(), a_img.get_size(), "%s normal tem mesmo tamanho que albedo" % png)
		var non_flat: int = 0
		var bad_z: int = 0
		for y: int in range(0, a_img.get_height(), 2):
			for x: int in range(0, a_img.get_width(), 2):
				if a_img.get_pixel(x, y).a > 0.5:
					var c: Color = n_img.get_pixel(x, y)
					if c.b <= 0.5:
						bad_z += 1
					if absf(c.r - 0.5) > 0.03 or absf(c.g - 0.5) > 0.03:
						non_flat += 1
		eq(bad_z, 0, "%s normal map tem Z > 0.5 em todas as amostras" % png)
		check(non_flat > 5, "%s normal map é volumétrico (%d amostras)" % [png, non_flat])
		var sp: Sprite3D = SpriteSheet.make_billboard(png)
		check(sp.material_override != null, "%s instancia billboard com normal map" % png)
		sp.free()


func test_tufos_de_capim_seco_e_flores_tem_base_rente_e_72_ppu() -> void:
	for name: String in ["capim", "capim_seco", "flores"]:
		eq(PixelTextures.px_per_unit(name), 72.0, "%s usa 72 ppu em PixelTextures" % name)
		var tex: Texture2D = PixelTextures.get_texture(name)
		var img: Image = tex.get_image()
		var bottom_opaque: int = 0
		var y_last: int = img.get_height() - 1
		for x: int in img.get_width():
			if img.get_pixel(x, y_last).a > 0.5:
				bottom_opaque += 1
		check(bottom_opaque > 0, "%s encosta na linha inferior y=%d para o grass.gdshader" % [name, y_last])
		var nrm: Texture2D = PixelTextures.get_normal(name)
		check(nrm != null and nrm.get_size() == tex.get_size(), "%s tem _n.png do mesmo tamanho" % name)
	eq(WorldVisuals.grass_texture_for_zone(1), "capim", "Vila usa capim verde")
	eq(WorldVisuals.grass_texture_for_zone(4), "capim_seco", "Pinheiral das Cinzas usa capim seco")
	eq(WorldVisuals.grass_texture_for_zone(6), "capim_seco", "Colinas do Norte usa capim seco")


func test_biomas_e_world_visuals_usam_todas_as_6_especies_e_3_variacoes() -> void:
	var seen: Dictionary = {}
	for zone: int in range(0, 7):
		for h: int in range(0, 100):
			var sp: String = Biomes.tree_for(zone, h)
			seen[sp] = true
			var path: String = WorldVisuals.tree_sprite_for(sp)
			check(SpriteSheet.exists(path), "sprite existe para espécie %s: %s" % [sp, path])
	for expected: String in ["carvalho", "pinheiro", "frutifera", "seca", "queimada", "salgueiro"]:
		check(seen.has(expected), "espécie %s aparece nos biomas" % expected)
	eq(WorldVisuals.tree_sprite_for("seca"), "res://assets/art/props/arvore_seca.png")
	eq(WorldVisuals.tree_sprite_for("queimada"), "res://assets/art/props/arvore_queimada.png")
	eq(WorldVisuals.tree_sprite_for("salgueiro"), "res://assets/art/props/arvore_salgueiro.png")
	# 3 variações (_1, _2, _3) ativas para todas as 6 árvores e arbusto
	for base: String in [
		"res://assets/art/props/arvore_carvalho.png",
		"res://assets/art/props/arvore_pinheiro.png",
		"res://assets/art/props/arvore_frutifera.png",
		"res://assets/art/props/arvore_seca.png",
		"res://assets/art/props/arvore_queimada.png",
		"res://assets/art/props/arvore_salgueiro.png",
		"res://assets/art/props/arbusto.png",
	]:
		var picked: Dictionary = {}
		for x: int in range(0, 24):
			picked[WorldVisuals.variant(base, x, x * 3 + 1)] = true
		eq(picked.size(), 3, "%s sorteia todas as 3 variações" % base)


func test_nos_de_flora_botanica_tem_sprite_dedicado() -> void:
	for item: String in ["raiz_de_bruxa", "flor_da_lua", "musgo_de_veio", "trigo", "cardo_cinza", "junco"]:
		var path: String = World.flora_node_sprite_path(item)
		check(not path.is_empty() and SpriteSheet.exists(path), "nó %s aponta para sprite dedicado: %s" % [item, path])
	eq(World.flora_node_sprite_path("item_inexistente"), "", "item sem sprite dedicado devolve vazio")


func test_estados_pos_colheita_beiras_e_marco_pinheiro_gigante() -> void:
	eq(WorldVisuals.depleted_sprite_for("O"), "res://assets/art/props/toco_cortado.png")
	eq(WorldVisuals.depleted_sprite_for("T"), "res://assets/art/props/toco_cortado.png")
	eq(WorldVisuals.depleted_sprite_for("F"), "res://assets/art/props/arvore_frutifera_esgotado.png")
	eq(WorldVisuals.depleted_sprite_for("b"), "res://assets/art/props/arbusto_esgotado.png")
	eq(WorldVisuals.depleted_sprite_for("B"), "res://assets/art/props/arbusto_frutifero_esgotado.png")
	# Alterna sprite entre cheio e esgotado via apply_prop_state
	var base: String = "res://assets/art/props/arvore_frutifera.png"
	var sp: Sprite3D = SpriteSheet.make_billboard(base)
	sp.set_meta(&"base_png", base)
	sp.set_meta(&"cell_ch", "F")
	WorldVisuals.apply_prop_state(sp, true)
	eq(sp.texture.resource_path, "res://assets/art/props/arvore_frutifera_esgotado.png", "frutífera troca para esgotada")
	WorldVisuals.apply_prop_state(sp, false)
	eq(sp.texture.resource_path, base, "frutífera volta para cheia após recarga")
	sp.free()
	# Beiras de paredão fora da vila (FLO-13)
	var edge_seen: Dictionary = {}
	for h: int in range(0, 12):
		edge_seen[WorldVisuals.cliff_edge_sprite_for(2, h)] = true
	check(edge_seen.has("res://assets/art/props/beira_raizes.png"), "beira_raizes aparece nas bordas de mata")
	check(edge_seen.has("res://assets/art/props/beira_pedras.png"), "beira_pedras aparece nas bordas de mata")
	# Marco pinheiro gigante (FLO-07)
	eq(WorldVisuals.MARK_SPRITES.get("pinheiro_gigante", ""), "props/marca_pinheiro_gigante.png")
	check(SpriteSheet.world_height("res://assets/art/props/marca_pinheiro_gigante.png") > 4.0, "pinheiro gigante tem presença de marco")
