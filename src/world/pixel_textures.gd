class_name PixelTextures
extends RefCounted
## Texturas de pixel art geradas por código para o cenário em geometria (casas, muros,
## cercas). São provisórias: quando a arte final existir em assets/art/cenario/<nome>.png,
## ela é usada no lugar (ver docs/arte/CONTRATO_CENARIO_3D.md).
##
## Todas repetem sem emenda. As geradas valem 32 px por unidade de mundo; as finais da
## arte valem ART_PX_PER_UNIT (mesma densidade dos sprites de 96 px).

const ART_DIR: String = "res://assets/art/cenario/"
## Densidade das texturas finais em assets/art/cenario/ (px por unidade de mundo).
const ART_PX_PER_UNIT: float = 64.0
## Densidade específica para texturas migradas para Síntese 5 (72 ppu): flora, arquitetura e relevo.
const ART_PPU_OVERRIDES: Dictionary = {
	"capim": 72.0,
	"capim_seco": 72.0,
	"flores": 72.0,
	"paredao": 72.0,
	"beirada": 72.0,
	"reboco": 72.0,
	"madeira": 72.0,
	"telha": 72.0,
	"pedra": 72.0,
	"pedra_lavrada": 72.0,
	"pedra_seca": 72.0,
	"ardosia": 72.0,
	"chapa_ferro": 72.0,
	"metal_pinho": 72.0,
	"lona": 72.0,
	"vidro_estufa": 72.0,
}
## Densidade das texturas provisórias geradas aqui.
const GENERATED_PX_PER_UNIT: float = 32.0

static var _cache: Dictionary = {}


