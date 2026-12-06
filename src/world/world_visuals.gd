class_name WorldVisuals
extends RefCounted
## Tudo o que o cliente desenha a partir de WorldLayout: chão com bordas irregulares,
## anel de cenário em volta do mapa, árvores e arbustos (sprites), casas em geometria,
## lanternas e capim com vento. Só visual; o servidor não usa nada daqui.
##
## O desenho é por chunk (WorldLayout.CHUNK, ADR 0003): build_chunk() monta um Node3D com
## tudo o que fica nos tiles daquele chunk (o anel de fora do mapa também é dividido em
## chunks, de coordenada negativa). ChunkStreamer carrega e descarta chunks em volta da
## câmera; build() monta todos de uma vez (testes e mapas pequenos).

const ART: String = "res://assets/art/"
const GroundShader: Shader = preload("res://src/world/ground.gdshader")
const GrassShader: Shader = preload("res://src/world/grass.gdshader")

const GROUND_TEXTURES: Dictionary = {
	WorldLayout.Ground.GRAMA: "res://assets/art/tiles/grama.png",
	WorldLayout.Ground.FLORESTA: "res://assets/art/tiles/floresta.png",
	WorldLayout.Ground.TRILHA: "res://assets/art/tiles/trilha.png",
	WorldLayout.Ground.PEDRA: "res://assets/art/tiles/pedra.png",
	WorldLayout.Ground.AGUA: "res://assets/art/tiles/agua.png",
}

## Quem cobre quem na borda entre dois tipos de chão (camadas físicas reais 2.5D:
## Pedra elevada > Grama que cresce sobre a borda > Trilha rebaixada > Floresta > Água).
const GROUND_PRIORITY: Dictionary = {
	WorldLayout.Ground.AGUA: 0,
	WorldLayout.Ground.FLORESTA: 1,
	WorldLayout.Ground.TRILHA: 2,
	WorldLayout.Ground.GRAMA: 3,
	WorldLayout.Ground.PEDRA: 4,
}
## Textura intermediária (72×72 @ 72 ppu) de transição por tipo de chão.
const GROUND_TRANSITIONS: Dictionary = {
	WorldLayout.Ground.FLORESTA: "res://assets/art/tiles/trans_borda_grama.png",
	WorldLayout.Ground.TRILHA: "res://assets/art/tiles/trans_borda_trilha.png",
	WorldLayout.Ground.GRAMA: "res://assets/art/tiles/trans_borda_grama.png",
	WorldLayout.Ground.PEDRA: "res://assets/art/tiles/trans_borda_pedra.png",
}
const SHORE_TEXTURE: String = "res://assets/art/tiles/trans_margem_agua.png"
## Quanto cada tile avança sobre o vizinho de prioridade menor (em unidades).
const GROUND_EXTEND: float = 0.28

## Sprite de cada caractere do mapa: lista de candidatos (o primeiro que existir).
## Variações <nome>_2.png, <nome>_3.png... são sorteadas por tile, de forma fixa.
const PROP_SPRITES: Dictionary = {
	"O": ["props/arvore_carvalho.png"],
	"T": ["props/arvore_pinheiro.png"],
	"F": ["props/arvore_frutifera.png", "props/arvore_carvalho.png"],
	"b": ["props/arbusto.png"],
	"B": ["props/arbusto_frutifero.png", "props/arbusto.png"],
	"P": ["props/poco.png"],
	"M": ["personagens/mestre_de_classes.png"],
}

## Sprite de cada espécie de árvore retornada por Biomes.tree_for().
const TREE_SPECIES_SPRITES: Dictionary = {
	"carvalho": "props/arvore_carvalho.png",
	"pinheiro": "props/arvore_pinheiro.png",
	"frutifera": "props/arvore_frutifera.png",
	"seca": "props/arvore_seca.png",
	"queimada": "props/arvore_queimada.png",
	"salgueiro": "props/arvore_salgueiro.png",
}

## Espécies de bioma que substituem árvores de madeira ("O"/"T") dentro do mapa.
const BIOME_TIMBER_SPECIES: Array[String] = ["seca", "queimada", "salgueiro"]

