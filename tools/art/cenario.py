"""Props do cenário (casa em 4 direções, poço, árvores, arbustos), gerados por rig3d.

Vistos pela câmera do jogo: ortográfica, elevação 35,26° (isométrica de verdade),
olhando na diagonal da grade. 32 px = 1 tile. Cada prop sai com o pivô no ponto do
chão que fica na posição do prop no mundo (centro da base), gravado no JSON.

Parâmetros: realismo=estilizado · contorno completo · luz alto-esquerda · rampas de
4 tons por material · texturas por material (telha, pedra, folhagem em aglomerados).
"""
from __future__ import annotations

import math

import numpy as np

import rig3d as R
from rig3d import Boneco, box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union

ELEV_ISO = math.degrees(math.atan(1 / math.sqrt(2)))  # 35,26°


def _hash(P, s, semente=0.0):
	c = np.floor(P / s)
	v = np.sin(c @ np.array([12.9898, 78.233, 37.719]) + semente) * 43758.5453
	return v - np.floor(v)


def tex_folhas(forca=0.16, cel=2.2, semente=0.0):
	"""Folhagem em aglomerados de 2-3 px: alguns clareiam, outros escurecem."""
	def f(P):
		h = _hash(P, cel, semente)
		return np.where(h > 0.78, forca, np.where(h < 0.25, -forca, 0.0))
	return f


def tex_telha(passo=4.0, forca=0.24):
	"""Fiadas de telha: faixa escura na base de cada fiada, deslocadas por coluna."""
	def f(P):
		d = np.abs(P[:, 2])  # distância da cumeeira, ao longo da água do telhado
		fiada = np.floor(d / passo)
		fase = d % passo
		u = (P[:, 0] + (fiada % 2) * 2.5) % 5.0
		borda = fase > passo - 1.0  # sombra na base de cada fiada
		junta = u < 0.7
		return np.where(borda, -forca, np.where(junta, -forca * 0.6, np.where(fase < 0.9, forca * 0.5, 0.0)))
	return f


def tex_pedra(alt=4.0, larg=7.0, forca=0.18):
	"""Blocos de pedra com rejunte escuro, fiadas alternadas."""
	def f(P):
		y = P[:, 1]
		u = P[:, 0] + P[:, 2]
		fiada = np.floor(y / alt)
		uu = (u + (fiada % 2) * larg * 0.5) % larg
		rej = ((y % alt) < 0.8) | (uu < 0.9)
		h = _hash(np.stack([np.floor(u / larg), fiada, fiada], 1), 1.0)
		return np.where(rej, -forca * 1.6, (h - 0.5) * forca)
	return f


def tex_tabuas(larg=3.0, forca=0.12):
	def f(P):
		u = (P[:, 0] + P[:, 2]) % larg
		return np.where(u < 0.7, -forca, 0.0)
	return f


# ---------------------------------------------------------------------------
# Casa (2×2 tiles), porta virada para +z do modelo
# ---------------------------------------------------------------------------

