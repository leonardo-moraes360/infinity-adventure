class_name StatusView
extends Node3D
## Cliente: leitura dos estados sobre um bicho ou jogador (habilidades §3.5, regra 3). Mostra
## o ícone do estado de maior prioridade sobre a cabeça e os outros pequenos ao lado, e dá a
## cor do sprite. Só lê a máscara replicada (`status_mask`); nada aqui decide regra.

## Ícones 7×7 em pixel, uma letra por cor: . vazio, a/b/c tons do estado, k contorno.
const ICONS: Dictionary = {
	StatusEffects.Kind.ATORDOADO: [".a...a.", "aba.aba", ".a...a.", "...a...", "..aba..", "...a...", "......."],
	StatusEffects.Kind.PRESO: ["aa...aa", "a.a.a.a", ".a.a.a.", "..aba..", ".a.a.a.", "a.a.a.a", "aa...aa"],
	StatusEffects.Kind.LENTO: ["...a...", "..aba..", ".abcba.", "abcccba", ".abcba.", "..aba..", "...a..."],
	StatusEffects.Kind.DESEQUILIBRADO: ["a......", ".a...a.", "..a.a..", "...b...", "..a.a..", ".a...a.", "......a"],
	StatusEffects.Kind.EM_BRASA: ["...a...", "..aa...", "..aba..", ".abba..", ".abcba.", "abccba.", ".abba.."],
	StatusEffects.Kind.PRESA: ["..aaa..", ".a...a.", "a..b..a", "a.bcb.a", "a..b..a", ".a...a.", "..aaa.."],
	StatusEffects.Kind.DEFESA: ["aaaaaaa", "abbbbba", "abcccba", "abcccba", ".abcba.", "..aba..", "...a..."],
	StatusEffects.Kind.ATAQUE: ["......a", ".....ab", "....ab.", "a..ab..", ".aab...", "..ba...", ".a.a..."],
	StatusEffects.Kind.ESCUDO: ["..aaa..", ".abbba.", "abcccba", "abcccba", "abcccba", ".abbba.", "..aaa.."],
	StatusEffects.Kind.REGENERA: ["...a...", "...a...", ".aaaaa.", "...a...", "...a...", "..b.b..", ".b...b."],
}
## Cores (luz, base, sombra) de cada estado; a leitura de §3.5.
const COLORS: Dictionary = {
	StatusEffects.Kind.ATORDOADO: [Color("#ffe27a"), Color("#e0a830"), Color("#a86a1c")],
	StatusEffects.Kind.PRESO: [Color("#c8a0ff"), Color("#8a5cd0"), Color("#5a3894")],
	StatusEffects.Kind.LENTO: [Color("#a8d8ff"), Color("#5a9ae0"), Color("#2f5fa8")],
	StatusEffects.Kind.DESEQUILIBRADO: [Color("#f0e0c0"), Color("#c0a070"), Color("#806040")],
	StatusEffects.Kind.EM_BRASA: [Color("#ffb04a"), Color("#f06a20"), Color("#ffe27a")],
	StatusEffects.Kind.PRESA: [Color("#ff7a6a"), Color("#d03a30"), Color("#ffe0d0")],
	StatusEffects.Kind.DEFESA: [Color("#d8dce8"), Color("#8a94a8"), Color("#ffffff")],
	StatusEffects.Kind.ATAQUE: [Color("#ff9a7a"), Color("#d04a30"), Color("#ffffff")],
	StatusEffects.Kind.ESCUDO: [Color("#a8e0ff"), Color("#5aa8e0"), Color("#e8f8ff")],
	StatusEffects.Kind.REGENERA: [Color("#a8f0a0"), Color("#4ac05a"), Color("#e8ffe0")],
}
const OUTLINE: Color = Color("#1a1420")
## Cor do sprite pelo estado de maior prioridade (amarelo, roxo, laranja, azul).
const TINT: Dictionary = {
	StatusEffects.Kind.ATORDOADO: Color(1.0, 0.95, 0.55),
	StatusEffects.Kind.PRESO: Color(0.8, 0.6, 1.0),
	StatusEffects.Kind.EM_BRASA: Color(1.0, 0.72, 0.5),
	StatusEffects.Kind.LENTO: Color(0.6, 0.8, 1.0),
	StatusEffects.Kind.DESEQUILIBRADO: Color(0.95, 0.9, 0.82),
}
## Buffs (contorno colorido no jogador, §3.5): ordem de leitura.
const BUFFS: Array = [StatusEffects.Kind.ESCUDO, StatusEffects.Kind.DEFESA, StatusEffects.Kind.ATAQUE,
	StatusEffects.Kind.REGENERA]

