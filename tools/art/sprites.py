"""Fonte da pixel art do Infinity Adventure.

Cada sprite é uma grade de caracteres; cada caractere é uma cor da PALETA mestre.
Os tiles de chão são gerados por código (ruído determinístico), os personagens são
desenhados à mão linha a linha.

Parâmetros: modo=chibi · detalhe=médio · tile=32 px · personagem=32 px de altura ·
tipo=2.5D billboard (câmera isométrica fixa) · luz alto-esquerda · paleta mestre única.

`paprika_sync.py` envia estes sprites ao canvas Paprika e exporta os PNGs para assets/art.
`python3 tools/art/sprites.py --preview DIR` gera prévias locais ampliadas.
"""
from __future__ import annotations

import random

# (caractere, cor, nome). "." é transparente.
PALETTE: list[tuple[str, str, str]] = [
	("o", "#1a1420", "contorno"),
	# pele
	("S", "#f2c9a0", "pele luz"),
	("s", "#d9a07a", "pele base"),
	("k", "#a8664a", "pele sombra"),
	# cabelo
	("H", "#7a4a2a", "cabelo base"),
	("h", "#4f2e1c", "cabelo sombra"),
	# capa do Vagante (couro/lã)
	("C", "#8a6a3c", "capa base"),
	("c", "#6a4e2a", "capa sombra"),
	("D", "#463218", "capa escura"),
	# camisa
	("T", "#c8b48a", "camisa base"),
	("t", "#9a8460", "camisa sombra"),
	# calça
	("P", "#4a5a7a", "calça base"),
	("p", "#34405a", "calça sombra"),
	# madeira / botas
	("B", "#a0683a", "madeira luz"),
	("b", "#7a4a26", "madeira base"),
	("W", "#522f18", "madeira sombra"),
	# metal
	("M", "#e8eef0", "metal brilho"),
	("m", "#a8b4bc", "metal base"),
	("n", "#6a7480", "metal sombra"),
	# grama
	("G", "#9ccf62", "grama luz"),
	("g", "#74a84a", "grama base"),
	("v", "#548436", "grama sombra"),
	("V", "#3a6228", "grama escura"),
	("F", "#2a4a22", "floresta escura"),
	("f", "#1e3618", "floresta profunda"),
	# terra / trilha
	("E", "#d8b070", "terra luz"),
	("e", "#b88c50", "terra base"),
	("d", "#8c6636", "terra sombra"),
	# pedra
	("R", "#d0ccc0", "pedra luz"),
	("r", "#a09c90", "pedra base"),
	("q", "#747066", "pedra sombra"),
	("Q", "#4e4b46", "pedra escura"),
	# telhado
	("L", "#c85a44", "telhado luz"),
	("l", "#9a3a2e", "telhado base"),
	("j", "#6a2420", "telhado sombra"),
	# parede de reboco
	("X", "#efe4c8", "reboco luz"),
	("x", "#cdbd98", "reboco base"),
	("y", "#a89670", "reboco sombra"),
	# lobo
	("U", "#c8c8d0", "pelo luz"),
	("u", "#94949f", "pelo base"),
	("w", "#666673", "pelo sombra"),
	("z", "#41414d", "pelo escuro"),
	("Z", "#e84a3a", "olho vermelho"),
	# poções
	("1", "#ff6a5a", "poção vida luz"),
	("2", "#d8342c", "poção vida base"),
	("3", "#8e1c1c", "poção vida sombra"),
	("4", "#7aa8ff", "poção mana luz"),
	("5", "#3a64d8", "poção mana base"),
	("6", "#22388e", "poção mana sombra"),
	("7", "#a6ec6a", "poção estamina luz"),
	("8", "#5cbc36", "poção estamina base"),
	("9", "#2e7a22", "poção estamina sombra"),
	("K", "#f4fbff", "vidro brilho"),
	("A", "#bcd8e6", "vidro"),
	# manto do Mestre de Classes
	("I", "#6a7ad8", "manto luz"),
	("i", "#4452a8", "manto base"),
	("J", "#2c3470", "manto sombra"),
	("Y", "#f0d060", "ouro"),
	# água
	("O", "#7ab8e8", "água luz"),
	("a", "#4a86c8", "água base"),
	("N", "#2e5a94", "água sombra"),
]

