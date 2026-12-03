"""Proposta de corpo-base esguio (manequim humano, ~7,5 cabeças) para os personagens.

Frame 64×112 (64 px por tile), pivô (32, 104). Altura do homem ~86 px, cabeça ~11,5 px;
mulher ~83 px, ombros 1,75 cabeça, quadril mais largo. Cânone de 7,5 cabeças (skill
pixel-artist §3): mamilos a 2 cabeças, umbigo a 3, virilha a 4, joelho no meio da perna,
cotovelo no umbigo, pulso na virilha. Caminhada com joelho dobrando (não perna dura).

Mesma interface de camadas do personagens.py (corpo, cabeça, arma) e mesmas rampas:
pele e cabelo só em pele e cabelo, íris no tom EYE_SOURCE.
Uso só como teste: `arte_96.py esguio` grava em assets/art/personagens/esguio/.
"""
from __future__ import annotations

import numpy as np

import rig3d as R
from rig3d import Boneco, box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union

W, H, BASE_Y = 64, 112, 104
ESCALA = 1.0
ELEV = 16.0
LIMIARES = (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)
BORDA = 3.0
TOM_BORDA = 4

# poses: (coxa esq, joelho esq, coxa dir, joelho dir, sobe-desce, braço direito no ataque)
# ângulo da coxa: + para trás; dobra do joelho: + dobra a canela para trás
ANDAR = [
	(0.0, 4.0, 0.0, 4.0, 0.0, None),       # parado
	(-24.0, 6.0, 20.0, 18.0, -0.6, None),  # contato: esquerda na frente
	(4.0, 32.0, -6.0, 4.0, 0.6, None),     # passagem: esquerda dobrada passando
	(20.0, 18.0, -24.0, 6.0, -0.6, None),  # contato: direita na frente
]
ATACAR = [(0.0, 6.0, 8.0, 10.0, 0.0, 130.0), (-10.0, 8.0, 14.0, 12.0, -0.4, -80.0), (-6.0, 8.0, 10.0, 10.0, -0.3, -45.0), (0.0, 4.0, 0.0, 4.0, 0.0, -10.0)]


def _dobras(P):
	ang = np.arctan2(P[:, 0], P[:, 2])
	s = np.sin(ang * 8 + np.sin(P[:, 1] * 0.35) * 0.9)
	return np.where(s > 0.7, 0.06, np.where(s < -0.65, -0.10, 0.0))


def _fios(P):
	ang = np.arctan2(P[:, 0], P[:, 2] + 0.5)
	s = np.sin(ang * 13 + P[:, 1] * 0.5)
	return np.where(s > 0.75, 0.08, np.where(s < -0.72, -0.09, 0.0))


def _rosto(up, k=1.0):
	off = np.array(up, float)

	def f(P):
		P = P - off
		x, y = np.abs(P[:, 0]), P[:, 1] / k
		m = np.full(len(P), "", dtype=object)
		frente = P[:, 2] > 2.2
		m[frente & (np.abs(x - 1.9) < 1.0) & (np.abs(y - 80.4) < 0.75)] = "iris"  # olhos: íris (EYE_SOURCE)
		m[frente & (np.abs(x - 1.9) < 1.2) & (np.abs(y - 82.0) < 0.45)] = "sobrancelha"
		m[frente & (x < 1.0) & (np.abs(y - 76.4) < 0.45)] = "boca"
		return m
	return f