def casa() -> Boneco:
	b = Boneco(fusao=0.0)
	HX, HZ, HP = 27.0, 24.0, 38.0  # meia largura, meia profundidade, altura da parede
	# base de pedra e paredes de reboco com enxaimel
	b.add("base", box((0, 4.5, 0), (HX + 1.2, 4.5, HZ + 1.2), 0.6), "pedra", "base", textura=tex_pedra())
	b.add("parede", box((0, HP / 2 + 4, 0), (HX, HP / 2 - 4, HZ), 0.4), "reboco", "parede")
	vigas = []
	for sx in (-1, 1):
		for sz in (-1, 1):
			vigas.append(box((sx * HX, HP / 2 + 4, sz * HZ), (1.6, HP / 2 - 4, 1.6), 0.3))
	for y in (24.0, HP - 0.5):
		vigas.append(box((0, y, HZ), (HX + 0.6, 1.2, 0.9), 0.2))
		vigas.append(box((0, y, -HZ), (HX + 0.6, 1.2, 0.9), 0.2))
		vigas.append(box((HX, y, 0), (0.9, 1.2, HZ + 0.6), 0.2))
		vigas.append(box((-HX, y, 0), (0.9, 1.2, HZ + 0.6), 0.2))
	# mãos-francesas em diagonal na fachada
	for sx in (-1, 1):
		vigas.append(round_cone((sx * (HX - 1.5), 10.0, HZ + 0.4), (sx * (HX - 9.0), 23.5, HZ + 0.4), 0.9, 0.9))
	b.add("vigas", union(*vigas), "madeira", "vigas", textura=tex_tabuas(4.0, 0.08))
	# telhado de duas águas (cumeeira em x), com beiral
	k = 0.95
	topo = HP + 2 + (HZ + 4.5) * k
	telhado = intersect(box((0, (HP + topo) / 2, 0), (HX + 4.0, (topo - HP) / 2 + 1, HZ + 6.0)),
		halfspace((0, -1, -k), -topo), halfspace((0, -1, k), -topo), halfspace((0, 1, 0), HP - 1.0))
	b.add("telhado", telhado, "telhado", "telhado", textura=tex_telha())
	# empenas (triângulos de reboco nas laterais)
	empena = intersect(box((0, (HP + topo) / 2, 0), (HX - 0.4, (topo - HP) / 2, HZ)),
		halfspace((0, -1, -k), -topo + 2.5), halfspace((0, -1, k), -topo + 2.5))
	b.add("empena", empena, "reboco", "parede")
	# chaminé
	b.add("chamine", box((HX - 9.0, topo - 4.0, -8.0), (3.4, 13.0, 3.4), 0.4), "pedra", "chamine", textura=tex_pedra(3.0, 5.0))
	b.add("chamine_topo", box((HX - 9.0, topo + 9.2, -8.0), (4.0, 1.0, 4.0), 0.3), "pedra", "chamine")
	# porta com batente e degrau
	b.add("batente", box((-7.0, 15.5, HZ + 0.5), (6.6, 11.5, 0.9), 0.3), "madeira", "batente", vies=-0.1)
	b.add("porta", box((-7.0, 15.0, HZ + 0.9), (5.2, 10.5, 0.9), 0.2), "madeira", "porta", textura=tex_tabuas(2.6, 0.12))
	b.add("macaneta", sphere((-3.4, 15.0, HZ + 2.0), 0.9), "ouro", "macaneta", vies=0.2)
	b.add("degrau", box((-7.0, 1.6, HZ + 3.2), (7.4, 1.6, 2.6), 0.4), "pedra", "degrau")
	# janelas (frente e laterais) com floreira na frente
	def janela(c, normal_x):
		cx, cy, cz = c
		if normal_x:
			fr = box((cx, cy, cz), (0.9, 5.8, 5.8), 0.3)
			vid = box((cx + 0.5 * np.sign(cx), cy, cz), (0.5, 4.4, 4.4), 0.1)
			cruz = union(box((cx + 0.8 * np.sign(cx), cy, cz), (0.4, 4.4, 0.5)), box((cx + 0.8 * np.sign(cx), cy, cz), (0.4, 0.5, 4.4)))
		else:
			fr = box((cx, cy, cz), (5.8, 5.8, 0.9), 0.3)
			vid = box((cx, cy, cz + 0.5), (4.4, 4.4, 0.5), 0.1)
			cruz = union(box((cx, cy, cz + 0.8), (0.5, 4.4, 0.4)), box((cx, cy, cz + 0.8), (4.4, 0.5, 0.4)))
		b.add("moldura", fr, "madeira", "moldura")
		b.add("vidro", vid, "vidro", "vidro")
		b.add("cruz", cruz, "madeira", "moldura")
	janela((12.0, 23.0, HZ + 0.3), False)
	janela((HX + 0.3, 23.0, -6.0), True)
	janela((-HX - 0.3, 23.0, -6.0), True)
	janela((10.0, 23.0, -HZ - 0.3), False)
	b.add("floreira", box((12.0, 15.6, HZ + 2.0), (6.4, 1.6, 1.8), 0.3), "madeira", "floreira")
	flores = union(*(sphere((12.0 + dx, 18.0 + (dx % 2) * 0.4, HZ + 2.2), 1.3) for dx in (-4.5, -1.5, 1.5, 4.5)))
	b.add("flores", flores, "flor", "flores", vies=0.1)
	folhas = union(*(sphere((12.0 + dx, 17.2, HZ + 2.6), 1.1) for dx in (-3.0, 0.0, 3.0)))
	b.add("folhas", folhas, "folha", "folhas")
	# barril ao lado da porta
	b.add("barril", round_cone((-20.0, 0.5, HZ + 5.0), (-20.0, 8.5, HZ + 5.0), 3.6, 3.4), "madeira", "barril", textura=tex_tabuas(2.0, 0.1))
	b.add("aro", union(*(intersect(round_cone((-20.0, y - 0.6, HZ + 5.0), (-20.0, y + 0.6, HZ + 5.0), 3.9, 3.9), halfspace((0, 1, 0), y - 0.6)) for y in (2.4, 7.0))), "metal", "aro")
	return b


