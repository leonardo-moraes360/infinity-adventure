"""Animais da floresta em 8 direções, no mesmo rig do lobo.

Tags: andar_<dir> (frame 0 parado), atacar_<dir> (cobra, javali, urso) e voar_<dir>
(pássaro em fuga). `frames(nome, k)` aceita densidade k: 1 = 32 px por tile, 2 = 64 px.
"""
from __future__ import annotations

import numpy as np

import rig3d as R
from rig3d import Boneco, box, ellipsoid, halfspace, intersect, round_cone, sphere, transformed, union

ELEV = 28.0
TROTE = [(0.0, 0.0), (24.0, 0.0), (0.0, 0.7), (-24.0, 0.0)]


def _pelo(forca=0.09, f=1.1):
	def t(P):
		o = np.sin(P[:, 2] * f + np.sin(P[:, 1] * 1.7 + P[:, 0] * 0.9) * 1.6)
		return np.where(o < -0.8, -forca, np.where(o > 0.9, forca * 0.5, 0.0))
	return t


def _pernas(b, mat, casco, x, zs, altura, r0, r1, balanco, bob, av=0.0, pata=1.3, frente=None, tex=None):
	"""Quatro pernas em pares diagonais; `frente` transforma só as dianteiras."""
	for i, z in enumerate(zs):
		for lado in (1, -1):
			ang = balanco * lado * (1 if i == 0 else -1)
			q = (x * lado, altura, z)
			joelho = (x * lado, altura * 0.45, z + (0.6 if i == 0 else -1.4))
			perna = union(round_cone(q, joelho, r0, r1), round_cone(joelho, (x * lado, 1.2, z + 0.3), r1, r1 * 0.85))
			pe = ellipsoid((x * lado, 0.9, z + 0.9), (pata, 0.95, pata * 1.25))
			g = lambda f: transformed(f, pivot=q, rot_x=ang, offset=(0, bob * 0.5, av))
			pf, ef = g(perna), g(pe)
			if i == 0 and frente:
				pf, ef = frente(pf), frente(ef)
			b.add("perna", pf, mat, "perna", textura=tex)
			b.add("pe", ef, casco, "pe")


def _olhos(b, T, x, y, z, r=0.55, mat="olho"):
	for s in (1, -1):
		b.add("olho", T(ellipsoid((x * s, y, z), (r, r * 1.1, r))), mat, "olho")


def veado(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=1.0)
	T = lambda f: transformed(f, offset=(0, bob, 0))
	px = _pelo(0.07)

	def manchas(P):
		m = np.full(len(P), "", dtype=object)
		c = np.floor(np.stack([P[:, 2] / 2.6, P[:, 1] / 2.2], 1)).astype(int)
		d = np.hypot(P[:, 2] / 2.6 % 1 - 0.5, P[:, 1] / 2.2 % 1 - 0.5)
		m[(P[:, 1] > 20) & (P[:, 2] < 3) & ((c[:, 0] + c[:, 1]) % 2 == 0) & (d < 0.33)] = "pelo_claro"
		m[P[:, 1] < 16.2] = "pelo_claro"
		return m
	b.add("peito", T(ellipsoid((0, 20, 5), (4.4, 5.0, 6.0))), "veado", "corpo", textura=px, pintura=manchas)
	b.add("quadril", T(ellipsoid((0, 20.2, -5), (4.3, 4.8, 6.4))), "veado", "corpo", textura=px, pintura=manchas)
	b.add("pescoco", T(round_cone((0, 21.5, 8.5), (0, 30.5, 12.5), 3.2, 2.1)), "veado", "corpo", textura=px)
	b.add("garganta", T(round_cone((0, 21.0, 10.6), (0, 28.0, 13.4), 1.9, 1.2)), "pelo_claro", "corpo")
	b.add("cabeca", T(ellipsoid((0, 32.4, 13.8), (2.7, 2.6, 3.2))), "veado", "cabeca")
	b.add("focinho", T(round_cone((0, 31.6, 16), (0, 30.6, 19.2), 1.7, 1.15)), "veado", "cabeca")
	b.add("queixo", T(round_cone((0, 30.6, 16), (0, 29.9, 18.6), 1.1, 0.8)), "pelo_claro", "cabeca")
	b.add("nariz", T(sphere((0, 31.0, 20.1), 0.8)), "nariz", "nariz")
	_olhos(b, T, 2.35, 32.9, 15.2, 0.65)
	for s in (1, -1):
		b.add("orelha", T(ellipsoid((s * 4.2, 33.8, 12.4), (2.1, 0.95, 0.9))), "veado", "orelha")
		g = [((1.2, 34.5, 13), (3.4, 39.5, 11.5)), ((3.4, 39.5, 11.5), (4.6, 45.0, 12.5)), ((2.6, 37.6, 12), (2.4, 40.6, 15)), ((3.9, 41.6, 11.9), (7.0, 43.6, 11.4))]
		b.add("chifre", T(union(*(round_cone((s * p[0], p[1], p[2]), (s * q[0], q[1], q[2]), 0.75, 0.55) for p, q in g))), "chifre", "chifre", vies=0.08)
	b.add("rabo", T(round_cone((0, 22, -11), (0, 19.8, -12.8), 1.3, 1.0)), "pelo_claro", "rabo")
	_pernas(b, "veado", "nariz", 2.6, (7.0, -7.5), 18.0, 1.9, 1.0, bal, bob, pata=1.0)
	return b