## Sprite de estado pós-colheita / esgotado para fontes coletáveis do mapa (COL-01).
const DEPLETED_PROP_SPRITES: Dictionary = {
	"O": "props/toco_cortado.png",
	"T": "props/toco_cortado.png",
	"F": "props/arvore_frutifera_esgotado.png",
	"b": "props/arbusto_esgotado.png",
	"B": "props/arbusto_frutifero_esgotado.png",
}

## Massa densa de mata fechada na orla do mapa (FLO-10) e beiras de paredão fora da vila (FLO-13).
const DENSE_BUSH_SPRITE: String = "props/moita_fechada.png"
const CLIFF_EDGE_ROOTS_SPRITE: String = "props/beira_raizes.png"
const CLIFF_EDGE_STONES_SPRITE: String = "props/beira_pedras.png"

## Zonas secas/queimadas que usam tufo de capim seco (FLO-11: Pinheiral das Cinzas e Colinas do Norte).
const DRY_GRASS_ZONES: Array[int] = [4, 6]

## Sprite de cada marca de marcas.png (ADR-0003 adendo A · Síntese 5 72 ppu em tools/art/cenario_sec2.py).
const MARK_SPRITES: Dictionary = {
	"estaca": "props/marca_estaca.png", "carroca": "props/marca_carroca.png",
	"carroca_garras": "props/marca_carroca_garras.png",
	"cerca_espinho": "props/marca_cerca_espinho.png", "cratera": "props/marca_cratera.png",
	"estandarte": "props/marca_estandarte.png", "torre_vigia": "props/marca_torre_vigia.png",
	"amuleto": "props/marca_amuleto_galho.png",
	"pinheiro_gigante": "props/marca_pinheiro_gigante.png",
}

## Anel de cenário fora do mapa (em tiles), só visual: a câmera em perspectiva vê
## longe para o fundo (norte) e pouco para a frente (sul). Fora do mapa nada é andável.
const BORDER_NORTH: int = 18
const BORDER_SOUTH: int = 9
const BORDER_SIDES: int = 17

## Tufos de capim por tile (grama, chão da floresta) e chance de flores na grama.
const GRASS_PER_TILE: Dictionary = {WorldLayout.Ground.GRAMA: 2, WorldLayout.Ground.FLORESTA: 2}
const FLOWER_CHANCE: float = 0.35


## Monta todos os chunks de uma vez.
static func build(world: Node3D) -> void:
	var r: Rect2i = chunk_range()
	for cz: int in range(r.position.y, r.end.y):
		for cx: int in range(r.position.x, r.end.x):
			world.add_child(build_chunk(Vector2i(cx, cz)))


## Tiles desenhados: o mapa mais o anel de cenário em volta.
static func visual_rect() -> Rect2i:
	return Rect2i(-BORDER_SIDES, -BORDER_NORTH,
		WorldLayout.width() + BORDER_SIDES * 2, WorldLayout.height() + BORDER_NORTH + BORDER_SOUTH)


## Faixa de chunks (inclusive o anel) que tem algo para desenhar.
static func chunk_range() -> Rect2i:
	var v: Rect2i = visual_rect()
	var c := WorldLayout.CHUNK
	var first := Vector2i(floori(v.position.x / float(c)), floori(v.position.y / float(c)))
	var last := Vector2i(floori((v.end.x - 1) / float(c)), floori((v.end.y - 1) / float(c)))
	return Rect2i(first, last - first + Vector2i.ONE)


## Tiles do chunk `c` que entram no desenho (vazio se o chunk está fora).
static func chunk_tiles(c: Vector2i) -> Rect2i:
	return Rect2i(c * WorldLayout.CHUNK, Vector2i.ONE * WorldLayout.CHUNK).intersection(visual_rect())


