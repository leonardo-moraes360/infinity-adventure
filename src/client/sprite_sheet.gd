class_name SpriteSheet
extends RefCounted
## Monta SpriteFrames a partir das spritesheets exportadas do canvas Paprika
## (PNG + JSON com frames e tags) e configura sprites billboard para a câmera iso.
##
## Se existir <nome>_n.png ao lado do PNG, o sprite passa a ser iluminado com
## normal map (luz do sol e das lanternas); senão é desenhado sem sombreamento.

const SHADOW_PNG: String = "res://assets/art/fx/sombra.png"

static var _cache: Dictionary = {}
static var _exists_cache: Dictionary = {}
static var _meta_cache: Dictionary = {}


static func load_frames(png_path: String) -> SpriteFrames:
	if _cache.has(png_path):
		return _cache[png_path]
	var frames: SpriteFrames = _frames_from(load(png_path), read_meta(png_path))
	_cache[png_path] = frames
	return frames


static func _frames_from(texture: Texture2D, meta: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var rects: Array[Rect2] = []
	var durations: Array[float] = []
	for f: Dictionary in meta.get("frames", []):
		rects.append(Rect2(f["x"], f["y"], f["w"], f["h"]))
		durations.append(float(f.get("duration", 100)) / 1000.0)
	if rects.is_empty():
		rects.append(Rect2(Vector2.ZERO, texture.get_size()))
		durations.append(0.1)
	var tags: Array = meta.get("tags", [])
	if tags.is_empty():
		tags = [{"name": "default", "from": 0, "to": rects.size() - 1}]
	for tag: Dictionary in tags:
		var anim := StringName(tag["name"])
		frames.add_animation(anim)
		var default_loop: bool = not str(tag["name"]).begins_with("atacar")
		frames.set_animation_loop(anim, bool(tag.get("loop", default_loop)))
		var first: int = tag["from"]
		var base: float = durations[first]
		frames.set_animation_speed(anim, 1.0 / base)
		for i: int in range(first, int(tag["to"]) + 1):
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = rects[i]
			frames.add_frame(anim, atlas, durations[i] / base)
	return frames


static func read_meta(png_path: String) -> Dictionary:
	if _meta_cache.has(png_path):
		return _meta_cache[png_path]
	var json_path: String = png_path.get_basename() + ".json"
	var meta: Dictionary = {}
	if FileAccess.file_exists(json_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if parsed is Dictionary:
			meta = parsed
	_meta_cache[png_path] = meta
	return meta


## Tamanho de um frame em px (do JSON; sem JSON, a imagem inteira).
static func frame_size(png_path: String) -> Vector2:
	var meta: Dictionary = read_meta(png_path)
	if meta.has("frameSize"):
		return Vector2(meta["frameSize"]["w"], meta["frameSize"]["h"])
	var tex: Texture2D = load(png_path)
	return tex.get_size()


## Altura em unidades de mundo de um frame do sprite billboard (respeita `pixelsPerUnit`).
static func world_height(png_path: String) -> float:
	var ppu: float = float(read_meta(png_path).get("pixelsPerUnit", 1.0 / Iso.PIXEL_SIZE))
	return (frame_size(png_path).y / maxf(ppu, 1.0)) * Iso.BILLBOARD_Y_SCALE


## Deslocamento que põe o ponto `pivot` do JSON (x, y do pixel que fica no chão, na
## posição do objeto) na origem do nó. Sem `pivot`: centro da última linha (pés).
static func pivot_offset(png_path: String) -> Vector2:
	var size: Vector2 = frame_size(png_path)
	var meta: Dictionary = read_meta(png_path)
	if meta.has("pivot"):
		var px: float = float(meta["pivot"]["x"])
		var py: float = float(meta["pivot"]["y"])
		# x é a coordenada da borda (16 num frame de 32 = meio exato); a linha y assenta
		# no chão pela borda de baixo
		return Vector2(size.x / 2.0 - px, py + 1.0 - size.y / 2.0)
	return Vector2(0, size.y / 2.0)


static func normal_map_path(png_path: String) -> String:
	return png_path.get_basename() + "_n.png"


static func exists(path: String) -> bool:
	# cache: o mapa por chunk pergunta pelas mesmas variações de arte milhares de vezes
	if not _exists_cache.has(path):
		_exists_cache[path] = ResourceLoader.exists(path)
	return _exists_cache[path]


## Primeiro caminho que existe, ou "".
static func first_existing(paths: Array) -> String:
	for p: String in paths:
		if exists(p):
			return p
	return ""


## Sprite3D estático (props) com pivô nos pés.
static func make_billboard(png_path: String) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(png_path)
	configure(sprite, png_path)
	return sprite


## Sprite animado com pivô nos pés.
static func make_animated(png_path: String) -> AnimatedSprite3D:
	var sprite := AnimatedSprite3D.new()
	sprite.sprite_frames = load_frames(png_path)
	configure(sprite, png_path)
	return sprite


static func configure(sprite: SpriteBase3D, png_path: String) -> void:
	# densidade da arte: 32 px por unidade, ou o "pixelsPerUnit" do JSON (ex.: 64 no teste de 96 px)
	sprite.pixel_size = 1.0 / float(read_meta(png_path).get("pixelsPerUnit", 1.0 / Iso.PIXEL_SIZE))  # densidade da arte
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.centered = true
	sprite.scale = Vector3(1.0, Iso.BILLBOARD_Y_SCALE, 1.0)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.offset = pivot_offset(png_path)
	var normal_path: String = normal_map_path(png_path)
	if exists(normal_path):
		var albedo_tex: Texture2D = load(png_path)
		var norm_tex: Texture2D = load(normal_path)
		if albedo_tex and norm_tex and albedo_tex.get_size() == norm_tex.get_size():
			sprite.material_override = lit_material_from(albedo_tex, norm_tex)
		else:
			sprite.material_override = null
	else:
		sprite.material_override = null


# --- Camadas (visual híbrido: corpo, arma, cabeça) ------------------------------

static var _layer_cache: Dictionary = {}


## Junta camadas de mesmo layout (corpo primeiro, depois arma e cabeça) numa sheet só,
## com o normal map composto do mesmo jeito. Camadas que não existem são puladas.
## Retorna {"frames", "texture", "normal", "meta"}; o resultado fica em cache.
## `recolor` = {cor RGBA8 (int): cor nova} aplicado à imagem composta (Appearance.recolor_map).
static func compose_layers(paths: Array, recolor: Dictionary = {}, recolor_key: String = "") -> Dictionary:
	var present: Array = paths.filter(func(p: String) -> bool: return exists(p))
	var key: String = "|".join(present) + "#" + recolor_key
	if _layer_cache.has(key):
		return _layer_cache[key]
	var color: Image = null
	var normal: Image = null
	for p: String in present:
		var img: Image = (load(p) as Texture2D).get_image()
		img.convert(Image.FORMAT_RGBA8)
		var n_path: String = normal_map_path(p)
		var n_img: Image = (load(n_path) as Texture2D).get_image() if exists(n_path) else null
		if n_img:
			if n_img.get_size() != img.get_size():
				n_img = null
			else:
				n_img.convert(Image.FORMAT_RGBA8)
		if color == null:
			color = img
			normal = n_img
			continue
		if img.get_size() != color.get_size():
			continue  # evita misturar camadas legadas de resolução diferente
		var rect := Rect2i(Vector2i.ZERO, img.get_size())
		color.blend_rect(img, rect, Vector2i.ZERO)
		if normal and n_img:
			normal.blend_rect(n_img, rect, Vector2i.ZERO)
	if not recolor.is_empty():
		color = _recolor(color, recolor)
	var meta: Dictionary = read_meta(present[0])
	var tex := ImageTexture.create_from_image(color)
	var out: Dictionary = {
		"frames": _frames_from(tex, meta), "texture": tex,
		"normal": ImageTexture.create_from_image(normal) if normal else null, "meta": meta, "base": present[0],
	}
	_layer_cache[key] = out
	return out


## Troca cores exatas (pixel art quantizada na paleta): rápido o bastante para uma sheet
## por aparência, e o resultado fica no cache de composição.
static func _recolor(img: Image, recolor: Dictionary) -> Image:
	var px: PackedInt32Array = img.get_data().to_int32_array()
	for i: int in px.size():
		var c: int = px[i]
		if c != 0 and recolor.has(c):
			px[i] = recolor[c]
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())


## Compõe camadas modulares respeitando a ordem de profundidade específica de cada direção `Dir8`
## por quadro do atlas (ex.: arma atrás do corpo em `N/NL/NO`, na frente em `L/O`), gerando uma
## única textura composta + normal map em cache — zero recomposição ao virar em runtime.
static func compose_directional_layers(
	slot_paths: Dictionary,
	order_by_dir: Dictionary,
	default_order: Array,
	recolor: Dictionary = {},
	recolor_key: String = "",
) -> Dictionary:
	var present: Dictionary = {}
	var key_parts: PackedStringArray = []
	var sorted_slots: Array = slot_paths.keys()
	sorted_slots.sort()
	for sl_v: Variant in sorted_slots:
		var sl: String = str(sl_v)
		var p: String = str(slot_paths[sl])
		if p != "" and exists(p):
			present[sl] = p
			key_parts.append("%s=%s" % [sl, p])
	var key: String = "dir|" + "|".join(key_parts) + "#" + recolor_key
	if _layer_cache.has(key):
		return _layer_cache[key]
	var base_path: String = ""
	for sl_v: Variant in default_order:
		var sl: String = str(sl_v)
		if present.has(sl):
			base_path = str(present[sl])
			break
	if base_path == "" and not present.is_empty():
		base_path = str(present.values()[0])
	var meta: Dictionary = read_meta(base_path)
	var imgs: Dictionary = {}
	var nrms: Dictionary = {}
	var canvas_size := Vector2i.ZERO
	for sl: String in present:
		var p: String = str(present[sl])
		var img: Image = (load(p) as Texture2D).get_image()
		img.convert(Image.FORMAT_RGBA8)
		if canvas_size == Vector2i.ZERO:
			canvas_size = img.get_size()
		elif img.get_size() != canvas_size:
			continue
		imgs[sl] = img
		var n_path: String = normal_map_path(p)
		if exists(n_path):
			var n_img: Image = (load(n_path) as Texture2D).get_image()
			if n_img.get_size() == canvas_size:
				n_img.convert(Image.FORMAT_RGBA8)
				nrms[sl] = n_img
	var color := Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
	var normal: Image = Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8) if not nrms.is_empty() else null
	var f_list: Array = meta.get("frames", [])
	var frame_dirs: Array[int] = []
	frame_dirs.resize(f_list.size())
	frame_dirs.fill(Dir8.SL)
	for tag: Dictionary in meta.get("tags", []):
		var tname: String = str(tag.get("name", ""))
		for d_id: int in range(Dir8.NAMES.size()):
			if tname.ends_with("_" + Dir8.name_of(d_id)):
				var f0: int = clampi(int(tag["from"]), 0, f_list.size() - 1)
				var f1: int = clampi(int(tag["to"]), 0, f_list.size() - 1)
				for fi: int in range(f0, f1 + 1):
					frame_dirs[fi] = d_id
				break
	for fi: int in range(f_list.size()):
		var fd: Dictionary = f_list[fi]
		var rect := Rect2i(int(fd["x"]), int(fd["y"]), int(fd["w"]), int(fd["h"]))
		var order: Array = order_by_dir.get(frame_dirs[fi], default_order)
		for sl_v: Variant in order:
			var sl: String = str(sl_v)
			if imgs.has(sl):
				color.blend_rect(imgs[sl], rect, rect.position)
				if normal and nrms.has(sl):
					normal.blend_rect(nrms[sl], rect, rect.position)
	if not recolor.is_empty():
		color = _recolor(color, recolor)
	var tex := ImageTexture.create_from_image(color)
	var out: Dictionary = {
		"frames": _frames_from(tex, meta), "texture": tex,
		"normal": ImageTexture.create_from_image(normal) if normal else null, "meta": meta, "base": base_path,
	}
	_layer_cache[key] = out
	return out


