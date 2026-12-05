"""Monstros em 8 direções, gerados por rig3d.

Lobo: frame 48×32, pivô nos pés, tags andar_<dir> (4 frames, frame 0 parado) e
atacar_<dir> (4 frames: preparo, bote, mordida, recuperação).
Parâmetros: realismo=estilizado · lobo cinzento com sela escura nas costas, peito e
focinho claros, olhos âmbar · contorno completo · luz alto-esquerda.
"""
from __future__ import annotations

import numpy as np

import rig3d as R
from rig3d import Boneco, ellipsoid, round_cone, sphere, intersect, halfspace, transformed, union

K = 2  # densidade: 64 px por tile
W, H = 58 * K, 48 * K  # largura 116 px (margem lateral p/ bote L/O sem clipping)
BASE_Y = 37 * K + K - 1  # pivô: centro do lobo no chão, não a última linha
ESCALA = float(K)
LIMIARES = (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)
ELEV = 28.0

# (balanço das patas, sobe-desce, ataque: 0 nada, 1 preparo, 2 bote, 3 mordida, 4 recuperação)
ANDAR = [(0.0, 0.0, 0), (24.0, 0.0, 0), (0.0, 0.7, 0), (-24.0, 0.0, 0)]
ATACAR = [(0.0, -0.8, 1), (8.0, 0.6, 2), (-6.0, 0.3, 3), (0.0, 0.0, 4)]


def _pelo(escala_v: float = 0.10):
	"""Mechas de pelo: faixas onduladas ao longo do corpo, em grupos de 2-3 px."""
	def f(P):
		z, y, x = P[:, 2], P[:, 1], P[:, 0]
		onda = np.sin(z * 1.05 + np.sin(y * 1.7 + x * 0.9) * 1.6 + x * 0.4)
		return np.where(onda < -0.8, -escala_v, np.where(onda > 0.9, escala_v * 0.5, 0.0))
	return f