class Manequim:
	"""Corpo humano esguio, com roupa por material; guarda os ossos dos braços."""

	def __init__(self, b: Boneco, sexo: str, pose, roupa: dict):
		ce, je, cd, jd, bob, ataque = pose
		f = sexo == "f"
		k = 0.965 if f else 1.0  # mulher um pouco menor
		self.b, self.sexo, self.k = b, sexo, k
		self.up = up = (0, bob, 0)
		self.T = T = lambda g, **kw: transformed(g, offset=up, **kw)
		pele = roupa.get("pele", "pele")
		y = lambda v: v * k  # alturas escaladas
		b.camada_atual = "corpo"
		rosto = _rosto((0, bob, 0), k)
		# cabeça: crânio, mandíbula, nariz, orelhas, pescoço com trapézio
		b.add("cranio", T(ellipsoid((0, y(80.8), 0.0), (4.3, 5.4, 4.9))), pele, "pele", vies=0.08, pintura=rosto)
		b.add("mandibula", T(ellipsoid((0, y(77.2), 1.0), (3.3 if f else 3.6, 3.0, 3.6))), pele, "pele", vies=0.08, pintura=rosto)
		b.add("nariz", T(ellipsoid((0, y(78.6), 4.4), (0.6, 1.0, 0.8))), pele, "pele", vies=0.12)
		for s in (1, -1):
			b.add("orelha", T(ellipsoid((s * 4.3, y(79.6), -0.3), (0.6, 1.3, 0.9))), pele, "pele")
		b.add("pescoco", T(round_cone((0, y(70.0), -0.2), (0, y(76.0), 0.2), 2.1 if f else 2.4, 1.9 if f else 2.2)), pele, "pele")
		# tronco: peito, cintura, pelve (fusão suave)
		ombro = 8.0 if f else 9.2
		self.ombro_x = ombro
		tronco = roupa["tronco"]
		b.add("peito", T(ellipsoid((0, y(62.5), 0.4), (6.6 if f else 7.8, 7.6, 4.6 if f else 5.0))), tronco, "tronco", textura=_dobras)
		if f:
			for s in (1, -1):
				b.add("busto", T(sphere((s * 2.3, y(61.8), 3.4), 2.4)), tronco, "tronco", textura=_dobras)
		b.add("cintura", T(ellipsoid((0, y(52.5), 0.2), (5.0 if f else 6.0, 6.0, 3.8))), tronco, "tronco", textura=_dobras)
		b.add("trapezio", T(ellipsoid((0, y(69.0), -0.6), (ombro - 1.5, 2.4, 3.4))), tronco, "tronco")
		b.add("pelve", T(ellipsoid((0, y(43.5), 0.0), (7.4 if f else 6.6, 5.2, 4.4))), roupa.get("pelve", roupa.get("perna", "calca")), "tronco")
		if roupa.get("saia"):
			b.add("saia", T(round_cone((0, y(49.0), 0.2), (0, y(roupa.get("saia_y", 36.0)), 0.3), 5.6, 7.0 if f else 6.6)), roupa["saia"], "tronco", textura=_dobras)
		if roupa.get("cinto", "couro"):
			b.add("cinto", T(intersect(ellipsoid((0, y(47.5), 0.1), (6.6 if f else 6.4, 2.2, 4.6)), halfspace((0, 1, 0), y(46.6)), halfspace((0, -1, 0), -y(48.4)))), roupa.get("cinto", "couro"), "cinto")
			b.add("fivela", T(box((0.6, y(47.5), 4.5), (1.0, 0.9, 0.5), 0.2)), "ouro", "fivela", vies=0.1)
		# braços: ombro, braço, antebraço, mão; o direito (-x) ataca
		self.ossos = {}
		fator = roupa.get("braco_fator", {})
		base = roupa.get("braco_base", {})
		balanco = (ce - cd) * 0.5
		for lado in (1, -1):
			sx = ombro * lado
			ang = -balanco * 0.9 * lado * fator.get(lado, 1.0) + base.get(lado, 0.0)
			if ataque is not None and lado == -1:
				ang = ataque
			o = (sx, y(68.0), 0.0)
			self.ossos[lado] = (o, ang)
			A = lambda g, o=o, a=ang: transformed(g, pivot=o, rot_x=a, offset=up)
			cot = (sx * 1.06, y(53.5), 0.2)
			pulso = (sx * 1.1, y(41.5), 1.2)
			# antebraço levemente dobrado para a frente
			b.add("deltoide", A(sphere(o, 2.4 if not f else 2.1)), roupa.get("braco", tronco), "braco")
			b.add("braco", A(round_cone(o, cot, 2.6 if not f else 2.2, 2.0)), roupa.get("braco", tronco), "braco", textura=_dobras)
			b.add("antebraco", A(round_cone(cot, pulso, 2.0, 1.4)), roupa.get("antebraco", roupa.get("braco", tronco)), "braco")
			b.add("mao", A(ellipsoid((sx * 1.11, y(38.6), 1.5), (1.2, 2.8, 1.7))), roupa.get("mao", pele), "mao", vies=0.05)
		# pernas: coxa e canela com joelho dobrando, pé
		for lado, ac, aj in ((1, ce, je), (-1, cd, jd)):
			sx = (4.2 if f else 3.8) * lado
			q = (sx, y(41.5), 0.0)
			joelho = (sx * 0.96, y(22.0), 0.4)
			tornozelo = (sx * 0.92, y(4.0), -0.2)
			off = (0, bob * 0.6, 0)
			Lq = lambda g, q=q, a=ac: transformed(g, pivot=q, rot_x=a, offset=off)
			Lj = lambda g, q=q, a=ac, j=joelho, aj=aj: transformed(transformed(g, pivot=j, rot_x=aj), pivot=q, rot_x=a, offset=off)
			perna = roupa.get("perna", "calca")
			b.add("coxa", Lq(round_cone(q, joelho, 4.3 if f else 4.0, 2.6)), perna, "perna", textura=_dobras)
			b.add("joelho", Lq(sphere(joelho, 2.5)), perna, "perna")
			b.add("canela", Lj(union(round_cone(joelho, tornozelo, 2.5, 1.6), ellipsoid((sx * 0.94, y(15.0), -0.9), (2.3, 4.6, 2.3)))), roupa.get("canela", perna), "perna")
			bota = roupa.get("bota", "couro")
			b.add("bota", Lj(union(round_cone((sx * 0.92, y(11.0), -0.3), tornozelo, 2.4, 1.9), ellipsoid((sx * 0.92, 1.6, 1.6), (1.8, 1.6, 4.0)))), bota, "bota")
			b.add("sola", Lj(intersect(ellipsoid((sx * 0.92, 1.1, 1.6), (2.0, 1.3, 4.3)), halfspace((0, -1, 0), -0.7))), "casca", "sola", vies=-0.15)
			if roupa.get("cano"):
				b.add("cano", Lj(round_cone((sx * 0.92, y(12.0), -0.3), (sx * 0.92, y(10.6), -0.3), 2.7, 2.8)), roupa["cano"], "cano")

	def mao(self, lado):
		return (self.ombro_x * lado * 1.11, 38.6 * self.k, 1.5)

	def na_mao(self, lado, g):
		o, a = self.ossos[lado]
		return transformed(g, pivot=o, rot_x=a, offset=self.up)