def urso(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=1.5)
	emp = {0: 0.0, 1: -22.0, 2: -40.0, 3: 6.0, 4: 0.0}[at]  # empina e desce a patada
	av = {0: 0.0, 1: -1.0, 2: 0.0, 3: 3.0, 4: 1.0}[at]
	E = lambda f: transformed(f, pivot=(0, 8, -8), rot_x=emp)
	T = lambda f: E(transformed(f, offset=(0, bob, av)))
	px = _pelo(0.10, 0.9)
	b.add("peito", T(ellipsoid((0, 14.5, 5.5), (8.0, 8.0, 8.5))), "urso", "corpo", textura=px)
	b.add("cupim", T(ellipsoid((0, 19.5, 5.5), (5.0, 4.0, 5.5))), "urso", "corpo", textura=px)
	b.add("quadril", T(ellipsoid((0, 13.5, -6.5), (8.2, 8.0, 8.0))), "urso", "corpo", textura=px)
	b.add("cabeca", T(ellipsoid((0, 18.0, 15.5), (5.4, 5.0, 5.0))), "urso", "cabeca", textura=px)
	b.add("focinho", T(round_cone((0, 16.8, 19), (0, 16.3, 22), 2.7, 2.0)), "urso_focinho", "focinho")
	b.add("nariz", T(ellipsoid((0, 17.5, 23.8), (1.3, 0.9, 0.8))), "nariz", "nariz")
	if at in (2, 3):
		b.add("boca", T(ellipsoid((0, 14.6, 21.2), (1.7, 1.5, 2.0))), "lingua", "boca")
		for s in (1, -1):
			b.add("dente", T(round_cone((s * 1.2, 15.2, 22.8), (s * 1.2, 14.0, 23.0), 0.5, 0.25)), "dente", "dente")
	_olhos(b, T, 2.5, 19.2, 19.6, 0.65)
	for s in (1, -1):
		b.add("orelha", T(sphere((s * 4.2, 22.6, 14.2), 1.9)), "urso", "orelha")
		b.add("dentro", T(sphere((s * 4.2, 22.7, 15.5), 1.05)), "urso_focinho", "dentro")
	_pernas(b, "urso", "urso", 5.0, (7.5, -8.5), 12.0, 3.8, 3.0, bal * 0.8, bob, av, 2.9, frente=E, tex=px)
	for s in (1, -1):  # garras
		for dx in (-1.3, 0, 1.3):
			g = round_cone((s * 5 + dx, 1.0, 11.8), (s * 5 + dx, 0.5, 13.0), 0.5, 0.25)
			b.add("garra", E(transformed(g, pivot=(s * 5, 12, 7.5), rot_x=bal * 0.8 * s, offset=(0, bob * 0.5, av))), "chifre", "garra")
	return b