COLORS: dict[str, str] = {ch: hex_ for ch, hex_, _ in PALETTE}


def _check(name: str, rows: list[str], w: int, h: int) -> list[str]:
	assert len(rows) == h, f"{name}: {len(rows)} linhas, esperado {h}"
	for i, row in enumerate(rows):
		assert len(row) == w, f"{name}: linha {i} tem {len(row)} colunas, esperado {w}: {row!r}"
		for ch in row:
			assert ch == "." or ch in COLORS, f"{name}: cor desconhecida {ch!r} na linha {i}"
	return rows


def _pad(rows: list[str], h: int, top: int = 0) -> list[str]:
	w = len(rows[0])
	out = ["." * w] * top + rows
	return out + ["." * w] * (h - len(out))


def _flip(rows: list[str]) -> list[str]:
	return [r[::-1] for r in rows]


def _shift(rows: list[str], dy: int) -> list[str]:
	"""Desloca a imagem dy linhas para baixo (dy > 0) ou para cima (dy < 0)."""
	w = len(rows[0])
	if dy > 0:
		return ["." * w] * dy + rows[:-dy]
	if dy < 0:
		return rows[-dy:] + ["." * w] * (-dy)
	return rows


# ---------------------------------------------------------------------------
# Tiles de chão (32×32), gerados por ruído determinístico
# ---------------------------------------------------------------------------

def _noise_tile(seed: int, base: str, ramp: list[tuple[str, float]], tufts: list[tuple[str, str]] | None = None, n_tufts: int = 0) -> list[str]:
	rng = random.Random(seed)
	grid = [[base] * 32 for _ in range(32)]
	for y in range(32):
		for x in range(32):
			r = rng.random()
			acc = 0.0
			for ch, p in ramp:
				acc += p
				if r < acc:
					grid[y][x] = ch
					break
	# tufos: luz em cima, sombra embaixo (luz alto-esquerda)
	for _ in range(n_tufts):
		if not tufts:
			break
		x, y = rng.randrange(1, 31), rng.randrange(1, 30)
		hi, lo = rng.choice(tufts)
		grid[y][x] = hi
		grid[y + 1][x] = lo
		if rng.random() < 0.5:
			grid[y + 1][x - 1] = hi
	return ["".join(r) for r in grid]


def tile_grass(seed: int = 1) -> list[str]:
	return _noise_tile(seed, "g", [("v", 0.10), ("G", 0.04)], [("G", "v")], 18)


def tile_forest(seed: int = 7) -> list[str]:
	return _noise_tile(seed, "V", [("F", 0.14), ("v", 0.05)], [("v", "F"), ("g", "F")], 14)


def tile_path(seed: int = 3) -> list[str]:
	rows = _noise_tile(seed, "e", [("d", 0.08), ("E", 0.06)])
	rng = random.Random(seed + 100)
	grid = [list(r) for r in rows]
	# pedrinhas
	for _ in range(6):
		x, y = rng.randrange(1, 30), rng.randrange(1, 30)
		grid[y][x] = "r"
		grid[y][x + 1] = "R" if rng.random() < 0.5 else "r"
		grid[y + 1][x] = "q"
		grid[y + 1][x + 1] = "q"
	return ["".join(r) for r in grid]


def tile_stone(seed: int = 5) -> list[str]:
	"""Calçamento da praça: blocos em tijolinho 8×8, deslocamento de 4 px."""
	rng = random.Random(seed)
	grid = [["r"] * 32 for _ in range(32)]
	for y in range(32):
		row_block = y // 8
		off = 4 if row_block % 2 else 0
		for x in range(32):
			lx = (x + off) % 8
			ly = y % 8
			if ly == 7 or lx == 7:
				grid[y][x] = "Q"  # rejunte
			elif ly == 0 or lx == 0:
				grid[y][x] = "R"  # aresta iluminada
			elif ly == 6 or lx == 6:
				grid[y][x] = "q"  # aresta em sombra
			elif rng.random() < 0.07:
				grid[y][x] = "q"
	return ["".join(r) for r in grid]


