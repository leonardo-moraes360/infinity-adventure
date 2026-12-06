extends TestCase
## Regressão da Seção 4 do Cenário (Relevo 2.5D · Síntese 5 · 72 ppu):
## 1) `paredao.{png,_n.png}` e `beirada.{png,_n.png}` em 144×144 (2×2 m @ 72 ppu), 100% opacos, _n OpenGL.
## 2) `PixelTextures` usa 72 ppu (`uv1_scale = 0.5`), triplanar e normal map OpenGL.
## 3) Efeito 2.5D: `_edge_code` codifica 0.35 (terra) / 1.0 (água) no pé de paredão elevado,
##    0.0 no topo, e `Beirada` 3D (1.0 × 0.12 × 0.18) projeta sombra sobre o `Paredao`.

const RELIEF_MATERIALS: Array[String] = ["paredao", "beirada"]


func test_paredao_e_beirada_144x144_opacos_e_normais_opengl() -> void:
	for name_key: String in RELIEF_MATERIALS:
		var path: String = "res://assets/art/cenario/%s.png" % name_key
		var npath: String = "res://assets/art/cenario/%s_n.png" % name_key
		check(ResourceLoader.exists(path), "existe %s" % path)
		check(ResourceLoader.exists(npath), "existe %s" % npath)
		var img: Image = (load(path) as Texture2D).get_image()
		var nimg: Image = (load(npath) as Texture2D).get_image()
		eq(img.get_size(), Vector2i(144, 144), "%s tem 144x144 (2x2 m @ 72 ppu)" % name_key)
		eq(nimg.get_size(), Vector2i(144, 144), "%s_n tem 144x144" % name_key)
		var bad_alpha: int = 0
		var bad_z: int = 0
		var non_flat: int = 0
		for y: int in range(0, 144, 4):
			for x: int in range(0, 144, 4):
				if img.get_pixel(x, y).a < 0.99:
					bad_alpha += 1
				var nc: Color = nimg.get_pixel(x, y)
				if nc.b <= 0.5:
					bad_z += 1
				if absf(nc.r - 0.5) > 0.02 or absf(nc.g - 0.5) > 0.02:
					non_flat += 1
		eq(bad_alpha, 0, "%s 100%% opaco" % name_key)
		eq(bad_z, 0, "%s_n sem Z <= 0.5" % name_key)
		check(non_flat > 40, "%s_n volumétrico (%d amostras)" % [name_key, non_flat])


func test_pixel_textures_72ppu_triplanar_e_normal_map() -> void:
	for name_key: String in RELIEF_MATERIALS:
		check(is_equal_approx(PixelTextures.px_per_unit(name_key), 72.0), "px_per_unit(%s) == 72.0" % name_key)
		var mat: StandardMaterial3D = PixelTextures.material(name_key)
		check(mat != null, "material(%s) criado" % name_key)
		check(mat.uv1_triplanar and mat.uv1_world_triplanar, "material(%s) triplanar em mundo" % name_key)
		check(is_equal_approx(mat.uv1_scale.x, 0.5), "material(%s) uv1_scale == 0.5 (72/144)" % name_key)
		check(mat.normal_enabled and mat.normal_texture != null, "material(%s) normal OpenGL ativo" % name_key)


func test_efeito_25d_sombra_pe_de_paredao_e_beirada_saliente() -> void:
	var found_pair := false
	for z: int in range(1, WorldLayout.height() - 1):
		for x: int in range(1, WorldLayout.width() - 1):
			if WorldLayout.is_stair(x, z):
				continue
			var lv: int = WorldLayout.level(x, z)
			for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var nz: int = z + d.y
				if WorldLayout.is_stair(nx, nz):
					continue
				if WorldLayout.level(nx, nz) > lv:
					var kind: int = WorldVisuals.ground_at(x, z)
					var prio: int = WorldVisuals.GROUND_PRIORITY[kind]
					var code_low: float = WorldVisuals._edge_code(x, z, nx, nz, kind, prio)
					var expected: float = 1.0 if kind == WorldLayout.Ground.AGUA else 0.35
					check(is_equal_approx(code_low, expected), "_edge_code pé de paredão (%d,%d)->(%d,%d) == %.2f" % [x, z, nx, nz, expected])
					var nkind: int = WorldVisuals.ground_at(nx, nz)
					var nprio: int = WorldVisuals.GROUND_PRIORITY[nkind]
					var code_top: float = WorldVisuals._edge_code(nx, nz, x, z, nkind, nprio)
					check(is_equal_approx(code_top, 0.0), "_edge_code topo de paredão == 0.0")
					found_pair = true
					break
			if found_pair:
				break
		if found_pair:
			break
	check(found_pair, "encontrou desnível sem escada no mapa")

	var root := Node3D.new()
	WorldVisuals._build_cliffs_and_stairs(root, Rect2i(0, 0, WorldLayout.width(), WorldLayout.height()))
	var relevo: Node3D = root.get_node_or_null("Relevo")
	check(relevo != null, "nó Relevo criado")
	if relevo != null:
		var paredao: MultiMeshInstance3D = relevo.get_node_or_null("Paredao")
		var beirada: MultiMeshInstance3D = relevo.get_node_or_null("Beirada")
		check(paredao != null and beirada != null, "Paredao e Beirada criados")
		if paredao != null and beirada != null:
			check(paredao.multimesh.instance_count > 0, "Paredao tem instâncias")
			check(beirada.multimesh.instance_count > 0, "Beirada tem instâncias")
			eq(beirada.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "Beirada projeta sombra 3D no Paredao")
			var lip_mesh: BoxMesh = beirada.multimesh.mesh as BoxMesh
			check(lip_mesh != null and lip_mesh.size.y >= 0.11 and lip_mesh.size.z >= 0.17, "Beirada tem perfil 3D saliente")
	root.free()