## Monta o visual de um chunk num Node3D chamado "Chunk_<x>_<z>" (ainda fora da árvore).
static func build_chunk(c: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.name = chunk_node_name(c)
	var tiles: Rect2i = chunk_tiles(c)
	if tiles.has_area():
		_build_ground(root, tiles)
		_build_cliffs_and_stairs(root, tiles)
		_build_props(root, tiles)
		_build_vegetation(root, tiles, c)
	return root


static func chunk_node_name(c: Vector2i) -> String:
	return "Chunk_%d_%d" % [c.x, c.y]


## Tipo de chão em (x, z); fora do mapa, continua o da borda mais próxima (sem trilha
## nem calçamento, que não seguem para fora).
static func ground_at(x: int, z: int) -> int:
	var cx: int = clampi(x, 0, WorldLayout.width() - 1)
	var cz: int = clampi(z, 0, WorldLayout.height() - 1)
	var kind: int = WorldLayout.ground(WorldLayout.cell(cx, cz))
	if (cx != x or cz != z) and (kind == WorldLayout.Ground.TRILHA or kind == WorldLayout.Ground.PEDRA):
		return WorldLayout.Ground.GRAMA
	return kind


static func in_map(x: int, z: int) -> bool:
	return x >= 0 and x < WorldLayout.width() and z >= 0 and z < WorldLayout.height()


# --- Chão ---------------------------------------------------------------------

static func _build_ground(world: Node3D, tiles: Rect2i) -> void:
	var ground := Node3D.new()
	ground.name = "Ground"
	world.add_child(ground)
	# um MultiMesh por textura (tipo de chão + variação); custom = W/E/N/S, color = NW/NE/SW/SE
	var cells: Dictionary = {}
	var cell_kinds: Dictionary = {}
	for z: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			if WorldLayout.is_stair(x, z):
				continue
			var kind: int = ground_at(x, z)
			var png: String = variant(GROUND_TEXTURES[kind], x, z)
			if not cells.has(png):
				cells[png] = []
				cell_kinds[png] = kind
			var prio: int = GROUND_PRIORITY[kind]
			var sides := Color(
				_edge_code(x, z, x - 1, z, kind, prio),
				_edge_code(x, z, x + 1, z, kind, prio),
				_edge_code(x, z, x, z - 1, kind, prio),
				_edge_code(x, z, x, z + 1, kind, prio))
			var corners := Color(
				_edge_code(x, z, x - 1, z - 1, kind, prio),
				_edge_code(x, z, x + 1, z - 1, kind, prio),
				_edge_code(x, z, x - 1, z + 1, kind, prio),
				_edge_code(x, z, x + 1, z + 1, kind, prio))
			var y: float = -0.03 if kind == WorldLayout.Ground.AGUA else 0.002 * prio
			cells[png].append([WorldLayout.cell_center(x, z) + Vector3(0, y, 0), sides, corners])
	for png: String in cells:
		var kind: int = int(cell_kinds[png])
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE * (1.0 + GROUND_EXTEND * 2.0)
		quad.material = _ground_material(png, kind)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = quad
		var items: Array = cells[png]
		mm.instance_count = items.size()
		for i: int in items.size():
			mm.set_instance_transform(i, Transform3D(Basis(), items[i][0]))
			mm.set_instance_custom_data(i, items[i][1])
			mm.set_instance_color(i, items[i][2])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = png.get_file().get_basename()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mmi)


static func _ground_material(png: String, kind: int = WorldLayout.Ground.GRAMA) -> ShaderMaterial:
	var key: String = "%s:%d" % [png, kind]
	if not _ground_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = GroundShader
		mat.set_shader_parameter(&"albedo_tex", load(png))
		mat.set_shader_parameter(&"extend", GROUND_EXTEND)
		mat.set_shader_parameter(&"material_kind", int(GROUND_PRIORITY[kind]))
		var normal_png: String = SpriteSheet.normal_map_path(png)
		if SpriteSheet.exists(normal_png):
			mat.set_shader_parameter(&"normal_tex", load(normal_png))
		var trans_png: String = String(GROUND_TRANSITIONS.get(kind, ""))
		if not trans_png.is_empty() and SpriteSheet.exists(trans_png):
			mat.set_shader_parameter(&"trans_albedo_tex", load(trans_png))
			mat.set_shader_parameter(&"has_trans", true)
			var trans_n: String = SpriteSheet.normal_map_path(trans_png)
			if SpriteSheet.exists(trans_n):
				mat.set_shader_parameter(&"trans_normal_tex", load(trans_n))
		if kind != WorldLayout.Ground.AGUA and SpriteSheet.exists(SHORE_TEXTURE):
			mat.set_shader_parameter(&"shore_albedo_tex", load(SHORE_TEXTURE))
			mat.set_shader_parameter(&"has_shore", true)
			var shore_n: String = SpriteSheet.normal_map_path(SHORE_TEXTURE)
			if SpriteSheet.exists(shore_n):
				mat.set_shader_parameter(&"shore_normal_tex", load(shore_n))
		_ground_materials[key] = mat
	return _ground_materials[key]