def javali(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=1.0)
	av = {0: 0.0, 1: -2.0, 2: 2.5, 3: 4.0, 4: 1.0}[at]
	cab = {0: 0.0, 1: 16.0, 2: 8.0, 3: -24.0, 4: 0.0}[at]  # abaixa e ergue as presas
	T = lambda f: transformed(f, offset=(0, bob, av))
	C = lambda f: T(transformed(f, pivot=(0, 11, 8), rot_x=cab))
	px = _pelo(0.12, 1.5)
	b.add("peito", T(ellipsoid((0, 11.0, 3.5), (5.2, 6.0, 6.8))), "javali", "corpo", textura=px)
	b.add("quadril", T(ellipsoid((0, 10.0, -5.5), (4.6, 5.0, 6.0))), "javali", "corpo", textura=px)
	crina = [round_cone((0, 15.5 - abs(i - 1) * 0.5, 7 - i * 2.4), (0, 18.6 - abs(i - 1) * 0.8, 5.6 - i * 2.4), 1.3, 0.35) for i in range(6)]
	b.add("crina", T(union(*crina)), "pelo_escuro", "crina")
	b.add("cabeca", C(ellipsoid((0, 10.6, 11.0), (3.9, 4.2, 4.6))), "javali", "cabeca", textura=px)
	b.add("focinho", C(round_cone((0, 9.4, 14), (0, 8.2, 18.2), 2.6, 1.8)), "javali", "cabeca")
	b.add("disco", C(ellipsoid((0, 8.1, 19.8), (1.7, 1.5, 0.7))), "labio_animal", "disco")
	for s in (1, -1):
		b.add("presa", C(round_cone((s * 1.9, 7.6, 17.0), (s * 3.0, 10.4, 18.0), 0.7, 0.3)), "dente", "presa", vies=0.1)
		b.add("orelha", C(round_cone((s * 2.6, 13.6, 10), (s * 3.6, 17.0, 9.6), 1.5, 0.4)), "pelo_escuro", "orelha")
	_olhos(b, C, 3.0, 11.8, 13.8, 0.6)
	b.add("rabo", T(round_cone((0, 12.5, -11), (0.6, 9.0, -13), 0.7, 0.6)), "pelo_escuro", "rabo")
	_pernas(b, "javali", "nariz", 2.9, (5.5, -7.0), 8.0, 2.1, 1.2, bal, bob, av, 1.2)
	return b


def coelho(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=0.7)
	T = lambda f: transformed(f, offset=(0, bob, 0))
	b.add("corpo", T(ellipsoid((0, 4.8, -1.2), (3.5, 4.0, 4.7))), "coelho", "corpo", textura=_pelo(0.06))
	b.add("cabeca", T(ellipsoid((0, 8.2, 3.6), (2.9, 2.8, 3.0))), "coelho", "corpo")
	b.add("focinho", T(ellipsoid((0, 7.3, 5.9), (1.6, 1.3, 1.2))), "branco", "focinho")
	b.add("nariz", T(sphere((0, 7.9, 7.1), 0.5)), "labio_animal", "nariz")
	for s in (1, -1):
		b.add("orelha", T(round_cone((s * 1.2, 10.4, 2.8), (s * 2.0, 16.4, 1.4), 1.0, 0.9)), "coelho", "orelha")
		b.add("dentro", T(round_cone((s * 1.3, 11.4, 3.5), (s * 2.0, 15.6, 2.1), 0.55, 0.45)), "labio_animal", "dentro")
		b.add("coxa", T(ellipsoid((s * 2.7, 3.4, -2.4), (1.5, 2.7, 3.0))), "coelho", "coxa")
		b.add("pe", T(transformed(ellipsoid((s * 2.4, 0.9, -0.6), (1.0, 0.9, 2.5)), pivot=(s * 2.4, 2.5, -3), rot_x=bal)), "coelho", "pe")
		b.add("mao", T(transformed(round_cone((s * 1.4, 4.0, 2.4), (s * 1.4, 0.9, 3.4), 1.0, 0.8), pivot=(s * 1.4, 4, 2.4), rot_x=-bal)), "coelho", "pe")
	_olhos(b, T, 2.35, 8.8, 5.0, 0.75)
	b.add("rabo", T(sphere((0, 4.8, -6.3), 1.7)), "branco", "rabo", vies=0.1)
	return b