static var _cache: Dictionary = {}

var _mask: int = -1
var _icons: Array[Sprite3D] = []


## Textura 16×16 em PNG (assets/art/ui/status_*.png) com reserva procedural 9×9 se faltar arte.
static func icon(kind: int) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var key_name: String = String(StatusEffects.Kind.keys()[kind]).to_lower()
	var path: String = "res://assets/art/ui/status_%s.png" % key_name
	if ResourceLoader.exists(path):
		var loaded: Texture2D = load(path) as Texture2D
		if loaded != null:
			_cache[kind] = loaded
			return loaded
	var rows: Array = ICONS[kind]
	var cols: Array = COLORS[kind]
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y: int in 7:
		for x: int in 7:
			var c: String = String(rows[y])[x]
			if c != ".":
				img.set_pixel(x + 1, y + 1, cols["abc".find(c)])
	for y: int in 9:  # contorno de 1 px em volta do desenho
		for x: int in 9:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < 9 and q.y < 9 and img.get_pixelv(q).a > 0.0 \
						and img.get_pixelv(q) != OUTLINE:
					img.set_pixel(x, y, OUTLINE)
					break
	var tex := ImageTexture.create_from_image(img)
	_cache[kind] = tex
	return tex


## Cor do sprite para a máscara (estado de maior prioridade); branco sem estado de controle.
static func tint(mask: int) -> Color:
	return TINT.get(StatusEffects.top_of_mask(mask), Color.WHITE)


## Estados presentes na máscara, na ordem de leitura: o de maior prioridade primeiro, depois
## os outros negativos, a Presa e os buffs.
static func ordered(mask: int) -> Array:
	var out: Array = []
	for k: int in StatusEffects.PRIORITY + [StatusEffects.Kind.PRESA] + BUFFS:
		if mask & int(StatusEffects.BIT[k]) and not k in out:
			out.append(k)
	return out


## Cor do contorno de buff do jogador (§3.5), ou transparente.
static func buff_color(mask: int) -> Color:
	for k: int in BUFFS:
		if mask & int(StatusEffects.BIT[k]):
			return COLORS[k][1]
	return Color(0, 0, 0, 0)


## Atualiza os ícones sobre a cabeça. `height`: altura do topo do sprite (m).
func show_mask(mask: int, height: float) -> void:
	if mask == _mask:
		return
	_mask = mask
	for s: Sprite3D in _icons:
		s.queue_free()
	_icons.clear()
	var list: Array = ordered(mask)
	for i: int in list.size():
		var s := Sprite3D.new()
		s.texture = icon(list[i])
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.no_depth_test = true
		s.render_priority = 10
		var big: bool = i == 0  # o de maior prioridade maior, os outros pequenos ao lado
		var scale_fix: float = 9.0 / maxf(9.0, s.texture.get_width()) if s.texture else 1.0
		s.pixel_size = Iso.PIXEL_SIZE * (2.0 if big else 1.25) * scale_fix
		s.position = Vector3(0.0 if big else 0.16 * i - 0.04, height + (0.2 if big else 0.12), 0)
		add_child(s)
		_icons.append(s)