## Aplica composição modular com ordem de profundidade por direção Dir8 a um sprite animado.
static func apply_directional_layers(
	sprite: AnimatedSprite3D,
	slot_paths: Dictionary,
	order_by_dir: Dictionary,
	default_order: Array,
	recolor: Dictionary = {},
	recolor_key: String = "",
) -> void:
	var c: Dictionary = compose_directional_layers(slot_paths, order_by_dir, default_order, recolor, recolor_key)
	sprite.sprite_frames = c["frames"]
	configure(sprite, c["base"])
	if c["normal"]:
		sprite.material_override = lit_material_from(c["texture"], c["normal"])
	else:
		sprite.material_override = null


## Aplica uma composição de camadas a um sprite animado (pivô e densidade da primeira camada).
static func apply_layers(sprite: AnimatedSprite3D, paths: Array, recolor: Dictionary = {}, recolor_key: String = "") -> void:
	var c: Dictionary = compose_layers(paths, recolor, recolor_key)
	sprite.sprite_frames = c["frames"]
	configure(sprite, c["base"])
	if c["normal"]:
		sprite.material_override = lit_material_from(c["texture"], c["normal"])
	else:
		sprite.material_override = null


const LitShader: Shader = preload("res://src/client/sprite_lit.gdshader")


## Material iluminado com normal map (src/client/sprite_lit.gdshader): luz com wrap e
## terminador suave, sombra projetada com a silhueta inteira. As UVs geradas pelo
## SpriteBase3D apontam para a sheet inteira, então o mesmo material serve para todos
## os frames.
static func lit_material(png_path: String, normal_path: String) -> ShaderMaterial:
	return lit_material_from(load(png_path), load(normal_path))