def tile_water(seed: int = 9) -> list[str]:
	rng = random.Random(seed)
	grid = [["a"] * 32 for _ in range(32)]
	for _ in range(14):
		x, y = rng.randrange(0, 28), rng.randrange(0, 32)
		for i in range(rng.randrange(2, 5)):
			grid[y][(x + i) % 32] = "O"
	for _ in range(10):
		x, y = rng.randrange(0, 32), rng.randrange(0, 32)
		grid[y][x] = "N"
	return ["".join(r) for r in grid]


# ---------------------------------------------------------------------------
# Vagante (24×32): frente, costas, lado (direita; esquerda = espelho)
# ---------------------------------------------------------------------------

_V_HEAD_DOWN = [
	".........oooooo.........",
	".......ooHHHHHHoo.......",
	"......oHHHHHHHHHHo......",
	".....oHHHHHHHHHHHHo.....",
	".....oHHhHHHHHHhHHo.....",
	".....ohhSSSSSSSShho.....",
	".....ohSSSSSSSSSSho.....",
	".....ohSSoSSSSoSSso.....",
	".....ohSSoSSSSoSSso.....",
	".....okSSSSSSSSSsso.....",
	"......osSSSSsSSsso......",
	".......ossssssso........",
]

_V_HEAD_UP = [
	".........oooooo.........",
	".......ooHHHHHHoo.......",
	"......oHHHHHHHHHHo......",
	".....oHHHHHHHHHHHHo.....",
	".....oHHHHHHHHHHHHo.....",
	".....oHHHHHHHHHHHho.....",
	".....oHHHHHHHHHHhho.....",
	".....ohHHHHHHHHHhho.....",
	".....ohhHHHHHHHhhho.....",
	".....okhhhhhhhhhhko.....",
	"......oshhhhhhhhso......",
	".......ossssssso........",
]

_V_TORSO_DOWN = [
	"........okkkkkko........",
	".....ooCCCCTTCCCCoo.....",
	"....oCCCCCTTTTCCCCco....",
	"...oCCCCCTTTTTTCCCCco...",
	"...oCCcCCTTTTTTCCcCco...",
	"...oCCcCCTTttTTCCcCco...",
	"...oCCcCCWWWWWWCCcCco...",
	"...oCCcCCTTTTTTCCcCco...",
	"...oCcccCTTttTTCcccco...",
	"...oSoccCPPPPPPCccoSo...",
	"....ooDDDPPPPPPDDDoo....",
]

_V_TORSO_UP = [
	"........okkkkkko........",
	".....ooCCCCCCCCCCoo.....",
	"....oCCCCCCCCCCCCCco....",
	"...oCCCCCCCCCCCCCCCco...",
	"...oCCcCCCCCCCCCCcCco...",
	"...oCCcCCCCCCCCCCcCco...",
	"...oCCcCCCCCCCCCCcCco...",
	"...oCCcCCCCCCCCCCcCco...",
	"...oCcccCCCCCCCCcccco...",
	"...oSoccCCCCCCCCccoSo...",
	"....ooDDDDDDDDDDDDoo....",
]

# pernas: 6 linhas (calça ×3, bota ×2, sola)
_LEGS_STAND = [
	"........oPPPoPPpo.......",
	"........oPPpoPPpo.......",
	"........oPPpoPPpo.......",
	".......obBBbobBBbo......",
	".......obBBbobBBbo......",
	".......ooooooooooo......",
]
_LEGS_STEP_L = [  # perna esquerda (da imagem) levantada
	"........oPPPoPPpo.......",
	"........oPPpoPPpo.......",
	".......obBBboPPpo.......",
	".......obBBbobBBbo......",
	".......oooooobBBbo......",
	"............ooooo.......",
]
_LEGS_STEP_R = [  # perna direita levantada
	"........oPPPoPPpo.......",
	"........oPPpoPPpo.......",
	"........oPPpobBBbo......",
	".......obBBbobBBbo......",
	".......obBBbooooooo.....",
	".......ooooo............",
]