def esquilo(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=0.6)
	T = lambda f: transformed(f, offset=(0, bob, 0))
	b.add("corpo", T(ellipsoid((0, 4.6, -0.6), (2.6, 3.0, 3.9))), "esquilo", "corpo", textura=_pelo(0.06))
	b.add("barriga", T(ellipsoid((0, 4.2, 1.5), (1.8, 2.5, 2.2))), "branco", "barriga")
	b.add("cabeca", T(ellipsoid((0, 8.0, 3.2), (2.6, 2.4, 2.7))), "esquilo", "corpo")
	b.add("focinho", T(ellipsoid((0, 7.2, 5.3), (1.2, 1.0, 1.0))), "branco", "focinho")
	b.add("nariz", T(sphere((0, 7.7, 6.3), 0.45)), "nariz", "nariz")
	_olhos(b, T, 2.0, 8.5, 4.6, 0.7)
	for s in (1, -1):
		b.add("orelha", T(round_cone((s * 1.6, 9.8, 2.6), (s * 2.1, 12.4, 2.2), 0.9, 0.35)), "esquilo", "orelha")
		b.add("mao", T(transformed(round_cone((s * 1.5, 4.2, 1.8), (s * 1.4, 0.9, 2.8), 0.85, 0.7), pivot=(s * 1.5, 4, 2), rot_x=-bal)), "esquilo", "pe")
		b.add("pe", T(transformed(ellipsoid((s * 2.0, 1.0, -1.4), (1.0, 0.9, 1.9)), pivot=(s * 2, 2.5, -2), rot_x=bal)), "esquilo", "pe")
	cauda = union(round_cone((0, 4.0, -4), (0, 8.5, -6.6), 1.5, 2.6), round_cone((0, 8.5, -6.6), (0, 13.2, -6.0), 2.6, 2.7), round_cone((0, 13.2, -6.0), (0, 14.6, -8.6), 2.3, 1.2))
	b.add("cauda", T(transformed(cauda, pivot=(0, 4, -4), rot_x=bal * 0.3)), "esquilo", "cauda", textura=_pelo(0.12, 1.8))
	return b


def passaro(bal=0.0, bob=0.0, at=0) -> Boneco:
	"""at 0 = no chão; 1..4 = batida de asas em voo."""
	b = Boneco(fusao=0.5)
	T = lambda f: transformed(f, offset=(0, bob + (14.0 if at else 0.0), 0))
	b.add("corpo", T(ellipsoid((0, 5.4, 0), (2.7, 2.7, 3.7))), "penas", "corpo")
	b.add("peito", T(ellipsoid((0, 4.9, 1.6), (2.2, 2.2, 2.5))), "peito_ave", "peito")
	b.add("cabeca", T(sphere((0, 8.5, 2.5), 2.3)), "penas", "corpo")
	b.add("bico", T(round_cone((0, 8.2, 4.7), (0, 7.8, 6.7), 0.8, 0.3)), "bico", "bico")
	_olhos(b, T, 1.75, 9.0, 3.8, 0.6)
	b.add("rabo", T(box((0, 5.8, -5.0), (1.3, 0.6, 2.4), 0.4)), "penas", "rabo", vies=-0.1)
	for s in (1, -1):
		if at:
			a = {1: 50.0, 2: 10.0, 3: -35.0, 4: 10.0}[at] * s
			asa = union(ellipsoid((s * 5.0, 6.4, 0), (3.8, 0.75, 2.5)), ellipsoid((s * 8.0, 6.4, -0.8), (2.6, 0.6, 1.8)))
			b.add("asa", T(transformed(asa, pivot=(s * 2, 6.4, 0), rot_z=a)), "penas", "asa", vies=-0.04)
		else:
			b.add("asa", T(ellipsoid((s * 2.6, 5.6, -0.9), (0.8, 1.8, 3.3))), "penas", "asa", vies=-0.1)
			b.add("pata", T(round_cone((s * 1.0, 3.2, 0.2), (s * 1.0, 0.5, 0.7), 0.5, 0.5)), "bico", "pata")
	return b