static func lit_material_from(albedo: Texture2D, normal: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LitShader
	mat.set_shader_parameter(&"albedo_tex", albedo)
	mat.set_shader_parameter(&"normal_tex", normal)
	return mat


## Sombra de contato no chão. Usa fx/sombra.png se existir; senão uma elipse escura.
static func make_shadow(width_units: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if exists(SHADOW_PNG):
		var tex: Texture2D = load(SHADOW_PNG)
		mat.albedo_texture = tex
		var aspect: float = tex.get_size().y / tex.get_size().x
		quad.size = Vector2(width_units, width_units * aspect)
	else:
		mat.albedo_texture = _ellipse_texture()
		mat.albedo_color = Color(1, 1, 1, 0.35)
		quad.size = Vector2(width_units, width_units * 0.6)
	mesh.mesh = quad
	mesh.material_override = mat
	mesh.position.y = 0.01
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


static var _ellipse: Texture2D


static func _ellipse_texture() -> Texture2D:
	if _ellipse:
		return _ellipse
	var img := Image.create(16, 10, false, Image.FORMAT_RGBA8)
	for y: int in 10:
		for x: int in 16:
			var d: float = pow((x + 0.5 - 8.0) / 8.0, 2) + pow((y + 0.5 - 5.0) / 5.0, 2)
			img.set_pixel(x, y, Color(0, 0, 0, 1.0 if d <= 1.0 else 0.0))
	_ellipse = ImageTexture.create_from_image(img)
	return _ellipse