## Código de transição entre o tile (x, z) e o vizinho (nx, nz):
##   Em água:  1.0 se vizinho é terra ou paredão (margem + espuma + sombra), 0.0 se água.
##   Em terra: 0.0 igual, 0.25 vizinho superior mesmo nível, 0.35 paredão elevado (sombra de pé + AO),
##             0.50 terra inferior, 1.00 água.
static func _edge_code(x: int, z: int, nx: int, nz: int, kind: int, prio: int) -> float:
	if WorldLayout.is_stair(nx, nz):
		return 0.0
	var my_lv: int = WorldLayout.level(x, z)
	var n_lv: int = WorldLayout.level(nx, nz)
	if n_lv > my_lv:
		return 1.0 if kind == WorldLayout.Ground.AGUA else 0.35
	if n_lv < my_lv:
		return 0.0
	var nkind: int = ground_at(nx, nz)
	if kind == WorldLayout.Ground.AGUA:
		return 1.0 if nkind != WorldLayout.Ground.AGUA else 0.0
	var nprio: int = GROUND_PRIORITY[nkind]
	if nkind == WorldLayout.Ground.AGUA:
		return 1.0
	if nprio < prio:
		return 0.5
	if nprio > prio:
		return 0.25
	return 0.0


# --- Paredões e escadas -------------------------------------------------------

## Paredão de terra em toda borda entre tiles de níveis diferentes (com beirada de
## grama em cima) e escadas de pedra nos tiles de WorldLayout.stairs().
static func _build_cliffs_and_stairs(world: Node3D, tiles: Rect2i) -> void:
	var node := Node3D.new()
	node.name = "Relevo"
	world.add_child(node)
	var faces: Array[Transform3D] = []
	var lips: Array[Transform3D] = []
	var fence_posts: Array[Transform3D] = []
	var fence_rails: Array[Transform3D] = []
	var lh: float = WorldLayout.LEVEL_HEIGHT
	for z: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			var top: int = WorldLayout.level(x, z)
			for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var nx: int = x + d.x
				var nz: int = z + d.y
				var low: int = WorldLayout.level(nx, nz)
				if low >= top:
					continue
				var stair: Variant = WorldLayout.stairs().get(Vector2i(nx, nz))
				if stair != null and WorldLayout.STAIR_DIRS[stair] == Vector2(-d.x, -d.y):
					continue  # é o topo da escada: sem paredão
				var drop: float = (top - low) * lh
				var edge := Vector3(x + 0.5 + d.x * 0.5, low * lh, z + 0.5 + d.y * 0.5)
				var basis := Basis(Vector3.UP, atan2(float(d.x), float(d.y)))
				faces.append(Transform3D(basis.scaled(Vector3(1.0, drop, 1.0)), edge + Vector3(0, drop * 0.5, 0)))
				lips.append(Transform3D(basis, Vector3(edge.x, top * lh - 0.04, edge.z) + Vector3(d.x, 0, d.y) * 0.045))
				if in_map(x, z) and ground_at(x, z) == WorldLayout.Ground.GRAMA and WorldLayout.cell(x, z) == ".":
					var at := Vector3(edge.x, top * lh, edge.z) - Vector3(d.x, 0, d.y) * 0.14
					var along := basis
					fence_posts.append(Transform3D(Basis(), at + along.x * 0.5 + Vector3(0, 0.3, 0)))
					fence_posts.append(Transform3D(Basis(), at - along.x * 0.5 + Vector3(0, 0.3, 0)))
					fence_rails.append(Transform3D(along, at + Vector3(0, 0.22, 0)))
					fence_rails.append(Transform3D(along, at + Vector3(0, 0.46, 0)))
				elif in_map(x, z) and ground_at(x, z) == WorldLayout.Ground.FLORESTA and WorldLayout.zone(x, z) != 1:
					var eh: int = absi(hash(Vector3i(x * 19, z * 37, d.x * 5 + d.y * 11)))
					if eh % 2 == 0:
						var edge_png: String = cliff_edge_sprite_for(WorldLayout.zone(x, z), eh)
						if not edge_png.is_empty():
							var epos := Vector3(edge.x, top * lh, edge.z) - Vector3(d.x, 0, d.y) * 0.16
							var esp: Sprite3D = SpriteSheet.make_billboard(edge_png)
							esp.position = epos
							esp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							node.add_child(esp)
	node.add_child(_multimesh("Paredao", _quad(Vector2.ONE), PixelTextures.material("paredao"), faces, true))
	var lip := BoxMesh.new()
	lip.size = Vector3(1.0, 0.12, 0.18)
	var grass_mat := PixelTextures.material("beirada")
	node.add_child(_multimesh("Beirada", lip, grass_mat, lips, true))
	var fence_parts: Array[Mesh] = Props3D.fence_mesh_parts()
	var wood: Material = PixelTextures.material("madeira")
	node.add_child(_multimesh("CercaPostes", fence_parts[0], wood, fence_posts, true))
	node.add_child(_multimesh("CercaTabuas", fence_parts[1], wood, fence_rails, true))
	var stone: Material = PixelTextures.material("pedra")
	for cell: Vector2i in WorldLayout.stairs():
		if not tiles.has_point(cell):
			continue
		var dir: Vector2 = WorldLayout.STAIR_DIRS[WorldLayout.stairs()[cell]]
		var base: float = WorldLayout.level(cell.x, cell.y) * lh
		var steps: int = 5
		for i: int in steps:
			var t0: float = float(i) / steps
			var h: float = (i + 1) * lh / steps
			var depth: float = 1.0 - t0
			var center := Vector3(cell.x + 0.5, base + h * 0.5, cell.y + 0.5) + Vector3(dir.x, 0, dir.y) * (t0 * 0.5)
			var box := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(1.0 if dir.x == 0.0 else depth, h, 1.0 if dir.y == 0.0 else depth)
			box.mesh = mesh
			box.material_override = stone
			box.position = center
			node.add_child(box)


