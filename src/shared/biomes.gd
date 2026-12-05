class_name Biomes
extends RefCounted
## Bioma por zona como dados (cenario-e-mapa §3.1) e as fórmulas de mistura e cicatriz do
## compilador (§4.1, §4.2; ADR-0003 adendo A). `data/cenario/biomas.json`.

const DATA: String = "res://data/cenario/biomas.json"
## Espécies de árvore com arte definitiva em assets/art/props/arvore_<especie>.png.
const TREE_ART: Dictionary = {
	"carvalho": "carvalho",
	"frutifera": "frutifera",
	"salgueiro": "salgueiro",
	"pinheiro": "pinheiro",
	"seca": "seca",
	"queimada": "queimada",
}

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func of_zone(zone: int) -> Dictionary:
	var zs: Dictionary = data()["zonas"]
	return zs.get(str(zone), zs["0"])


## Cicatriz base pela coluna (4.2): clamp((x − X0)/(X1 − X0), 0, 1)^GAMA.
static func scar_base(x: float) -> float:
	var c: Dictionary = data()["cicatriz"]
	var t: float = clampf((x - float(c["x0"])) / (float(c["x1"]) - float(c["x0"])), 0.0, 1.0)
	return pow(t, float(c["gama"]))


## Espécie de árvore do tile pela mistura da zona, fixa pelo hash `h`.
static func tree_for(zone: int, h: int) -> String:
	var mix: Dictionary = of_zone(zone)["mistura_arvores"]
	var total: int = 0
	for k: String in mix:
		total += int(mix[k])
	var r: int = absi(h) % maxi(total, 1)
	for k: String in mix:
		r -= int(mix[k])
		if r < 0:
			return TREE_ART.get(k, "carvalho")
	return "carvalho"


## Mistura de bioma e cicatriz por tile (4.1, 4.2), com tabela de somas por zona.
## Devolve [tinta RGB8 (3 B por tile), cicatriz 8 bits].
static func blend(size: Vector2i, zones: PackedByteArray) -> Array:
	var r: int = int(data()["r_mistura"])
	var n: int = size.x * size.y
	var tint := PackedByteArray()
	tint.resize(n * 3)
	var scar := PackedByteArray()
	scar.resize(n)
	var present: Dictionary = {}
	for i: int in n:
		present[int(zones[i])] = true
	var sat: Dictionary = {}  # zona -> tabela de somas (size.x+1) × (size.y+1)
	for zid: int in present:
		var s := PackedInt32Array()
		s.resize((size.x + 1) * (size.y + 1))
		for z: int in size.y:
			var row: int = 0
			for x: int in size.x:
				row += 1 if int(zones[z * size.x + x]) == zid else 0
				s[(z + 1) * (size.x + 1) + x + 1] = s[z * (size.x + 1) + x + 1] + row
		sat[zid] = s
	var colors: Dictionary = {}
	var mins: Dictionary = {}
	for zid: int in present:
		colors[zid] = Color(String(of_zone(zid)["tinta_chao"]))
		mins[zid] = float(of_zone(zid)["cicatriz_min"])
	for z: int in size.y:
		var z0: int = maxi(0, z - r)
		var z1: int = mini(size.y, z + r + 1)
		for x: int in size.x:
			var x0: int = maxi(0, x - r)
			var x1: int = mini(size.x, x + r + 1)
			var area: float = float((z1 - z0) * (x1 - x0))
			var c := Color(0, 0, 0)
			var zmin: float = 0.0
			for zid: int in present:
				var s: PackedInt32Array = sat[zid]
				var cnt: int = s[z1 * (size.x + 1) + x1] - s[z0 * (size.x + 1) + x1] - s[z1 * (size.x + 1) + x0] + s[z0 * (size.x + 1) + x0]
				if cnt == 0:
					continue
				var w: float = cnt / area
				c += colors[zid] * w
				zmin += float(mins[zid]) * w
			var i: int = z * size.x + x
			tint[i * 3] = roundi(clampf(c.r, 0, 1) * 255.0)
			tint[i * 3 + 1] = roundi(clampf(c.g, 0, 1) * 255.0)
			tint[i * 3 + 2] = roundi(clampf(c.b, 0, 1) * 255.0)
			scar[i] = roundi(clampf(maxf(scar_base(x), zmin), 0.0, 1.0) * 255.0)
	return [tint, scar]
