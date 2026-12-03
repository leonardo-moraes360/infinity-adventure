"""Tiles de chão (32×32, repetem sem emenda), variações, fundos de parallax e sombra.

Tudo é gerado por código com ruído periódico (o tile dá a volta nas bordas) e
carimbos desenhados à mão (tufos de grama, pedrinhas, flores, folhas), quantizado nas
rampas de paleta.py. Os normal maps saem do mapa de altura de cada tile (OpenGL).

Parâmetros: estilizado · tile 32 px · aglomerados de 2-4 px (sem chuvisco) · luz
alto-esquerda · fundos com perspectiva atmosférica (menos contraste e saturação, cor
puxada para o céu) em vez de blur.
"""
from __future__ import annotations

import math

import numpy as np

import paleta

T = 32
RAMPAS = {
	"grama": ["#a8d468", "#8cc04e", "#74a84a", "#5c9040", "#467a34"],
	"floresta": ["#4e7a3a", "#3e6630", "#305426", "#24421e", "#1a3218"],
	"terra": ["#e0bc80", "#c8a064", "#b08850", "#8c6a3c", "#6a4e2e"],
	"pedra_chao": ["#d6d2c6", "#b8b4a8", "#9a968a", "#7a766c", "#58554e"],
	"agua_chao": ["#a8d8f4", "#7ab8e8", "#5a9cd8", "#4a86c8", "#3a6eb0"],
	"musgo": ["#8cb050", "#6a9040"],
	"folha_seca": ["#e0a040", "#c07030", "#8a4a26"],
	"flor_branca": ["#f8f4e8", "#d8d0c0"],
	"flor_amarela": ["#f8e060", "#d0a830"],
	"flor_azul": ["#a8c0ff", "#6a80d8"],
	"cogumelo": ["#e85a4a", "#f4ecdc", "#a8322c"],
	"graveto": ["#8a6a48", "#5e4630"],
	# fundos (perspectiva atmosférica)
	"serra_longe": ["#c4d4e4", "#aebfd6", "#98aac6", "#8496b4"],
	"serra_perto": ["#90a8b8", "#7a92a6", "#667e94", "#546a82"],
	"neve": ["#f4f8fc", "#dce6f0"],
	"mata_longe": ["#7a9e86", "#668c76", "#547a66", "#446856"],
	"mata_tronco": ["#5a6e62"],
	"sombra": ["#1a1420"],
}
paleta.RAMPAS.update({f"chao_{k}": v for k, v in RAMPAS.items()})  # entram na paleta mestre


def _hex(h):
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


def ruido_periodico(n, grades, rng, amp_decay=0.55):
	"""Ruído de valor periódico em n: grades aleatórias que dão a volta nas bordas."""
	v = np.zeros((n, n))
	a = 1.0
	for g in grades:
		g = max(2, int(g))
		grade = rng.uniform(0, 1, (g, g))
		c = (np.arange(n) + 0.5) / n * g - 0.5
		i0 = np.floor(c).astype(int)
		f = c - i0
		f = f * f * (3 - 2 * f)
		i0 %= g
		i1 = (i0 + 1) % g
		lin = grade[i0][:, i0] * (1 - f)[None, :] + grade[i0][:, i1] * f[None, :]
		lin2 = grade[i1][:, i0] * (1 - f)[None, :] + grade[i1][:, i1] * f[None, :]
		v += a * (lin * (1 - f)[:, None] + lin2 * f[:, None])
		a *= amp_decay
	v -= v.min()
	return v / max(v.max(), 1e-9)