def _vagante(head: list[str], torso: list[str], legs: list[str], bob: int = 0) -> list[str]:
	upper = _shift(_pad(head + torso, 23), 0)
	rows = upper + legs
	rows = _pad(rows, 32, top=32 - len(rows) - 1)
	if bob:
		# corpo desce 1 px no passo; pernas ficam no chão
		top = _shift(rows[:-7], 1)
		rows = top + rows[-7:]
	return rows


_V_SIDE = [
	"..........ooooo.........",
	"........ooHHHHHoo.......",
	".......oHHHHHHHHHo......",
	"......oHHHHHHHHHHHo.....",
	"......oHHHHHHHHhHHo.....",
	"......oHHHHHHhSSSSSo....",
	"......oHHHHHhSSSSSSo....",
	"......oHHHHhSSSSoSSo....",
	"......ohHHHhSSSSoSSo....",
	"......ohhHHkSSSSSSSo....",
	".......ohhhksSSSSSo.....",
	"........oooksssssoo.....",
	"..........okkkko........",
	"........ooCCCCTTo.......",
	".......oCCCCCCTTTo......",
	".......oCCCCCCTTTo......",
	".......oCcCCCCTTTo......",
	".......oCcCCCCTTTo......",
	".......oCcCCWWWWWo......",
	".......oCcCCCTTTTo......",
	".......oCccCCCSSso......",
	".......oDDDDPPPPPo......",
	"........ooooPPPPo.......",
]
_SIDE_LEGS_STAND = [
	"..........oPPpo.........",
	"..........oPPpo.........",
	"..........oPPpo.........",
	"..........obBBbo........",
	"..........obBBBBo.......",
	"..........ooooooo.......",
]
_SIDE_LEGS_A = [
	".........oPPoPPo........",
	"........oPPo.oPPo.......",
	"........oPpo.oPPo.......",
	".......obBbo..obBbo.....",
	"......obBBBo..obBBBo....",
	"......ooooo...ooooo.....",
]
_SIDE_LEGS_B = [
	"..........oPPpo.........",
	"..........oPPpo.........",
	".........oPPPPo.........",
	".........obBBbo.........",
	"........obBBBBo.........",
	"........oooooo..........",
]


def _side(legs: list[str], bob: int = 0) -> list[str]:
	rows = _V_SIDE + legs
	rows = _pad(rows, 32, top=32 - len(rows) - 1)
	if bob:
		top = _shift(rows[:-7], 1)
		rows = top + rows[-7:]
	return rows


def vagante_frames() -> tuple[list[list[str]], list[tuple[str, int, int]]]:
	down = [
		_vagante(_V_HEAD_DOWN, _V_TORSO_DOWN, _LEGS_STAND),
		_vagante(_V_HEAD_DOWN, _V_TORSO_DOWN, _LEGS_STEP_L, bob=1),
		_vagante(_V_HEAD_DOWN, _V_TORSO_DOWN, _LEGS_STAND),
		_vagante(_V_HEAD_DOWN, _V_TORSO_DOWN, _LEGS_STEP_R, bob=1),
	]
	up = [
		_vagante(_V_HEAD_UP, _V_TORSO_UP, _LEGS_STAND),
		_vagante(_V_HEAD_UP, _V_TORSO_UP, _LEGS_STEP_L, bob=1),
		_vagante(_V_HEAD_UP, _V_TORSO_UP, _LEGS_STAND),
		_vagante(_V_HEAD_UP, _V_TORSO_UP, _LEGS_STEP_R, bob=1),
	]
	side = [
		_side(_SIDE_LEGS_STAND),
		_side(_SIDE_LEGS_A, bob=1),
		_side(_SIDE_LEGS_STAND),
		_side(_SIDE_LEGS_B, bob=1),
	]
	frames = down + up + side
	tags = [("walk_down", 0, 3), ("walk_up", 4, 7), ("walk_side", 8, 11)]
	return frames, tags