def cobra(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=0.6)
	fase = bal / 24.0 * 1.5 + (1.5 if bob else 0.0)
	av = {0: 0.0, 1: -3.0, 2: 3.0, 3: 5.5, 4: 1.0}[at]
	alt = {0: 5.5, 1: 9.0, 2: 6.5, 3: 4.5, 4: 6.0}[at]

	def marca(P):
		m = np.full(len(P), "", dtype=object)
		m[(np.sin(P[:, 2] * 1.5) > 0.35) & (P[:, 1] > 1.5)] = "cobra_marca"
		return m
	pts = []
	for i in range(11):
		t = i / 10
		pts.append((np.sin(t * 8.5 + fase) * 4.4 * (1 - t * 0.55), 1.5, -14 + t * 18))
	raios = [0.5 + 1.2 * min(1.0, i / 4) for i in range(11)]
	b.add("corpo", union(*(round_cone(pts[i], pts[i + 1], raios[i], raios[i + 1]) for i in range(10))), "cobra", "corpo", pintura=marca)
	cab = np.array((0.0, alt, 9.0 + av))
	meio = (pts[-1][0] * 0.4, alt * 0.75, 5.0 + av * 0.4)
	b.add("pescoco", union(round_cone(pts[-1], meio, 1.7, 1.5), round_cone(meio, tuple(cab), 1.5, 1.4)), "cobra", "corpo", pintura=marca)
	b.add("cabeca", ellipsoid(cab + (0, 0.2, 1.2), (2.2, 1.5, 2.8)), "cobra", "cabeca")
	for s in (1, -1):
		b.add("olho", sphere(cab + (s * 1.5, 1.1, 2.0), 0.6), "olho_lobo", "olho")
	if at in (2, 3):
		b.add("boca", ellipsoid(cab + (0, -1.1, 2.4), (1.5, 0.9, 1.8)), "lingua", "boca")
	b.add("lingua", round_cone(cab + (0, -0.2, 3.8), cab + (0, -0.5, 6.2), 0.4, 0.35), "lingua", "lingua")
	return b