# 4 variantes: porta virada para +z (s), +x (l), -z (n), -x (o) do mundo.
# Câmera de +X+Z olhando para -X-Z: +z do mundo aparece para baixo-esquerda na tela.
CASA_DIRS = [("s", 315.0), ("l", 45.0), ("n", 135.0), ("o", 225.0)]


# ---------------------------------------------------------------------------
# Poço
# ---------------------------------------------------------------------------

def poco() -> Boneco:
	b = Boneco(fusao=0.0)
	borda = subtract(round_cone((0, 0, 0), (0, 10, 0), 11.0, 11.0), round_cone((0, 3, 0), (0, 12, 0), 8.0, 8.0))
	b.add("borda", borda, "pedra", "borda", textura=tex_pedra(3.4, 5.5))
	b.add("agua", round_cone((0, 6.0, 0), (0, 7.0, 0), 8.2, 8.2), "agua", "agua", vies=0.1)
	for sx in (-1, 1):
		b.add("poste", box((sx * 9.0, 22.0, 0), (1.4, 14.0, 1.4), 0.3), "madeira", "poste", textura=tex_tabuas(3.0, 0.08))
	b.add("rolo", round_cone((-9.0, 29.0, 0), (9.0, 29.0, 0), 1.3, 1.3), "madeira", "rolo")
	b.add("manivela", union(round_cone((10.5, 29.0, 0), (10.5, 26.0, 2.4), 0.5, 0.5), round_cone((10.5, 26.0, 2.4), (12.5, 26.0, 2.4), 0.6, 0.6)), "metal", "manivela")
	b.add("corda", round_cone((0, 28.0, 0), (0, 16.0, 0), 0.5, 0.5), "camisa", "corda")
	b.add("balde", round_cone((0, 13.0, 0), (0, 16.5, 0), 2.2, 2.6), "madeira", "balde")
	k = 1.1
	topo = 42.0
	telh = intersect(box((0, 38.5, 0), (12.5, 4.5, 6.0)), halfspace((0, -1, -k), -topo), halfspace((0, -1, k), -topo), halfspace((0, 1, 0), 35.5))
	b.add("telhado", telh, "telhado", "telhado", textura=tex_telha(3.2, 0.12))
	return b


# ---------------------------------------------------------------------------
# Árvores e arbustos (billboards: sempre de frente para a câmera)
# ---------------------------------------------------------------------------

def _copa(b, centros, mat, semente, vies=0.0):
	for i, (c, r) in enumerate(centros):
		b.add("copa", sphere(c, r), mat, "copa", vies=vies, textura=tex_folhas(0.16, 2.4, semente + i * 0.37))


def carvalho() -> Boneco:
	b = Boneco(fusao=2.0)
	tronco = union(round_cone((0, 0, 0), (0.5, 24, 0), 4.2, 2.8),
		round_cone((0, 1.0, 0), (5.0, 0.0, 2.0), 2.0, 1.0), round_cone((0, 1.0, 0), (-4.5, 0.0, 1.0), 2.0, 1.0),
		round_cone((0.5, 20, 0), (-7, 30, 1), 1.8, 1.0), round_cone((0.5, 20, 0), (8, 31, -1), 1.8, 1.0))
	b.add("tronco", tronco, "casca", "tronco", textura=tex_tabuas(2.2, 0.1))
	_copa(b, [((0, 38, 0), 13.0), ((-10, 33, 3), 9.0), ((10, 34, 2), 9.5), ((-5, 46, -2), 9.0), ((6, 45, 1), 9.0), ((0, 30, 8), 8.0)], "folha", 1.0)
	return b