# --- roupa de teste: Vagante -------------------------------------------------------

def roupa_vagante(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "tunica", "braco": "camisa", "saia": "tunica", "saia_y": 36.0, "cano": "capa"})
	k = c.k
	capa = intersect(ellipsoid((0, 54.0 * k, -1.2), (10.0, 17.0, 6.4)), halfspace((0, 0, -1), 0.4), halfspace((0, -1, 0), -69.5 * k))
	capa = subtract(capa, ellipsoid((0, 54.0 * k, -1.2), (9.2, 16.2, 5.6)))
	b.add("capa", c.T(capa), "capa", "capa", textura=lambda P: _dobras(P) * 1.4)
	b.add("gola", c.T(ellipsoid((0, 69.5 * k, -0.4), (7.0, 2.2, 5.2))), "capa", "gola")
	alca = union(round_cone((6.0, 68.0 * k, 3.0), (0.0, 56.0 * k, 5.0), 0.6, 0.6), round_cone((0.0, 56.0 * k, 5.0), (-6.4, 46.0 * k, 3.6), 0.6, 0.6))
	b.add("alca", c.T(alca), "couro", "alca")
	b.add("bolsa", c.T(box((-7.6, 43.0 * k, 2.0), (1.6, 2.6, 2.6), 0.7)), "couro", "bolsa")
	return c