def _ave(penas, peito, escala=1.0, olho=0.6, cabeca=2.3, coruja=False):
	"""Fábrica de ave no molde do pássaro (corvo, coruja): at 0 = chão, 1..4 = voo."""
	def fab(bal=0.0, bob=0.0, at=0) -> Boneco:
		b = Boneco(fusao=0.5)
		k = escala
		T = lambda f: transformed(f, offset=(0, bob + (14.0 if at else 0.0), 0))
		b.add("corpo", T(ellipsoid((0, 5.4 * k, 0), (2.7 * k, 2.9 * k, 3.7 * k))), penas, "corpo")
		b.add("peito", T(ellipsoid((0, 4.9 * k, 1.6 * k), (2.2 * k, 2.4 * k, 2.4 * k))), peito, "peito")
		hy = (8.0 if coruja else 8.5) * k
		b.add("cabeca", T(sphere((0, hy, (1.6 if coruja else 2.5) * k), cabeca * k)), penas, "corpo")
		if coruja:
			b.add("disco", T(ellipsoid((0, hy, 3.2 * k), (2.2 * k, 2.0 * k, 0.8 * k))), peito, "disco")
			for s in (1, -1):
				b.add("tufo", T(round_cone((s * 1.4 * k, hy + 1.8 * k, 1.4 * k), (s * 1.9 * k, hy + 3.4 * k, 1.0 * k), 0.6 * k, 0.2 * k)), penas, "tufo")
		bico_z = (3.6 if coruja else 4.7) * k
		if coruja:
			b.add("bico", T(round_cone((0, hy - 0.5 * k, bico_z), (0, hy - 1.4 * k, bico_z + 0.6 * k), 0.6 * k, 0.2 * k)), "bico", "bico")
			_olhos(b, T, 1.1 * k, hy + 0.4 * k, 3.6 * k, olho * k, "olho_lobo")
			for s in (1, -1):  # pupila: olho grande lê como olho, não como farol
				b.add("pupila", T(sphere((s * 1.15 * k, hy + 0.1 * k, 3.6 * k + olho * k * 0.75), olho * k * 0.42)), "olho", "olho")
			b.add("rabo", T(box((0, 4.6 * k, -3.6 * k), (1.0 * k, 0.5 * k, 1.1 * k), 0.4)), penas, "rabo", vies=-0.1)
		else:  # corvo: bico grosso e longo, olho com brilho, rabo em cunha
			b.add("bico", T(round_cone((0, hy - 0.1 * k, bico_z - 0.6 * k), (0, hy - 0.7 * k, bico_z + 2.4 * k), 1.0 * k, 0.3 * k)), "bico_corvo", "bico")
			_olhos(b, T, 1.75 * k, hy + 0.5 * k, 3.7 * k, olho * k, "bico_corvo")
			cunha = union(box((0, 5.8 * k, -5.0 * k), (1.1 * k, 0.5 * k, 2.2 * k), 0.4), box((0, 5.8 * k, -6.6 * k), (1.7 * k, 0.45 * k, 1.0 * k), 0.4))
			b.add("rabo", T(cunha), penas, "rabo", vies=-0.1)
		for s in (1, -1):
			if at:
				a = {1: 50.0, 2: 10.0, 3: -35.0, 4: 10.0}[at] * s
				asa = union(ellipsoid((s * 5.0 * k, 6.4 * k, 0), (3.8 * k, 0.75 * k, 2.5 * k)), ellipsoid((s * 8.0 * k, 6.4 * k, -0.8 * k), (2.6 * k, 0.6 * k, 1.8 * k)))
				b.add("asa", T(transformed(asa, pivot=(s * 2 * k, 6.4 * k, 0), rot_z=a)), penas, "asa", vies=-0.04)
			else:
				b.add("asa", T(ellipsoid((s * 2.6 * k, 5.6 * k, -0.9 * k), (0.8 * k, 1.9 * k, 3.3 * k))), penas, "asa", vies=-0.1)
				b.add("pata", T(round_cone((s * 1.0 * k, 3.2 * k, 0.2), (s * 1.0 * k, 0.5, 0.7), 0.5, 0.5)), "bico", "pata")
		return b
	return fab


corvo = _ave("penas_corvo", "penas_corvo", 1.15, olho=0.62)
coruja = _ave("penas_coruja", "peito_coruja", 1.1, olho=0.9, cabeca=2.6, coruja=True)