# ---------------------------------------------------------------------------
# Mestre de Classes (24×32): velho de manto azul e barba branca
# ---------------------------------------------------------------------------

MESTRE = [
	"..........oooo..........",
	".........oIIiio.........",
	"........oIIiiiJo........",
	".......oIIiiiiiJo.......",
	"......oIIiiiiiiiJo......",
	".....ooooooooooooooo....",
	"......oSSSSSSSSsko......",
	"......oSSoSSSSoskko.....",
	"......oSSSSSSSSsko......",
	"......oRRRRRRRRRro......",
	".....oRRRRRRRRRRRro.....",
	".....oIRRRRRRRRRrJo.....",
	"....oIIIRRRRRRRriiJo....",
	"...oIIiiiRRRRRriiiJJo...",
	"...oIiiiiiRRRriiiiiJo...",
	"...oIiiiYYYYYYYiiiiJo...",
	"...oSoiiiiiiiiiiiiioSo..",
	"...ooIiiiiiiiiiiiiJoo...",
	"....oIiiiiiiiiiiiiJo....",
	"....oIiiiiiiiiiiiiJo....",
	"....oIiiiiiiiiiiiiJo....",
	"...oIIiiiiiiiiiiiiJJo...",
	"...oIiiiiiiiiiiiiiiJo...",
	"...ooooooooooooooooooo..",
]


def mestre_frames() -> list[list[str]]:
	rows = _pad([r.ljust(24, ".")[:24] for r in MESTRE], 32, top=32 - len(MESTRE) - 1)
	# cajado à esquerda
	grid = [list(r) for r in rows]
	for y in range(4, 31):
		grid[y][1] = "b" if y > 5 else "Y"
		grid[y][2] = "o" if grid[y][2] == "." else grid[y][2]
	grid[3][1] = "o"
	return [["".join(r) for r in grid]]


# ---------------------------------------------------------------------------
# Lobo (32×24), de lado olhando à direita
# ---------------------------------------------------------------------------

_WOLF_BODY = [
	"................................",
	"..........................oo....",
	".........................ouo....",
	"........................ouUuo...",
	"...ooo.................oUUUuoo..",
	"..ozuuo.....ooooooooooUUUZUuUo..",
	"..ozwuuoooooUUUUUUUUUUUUUUUuuo..",
	"...ozwuuUUUUUUUUUUUUUUUUuuuuuoo.",
	"....ozuuuUUUUUUUUUUUUUuuuuuuUUUo",
	".....ozuuuuuuuuuuuuuuuuuuuuuwwwo",
	".....ozwuuuuuuuuuuuuuuuuuuwwoooo",
	"......ozwwuuuuuuuuuuuuuuuwwo....",
	"......ozzwwwwwwwwwwwwwwwwwzo....",
	".......ozzzzzzzzzzzzzzzzzo......",
]
_WOLF_LEGS_A = [
	".......ozwo.ozwo...ozwo.ozwo....",
	".......ozwo.ozwo...ozwo.ozwo....",
	".......ozwo.ozwo...ozwo.ozwo....",
	".......ozwo.ozwo...ozwo.ozwo....",
	"......ozzwooozzwo.ozzwooozzwo...",
	"......oooo..oooo..oooo..oooo....",
]
_WOLF_LEGS_B = [
	"........ozwoozwo....ozwoozwo....",
	".......ozwo...ozwo.ozwo...ozwo..",
	"......ozwo.....ozwozwo.....ozwo.",
	".....ozwo......ozwozwo.....ozwo.",
	".....ozzwo.....ozzwozzwo...ozzwo",
	".....oooo......oooooooo....oooo.",
]


