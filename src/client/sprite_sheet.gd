class_name SpriteSheet
extends RefCounted
## Monta SpriteFrames a partir das spritesheets exportadas do canvas Paprika
## (PNG + JSON com frames e tags, gerados por tools/art/paprika_sync.py).

static var _cache: Dictionary = {}


static func load_frames(png_path: String, fps_scale: float = 1.0) -> SpriteFrames:
	var key: String = "%s@%s" % [png_path, fps_scale]
	if _cache.has(key):
		return _cache[key]
	var texture: Texture2D = load(png_path)
	var meta: Dictionary = _read_meta(png_path.get_basename() + ".json")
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
		frames.set_animation_loop(anim, true)
		var first: int = tag["from"]
		var base: float = durations[first]
		frames.set_animation_speed(anim, fps_scale / base)
		for i: int in range(first, int(tag["to"]) + 1):
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = rects[i]
			frames.add_frame(anim, atlas, durations[i] / base)
	_cache[key] = frames
	return frames


static func _read_meta(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	return parsed if parsed is Dictionary else {}


## Sprite3D estático (props, tiles verticais) com o pivô nos pés.
static func make_billboard(png_path: String) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(png_path)
	configure(sprite)
	return sprite


static func configure(sprite: SpriteBase3D) -> void:
	sprite.pixel_size = Iso.PIXEL_SIZE
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.scale = Vector3(1.0, Iso.BILLBOARD_Y_SCALE, 1.0)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Ajusta o offset para o pivô ficar na base do sprite (pés no chão).
static func feet_pivot(sprite: SpriteBase3D, height_px: float) -> void:
	sprite.offset = Vector2(0, height_px / 2.0)