static func _quad(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


static func _multimesh(node_name: String, mesh: Mesh, mat: Material, transforms: Array[Transform3D], shadows: bool) -> MultiMeshInstance3D:
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


static var _variants: Dictionary = {}  ## png base -> Array[String] de variações
static var _ground_materials: Dictionary = {}  ## png -> ShaderMaterial (compartilhado entre chunks)
static var _depleted_tiles: Dictionary = {}  ## Vector2i -> true enquanto o ponto de coleta está esgotado


static func prop_node_name(x: int, z: int) -> String:
	return "Prop_%d_%d" % [x, z]


static func depleted_sprite_for(ch: String) -> String:
	var rel: String = DEPLETED_PROP_SPRITES.get(ch, "")
	if rel.is_empty():
		return ""
	var full: String = ART + rel
	return full if SpriteSheet.exists(full) else ""


static func is_tile_depleted(tile: Vector2i) -> bool:
	return _depleted_tiles.has(tile)


static func set_tile_depleted(tile: Vector2i, depleted: bool) -> void:
	if depleted:
		_depleted_tiles[tile] = true
	else:
		_depleted_tiles.erase(tile)


static func clear_depleted_tiles() -> void:
	_depleted_tiles.clear()


## Alterna um Sprite3D de árvore/arbusto entre a arte cheia e o estado pós-colheita (COL-01).
static func apply_prop_state(sprite: Sprite3D, depleted: bool) -> void:
	var base_png: String = String(sprite.get_meta(&"base_png", ""))
	var ch: String = String(sprite.get_meta(&"cell_ch", ""))
	if base_png.is_empty():
		return
	var target: String = depleted_sprite_for(ch) if depleted else base_png
	if target.is_empty():
		target = base_png
	sprite.texture = load(target)
	SpriteSheet.configure(sprite, target)


## Sprite de acabamento de beira do paredão fora da vila (FLO-13): raízes ou pedras por zona/hash.
static func cliff_edge_sprite_for(zone: int, h: int) -> String:
	var roots: String = ART + CLIFF_EDGE_ROOTS_SPRITE
	var stones: String = ART + CLIFF_EDGE_STONES_SPRITE
	var prefer_stones: bool = (zone == 6 and (absi(h) % 3) != 0) or (zone != 6 and (absi(h) % 2) == 1)
	if prefer_stones:
		return SpriteSheet.first_existing([stones, roots])
	return SpriteSheet.first_existing([roots, stones])


## Textura de tufo de capim pela zona (FLO-11): capim seco nas zonas 4 e 6, verde nas demais.
static func grass_texture_for_zone(zone: int) -> String:
	if zone in DRY_GRASS_ZONES and ResourceLoader.exists(PixelTextures.ART_DIR + "capim_seco.png"):
		return "capim_seco"
	return "capim"


## Escolhe, de forma fixa por tile, entre <base>.png, <base>_2.png, <base>_3.png...
static func variant(base_png: String, x: int, z: int) -> String:
	if not _variants.has(base_png):
		var found: Array[String] = [base_png]
		var n: int = 2
		while SpriteSheet.exists("%s_%d.png" % [base_png.get_basename(), n]):
			found.append("%s_%d.png" % [base_png.get_basename(), n])
			n += 1
		_variants[base_png] = found
	var options: Array[String] = _variants[base_png]
	if options.size() == 1:
		return base_png
	var h: int = absi(hash(Vector2i(x, z)))
	return options[h % options.size()]


# --- Props ----------------------------------------------------------------------

static func _build_props(world: Node3D, tiles: Rect2i) -> void:
	var props := Node3D.new()
	props.name = "Props"
	world.add_child(props)
	var in_map_tiles: Rect2i = tiles.intersection(Rect2i(Vector2i.ZERO, Vector2i(WorldLayout.width(), WorldLayout.height())))
	for z: int in range(in_map_tiles.position.y, in_map_tiles.end.y):
		for x: int in range(in_map_tiles.position.x, in_map_tiles.end.x):
			var ch: String = WorldLayout.cell(x, z)
			var at: Vector3 = WorldLayout.cell_center(x, z)
			if ch == "H":
				var house: Node3D = House3D.build(WorldLayout.house_facing(x, z))
				house.position = at + Vector3(0.5, 0, 0.5)
				props.add_child(house)
				_decorate_house(props, house, absi(hash(Vector2i(x, z))))
				_lantern(props, house.position + house.basis * House3D.LANTERN_LOCAL)
			elif ch == "P":
				var well: Node3D = Props3D.well()
				well.position = at
				props.add_child(well)
				_lantern(props, at + Vector3(0, 0.85, 0.72))
				Sfx.attach_loop(props, &"poco_agua", at)
			elif WorldLayout.data().mark_at(x, z) != "" and MARK_SPRITES.has(WorldLayout.data().mark_at(x, z)):
				var mpng: String = ART + MARK_SPRITES[WorldLayout.data().mark_at(x, z)]
				if SpriteSheet.exists(mpng):
					_sprite(props, mpng, at)
			elif PROP_SPRITES.has(ch):
				var png: String = ""
				if ch == "O" or ch == "T":
					var species: String = Biomes.tree_for(WorldLayout.zone(x, z), absi(hash(Vector2i(x * 7, z * 13))))
					if species in BIOME_TIMBER_SPECIES:
						png = tree_sprite_for(species)
				if png.is_empty():
					var candidates: Array = PROP_SPRITES[ch].map(func(p: String) -> String: return ART + p)
					png = SpriteSheet.first_existing(candidates)
				if png.is_empty():
					continue  # arte ainda não existe: não desenha nada
				var chosen_png: String = variant(png, x, z)
				if DEPLETED_PROP_SPRITES.has(ch):
					var tile := Vector2i(x, z)
					var active_png: String = depleted_sprite_for(ch) if is_tile_depleted(tile) else chosen_png
					if active_png.is_empty():
						active_png = chosen_png
					var sp: Sprite3D = _sprite(props, active_png, at)
					sp.name = prop_node_name(x, z)
					sp.set_meta(&"base_png", chosen_png)
					sp.set_meta(&"cell_ch", ch)
				else:
					_sprite(props, chosen_png, at)
				if ch == "M":
					props.add_child(name_label("Mestre de Classes", at, SpriteSheet.frame_size(png).y))
	_build_border_trees(props, tiles)
	_scatter_small_props(props, in_map_tiles)


## Caminho do sprite para a espécie de árvore devolvida por Biomes.tree_for().
static func tree_sprite_for(species: String) -> String:
	var rel: String = TREE_SPECIES_SPRITES.get(species, "props/arvore_carvalho.png")
	return SpriteSheet.first_existing([ART + rel, ART + "props/arvore_carvalho.png"])


## Mata fechando o anel de fora do mapa: mais densa quanto mais longe do mapa.
static func _build_border_trees(parent: Node3D, tiles: Rect2i) -> void:
	if tree_sprite_for("carvalho").is_empty():
		return
	var dense_bush: String = ART + DENSE_BUSH_SPRITE
	var has_dense_bush: bool = SpriteSheet.exists(dense_bush)
	for z: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			if in_map(x, z) or ground_at(x, z) == WorldLayout.Ground.AGUA:
				continue
			var cx: int = clampi(x, 0, WorldLayout.width() - 1)
			var cz: int = clampi(z, 0, WorldLayout.height() - 1)
			var dist: int = maxi(absi(x - cx), absi(z - cz))
			var h: int = absi(hash(Vector2i(x * 7, z * 13)))
			if dist < 2 or h % 100 >= mini(20 + dist * 5, 60):
				if has_dense_bush and dist <= 2 and (h / 100) % 100 < 28:
					var bush: Sprite3D = SpriteSheet.make_billboard(dense_bush)
					bush.position = WorldLayout.cell_center(x, z) + Vector3(float(h % 5) / 10.0 - 0.2, 0, float(h / 5 % 5) / 10.0 - 0.2)
					parent.add_child(bush)
				continue
			var png: String = tree_sprite_for(Biomes.tree_for(WorldLayout.zone(cx, cz), h))  # mistura da zona
			var sprite: Sprite3D = SpriteSheet.make_billboard(variant(png, x, z))
			sprite.position = WorldLayout.cell_center(x, z) + Vector3(float(h % 7) / 10.0 - 0.3, 0, float(h / 7 % 7) / 10.0 - 0.3)
			if dist > 4:
				sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(sprite)


## Barris, caixotes, lenha e varal encostados nas laterais e nos fundos da casa (fora
## do caminho da porta). `h` sorteia a combinação, sempre a mesma para a mesma casa.
static func _decorate_house(parent: Node3D, house: Node3D, h: int) -> void:
	var hw: float = House3D.WIDTH * 0.5
	var hd: float = House3D.DEPTH * 0.5
	var spots: Array = [
		[Props3D.barrel, Vector3(hw + 0.28, 0, hd - 0.25)],
		[Props3D.crate, Vector3(hw + 0.3, 0, hd - 0.75)],
		[Props3D.woodpile, Vector3(-hw - 0.22, 0, -0.1)],
		[Props3D.barrel, Vector3(-hw - 0.28, 0, hd - 0.3)],
		[Props3D.crate.bind(0.32), Vector3(hw + 0.25, 0, -hd + 0.3)],
	]
	for i: int in spots.size():
		if (h >> i) & 1 == 0 and i > 0:
			continue
		var make: Callable = spots[i][0]
		var node: Node3D = make.call()
		var local: Vector3 = spots[i][1]
		node.position = house.position + house.basis * local
		node.rotation.y = house.rotation.y + (0.0 if i != 2 else PI / 2.0)
		parent.add_child(node)
	if h % 3 == 0:  # varal no quintal ao lado
		var line: Node3D = Props3D.clothesline(h)
		line.position = house.position + house.basis * Vector3(-hw - 0.9, 0, hd + 0.4)
		line.rotation.y = house.rotation.y + PI / 2.0
		parent.add_child(line)


## Pedras e tocos espalhados (poucos) em grama e chão da floresta livres.
static func _scatter_small_props(parent: Node3D, tiles: Rect2i) -> void:
	for z: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			var ch: String = WorldLayout.cell(x, z)
			if not ".,".contains(ch) or WorldLayout.is_stair(x, z):
				continue
			var h: int = absi(hash(Vector2i(x * 31, z * 17)))
			if h % 100 >= 7:
				continue
			var prop: Node3D = Props3D.stump() if ch == "," and h % 2 == 0 else Props3D.rock(0.12 + (h % 5) * 0.03)
			prop.position = WorldLayout.cell_center(x, z) + Vector3(float(h % 5) * 0.12 - 0.24, 0, float(h / 5 % 5) * 0.12 - 0.24)
			prop.rotation.y = float(h % 628) / 100.0
			parent.add_child(prop)


static func _sprite(parent: Node3D, png: String, at: Vector3) -> Sprite3D:
	var sprite: Sprite3D = SpriteSheet.make_billboard(png)
	sprite.position = at
	parent.add_child(sprite)
	return sprite


static func name_label(text: String, at: Vector3, height_px: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.007
	label.font_size = 28
	label.outline_size = 8
	label.modulate = Color(1.0, 0.85, 0.4)
	label.no_depth_test = true
	label.position = at + Vector3(0, height_px * Iso.PIXEL_SIZE * Iso.BILLBOARD_Y_SCALE + 0.15, 0)
	return label


## Luz quente e curta de lanterna, com uma chama que brilha (glow).
static func _lantern(parent: Node3D, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.9
	light.omni_range = 3.2
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 2.0
	light.add_to_group(&"lanternas")
	parent.add_child(light)
	Sfx.attach_loop(parent, &"lanterna_crepitar", at)


# --- Capim ----------------------------------------------------------------------

## Tufos de capim e flores com vento, em MultiMesh, nos tiles de grama e floresta
## livres (sem árvore, casa, água, trilha ou calçamento).
static func _build_vegetation(world: Node3D, tiles: Rect2i, c: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 2026))  # fixo por chunk: o capim volta igual ao recarregar
	var grass: Array[Transform3D] = []
	var dry_grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for z: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			var kind: int = ground_at(x, z)
			if not GRASS_PER_TILE.has(kind):
				continue
			if (in_map(x, z) and "HhPMOTF".contains(WorldLayout.cell(x, z))) or WorldLayout.is_stair(x, z):
				continue
			var cx: int = clampi(x, 0, WorldLayout.width() - 1)
			var cz: int = clampi(z, 0, WorldLayout.height() - 1)
			var zone: int = WorldLayout.zone(cx, cz)
			var use_dry: bool = grass_texture_for_zone(zone) == "capim_seco"
			for i: int in roundi(GRASS_PER_TILE[kind] * Quality.grass_density()):
				if use_dry:
					dry_grass.append(_tuft_transform(rng, x, z))
				else:
					grass.append(_tuft_transform(rng, x, z))
			if kind == WorldLayout.Ground.GRAMA and not use_dry and rng.randf() < FLOWER_CHANCE:
				flowers.append(_tuft_transform(rng, x, z))
	world.add_child(_tuft_mesh("Capim", "capim", grass))
	if not dry_grass.is_empty():
		world.add_child(_tuft_mesh("CapimSeco", "capim_seco", dry_grass))
	world.add_child(_tuft_mesh("Flores", "flores", flowers))


static func _tuft_transform(rng: RandomNumberGenerator, x: int, z: int) -> Transform3D:
	var s: float = rng.randf_range(0.8, 1.25)
	var basis := Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3(s * (1.0 if rng.randf() < 0.5 else -1.0), s, s))
	return Transform3D(basis, Vector3(x + rng.randf_range(0.1, 0.9), WorldLayout.level(x, z) * WorldLayout.LEVEL_HEIGHT, z + rng.randf_range(0.1, 0.9)))


static func _tuft_mesh(node_name: String, texture: String, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var tex: Texture2D = PixelTextures.get_texture(texture)
	var quad := QuadMesh.new()
	quad.size = Vector2(tex.get_width(), tex.get_height()) / PixelTextures.px_per_unit(texture) * Vector2(1.0, Iso.BILLBOARD_Y_SCALE)
	quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
	var mat := ShaderMaterial.new()
	mat.shader = GrassShader
	mat.set_shader_parameter(&"tex", tex)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