class Tile:
	def __init__(self, n=None):
		self.n = n = n or T
		self.cor = np.full((n, n), "", dtype=object)
		self.alt = np.zeros((n, n))

	def base(self, rampa, campo, niveis=(0.22, 0.45, 0.7, 0.88), alt=0.3):
		r = RAMPAS[rampa]
		idx = np.digitize(campo, niveis)  # 0..4: claro -> escuro invertido abaixo
		idx = len(niveis) - idx
		idx = np.clip(idx, 0, len(r) - 1)
		for y in range(self.n):
			for x in range(self.n):
				self.cor[y, x] = r[idx[y, x]]
		self.alt = campo * alt

	def carimbo(self, x0, y0, desenho, legenda, h=0.6):
		"""desenho: linhas de caracteres; dá a volta nas bordas."""
		for dy, linha in enumerate(desenho):
			for dx, ch in enumerate(linha):
				if ch in legenda:
					y, x = (y0 + dy) % self.n, (x0 + dx) % self.n
					self.cor[y, x] = legenda[ch]
					self.alt[y, x] = h if ch.isupper() else h * 0.5

	def rgba(self):
		out = np.zeros((self.n, self.n, 4), np.uint8)
		for y in range(self.n):
			for x in range(self.n):
				out[y, x] = (*_hex(self.cor[y, x]), 255)
		return out

	def normal(self, forca=2.0):
		h = self.alt
		dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca
		dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
		n = np.stack([-dx, dy, np.ones_like(h)], -1)  # OpenGL: y para cima (linha de cima = +y)
		n /= np.linalg.norm(n, axis=-1, keepdims=True)
		out = np.zeros((self.n, self.n, 4), np.uint8)
		out[..., :3] = np.clip((n * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8)
		out[..., 3] = 255
		return out


def _espalhar(rng, n, k, dist_min=6):
	"""k pontos espaçados; k e a distância valem para o tile de 32 e escalam com n."""
	f = n / 32
	k = int(round(k * f * f * 0.8)) if f > 1 else k
	dist_min = int(dist_min * f * 0.9)
	pts = []
	tent = 0
	while len(pts) < k and tent < 2000:
		tent += 1
		p = rng.integers(0, n, size=2)
		ok = True
		for q in pts:
			d = np.abs(p - q)
			d = np.minimum(d, n - d)
			if d.max() < dist_min:
				ok = False
				break
		if ok:
			pts.append(p)
	return pts


TUFO = [".A.A.", "AaAaA", ".aDa."]
TUFO2 = ["A..A", "aAAa", ".DD."]
FLOR = [".W.", "WYW", ".W."]
PEDRINHA = [".LL", "LBd", "dd."]
FOLHA = ["OO", "Oo"]
GRAVETO = ["G...", ".Gg.", "..gG"]
COGUMELO = ["RRR", "WRW", ".S."]


def grama(semente=1, flores=0, tufos=7, rampa="grama"):
	rng = np.random.default_rng(semente)
	t = Tile()
	t.base(rampa, ruido_periodico(T, [3, 6, 12, 24][: 3 + (T > 32)], rng))
	r = RAMPAS[rampa]
	for i, (x, y) in enumerate(_espalhar(rng, T, tufos, 7)):
		t.carimbo(x, y, TUFO if i % 2 else TUFO2, {"A": r[0], "a": r[1], "D": r[4]})
	cores = ["flor_branca", "flor_amarela", "flor_azul"]
	for i, (x, y) in enumerate(_espalhar(rng, T, flores, 9)):
		c = RAMPAS[cores[i % 3]]
		t.carimbo(x, y, FLOR, {"W": c[0], "Y": RAMPAS["flor_amarela"][0] if cores[i % 3] != "flor_amarela" else RAMPAS["terra"][3]})
	return t


def floresta(semente=7, folhas=6, gravetos=1, cogumelos=0):
	rng = np.random.default_rng(semente)
	t = grama(semente, 0, 5, "floresta")
	for x, y in _espalhar(rng, T, folhas, 6):
		c = RAMPAS["folha_seca"]
		t.carimbo(x, y, FOLHA, {"O": c[rng.integers(0, 2)], "o": c[2]})
	for x, y in _espalhar(rng, T, gravetos, 10):
		t.carimbo(x, y, GRAVETO, {"G": RAMPAS["graveto"][0], "g": RAMPAS["graveto"][1]})
	for x, y in _espalhar(rng, T, cogumelos, 12):
		c = RAMPAS["cogumelo"]
		t.carimbo(x, y, COGUMELO, {"R": c[0], "W": c[1], "S": c[1]})
	return t


def trilha(semente=3, pedrinhas=5, sulcos=False):
	rng = np.random.default_rng(semente)
	t = Tile()
	campo = ruido_periodico(T, [3, 6, 11, 22][: 3 + (T > 32)], rng)
	if sulcos:
		y = np.mgrid[0:T, 0:T][1]
		campo = np.clip(campo + 0.35 * (np.cos(y / T * 2 * math.pi * 2) > 0.85), 0, 1)
	t.base("terra", campo, (0.2, 0.45, 0.72, 0.9))
	c = RAMPAS["pedra_chao"]
	for x, y in _espalhar(rng, T, pedrinhas, 7):
		t.carimbo(x, y, PEDRINHA, {"L": c[0], "B": c[1], "d": RAMPAS["terra"][4]})
	return t


def pedra(semente=5, musgo=0.0):
	"""Calçamento de pedras arredondadas (Voronoi periódico) com rejunte escuro."""
	rng = np.random.default_rng(semente)
	pts = np.array(_espalhar(rng, T, 22, 6), float)
	pts = pts + rng.uniform(0, 1, pts.shape)
	yy, xx = np.mgrid[0:T, 0:T] + 0.5
	d1 = np.full((T, T), 1e9)
	d2 = np.full((T, T), 1e9)
	cel = np.zeros((T, T), int)
	for i, (px, py) in enumerate(pts):
		dx = np.abs(xx - px)
		dx = np.minimum(dx, T - dx)
		dy = np.abs(yy - py)
		dy = np.minimum(dy, T - dy)
		d = np.hypot(dx, dy)
		m = d < d1
		d2 = np.where(m, d1, np.minimum(d2, d))
		cel = np.where(m, i, cel)
		d1 = np.where(m, d, d1)
	borda = d2 - d1  # 0 no rejunte
	alt = np.clip(borda / (3.0 * T / 32), 0, 1)
	# luz alto-esquerda pelo gradiente da altura
	gx = np.roll(alt, -1, 1) - np.roll(alt, 1, 1)
	gy = np.roll(alt, -1, 0) - np.roll(alt, 1, 0)
	luz = -gx * 0.7 - gy * 0.7
	tom = 0.5 - luz * 0.9 + (cel % 3 - 1) * 0.08
	r = RAMPAS["pedra_chao"]
	t = Tile()
	t.alt = alt
	for y in range(T):
		for x in range(T):
			if borda[y, x] < 0.9 * max(1.0, T / 40):
				t.cor[y, x] = r[4]
			else:
				k = int(np.clip(np.digitize(tom[y, x], (0.3, 0.48, 0.66)), 0, 3))
				t.cor[y, x] = r[k]
	if musgo > 0:
		m = ruido_periodico(T, [4, 8], rng)
		for y in range(T):
			for x in range(T):
				if borda[y, x] < 1.6 and m[y, x] > 1 - musgo:
					t.cor[y, x] = RAMPAS["musgo"][int(borda[y, x] < 0.9)]
	return t


def agua(semente=9, ondas=6):
	rng = np.random.default_rng(semente)
	t = Tile()
	t.base("agua_chao", ruido_periodico(T, [2, 4, 8], rng), (0.25, 0.5, 0.75, 0.92), 0.15)
	r = RAMPAS["agua_chao"]
	for x, y in _espalhar(rng, T, ondas, 7):
		t.carimbo(x, y, [".LLL.", "L...d"], {"L": r[0], "d": r[3]}, 0.3)
	return t


TILES = {
	"grama": lambda: grama(1, 0, 7), "grama_2": lambda: grama(21, 3, 6), "grama_3": lambda: grama(31, 1, 9),
	"floresta": lambda: floresta(7, 3, 1, 0), "floresta_2": lambda: floresta(17, 4, 1, 1), "floresta_3": lambda: floresta(27, 2, 0, 0),
	"trilha": lambda: trilha(3, 5), "trilha_2": lambda: trilha(13, 8), "trilha_3": lambda: trilha(23, 2),
	"pedra": lambda: pedra(5), "pedra_2": lambda: pedra(15, 0.35), "pedra_3": lambda: pedra(25),
	"agua": lambda: agua(9, 6), "agua_2": lambda: agua(19, 4),
}


# ---------------------------------------------------------------------------
# Fundos de parallax (repetem na horizontal, transparentes acima do recorte)
# ---------------------------------------------------------------------------

def _perfil(w, rng, freqs, amp):
	x = np.arange(w) / w * 2 * math.pi
	v = np.zeros(w)
	a = 1.0
	for f in freqs:
		v += a * np.sin(f * x + rng.uniform(0, 2 * math.pi))
		a *= 0.55
	v = (v - v.min()) / (v.max() - v.min())
	return v * amp


def fundo_serra(w=320, h=120, semente=4):
	rng = np.random.default_rng(semente)
	img = np.zeros((h, w, 4), np.uint8)

	def pinta(y, x, hexa):
		img[y, x] = (*_hex(hexa), 255)

	for camada, (rampa, base, amp, freqs) in enumerate([
		("serra_longe", 70, 58, [2, 3, 5, 9, 17]),
		("serra_perto", 96, 40, [3, 4, 7, 13, 23]),
	]):
		topo = base - _perfil(w, rng, freqs, amp)
		r = RAMPAS[rampa]
		# picos (mínimos locais de topo, com a volta) e cristas descendo deles:
		# à esquerda da crista a encosta pega luz, à direita fica na sombra
		picos = [x for x in range(w) if topo[x] <= min(topo[(x + d) % w] for d in range(-9, 10))]
		inclin = {px: rng.uniform(-0.45, 0.45) for px in picos}
		for x in range(w):
			t0 = int(round(topo[x]))
			for y in range(max(t0, 0), h):
				prof = y - t0
				px = min(picos, key=lambda q: min(abs(q - x), w - abs(q - x)))
				dx = (x - px + w // 2) % w - w // 2
				crista = (y - topo[px]) * inclin[px]
				lado = 0 if dx < crista else 2
				k = min(3, lado + (prof > 34))
				if lado == 2 and prof < 3:
					k = 1  # borda da encosta de sombra um pouco mais clara (luz do céu)
				pinta(y, x, r[k])
				if camada == 0 and prof < 5 + (2 if lado == 0 else 0) and topo[x] < base - amp * 0.6:
					pinta(y, x, RAMPAS["neve"][0 if lado == 0 else 1])
	return img


def fundo_mata(w=256, h=64, semente=6):
	rng = np.random.default_rng(semente)
	img = np.zeros((h, w, 4), np.uint8)
	r = RAMPAS["mata_longe"]
	# copas: discos e pontas de pinheiro em fileira irregular, repetindo em w
	formas = []
	x = 0
	while x < w:
		alt = rng.integers(18, 34)
		larg = rng.integers(10, 18)
		formas.append((x, alt, larg, rng.random() < 0.4))
		x += int(larg * 0.75)
	yy, xx = np.mgrid[0:h, 0:w]
	dentro = np.zeros((h, w), bool)
	tom = np.full((h, w), 1, int)
	for cx, alt, larg, pinho in formas:
		for off in (-w, 0, w):
			dx = xx - (cx + off)
			topo = h - alt
			if pinho:
				m = (yy >= topo + np.abs(dx) * 2.2) & (np.abs(dx) <= larg // 2)
			else:
				m = ((dx / (larg / 2)) ** 2 + ((yy - topo - larg / 2) / (larg / 2)) ** 2 <= 1) | ((yy >= topo + larg / 2) & (np.abs(dx) <= larg / 2))
			novo = m & ~dentro
			# lado esquerdo das copas mais claro
			tom = np.where(novo & (dx < -larg * 0.15) & (yy < topo + larg * 0.8), 0, np.where(novo & (dx > larg * 0.2), 2, np.where(novo, 1, tom)))
			dentro |= m
	tom = np.where(dentro & (yy > h - 14), 3, tom)
	for y in range(h):
		for x in range(w):
			if dentro[y, x]:
				img[y, x] = (*_hex(r[tom[y, x]]), 255)
	return img


def sombra(w=16, h=8):
	"""Sombra de contato: elipse em 2 níveis de alfa (único arquivo com alfa parcial)."""
	img = np.zeros((h, w, 4), np.uint8)
	yy, xx = np.mgrid[0:h, 0:w] + 0.5
	d = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2
	cor = _hex(RAMPAS["sombra"][0])
	img[d <= 1.0] = (*cor, 70)
	img[d <= 0.45] = (*cor, 120)
	return img
