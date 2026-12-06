extends TestCase
## Regressão dos 19 Tiles de Chão 2.5D (Seção 3 · 15 base + 4 trans_* · 72×72 @ 72 ppu · _n OpenGL)
## e da hierarquia física + shader de transições de 8 vizinhos (CONTRATO_TRANSICOES_CHAO_25D.md).

const BASE_TYPES: Array[String] = ["grama", "floresta", "trilha", "pedra", "agua"]
const TRANS_TILES: Array[String] = [
	"trans_margem_agua",
	"trans_borda_pedra",
	"trans_borda_trilha",
	"trans_borda_grama",
]


func _check_tile_pair(name: String) -> void:
	var png: String = "res://assets/art/tiles/%s.png" % name
	var nrm: String = SpriteSheet.normal_map_path(png)
	check(SpriteSheet.exists(png), "tile existe: %s" % png)
	check(SpriteSheet.exists(nrm), "normal map de tile existe: %s" % nrm)
	var a_img: Image = (load(png) as Texture2D).get_image()
	var n_img: Image = (load(nrm) as Texture2D).get_image()
	eq(a_img.get_size(), Vector2i(72, 72), "%s tem 72x72 (72 ppu)" % name)
	eq(n_img.get_size(), Vector2i(72, 72), "%s_n tem 72x72" % name)
	var bad_alpha: int = 0
	var bad_z: int = 0
	var non_flat: int = 0
	for y: int in range(0, 72, 2):
		for x: int in range(0, 72, 2):
			if a_img.get_pixel(x, y).a < 0.99:
				bad_alpha += 1
			var nc: Color = n_img.get_pixel(x, y)
			if nc.b <= 0.5:
				bad_z += 1
			if absf(nc.r - 0.5) > 0.02 or absf(nc.g - 0.5) > 0.02:
				non_flat += 1
	eq(bad_alpha, 0, "%s 100%% opaco" % name)
	eq(bad_z, 0, "%s_n sem Z inválido" % name)
	check(non_flat > 20, "%s_n volumétrico (%d amostras)" % [name, non_flat])


func test_tiles_base_e_transicao_sec3_72x72_opacos_e_volumetricos() -> void:
	for t: String in BASE_TYPES:
		for suf: String in ["", "_2", "_3"]:
			_check_tile_pair(t + suf)
	for tr: String in TRANS_TILES:
		_check_tile_pair(tr)


func test_hierarquia_fisica_e_variacoes_do_chao_25d() -> void:
	check(WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.AGUA] < WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.FLORESTA], "agua < floresta")
	check(WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.FLORESTA] < WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.TRILHA], "floresta < trilha")
	check(WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.TRILHA] < WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.GRAMA], "trilha < grama (grama cresce sobre borda da trilha)")
	check(WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.GRAMA] < WorldVisuals.GROUND_PRIORITY[WorldLayout.Ground.PEDRA], "grama < pedra")
	check(SpriteSheet.exists(WorldVisuals.SHORE_TEXTURE), "trans_margem_agua mapeada e existente")
	for kind: int in WorldVisuals.GROUND_TRANSITIONS:
		check(SpriteSheet.exists(String(WorldVisuals.GROUND_TRANSITIONS[kind])), "transição existe para kind=%d" % kind)
	for kind: int in WorldVisuals.GROUND_TEXTURES:
		var base: String = String(WorldVisuals.GROUND_TEXTURES[kind])
		var seen: Dictionary = {}
		for i: int in range(30):
			seen[WorldVisuals.variant(base, i, i * 3)] = true
		eq(seen.size(), 3, "WorldVisuals.variant() descobre 3 variações para %s" % base)


func test_ground_chunk_monta_multimesh_com_8_vizinhos_e_shader() -> void:
	var root := Node3D.new()
	WorldVisuals._build_ground(root, Rect2i(0, 0, 4, 4))
	var ground: Node = root.get_node_or_null(^"Ground")
	check(ground != null and ground.get_child_count() > 0, "Ground monta MultiMeshInstance3D")
	for child: Node in ground.get_children():
		var mmi := child as MultiMeshInstance3D
		check(mmi != null and mmi.multimesh != null, "filho é MultiMeshInstance3D")
		check(mmi.multimesh.use_custom_data, "usa INSTANCE_CUSTOM (W/E/N/S)")
		check(mmi.multimesh.use_colors, "usa COLOR (NW/NE/SW/SE)")
		var mat := mmi.multimesh.mesh.surface_get_material(0) as ShaderMaterial
		check(mat != null and mat.shader == WorldVisuals.GroundShader, "usa ground.gdshader")
	root.free()
