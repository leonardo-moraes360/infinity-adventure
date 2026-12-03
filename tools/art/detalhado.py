"""Teste de personagem em 96 px (frame 64×96): mesmo rig, o dobro de pixels e mais detalhe.

O que os pixels extras compram: rosto com íris, sobrancelha e boca, cabelo em mechas,
dedos, dobras na túnica, costuras, fivela, bota com cano dobrado. Rampas de 7 tons.
"""
from __future__ import annotations

import numpy as np

import rig3d as R
from rig3d import Boneco, box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union

W, H, BASE_Y, ESCALA, ELEV = 64, 96, 89, 1.78, 16.0
LIMIARES = (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)


def _rosto(P):
	x, y = np.abs(P[:, 0]), P[:, 1]
	m = np.full(len(P), "", dtype=object)
	frente = P[:, 2] > 2.0
	def el(cx, cy, rx, ry):
		return frente & (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1)
	m[el(4.9, 33.9, 1.5, 0.9)] = "bochecha"
	m[el(3.0, 36.0, 1.6, 1.9)] = "olho_branco"
	m[el(2.85, 35.9, 1.15, 1.75)] = "iris"
	m[el(2.85, 36.2, 0.75, 1.35)] = "olho"
	# pálpebra de cima e sobrancelha
	m[frente & (np.abs(x - 3.0) < 1.8) & (np.abs(y - 37.8) < 0.35)] = "olho"
	m[frente & (np.abs(x - 3.1) < 1.8) & (np.abs(y - 39.1 + np.abs(x - 2.8) * 0.18) < 0.33)] = "sobrancelha"
	# brilho do olho do lado da luz (esquerda de cada olho)
	m[frente & (np.abs(P[:, 0] - np.sign(P[:, 0]) * 2.85 + 0.45) < 0.35) & (np.abs(y - 36.9) < 0.35)] = "olho_branco"
	m[frente & (x < 1.3) & (np.abs(y - 32.4 - x * 0.25) < 0.36)] = "boca"
	return m


def _dobras(P):
	"""Dobras verticais da túnica: nascem no cinto e abrem para baixo e para cima."""
	ang = np.arctan2(P[:, 0], P[:, 2])
	y = P[:, 1]
	s = np.sin(ang * 7 + np.sin(y * 0.5) * 0.9)
	forca = np.clip(np.abs(y - 16.5) / 5, 0.35, 1.0) * np.where(y > 23, 0.5, 1.0)
	return np.where(s > 0.65, 0.07, np.where(s < -0.6, -0.12, 0.0)) * forca


def _fios(P):
	"""Fios do cabelo, do topo para as pontas."""
	ang = np.arctan2(P[:, 0], P[:, 2] + 0.7)
	s = np.sin(ang * 15 + P[:, 1] * 0.35)
	return np.where(s > 0.72, 0.09, np.where(s < -0.7, -0.10, 0.0))


def _la(P):
	s = np.sin(P[:, 1] * 2.2 + np.sin(P[:, 0] * 1.1) * 0.8)
	return np.where(s < -0.75, -0.07, 0.0)


def _costura(P):
	m = np.full(len(P), "", dtype=object)
	m[(np.abs(P[:, 1] - 12.3) < 0.4) & (np.floor(P[:, 0] * 1.2 + P[:, 2] * 1.2) % 2 == 0)] = "camisa"
	return m