def lobo(balanco: float = 0.0, bob: float = 0.0, ataque: int = 0) -> Boneco:
	b = Boneco(fusao=1.2)
	pelo = _pelo()
	# deslocamentos do ataque: corpo recua no preparo e avança no bote
	avanco = {0: 0.0, 1: -1.5, 2: 2.5, 3: 3.0, 4: 1.0}[ataque]
	cab_rot = {0: 0.0, 1: 14.0, 2: -12.0, 3: -4.0, 4: 4.0}[ataque]  # graus em x (+ abaixa)
	boca = {0: 0.0, 1: 6.0, 2: 26.0, 3: 12.0, 4: 4.0}[ataque]
	up = (0, bob, avanco)

	def T(f, **kw):
		return transformed(f, offset=up, **kw)

	# tronco: peito fundo na frente, quadril mais estreito atrás
	b.add("peito", T(ellipsoid((0, 13.0, 4.5), (5.6, 5.4, 7.0))), "pelo", "corpo", textura=pelo)
	b.add("quadril", T(ellipsoid((0, 12.6, -6.0), (5.0, 4.6, 6.2))), "pelo", "corpo", textura=pelo)
	b.add("barriga", T(ellipsoid((0, 10.6, -0.5), (4.4, 3.4, 8.0))), "pelo_claro", "corpo")
	# sela escura nas costas
	b.add("sela", T(intersect(ellipsoid((0, 14.0, -1.5), (5.5, 4.4, 11.0)), halfspace((0, 1, 0.12), 15.2))), "pelo_escuro", "sela", textura=pelo)
	# juba/ruff no pescoço e peito claro
	b.add("juba", T(ellipsoid((0, 15.4, 8.8), (5.9, 5.2, 3.8))), "pelo", "corpo", textura=pelo)
	b.add("peito_claro", T(ellipsoid((0, 12.0, 10.2), (3.4, 4.4, 2.6))), "pelo_claro", "corpo", textura=_pelo(0.08))

	# cabeça (gira em torno da nuca no ataque)
	nuca = (0, 17.0, 11.0)
	cab = []
	cab.append(("cranio", ellipsoid((0, 19.0, 14.2), (3.9, 3.1, 3.7)), "pelo", 0.0))
	cab.append(("bochecha", ellipsoid((0, 17.8, 14.0), (4.4, 2.4, 3.0)), "pelo_claro", 0.0))
	cab.append(("focinho", round_cone((0, 18.6, 16.4), (0, 18.0, 21.0), 1.9, 1.15), "pelo", 0.0))
	cab.append(("focinho_claro", round_cone((0, 17.4, 16.6), (0, 17.3, 20.4), 1.5, 1.0), "pelo_claro", 0.0))
	cab.append(("nariz", sphere((0, 18.3, 21.4), 0.85), "nariz", 0.0))
	for sx in (1.9, -1.9):
		orelha = round_cone((sx, 21.0, 13.4), (sx * 1.15, 24.6, 12.6), 1.35, 0.35)
		cab.append(("orelha", orelha, "pelo_escuro", 0.0))
		cab.append(("olho", ellipsoid((sx * 1.15, 19.5, 16.7), (0.55, 0.45, 0.5)), "olho_lobo", 0.0))
	for nome, f, mat, v in cab:
		b.add(nome, T(f, pivot=nuca, rot_x=cab_rot), mat, "cabeca" if mat != "olho_lobo" else "olho", vies=v,
			textura=pelo if mat == "pelo" else None)
	# mandíbula: abre girando em torno do canto da boca
	canto = (0, 17.2, 16.0)
	mand = round_cone((0, 16.7, 16.2), (0, 16.6, 20.0), 1.3, 0.9)
	b.add("mandibula", T(transformed(mand, pivot=canto, rot_x=boca), pivot=nuca, rot_x=cab_rot), "pelo_claro", "mandibula")
	if boca > 8:
		lingua = round_cone((0, 16.9, 16.8), (0, 16.8, 19.2), 0.8, 0.6)
		b.add("lingua", T(transformed(lingua, pivot=canto, rot_x=boca * 0.6), pivot=nuca, rot_x=cab_rot), "lingua", "lingua")
		for sx in (0.8, -0.8):
			dente = round_cone((sx, 17.6, 20.0), (sx, 16.6, 20.2), 0.45, 0.2)
			b.add("dente", T(dente, pivot=nuca, rot_x=cab_rot), "dente", "dente")
	b.add("pescoco", T(round_cone((0, 14.5, 8.0), (0, 17.6, 12.6), 3.6, 2.9)), "pelo", "corpo", textura=pelo)

	# patas: pares diagonais
	for lado, sx in ((1, 3.3), (-1, -3.3)):
		# dianteira
		ang = balanco * lado
		ombro = (sx, 12.0, 6.5)
		pata_d = union(round_cone(ombro, (sx, 6.0, 7.4), 2.0, 1.3),
			round_cone((sx, 6.0, 7.4), (sx, 1.3, 7.8), 1.2, 0.95),
			ellipsoid((sx, 0.9, 8.6), (1.25, 0.9, 1.6)))
		b.add("pata_d", transformed(pata_d, pivot=ombro, rot_x=ang, offset=(0, bob * 0.5, avanco)), "pelo", "pata", textura=pelo)
		# traseira (balança ao contrário: par diagonal)
		ang_t = -balanco * lado
		anca = (sx, 12.2, -7.5)
		pata_t = union(round_cone(anca, (sx, 7.0, -6.2), 2.7, 1.6),
			round_cone((sx, 7.0, -6.2), (sx, 4.0, -9.0), 1.3, 1.0),
			round_cone((sx, 4.0, -9.0), (sx, 1.3, -8.3), 1.0, 0.9),
			ellipsoid((sx, 0.9, -7.6), (1.25, 0.9, 1.6)))
		b.add("pata_t", transformed(pata_t, pivot=anca, rot_x=ang_t, offset=(0, bob * 0.5, avanco)), "pelo", "pata", textura=pelo)

	# cauda espessa, balança um pouco
	ab = balanco * 0.3
	base = (0, 14.0, -11.0)
	cauda = union(round_cone(base, (0, 11.4, -15.6), 2.0, 2.8), round_cone((0, 11.4, -15.6), (0, 8.0, -17.4), 2.4, 1.5))
	ponta = round_cone((0, 9.2, -17.0), (0, 7.2, -17.6), 1.9, 1.2)
	b.add("cauda", T(cauda, pivot=base, rot_y=ab), "pelo", "cauda", textura=pelo)
	b.add("ponta", T(ponta, pivot=base, rot_y=ab), "pelo_escuro", "cauda")
	return b


def frames(_: str = "lobo"):
	saida = []
	for nome, ang in R.DIRECOES:
		quadros = []
		for balanco, bob, at in ANDAR:
			bn = lobo(balanco, bob, at)
			quadros.append((R.render(bn, ang, W, H, BASE_Y, escala=ESCALA, elevacao=ELEV, limiares=LIMIARES), bn))
		saida.append((f"andar_{nome}", quadros))
	for nome, ang in R.DIRECOES:
		quadros = []
		for balanco, bob, at in ATACAR:
			bn = lobo(balanco, bob, at)
			quadros.append((R.render(bn, ang, W, H, BASE_Y, escala=ESCALA, elevacao=ELEV, limiares=LIMIARES), bn))
		saida.append((f"atacar_{nome}", quadros))
	return saida


CLASSES = {"lobo": lobo}