def _wolf(legs: list[str], bob: int = 0) -> list[str]:
	rows = [r.ljust(32, ".")[:32] for r in _WOLF_BODY + legs]
	rows = _pad(rows, 24, top=24 - len(rows) - 1)
	if bob:
		top = _shift(rows[:-7], bob)
		rows = top + rows[-7:]
	return rows


def lobo_frames() -> tuple[list[list[str]], list[tuple[str, int, int]]]:
	walk = [_wolf(_WOLF_LEGS_A), _wolf(_WOLF_LEGS_B, bob=1)]
	# ataque: corpo avança e abaixa (antecipação + bote)
	lunge = [".." + r[:-2] for r in _wolf(_WOLF_LEGS_B)]
	frames = walk + [_shift(walk[0], 1), lunge]
	return frames, [("walk", 0, 1), ("attack", 2, 3)]


# ---------------------------------------------------------------------------
# Props
# ---------------------------------------------------------------------------

def _ellipse_fill(grid: list[list[str]], cx: float, cy: float, rx: float, ry: float, ch: str) -> None:
	for y in range(len(grid)):
		for x in range(len(grid[0])):
			if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
				grid[y][x] = ch


def _outline(grid: list[list[str]], ch: str = "o") -> None:
	h, w = len(grid), len(grid[0])
	marks = []
	for y in range(h):
		for x in range(w):
			if grid[y][x] != ".":
				continue
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				nx, ny = x + dx, y + dy
				if 0 <= nx < w and 0 <= ny < h and grid[ny][nx] not in (".", ch):
					marks.append((x, y))
					break
	for x, y in marks:
		grid[y][x] = ch


def tree_oak(seed: int = 11) -> list[str]:
	w, h = 40, 56
	g = [["."] * w for _ in range(h)]
	# tronco
	for y in range(34, 54):
		for x in range(17, 23):
			g[y][x] = "b" if x < 19 else ("W" if x > 21 else "b")
		g[y][17] = "B"
	for x in (15, 16, 23, 24):
		g[53][x] = "W"
	# copa: massas sobrepostas, sombra embaixo-direita
	rng = random.Random(seed)
	for cx, cy, rx, ry in ((20, 22, 17, 15), (12, 26, 9, 8), (28, 26, 9, 8), (20, 12, 11, 9)):
		_ellipse_fill(g, cx, cy, rx, ry, "v")
	for cx, cy, rx, ry in ((17, 18, 12, 10), (11, 24, 6, 5), (20, 10, 8, 6)):
		_ellipse_fill(g, cx, cy, rx, ry, "g")
	for cx, cy, rx, ry in ((15, 13, 6, 4), (9, 22, 3, 2)):
		_ellipse_fill(g, cx, cy, rx, ry, "G")
	# borda inferior escura
	for y in range(h):
		for x in range(w):
			if g[y][x] in "vgG" and (y + 1 >= h or g[y + 1][x] in ".bBW") and y > 28:
				g[y][x] = "V"
	# textura de folhas
	for _ in range(90):
		x, y = rng.randrange(w), rng.randrange(h)
		if g[y][x] == "g":
			g[y][x] = "v" if rng.random() < 0.6 else "G"
		elif g[y][x] == "v":
			g[y][x] = "V" if rng.random() < 0.5 else "g"
	_outline(g)
	return ["".join(r) for r in g]