## Textura do material `name` (reboco, madeira, telha, pedra, paredao, capim, flores).
static func get_texture(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var path: String = ART_DIR + name + ".png"
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		tex = _generate(name)
	_cache[name] = tex
	return tex


## px por unidade de mundo da textura `name` (final da arte ou provisória).
static func px_per_unit(name: String) -> float:
	if ResourceLoader.exists(ART_DIR + name + ".png"):
		return float(ART_PPU_OVERRIDES.get(name, ART_PX_PER_UNIT))
	return GENERATED_PX_PER_UNIT


## Normal map do material, se a arte final trouxer <nome>_n.png.
static func get_normal(name: String) -> Texture2D:
	var path: String = ART_DIR + name + "_n.png"
	return load(path) if ResourceLoader.exists(path) else null


## Material de parede/telhado: textura projetada no mundo (triplanar), pixel nítido.
static func material(name: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "mat:%s:%s" % [name, tint.to_html()]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = get_texture(name)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * (px_per_unit(name) / tex.get_width())
	m.roughness = 1.0
	var normal: Texture2D = get_normal(name)
	if normal:
		m.normal_enabled = true
		m.normal_texture = normal
	_cache[key] = m
	return m


static func _generate(name: String) -> Texture2D:
	match name:
		"reboco":
			return _plaster()
		"madeira":
			return _wood()
		"telha":
			return _roof()
		"pedra":
			return _stone()
		"paredao":
			return _cliff()
		"beirada":
			return load("res://assets/art/tiles/grama.png")
		"capim":
			return _blades(false, 11)
		"capim_seco":
			return _blades(false, 13)
		"flores":
			return _blades(true, 12)
	return _plaster()


static func _noise(freq: float, seed_: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	return n


## Imagem w×h em que f(x, y) devolve o índice na rampa de cores.
static func _ramp_image(w: int, h: int, ramp: Array, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var i: int = clampi(int(f.call(x, y)), 0, ramp.size() - 1)
			img.set_pixel(x, y, Color(ramp[i]))
	return ImageTexture.create_from_image(img)


## Ruído periódico (sem emenda) w×h, valores em -1..1 lidos com _at().
static func _seamless(freq: float, seed_: int, w: int, h: int) -> Image:
	var n := _noise(freq, seed_)
	return n.get_seamless_image(w, h)


static func _at(img: Image, x: int, y: int) -> float:
	return img.get_pixel(posmod(x, img.get_width()), posmod(y, img.get_height())).r * 2.0 - 1.0


static func _plaster() -> ImageTexture:
	var n := _seamless(0.25, 5, 32, 32)
	var ramp := ["#b8a98c", "#cdbf9f", "#ddd2b6", "#e8dfc6"]
	return _ramp_image(32, 32, ramp, func(x: int, y: int) -> int:
		return int((_at(n, x, y) + 1.0) * 1.6 + 0.6))


static func _wood() -> ImageTexture:
	var n := _seamless(0.35, 2, 16, 16)
	var ramp := ["#24170f", "#3b2618", "#553823", "#6d4a2e"]
	return _ramp_image(16, 16, ramp, func(x: int, y: int) -> int:
		return int((_at(n, x / 4, y) + 1.0) * 1.7 + 0.2) - (1 if y % 8 == 0 else 0))


static func _roof() -> ImageTexture:
	var ramp := ["#3a1f16", "#5c3020", "#7d4428", "#9a5a33", "#b5743f"]
	var n := _seamless(0.3, 11, 32, 32)
	return _ramp_image(32, 32, ramp, func(x: int, y: int) -> int:
		var row: int = y / 8
		var lx: int = (x + (row % 2) * 4) % 8
		var ly: int = y % 8
		var v: int = 3 - ly / 3
		if lx == 0:
			v -= 2
		if ly == 7:
			v = 0
		return v + int(_at(n, x, y) * 1.2))


## Paredão de terra: listras verticais irregulares, camadas mais escuras a cada 16 px.
static func _cliff() -> ImageTexture:
	var n := _seamless(0.12, 3, 64, 64)
	var fine := _seamless(0.5, 9, 64, 64)
	var ramp := ["#2a1d14", "#3e2c1e", "#5a4029", "#76583a", "#8f7250"]
	return _ramp_image(64, 64, ramp, func(x: int, y: int) -> int:
		var v: float = _at(n, x * 3, y / 3) * 0.9 + _at(fine, x, y) * 0.35
		var streak: float = 0.5 if (x + int(_at(n, x, y) * 3.0)) % 5 == 0 else 0.0
		return int((v + 1.0) * 2.0 - streak - (0.7 if y % 16 < 2 else 0.0)))


static func _stone() -> ImageTexture:
	var ramp := ["#3d3a36", "#5d5850", "#7b756a", "#958e80", "#aaa392"]
	var n := _seamless(0.25, 4, 32, 32)
	return _ramp_image(32, 32, ramp, func(x: int, y: int) -> int:
		var row: int = y / 8
		var lx: int = (x + (row % 2) * 8) % 16
		var ly: int = y % 8
		if lx == 0 or ly == 0:
			return 0
		var v: int = 3 if ly <= 2 else 2
		if ly == 7 or lx == 15:
			v = 1
		return v + int(_at(n, x, y) * 1.3))


## Tufo de capim (com flores, se pedido): fundo transparente, base na última linha.
static func _blades(flowers: bool, seed_: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	var greens := [Color("#2b4a1d"), Color("#3e6a27"), Color("#548a31"), Color("#6fa23e")]
	for b: int in 7:
		var x0: float = rng.randf_range(3, 21)
		var h: int = rng.randi_range(4, 11)
		var lean: float = rng.randf_range(-0.35, 0.35)
		for t: int in h:
			var x: int = int(x0 + lean * t)
			if x >= 0 and x < 24:
				img.set_pixel(x, 15 - t, greens[clampi(int(float(t) / h * 4.0), 0, 3)])
	if flowers:
		var cols := [Color("#f2f0e6"), Color("#e9c64a"), Color("#c780d8"), Color("#e46a5a")]
		for f: int in 3:
			var c: Color = cols[rng.randi() % cols.size()]
			var fx: int = rng.randi_range(3, 20)
			var fy: int = rng.randi_range(6, 11)
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				img.set_pixel(fx + o.x, fy + o.y, c)
			img.set_pixel(fx, fy, Color("#f7e27a"))
	return ImageTexture.create_from_image(img)