def cabeca_cabelo_curto(c, mat="cabelo"):
	b, k = c.b, c.k
	b.camada_atual = "cabeca"
	casca = intersect(ellipsoid((0, 81.6 * k, -0.6), (4.8, 5.4, 5.4)), halfspace((0, 1, -0.7), 79.0 * k))
	b.add("cabelo", c.T(casca), mat, "cabelo", textura=_fios)
	mechas = [round_cone((x0, 85.6 * k, 2.0), (x1, 82.0 * k, 4.6), 1.5, 0.5) for x0, x1 in ((-2.0, -3.6), (0.2, -0.8), (2.0, 2.8))]
	b.add("mechas", c.T(union(*mechas)), mat, "cabelo", textura=_fios)


def cabeca_cabelo_longo(c, mat="cabelo"):
	b, k = c.b, c.k
	b.camada_atual = "cabeca"
	casca = intersect(ellipsoid((0, 81.6 * k, -0.6), (4.9, 5.5, 5.5)), halfspace((0, 1, -0.7), 79.4 * k))
	b.add("cabelo", c.T(casca), mat, "cabelo", textura=_fios)
	costas = [round_cone((np.sin(a * 0.5) * 4.2, 80.0 * k, -np.cos(a * 0.5) * 4.4), (np.sin(a * 0.5) * 4.6, 62.0 * k + abs(a), -np.cos(a * 0.5) * 4.0 - 1.6), 1.7, 1.0) for a in range(-3, 4)]
	b.add("costas", c.T(union(*costas)), mat, "cabelo", textura=_fios)
	for s in (1, -1):
		b.add("lado", c.T(round_cone((s * 4.4, 80.5 * k, 1.4), (s * 4.6, 70.0 * k, 2.4), 1.3, 0.8)), mat, "cabelo", textura=_fios)


def arma_porrete(c):
	c.b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	c.b.add("porrete", c.na_mao(-1, round_cone((mx, my + 1.0, mz + 0.6), (mx, my - 1.0, mz + 10.0), 0.9, 1.6)), "madeira", "arma")


def montar(tipo, sexo, pose):
	b = Boneco(fusao=1.2)
	c = roupa_vagante(b, sexo, pose)
	if tipo == "cabeca":
		(cabeca_cabelo_curto if sexo == "m" else cabeca_cabelo_longo)(c)
	elif tipo == "arma":
		arma_porrete(c)
	b.camada_atual = "corpo"
	return b


def quadro(tipo, sexo, ang, pose):
	import paleta
	b = montar(tipo, sexo, pose)
	r = R.render(b, ang, W, H, BASE_Y, escala=ESCALA, elevacao=ELEV, limiares=LIMIARES, ao_forca=0.8)
	img = R.compor(r, b, paleta.rampas_hd(), paleta.CONTORNO, borda_interna=BORDA, tom_borda=TOM_BORDA)
	if tipo in ("cabeca", "arma"):
		img = R.recortar_camada(img, r, b, tipo, paleta.CONTORNO, BORDA)
		r.mat = np.where(img != "", r.mat, -1)
	return img, r


def tarefas(tipo, sexo):
	saida = []
	for acao, poses in (("andar", ANDAR), ("atacar", ATACAR)):
		for d, ang in R.DIRECOES:
			saida.append((f"{acao}_{d}", [(tipo, sexo, ang, p) for p in poses]))
	return saida