def tree_pine(seed: int = 13) -> list[str]:
	w, h = 32, 56
	g = [["."] * w for _ in range(h)]
	for y in range(44, 54):
		for x in range(14, 18):
			g[y][x] = "B" if x == 14 else ("W" if x == 17 else "b")
	# três camadas triangulares
	for top, bottom, half in ((2, 22, 8), (12, 34, 11), (22, 46, 14)):
		for y in range(top, bottom):
			t = (y - top) / (bottom - top)
			hw = int(1 + t * half)
			for x in range(16 - hw, 16 + hw):
				if 0 <= x < w:
					light = x < 16 - hw // 3
					g[y][x] = "v" if light else ("F" if x >= 16 + hw // 3 else "V")
			if y == bottom - 1:
				for x in range(16 - hw, 16 + hw):
					if 0 <= x < w:
						g[y][x] = "f"
	rng = random.Random(seed)
	for _ in range(60):
		x, y = rng.randrange(w), rng.randrange(h)
		if g[y][x] == "V":
			g[y][x] = "F" if rng.random() < 0.5 else "v"
	_outline(g)
	return ["".join(r) for r in g]


def house() -> list[str]:
	"""Casa medieval em vista 3/4 (frente + empena), 64×64."""
	w, h = 64, 64
	g = [["."] * w for _ in range(h)]
	# parede frontal
	for y in range(30, 60):
		for x in range(6, 58):
			g[y][x] = "x"
	for y in range(30, 60):
		g[y][6] = "X"
		g[y][7] = "X"
	# enxaimel (vigas de madeira)
	for x in (6, 22, 41, 57):
		for y in range(30, 60):
			g[y][x] = "W" if x == 57 else "b"
	for y in (30, 44, 59):
		for x in range(6, 58):
			g[y][x] = "b"
	for i in range(14):  # diagonais
		g[30 + i][8 + i] = "b"
		g[30 + i][55 - i] = "b"
	# sombra do beiral
	for y in range(31, 34):
		for x in range(7, 57):
			if g[y][x] == "x":
				g[y][x] = "y"
	# porta
	for y in range(45, 59):
		for x in range(28, 36):
			g[y][x] = "b" if x not in (28, 35) else "W"
	for y in range(45, 59):
		g[y][31] = "W"
	g[52][33] = "Y"
	# janelas
	for wx in (12, 46):
		for y in range(47, 54):
			for x in range(wx, wx + 6):
				g[y][x] = "N" if (x + y) % 3 else "a"
		for x in range(wx, wx + 6):
			g[46][x] = "W"
			g[54][x] = "W"
		for y in range(46, 55):
			g[y][wx - 1] = "W"
			g[y][wx + 6] = "W"
		for y in range(47, 54):
			g[y][wx + 2] = "W"
	# telhado: trapézio com telhas em fileiras
	for y in range(4, 31):
		t = (y - 4) / 26
		left = int(20 - t * 18)
		right = int(44 + t * 18)
		for x in range(left, right):
			row = (y - 4) // 3
			if (y - 4) % 3 == 2:
				g[y][x] = "j"
			elif x < left + 3:
				g[y][x] = "L"
			else:
				g[y][x] = "l" if (x + row * 2) % 6 else "j"
	for x in range(18, 46):
		g[4][x] = "L"
	# chaminé
	for y in range(0, 12):
		for x in range(44, 50):
			g[y][x] = "r" if x < 48 else "q"
	for x in range(43, 51):
		g[0][x] = "R"
	_outline(g)
	return ["".join(r) for r in g]


def well() -> list[str]:
	w, h = 32, 40
	g = [["."] * w for _ in range(h)]
	# postes e telhadinho
	for y in range(6, 26):
		g[y][5] = "b"
		g[y][6] = "W"
		g[y][25] = "b"
		g[y][26] = "W"
	for y in range(1, 8):
		t = (y - 1) / 6
		for x in range(int(15 - t * 14), int(17 + t * 14)):
			g[y][x] = "l" if (y % 2) else "j"
	for x in range(2, 30):
		g[7][x] = "j"
	# corda e balde
	for y in range(8, 18):
		g[y][16] = "E"
	for y in range(18, 21):
		for x in range(14, 19):
			g[y][x] = "n" if x in (14, 18) else "m"
	# boca de pedra (elipse)
	_ellipse_fill(g, 16, 30, 13, 8, "r")
	_ellipse_fill(g, 16, 27, 10, 4, "N")
	_ellipse_fill(g, 16, 28, 8, 2, "a")
	for y in range(30, 39):
		for x in range(3, 29):
			if g[y][x] == "r" and (x + (y // 3) * 3) % 6 == 0:
				g[y][x] = "q"
			if g[y][x] == "r" and y % 3 == 0:
				g[y][x] = "q"
	for y in range(26, 39):
		for x in range(3, 8):
			if g[y][x] == "r":
				g[y][x] = "R"
	_outline(g)
	return ["".join(r) for r in g]


# ---------------------------------------------------------------------------
# Poções (16×16): mesma garrafa, líquido trocado
# ---------------------------------------------------------------------------

_POTION = [
	"................",
	"......oooo......",
	"......obbo......",
	"......oWWo......",
	".......oo.......",
	"......oAKo......",
	".....oAKAAo.....",
	"....oAK111Ao....",
	"...oAK11222Ao...",
	"...oA1122223o...",
	"...oA1222223o...",
	"...oA2222233o...",
	"....oA22233o....",
	".....oo333oo....",
	".......ooo......",
	"................",
]


def potion(kind: str) -> list[str]:
	swap = {"vida": "123", "mana": "456", "estamina": "789"}[kind]
	table = str.maketrans("123", swap)
	return [r.translate(table) for r in _POTION]


# ---------------------------------------------------------------------------
# Catálogo
# ---------------------------------------------------------------------------

def catalog() -> list[dict]:
	"""Lista de sprites: name, w, h, frames (listas de linhas), tags, out (caminho em assets/art)."""
	items: list[dict] = []

	def add(name: str, frames: list[list[str]], out: str, tags: list[tuple[str, int, int]] | None = None, duration: int = 150) -> None:
		w, h = len(frames[0][0]), len(frames[0])
		for i, f in enumerate(frames):
			_check(f"{name}[{i}]", f, w, h)
		items.append({"name": name, "w": w, "h": h, "frames": frames, "tags": tags or [], "out": out, "duration": duration})

	add("tile_grama", [tile_grass()], "tiles/grama.png")
	add("tile_floresta", [tile_forest()], "tiles/floresta.png")
	add("tile_trilha", [tile_path()], "tiles/trilha.png")
	add("tile_pedra", [tile_stone()], "tiles/pedra.png")
	add("tile_agua", [tile_water()], "tiles/agua.png")
	frames, tags = vagante_frames()
	add("vagante", frames, "personagens/vagante.png", tags)
	add("mestre_de_classes", mestre_frames(), "personagens/mestre_de_classes.png")
	frames, tags = lobo_frames()
	add("lobo", frames, "monstros/lobo.png", tags, duration=180)
	add("arvore_carvalho", [tree_oak()], "props/arvore_carvalho.png")
	add("arvore_pinheiro", [tree_pine()], "props/arvore_pinheiro.png")
	add("casa", [house()], "props/casa.png")
	add("poco", [well()], "props/poco.png")
	for kind in ("vida", "mana", "estamina"):
		add(f"pocao_{kind}", [potion(kind)], f"itens/pocao_{kind}.png")
	return items


def to_image(frames: list[list[str]], scale: int = 1):
	from PIL import Image

	w, h = len(frames[0][0]), len(frames[0])
	img = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
	for i, rows in enumerate(frames):
		for y, row in enumerate(rows):
			for x, ch in enumerate(row):
				if ch != ".":
					c = COLORS[ch]
					img.putpixel((i * w + x, y), (int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16), 255))
	if scale != 1:
		img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
	return img


if __name__ == "__main__":
	import sys
	from pathlib import Path

	if len(sys.argv) >= 3 and sys.argv[1] == "--preview":
		out = Path(sys.argv[2])
		out.mkdir(parents=True, exist_ok=True)
		for item in catalog():
			to_image(item["frames"], 6).save(out / f"{item['name']}.png")
		print(f"{len(catalog())} prévias em {out}")
	else:
		for item in catalog():
			print(item["name"], item["w"], "x", item["h"], len(item["frames"]), "frames")
