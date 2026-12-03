class_name Appearance
extends RefCounted
## Aparência escolhida na criação (D2, D18): sexo, estilo e cor do cabelo, cor da pele e
## dos olhos. As cores trocam rampas da paleta da arte (tools/art/paleta.py) na composição
## das camadas (SpriteSheet.compose_layers), sem sheet nova por cor.

const SEXES: Array[String] = ["m", "f"]
const HAIR_STYLES: Dictionary = {"cabelo_curto": "Curto", "cabelo_longo": "Longo"}

## Rampas de 4 tons (luz -> sombra profunda), expandidas para 7 como em paleta.rampas_hd().
## A primeira de cada grupo é a que a arte usa; trocar por ela não muda nada.
const SKIN: Dictionary = {
	"clara": ["#f2c9a0", "#d9a07a", "#a8664a", "#7a4038"],
	"rosada": ["#f6d2c2", "#e0a898", "#b07068", "#7a4448"],
	"oliva": ["#e0bc8a", "#c09a68", "#8e6a46", "#5e4430"],
	"morena": ["#d8a070", "#b47a50", "#8a5436", "#5e3626"],
	"escura": ["#a87050", "#86523a", "#5e3828", "#3e221c"],
}
const SKIN_NAMES: Dictionary = {"clara": "Clara", "rosada": "Rosada", "oliva": "Oliva", "morena": "Morena", "escura": "Escura"}

const HAIR: Dictionary = {
	"castanho": ["#9a6236", "#7a4a2a", "#4f2e1c", "#36201a"],
	"preto": ["#4a4250", "#33293a", "#241c2c", "#181220"],
	"loiro": ["#f0d890", "#d0b060", "#a08040", "#6e5430"],
	"ruivo": ["#d8783a", "#b45a2a", "#84401e", "#5a2a16"],
	"grisalho": ["#f4f2ec", "#cfcdc6", "#9e9c98", "#6e6c6c"],
}
const HAIR_NAMES: Dictionary = {"castanho": "Castanho", "preto": "Preto", "loiro": "Loiro", "ruivo": "Ruivo", "grisalho": "Grisalho"}

## Olhos: um tom. A arte hoje pinta os olhos com a cor do contorno; a troca passa a valer
## quando os olhos usarem EYE_SOURCE (pedido à thread de arte).
const EYE_SOURCE: String = "#2a1e3a"
const EYES: Dictionary = {
	"escuro": "#2a1e3a", "castanho": "#6a3e22", "azul": "#3a6ad0", "verde": "#3e8a3a", "mel": "#b08030", "cinza": "#7a8490",
}
const EYE_NAMES: Dictionary = {"escuro": "Escuros", "castanho": "Castanhos", "azul": "Azuis", "verde": "Verdes", "mel": "Mel", "cinza": "Cinza"}

## Preços no NPC depois da criação (D2, D18).
const PRICE_SEX: int = 50
const PRICE_LOOK: int = 20


static func default_look() -> Dictionary:
	return {"sexo": "m", "cabelo": "cabelo_curto", "cor_cabelo": "castanho", "cor_pele": "clara", "cor_olhos": "escuro"}


## Completa com o padrão e descarta valores desconhecidos.
static func sanitize(look: Variant) -> Dictionary:
	var out: Dictionary = default_look()
	if not look is Dictionary:
		return out
	if str(look.get("sexo", "")) in SEXES:
		out["sexo"] = str(look["sexo"])
	if HAIR_STYLES.has(str(look.get("cabelo", ""))):
		out["cabelo"] = str(look["cabelo"])
	if HAIR.has(str(look.get("cor_cabelo", ""))):
		out["cor_cabelo"] = str(look["cor_cabelo"])
	if SKIN.has(str(look.get("cor_pele", ""))):
		out["cor_pele"] = str(look["cor_pele"])
	if EYES.has(str(look.get("cor_olhos", ""))):
		out["cor_olhos"] = str(look["cor_olhos"])
	return out


## "" se `look` só tem valores válidos; senão o motivo.
static func validate(look: Dictionary) -> String:
	for k: String in default_look():
		if not look.has(k):
			return "Aparência incompleta."
	if sanitize(look) != look:
		return "Opção inválida."
	return ""


## Ouro para mudar de `before` para `after` no NPC: sexo 50, qualquer outra mudança 20.
static func price(before: Dictionary, after: Dictionary) -> int:
	if before == after:
		return 0
	return PRICE_SEX if before.get("sexo") != after.get("sexo") else PRICE_LOOK


static func expand_ramp(base: Array) -> Array[Color]:
	var out: Array[Color] = [Color(base[0])]
	for i: int in range(1, base.size()):
		var a := Color(base[i - 1])
		var b := Color(base[i])
		# Mesmo arredondamento de paleta._meio: média inteira de cada canal.
		out.append(Color8((a.r8 + b.r8) / 2, (a.g8 + b.g8) / 2, (a.b8 + b.b8) / 2))
		out.append(b)
	return out


## Troca de cores para a composição: {cor RGBA8 de origem (int): cor de destino (int)}.
## Vazio quando a aparência usa as cores originais da arte.
static func recolor_map(look: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	_map_ramp(out, SKIN["clara"], SKIN.get(look.get("cor_pele", "clara"), SKIN["clara"]))
	_map_ramp(out, HAIR["castanho"], HAIR.get(look.get("cor_cabelo", "castanho"), HAIR["castanho"]))
	var eye: String = EYES.get(look.get("cor_olhos", "escuro"), EYE_SOURCE)
	if eye != EYE_SOURCE:
		out[rgba_key(Color(EYE_SOURCE))] = rgba_key(Color(eye))
	return out


static func _map_ramp(out: Dictionary, src: Array, dst: Array) -> void:
	if src == dst:
		return
	var a: Array[Color] = expand_ramp(src)
	var b: Array[Color] = expand_ramp(dst)
	for i: int in a.size():
		out[rgba_key(a[i])] = rgba_key(b[i])


## Cor como o int32 que PackedByteArray.to_int32_array() dá para um pixel RGBA8.
static func rgba_key(c: Color) -> int:
	var v: int = c.r8 | (c.g8 << 8) | (c.b8 << 16) | (c.a8 << 24)
	return v - (1 << 32) if v >= (1 << 31) else v


## Chave curta para cache e para comparar aparências.
static func key(look: Dictionary) -> String:
	return "%s_%s_%s_%s_%s" % [look.get("sexo"), look.get("cabelo"), look.get("cor_cabelo"), look.get("cor_pele"), look.get("cor_olhos")]