def raposa(bal=0.0, bob=0.0, at=0) -> Boneco:
	b = Boneco(fusao=0.8)
	T = lambda f: transformed(f, offset=(0, bob, 0))
	px = _pelo(0.07)
	b.add("corpo", T(ellipsoid((0, 9.0, -0.5), (3.5, 3.3, 6.8))), "raposa", "corpo", textura=px)
	b.add("peito", T(ellipsoid((0, 8.8, 4.4), (2.6, 2.9, 2.6))), "pelo_claro", "corpo")
	b.add("pescoco", T(round_cone((0, 10.4, 4.0), (0, 13.6, 6.6), 2.2, 1.9)), "raposa", "corpo", textura=px)
	b.add("cabeca", T(ellipsoid((0, 14.6, 7.4), (2.6, 2.4, 2.6))), "raposa", "cabeca")
	b.add("focinho", T(round_cone((0, 14.0, 9.0), (0, 13.4, 12.4), 1.4, 0.55)), "raposa", "cabeca")
	b.add("queixo", T(round_cone((0, 13.4, 9.0), (0, 13.1, 11.6), 0.9, 0.5)), "pelo_claro", "cabeca")
	b.add("nariz", T(sphere((0, 13.5, 12.6), 0.5)), "nariz", "nariz")
	_olhos(b, T, 1.4, 15.2, 9.4, 0.36, "olho")
	for s in (1, -1):  # bochecha clara (máscara da raposa)
		b.add("bochecha", T(ellipsoid((s * 1.5, 13.8, 8.5), (1.2, 1.0, 1.4))), "pelo_claro", "cabeca")
	for s in (1, -1):
		b.add("orelha", T(round_cone((s * 1.6, 16.2, 6.8), (s * 2.3, 19.8, 6.2), 1.1, 0.25)), "raposa", "orelha")
	cauda = union(round_cone((0, 10.0, -6.6), (0, 10.4, -11.0), 1.5, 2.8), round_cone((0, 10.4, -11.0), (0, 9.2, -14.2), 2.8, 1.8))
	b.add("cauda", T(transformed(cauda, pivot=(0, 10, -7), rot_x=bal * 0.2)), "raposa", "cauda", textura=_pelo(0.1, 1.6))
	b.add("ponta", T(sphere((0, 9.0, -15.0), 1.5)), "pelo_claro", "cauda")
	_pernas(b, "raposa", "nariz", 1.9, (4.3, -4.6), 7.6, 1.2, 0.75, bal, bob, pata=0.8)
	return b


SALTO = [(0.0, 0.0), (22.0, 2.0), (0.0, 3.6), (-22.0, 1.2)]
GOLPE = [(0.0, 0.0, 1), (8.0, 0.0, 2), (-8.0, 0.0, 3), (0.0, 0.0, 4)]
VOO = [(0.0, 0.0, 1), (0.0, 0.8, 2), (0.0, 1.4, 3), (0.0, 0.8, 4)]

# nome -> (fábrica, largura, altura, linha do chão, poses de andar, {outra ação: poses})
ANIMAIS = {
	"esquilo": (esquilo, 32, 36, 27, SALTO, {}),
	"coelho": (coelho, 32, 36, 27, SALTO, {}),
	"passaro": (passaro, 32, 48, 41, SALTO, {"voar": VOO}),
	"veado": (veado, 56, 72, 61, TROTE, {}),
	"cobra": (cobra, 48, 44, 29, TROTE, {"atacar": GOLPE}),
	"javali": (javali, 56, 52, 37, TROTE, {"atacar": GOLPE}),
	"urso": (urso, 72, 80, 60, TROTE, {"atacar": GOLPE}),
	# novos da região (bestiário §3.5): modelos antigos, só referência; a arte do jogo
	# é a definitiva de tools/art/fauna_px.py (arte_96.py pula estes três)
	"corvo": (corvo, 36, 52, 43, SALTO, {"voar": VOO}),
	"coruja": (coruja, 36, 52, 43, SALTO, {"voar": VOO}),
	"raposa": (raposa, 48, 48, 37, TROTE, {}),
}
CLASSES = ANIMAIS


def quadro(nome, ang, pose, k=1):
	fab, w, h, base, _, _ = ANIMAIS[nome]
	b = fab(*pose)
	lim = {} if k == 1 else {"limiares": (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)}
	return R.render(b, ang, w * k, h * k, base * k + k - 1, escala=float(k), elevacao=ELEV, **lim), b


def frames(nome: str, k: int = 1):
	_, _, _, _, andar, outras = ANIMAIS[nome]
	saida = []
	for acao, poses in {"andar": andar, **outras}.items():
		for d, ang in R.DIRECOES:
			saida.append((f"{acao}_{d}", [quadro(nome, ang, p, k) for p in poses]))
	return saida