def vagante(balanco=0.0, bob=0.0, ataque=None) -> Boneco:
	b = Boneco(fusao=0.5)
	up = (0, bob, 0)

	def T(f, **kw):
		return transformed(f, offset=up, **kw)
	# cabeça: crânio e queixo mais estreito
	b.add("cabeca", T(ellipsoid((0, 38.0, 0), (7.9, 7.6, 7.5))), "pele", "pele", vies=0.10, pintura=lambda P: _rosto(P - np.array(up)))
	b.add("queixo", T(ellipsoid((0, 33.6, 0.9), (5.9, 3.9, 5.9))), "pele", "pele", vies=0.10, pintura=lambda P: _rosto(P - np.array(up)))
	for s in (1, -1):
		b.add("orelha", T(ellipsoid((s * 7.9, 35.8, -0.2), (1.0, 1.8, 1.3))), "pele", "pele")
	b.add("nariz", T(ellipsoid((0, 34.4, 7.0), (0.75, 0.8, 0.9))), "pele", "nariz", vies=0.14)
	b.add("pescoco", T(round_cone((0, 27, 0), (0, 31, 0), 2.6, 2.6)), "pele", "pele")
	# cabelo: casca e mechas
	casca = intersect(ellipsoid((0, 39.0, -0.8), (8.6, 8.0, 8.3)), halfspace((0, 1, -0.6), 35.2))
	casca = subtract(casca, box((0, 34.4, 7.8), (9.5, 5.2, 4.4)))
	b.add("cabelo", T(casca), "cabelo", "cabelo", textura=_fios)
	mechas = []
	for x0, x1, y1 in ((-2.5, -6.4, 37.6), (-1.5, -3.6, 39.0), (0.0, -0.6, 39.6), (1.6, 2.6, 38.8), (3.2, 5.6, 38.2), (4.6, 7.6, 36.8)):
		mechas.append(round_cone((x0, 43.4, 3.6), (x1, y1 + 1.4, 7.9 - abs(x1) * 0.45), 2.0, 0.55))
	for a in range(-3, 4):  # nuca repicada
		x = np.sin(a * 0.42) * 7.6
		z = -np.cos(a * 0.42) * 7.6
		mechas.append(round_cone((x, 35.5, z), (x * 1.02, 31.2 + (a % 2) * 0.9, z * 0.98), 1.9, 0.5))
	mechas.append(round_cone((1.0, 45.5, -1.5), (3.6, 48.2, -3.0), 1.5, 0.4))  # redemoinho
	b.add("mechas", T(union(*mechas)), "cabelo", "cabelo", textura=_fios)
	# tronco, saia da túnica com barra, camisa na gola
	b.add("tronco", T(ellipsoid((0, 21.5, 0), (5.9, 7.5, 4.3))), "tunica", "tronco", textura=_dobras)
	b.add("saia", T(round_cone((0, 17.5, 0), (0, 13.4, 0), 4.9, 5.7)), "tunica", "tronco", textura=_dobras, pintura=_costura)
	b.add("cinto", T(intersect(ellipsoid((0, 16.4, 0), (5.9, 4.0, 5.9)), halfspace((0, 0, 1), -4.5), halfspace((0, 1, 0), 15.5), halfspace((0, -1, 0), -17.3))), "couro", "cinto")
	b.add("fivela", T(subtract(box((0.6, 16.4, 5.4), (1.5, 1.3, 0.9), 0.2), box((0.6, 16.4, 6.2), (0.7, 0.5, 0.9)))), "ouro", "fivela", vies=0.1)
	b.add("ponta_cinto", T(round_cone((2.2, 16.0, 5.3), (3.0, 12.6, 5.3), 0.6, 0.5)), "couro", "cinto")
	# braços: manga, punho, mão com dedos
	for lado, sx in ((1, 6.2), (-1, -6.2)):
		ang = -balanco * 0.8 * lado
		if ataque is not None and lado == -1:
			ang = ataque
		ombro = (sx, 26.3, 0)

		def A(f):
			return transformed(f, pivot=ombro, rot_x=ang, offset=up)
		k = sx * 1.18
		b.add("manga", A(union(round_cone(ombro, (sx * 1.1, 22.4, 0), 2.3, 2.0), round_cone((sx * 1.1, 22.4, 0), (k, 19.2, 0.6), 2.0, 2.1))), "camisa", "manga", textura=_la)
		b.add("punho", A(round_cone((k, 18.9, 0.6), (k, 18.2, 0.65), 1.95, 1.9)), "couro", "punho")
		s = np.sign(sx)
		mao = [ellipsoid((k, 16.8, 0.8), (1.25, 1.5, 1.6))]
		for i in range(4):
			mao.append(round_cone((k + s * 0.1, 15.9, -0.4 + i * 0.8), (k - s * 0.25, 14.2 + (i == 0) * 0.4, -0.2 + i * 0.75), 0.48, 0.42))
		mao.append(round_cone((k - s * 0.6, 17.0, 2.0), (k - s * 1.2, 15.4, 2.7), 0.6, 0.45))
		b.add("mao", A(union(*mao)), "pele", "mao", vies=0.05)
	# pernas, botas de cano dobrado com sola
	for lado, sx in ((1, 2.6), (-1, -2.6)):
		ang = balanco * lado
		quadril = (sx, 13.5, 0)
		off = (0, bob * 0.5, 0)

		def L(f):
			return transformed(f, pivot=quadril, rot_x=ang, offset=off)
		b.add("perna", L(round_cone(quadril, (sx, 5.5, 0), 2.4, 1.95)), "calca", "perna", textura=_la)
		b.add("bota", L(union(round_cone((sx, 5.6, 0), (sx, 2.0, 0.2), 2.15, 1.95), ellipsoid((sx, 1.8, 1.4), (2.05, 1.6, 3.0)))), "couro", "bota")
		b.add("cano", L(round_cone((sx, 6.4, 0), (sx, 5.8, 0), 2.5, 2.6)), "capa", "cano")
		b.add("sola", L(intersect(ellipsoid((sx, 1.2, 1.4), (2.35, 1.4, 3.3)), halfspace((0, -1, 0), -0.8))), "casca", "sola", vies=-0.15)
	# capa com dobras, capuz caído e broche
	capa = intersect(ellipsoid((0, 20.0, -0.6), (7.4, 9.8, 5.6)), halfspace((0, 0, -1), -0.8), halfspace((0, -1, 0), -29.0))
	capa = subtract(capa, ellipsoid((0, 20.0, -0.6), (6.6, 9.0, 4.8)))
	b.add("capa", T(capa), "capa", "capa", textura=lambda P: _dobras(P) * 1.3)
	gola = union(round_cone((-4.6, 28.2, 1.6), (0.0, 26.8, 4.3), 1.5, 1.2), round_cone((4.6, 28.2, 1.6), (0.0, 26.8, 4.3), 1.5, 1.2),
		ellipsoid((0, 28.2, -1.6), (6.4, 1.9, 4.6)), ellipsoid((0, 26.4, -5.2), (4.2, 2.8, 1.8)))
	b.add("gola", T(gola), "capa", "gola", textura=_la)
	b.add("broche", T(sphere((0, 26.8, 5.5), 0.95)), "ouro", "broche", vies=0.15)
	# alça e bolsa com aba e botão
	alca = union(round_cone((4.4, 26.6, 3.0), (0.0, 21.4, 4.6), 0.6, 0.6), round_cone((0.0, 21.4, 4.6), (-5.4, 16.4, 3.0), 0.6, 0.6))
	b.add("alca", T(alca), "couro", "alca")
	b.add("bolsa", T(box((-6.5, 14.2, 2.0), (1.5, 2.3, 2.4), 0.7)), "couro", "bolsa")
	b.add("aba_bolsa", T(box((-6.8, 15.6, 2.1), (1.6, 1.2, 2.6), 0.6)), "avental", "bolsa_aba")
	b.add("botao", T(sphere((-8.4, 14.6, 2.2), 0.5)), "ouro", "botao", vies=0.1)
	return b


def quadro(ang, balanco=0.0, bob=0.0, ataque=None):
	import paleta
	b = vagante(balanco, bob, ataque)
	r = R.render(b, ang, W, H, BASE_Y, escala=ESCALA, elevacao=ELEV, limiares=LIMIARES, ao_forca=0.8)
	img = R.compor(r, b, paleta.rampas_hd(), paleta.CONTORNO, borda_interna=4.0, tom_borda=4)
	return img, r


def frames():
	"""Mesmas tags e poses do Vagante de 48 px."""
	import personagens as P
	saida = []
	for prefixo, poses in (("andar", [(a, c, None) for a, c in P.ANDAR]), ("atacar", P.ATACAR)):
		for nome, ang in R.DIRECOES:
			saida.append((f"{prefixo}_{nome}", [quadro(ang, *p) for p in poses]))
	return saida