def frutifera() -> Boneco:
	"""Macieira: copa arredondada mais clara, maçãs vermelhas espalhadas."""
	b = Boneco(fusao=2.0)
	tronco = union(round_cone((0, 0, 0), (0, 18, 0), 3.4, 2.4), round_cone((0, 15, 0), (-6, 24, 1), 1.6, 1.0),
		round_cone((0, 15, 0), (6, 25, 0), 1.6, 1.0))
	b.add("tronco", tronco, "casca", "tronco", textura=tex_tabuas(2.2, 0.1))
	copa = [((0, 31, 0), 11.5), ((-9, 27, 3), 7.5), ((9, 28, 2), 8.0), ((0, 39, -1), 8.5), ((-4, 25, 7), 6.5)]
	_copa(b, copa, "folha_clara", 7.0)
	rng = np.random.default_rng(4)
	macas = []
	for c, r in copa:
		for _ in range(4):
			v = rng.normal(size=3)
			v[2] = abs(v[2]) + 0.6  # de preferência no lado visível
			v /= np.linalg.norm(v)
			macas.append(sphere(np.asarray(c) + v * (r - 0.2), 1.35))
	b.add("macas", union(*macas), "maca", "macas", vies=0.15)
	return b


def pinheiro() -> Boneco:
	b = Boneco(fusao=1.0)
	b.add("tronco", round_cone((0, 0, 0), (0, 20, 0), 3.0, 2.0), "casca", "tronco", textura=tex_tabuas(2.0, 0.1))
	saias = []
	for i, (y, r, h) in enumerate([(10, 15, 14), (20, 12.5, 13), (30, 10, 12), (39, 7.5, 11), (47, 5, 10)]):
		saias.append(round_cone((0, y, 0), (0, y + h, 0), r, 0.6))
	b.add("agulhas", union(*saias), "pinho", "agulhas", textura=tex_folhas(0.14, 2.0, 3.0))
	return b


def arbusto(frutas: bool = False) -> Boneco:
	b = Boneco(fusao=1.6)
	_copa(b, [((0, 6, 0), 7.0), ((-6, 4.5, 1.5), 5.0), ((6, 5, 1), 5.5), ((0, 9.5, -1), 5.5)], "folha", 11.0 + frutas)
	if frutas:
		rng = np.random.default_rng(9)
		bagas = []
		for c, r in [((0, 6, 0), 7.0), ((-6, 4.5, 1.5), 5.0), ((6, 5, 1), 5.5), ((0, 9.5, -1), 5.5)]:
			for _ in range(3):
				v = rng.normal(size=3)
				v[2] = abs(v[2]) + 0.8
				v /= np.linalg.norm(v)
				bagas.append(sphere(np.asarray(c) + v * (r - 0.1), 0.95))
		b.add("bagas", union(*bagas), "amora", "bagas", vies=0.1)
	return b


# nome -> (fábrica, W, H, base_y, ângulo)
PROPS = {
	"poco": (poco, 48, 64, 52, 20.0),
	"arvore_carvalho": (carvalho, 64, 80, 74, 0.0),
	"arvore_frutifera": (frutifera, 56, 64, 58, 0.0),
	"arvore_pinheiro": (pinheiro, 48, 80, 74, 0.0),
	"arbusto": (lambda: arbusto(False), 32, 24, 19, 0.0),
	"arbusto_frutifero": (lambda: arbusto(True), 32, 24, 19, 0.0),
}
CASA = (casa, 104, 120, 88)


K = 2  # densidade: 64 px por tile
LIMIARES = (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)


def render_prop(nome: str):
	fab, w, h, base_y, ang = PROPS[nome]
	b = fab()
	w, h, base_y = w * K, h * K, base_y * K + K - 1
	r = R.render(b, ang, w, h, base_y, elevacao=ELEV_ISO, orto=True, alcance=60.0 * K, passo=0.3, escala=float(K), limiares=LIMIARES)
	return r, b, (w // 2, base_y)


def render_casa(phi: float):
	fab, w, h, base_y = CASA
	b = fab()
	w, h, base_y = w * K, h * K, base_y * K + K - 1
	r = R.render(b, phi, w, h, base_y, elevacao=ELEV_ISO, orto=True, alcance=80.0 * K, passo=0.35, escala=float(K), limiares=LIMIARES)
	return r, b, (w // 2, base_y)
