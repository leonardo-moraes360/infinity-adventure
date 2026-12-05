"""Proposta de corpo-base esguio (manequim humano, ~7,5 cabeças) para os personagens.

Frame 64×112 (64 px por tile), pivô (32, 104). Altura do homem ~86 px, cabeça ~11,5 px;
mulher ~83 px, ombros 1,75 cabeça, quadril mais largo. Cânone de 7,5 cabeças (skill
pixel-artist §3): mamilos a 2 cabeças, umbigo a 3, virilha a 4, joelho no meio da perna,
cotovelo no umbigo, pulso na virilha. Caminhada com joelho dobrando (não perna dura).

Mesma interface de camadas do personagens.py (corpo, cabeça, arma) e mesmas rampas:
pele e cabelo só em pele e cabelo, íris no tom EYE_SOURCE.
A cor sai sem luz direcional pintada (só oclusão nas junções e textura): o volume vem
do normal map e da luz do jogo (sprite_lit.gdshader). Exportado por `arte_96.py personagens npcs`.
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
		if roupa.get("manto_longo"):
			b.add("manto", T(round_cone((0, y(50.0), 0.2), (0, y(4.0), 0.6), 5.8, 7.8 if f else 7.4)), roupa.get("saia", tronco), "tronco", textura=_dobras)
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
			larga = 3.4 if roupa.get("manga_larga") else 1.4
			b.add("antebraco", A(round_cone(cot, pulso, 2.0, larga)), roupa.get("antebraco", roupa.get("braco", tronco)), "braco")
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
			if not roupa.get("manto_longo"):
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




def _faixa(passo, forca):
	def f(P):
		return np.where((P[:, 1] / passo).astype(int) % 2 == 0, -forca, 0.0)
	return f


def _anel(P):
	return np.where(((P[:, 0] * 1.3 + P[:, 1] * 1.3).astype(int) % 2 == 0), -0.08, 0.0)


def _capa(c, mat, curta=False):
	b, k = c.b, c.k
	baixo = 34.0 if curta else 26.0
	cy, ry = (69.5 + baixo) / 2 * k, (69.5 - baixo) / 2 * k + 1.0
	capa = intersect(ellipsoid((0, cy, -1.2), (10.0, ry, 6.4)), halfspace((0, 0, -1), 0.4), halfspace((0, -1, 0), -69.5 * k))
	capa = subtract(capa, ellipsoid((0, cy, -1.2), (9.2, ry - 0.8, 5.6)))
	b.add("capa", c.T(capa), mat, "capa", textura=lambda P: _dobras(P) * 1.4)
	b.add("gola", c.T(ellipsoid((0, 69.5 * k, -0.4), (7.0, 2.2, 5.2))), mat, "gola")
	b.add("broche", c.T(sphere((0, 68.6 * k, 4.6), 0.8)), "ouro", "broche", vies=0.1)


# --- Roupas das classes (camada corpo) ------------------------------------------------

def roupa_vagante(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "tunica", "braco": "camisa", "saia": "tunica", "saia_y": 36.0, "cano": "capa"})
	k = c.k
	_capa(c, "capa")
	alca = union(round_cone((6.0, 68.0 * k, 3.0), (0.0, 56.0 * k, 5.0), 0.6, 0.6), round_cone((0.0, 56.0 * k, 5.0), (-6.4, 46.0 * k, 3.6), 0.6, 0.6))
	b.add("alca", c.T(alca), "couro", "alca")
	b.add("bolsa", c.T(box((-7.6, 43.0 * k, 2.0), (1.6, 2.6, 2.6), 0.7)), "couro", "bolsa")
	b.add("aba_bolsa", c.T(box((-7.8, 44.6 * k, 2.1), (1.7, 1.3, 2.8), 0.6)), "avental", "bolsa_aba")
	return c


def roupa_guerreiro(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "calca", "braco": "calca", "mao": "couro", "bota": "metal", "cano": "metal",
		"pelve": "calca", "braco_fator": {1: 0.3}})
	k, f = c.k, sexo == "f"
	_capa(c, "capa_vermelha", curta=True)
	b.add("couraca", c.T(intersect(ellipsoid((0, 59.5 * k, 0.6), (7.2 if f else 8.4, 11.5, 5.6)), halfspace((0, 1, 0), 49.0 * k))), "metal", "couraca")
	b.add("quilha", c.T(round_cone((0, 68.0 * k, 5.2), (0, 50.0 * k, 5.4), 0.6, 0.6)), "metal", "couraca", vies=0.15)
	for s in (1, -1):
		sx = c.ombro_x * s
		ombreira = union(*(intersect(ellipsoid((sx * (1.02 + 0.03 * i), (69.0 - i * 2.0) * k, 0), (3.6 - i * 0.2, 2.6, 3.8 - i * 0.2)), halfspace((0, 1, 0), (67.0 - i * 2.0) * k)) for i in range(3)))
		b.add("ombreira", c.T(ombreira), "metal", "ombreira", textura=_faixa(2.0, 0.1))
	b.add("saiote", c.T(intersect(round_cone((0, 48.0 * k, 0), (0, 35.0 * k, 0), 7.0, 8.0), halfspace((0, -1, 0), -48.0 * k))), "metal", "saiote", textura=_anel)
	return c


def _barra(c, mat, y_ate=8.0):
	f = c.sexo == "f"
	forma = round_cone((0, 50.0 * c.k, 0.2), (0, 4.0 * c.k, 0.6), 6.0, (7.8 if f else 7.4) + 0.25)
	c.b.add("barra", c.T(intersect(forma, halfspace((0, -1, 0), -y_ate * c.k))), mat, "barra", vies=0.05)


def roupa_mago(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "braco": "manto", "manga_larga": True, "braco_fator": {-1: 0.25}})
	b.add("gola", c.T(ellipsoid((0, 69.6 * c.k, 0.0), (6.2, 1.8, 4.8))), "ouro", "gola")
	_barra(c, "ouro")
	return c


def roupa_arqueiro(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "couro", "braco": "capuz_verde", "perna": "calca", "pelve": "calca", "braco_fator": {1: 0.4}})
	b.add("capinha", c.T(intersect(ellipsoid((0, 66.0 * c.k, -0.4), (10.4, 6.0, 6.4)), halfspace((0, 1, 0), 62.0 * c.k))), "capuz_verde", "capinha", textura=_dobras)
	for y in (60.0, 56.0, 52.0):
		b.add("laco", c.T(round_cone((-2.4, y * c.k, 4.8), (2.4, y * c.k, 4.8), 0.4, 0.4)), "lenco", "laco")
	return c


def roupa_curador(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "branco", "manto_longo": True, "cinto": "ouro", "braco": "branco", "manga_larga": True, "braco_fator": {-1: 0.25}})
	k = c.k
	for s in (1, -1):
		b.add("estola", c.T(round_cone((s * 3.0, 69.0 * k, 3.6), (s * 3.2, 12.0 * k, 7.6), 1.2, 1.2)), "ouro", "estola")
	b.add("simbolo", c.T(sphere((0, 60.0 * k, 5.2), 1.0)), "folha", "simbolo", vies=0.1)
	return c


def roupa_invocador(b, sexo, pose):
	c = Manequim(b, sexo, pose, {"tronco": "roxo", "manto_longo": True, "cinto": "ouro", "braco": "roxo", "manga_larga": True,
		"braco_fator": {1: 0.2}, "braco_base": {1: -35.0}})
	_barra(c, "orbe_roxo", 9.0)
	return c


# --- Cabeças (camada cabeca) ----------------------------------------------------------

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


def cabeca_elmo(c):
	b, k = c.b, c.k
	b.camada_atual = "cabeca"
	elmo = intersect(ellipsoid((0, 81.8 * k, -0.2), (5.0, 6.0, 5.6)), halfspace((0, 1, -0.2), 79.4 * k))
	b.add("elmo", c.T(elmo), "metal", "elmo")
	b.add("aba", c.T(intersect(ellipsoid((0, 80.0 * k, -0.2), (5.6, 1.0, 6.0)), halfspace((0, 1, 0), 79.4 * k))), "metal", "elmo", vies=-0.1)
	b.add("nasal", c.T(round_cone((0, 80.6 * k, 5.4), (0, 77.2 * k, 5.2), 0.6, 0.5)), "metal", "nasal", vies=0.1)
	b.add("crista", c.T(intersect(ellipsoid((0, 87.4 * k, -0.6), (0.7, 1.8, 5.0)), halfspace((0, 1, 0), 86.4 * k))), "capa_vermelha", "crista", textura=_faixa(0.7, 0.12))
	b.add("rebites", c.T(union(*(sphere((np.sin(a) * 5.5, 80.6 * k, np.cos(a) * 5.9), 0.4) for a in np.linspace(-2.4, 2.4, 7)))), "ouro", "rebite", vies=0.1)


def cabeca_chapeu_mago(c, cabelo="cabelo"):
	cabeca_cabelo_curto(c, cabelo)
	b, k = c.b, c.k
	b.add("aba_chapeu", c.T(ellipsoid((0, 84.2 * k, -0.3), (7.6, 0.9, 7.2))), "manto", "chapeu", vies=-0.05)
	cone = union(round_cone((0, 84.0 * k, -0.4), (0, 92.0 * k, -1.6), 5.4, 2.8), round_cone((0, 92.0 * k, -1.6), (0, 95.0 * k, -5.0), 2.8, 0.5))
	b.add("chapeu", c.T(cone), "manto", "chapeu", textura=_dobras)
	b.add("faixa_chapeu", c.T(intersect(round_cone((0, 84.0 * k, -0.4), (0, 92.0 * k, -1.6), 5.6, 3.0), halfspace((0, 1, 0), 84.6 * k), halfspace((0, -1, 0), -86.0 * k))), "ouro", "faixa")


def _capuz(c, mat):
	b, k = c.b, c.k
	b.camada_atual = "cabeca"
	capuz = intersect(ellipsoid((0, 81.0 * k, -0.6), (5.6, 6.3, 5.8)), halfspace((0, 1, -0.25), 72.0 * k))
	capuz = subtract(capuz, box((0, 79.0 * k, 5.0), (3.6, 4.6, 3.0)))
	b.add("capuz", c.T(capuz), mat, "capuz", textura=_dobras)
	b.add("bico", c.T(round_cone((0, 84.0 * k, -4.4), (0, 79.0 * k, -7.6), 2.0, 0.6)), mat, "capuz")
	b.add("pano", c.T(intersect(ellipsoid((0, 70.0 * k, -0.6), (8.0, 3.0, 6.0)), halfspace((0, 1, 0), 68.6 * k))), mat, "capuz", textura=_dobras)


def cabeca_capuz_verde(c):
	cabeca_cabelo_curto(c)
	_capuz(c, "capuz_verde")


def cabeca_capuz_roxo(c):
	_capuz(c, "roxo")
	c.b.add("sombra_rosto", c.T(intersect(ellipsoid((0, 80.4 * c.k, 0.2), (4.4, 5.4, 5.0)), halfspace((0, 1, 0), 81.2 * c.k))), "pelo_escuro", "sombra")


# --- Armas (camada arma), nomeadas pelo tipo -------------------------------------------

def arma_porrete(c):
	c.b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	c.b.add("porrete", c.na_mao(-1, round_cone((mx, my + 1.0, mz + 0.6), (mx, my - 1.0, mz + 10.0), 0.9, 1.6)), "madeira", "arma")


def arma_espada_escudo(c):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("guarda", c.na_mao(-1, round_cone((mx, my + 2.0, mz - 1.4), (mx, my + 2.0, mz + 3.4), 0.6, 0.6)), "ouro", "guarda")
	b.add("lamina", c.na_mao(-1, round_cone((mx, my + 2.6, mz + 1.0), (mx - 2.0, my + 18.0, mz + 7.0), 1.0, 0.35)), "aco_claro", "lamina", vies=0.1)
	b.add("pomo", c.na_mao(-1, sphere((mx, my - 1.4, mz - 0.4), 0.7)), "ouro", "pomo")
	ex, ey, ez = c.mao(1)
	cen = (ex + 2.2, ey + 6.0, ez + 1.2)
	b.add("escudo", c.na_mao(1, intersect(ellipsoid(cen, (1.3, 7.0, 7.0)), halfspace((1, 0, 0), ex + 1.2))), "capa_vermelha", "escudo")
	b.add("aro", c.na_mao(1, subtract(ellipsoid(cen, (1.4, 7.4, 7.4)), ellipsoid(cen, (2.0, 6.4, 6.4)))), "metal", "aro")
	b.add("bossa", c.na_mao(1, sphere((cen[0] + 1.2, cen[1], cen[2]), 1.5)), "metal", "bossa", vies=0.15)


def _cajado(c, topo, mat, alto=64.0):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, 2.0, mz + 0.5), (mx, alto * c.k, mz + 0.5), 0.9, 0.9)), "madeira", "cajado", textura=_faixa(3.0, 0.06))
	t = alto * c.k
	if topo == "orbe":
		b.add("orbe", c.na_mao(-1, sphere((mx, t + 3.0, mz + 0.5), 2.8)), mat, "orbe", vies=0.25)
		garra = union(*(round_cone((mx + dx, t - 0.6, mz + 0.5 + dz), (mx + dx * 1.2, t + 3.4, mz + 0.5 + dz * 1.2), 0.55, 0.35) for dx, dz in ((2.0, 0), (-2.0, 0), (0, 2.0), (0, -2.0))))
		b.add("garra", c.na_mao(-1, garra), "madeira", "cajado")
	else:
		folhas = union(ellipsoid((mx - 1.8, t + 2.0, mz + 0.5), (1.6, 2.8, 1.0)), ellipsoid((mx + 1.8, t + 2.0, mz + 0.5), (1.6, 2.8, 1.0)), ellipsoid((mx, t + 3.6, mz + 0.5), (1.4, 2.8, 1.0)))
		b.add("folhas", c.na_mao(-1, folhas), "folha", "folhas", vies=0.1)
		b.add("joia", c.na_mao(-1, sphere((mx, t + 0.8, mz + 1.2), 1.1)), "ouro", "joia", vies=0.2)


def arma_cajado(c):
	_cajado(c, "orbe", "orbe")


def arma_cajado_folha(c):
	_cajado(c, "folha", "folha", 60.0)


def arma_arco(c):
	b = c.b
	b.camada_atual = "arma"
	k = c.k
	b.add("aljava", c.T(round_cone((-4.0, 44.0 * k, -6.0), (4.0, 66.0 * k, -6.6), 2.2, 2.6)), "couro", "aljava", textura=_faixa(3.0, 0.08))
	for dx in (-1.0, 0.0, 1.0):
		b.add("pena", c.T(round_cone((4.4 + dx, 66.6 * k, -6.6), (5.4 + dx, 70.6 * k, -6.8), 0.8, 0.5)), "branco", "pena")
	ex, ey, ez = c.mao(1)
	pts = [(ex + 0.5, ey + (-1.0 + i / 3.0) * 16.0, ez + 1.4 + (1 - (-1.0 + i / 3.0) ** 2) * 5.0) for i in range(7)]
	b.add("arco", c.na_mao(1, union(*(round_cone(pts[i], pts[i + 1], 0.8, 0.8) for i in range(6)))), "madeira", "arco")
	b.add("empunhadura", c.na_mao(1, round_cone(pts[2], pts[4], 1.0, 1.0)), "couro", "arco")
	b.add("corda", c.na_mao(1, round_cone(pts[0], pts[-1], 0.3, 0.3)), "branco", "corda")


def arma_livro(c):
	b = c.b
	b.camada_atual = "arma"
	ex, ey, ez = c.mao(1)
	b.add("livro", c.na_mao(1, box((ex + 0.4, ey + 1.0, ez + 3.0), (2.6, 1.0, 3.2), 0.3)), "capa_vermelha", "livro")
	b.add("paginas", c.na_mao(1, box((ex + 0.4, ey + 2.0, ez + 3.0), (2.3, 0.3, 2.9), 0.1)), "branco", "paginas", textura=_faixa(0.4, 0.06))
	o = (ex + 3.0, ey + 18.0 + c.up[1] * 0.8, ez + 3.6)
	b.add("orbe", c.T(sphere(o, 2.8)), "orbe_roxo", "orbe", vies=0.3)
	b.add("aura", c.T(subtract(sphere(o, 3.8), sphere(o, 3.3))), "orbe_roxo", "aura", vies=0.4)


def arma_machado(c):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 3.0, mz + 0.2), (mx, my + 14.0, mz + 5.0), 0.8, 0.8)), "madeira", "cabo")
	b.add("lamina", c.na_mao(-1, intersect(ellipsoid((mx, my + 14.0, mz + 8.0), (0.6, 4.0, 3.4)), halfspace((0, 0, 1), mz + 5.6))), "metal", "lamina", vies=0.1)
	b.add("fio", c.na_mao(-1, intersect(ellipsoid((mx, my + 14.0, mz + 8.0), (0.65, 4.1, 3.5)), halfspace((0, 0, 1), mz + 10.4))), "aco_claro", "fio", vies=0.2)


def arma_lanca(c):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, my - 14.0, mz - 3.0), (mx, my + 34.0, mz + 7.0), 0.9, 0.9)), "madeira", "haste")
	b.add("ponta", c.na_mao(-1, round_cone((mx, my + 34.0, mz + 7.0), (mx, my + 41.0, mz + 8.6), 1.5, 0.15)), "metal", "ponta", vies=0.15)
	b.add("fita", c.na_mao(-1, round_cone((mx, my + 33.0, mz + 6.8), (mx + 2.0, my + 30.0, mz + 5.0), 0.5, 0.3)), "capa_vermelha", "fita")


def arma_besta(c):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("coronha", c.na_mao(-1, box((mx, my + 1.2, mz + 4.4), (1.0, 1.0, 5.2), 0.3)), "madeira", "coronha")
	pts = [(mx + dx, my + 1.8, mz + 9.0 - abs(dx) * 0.35) for dx in (-6.0, -3.0, 0.0, 3.0, 6.0)]
	b.add("arco", c.na_mao(-1, union(*(round_cone(pts[i], pts[i + 1], 0.6, 0.6) for i in range(4)))), "metal", "arco")
	b.add("corda", c.na_mao(-1, union(round_cone(pts[0], (mx, my + 1.8, mz + 5.4), 0.22, 0.22), round_cone(pts[-1], (mx, my + 1.8, mz + 5.4), 0.22, 0.22))), "branco", "corda")
	b.add("virote", c.na_mao(-1, round_cone((mx, my + 2.4, mz + 5.4), (mx, my + 2.4, mz + 10.6), 0.3, 0.3)), "metal", "virote")


def arma_adagas(c):
	b = c.b
	b.camada_atual = "arma"
	for lado in (-1, 1):
		mx, my, mz = c.mao(lado)
		b.add("cabo", c.na_mao(lado, round_cone((mx, my + 0.8, mz + 0.2), (mx, my - 1.6, mz + 1.4), 0.55, 0.55)), "couro", "cabo")
		b.add("guarda", c.na_mao(lado, round_cone((mx - 1.2, my - 1.8, mz + 1.6), (mx + 1.2, my - 1.8, mz + 1.6), 0.4, 0.4)), "ouro", "guarda")
		b.add("lamina", c.na_mao(lado, round_cone((mx, my - 2.2, mz + 2.0), (mx, my - 3.6, mz + 9.0), 0.85, 0.2)), "aco_claro", "lamina", vies=0.1)


def arma_orbe(c):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	o = (mx, my + 8.0 + c.up[1] * 0.6, mz + 3.0)
	b.add("orbe", c.T(sphere(o, 3.2)), "orbe", "orbe", vies=0.3)
	b.add("anel", c.T(transformed(subtract(ellipsoid(o, (5.0, 0.9, 5.0)), ellipsoid(o, (4.2, 1.4, 4.2))), pivot=o, rot_z=20.0)), "ouro", "anel", vies=0.1)


ROUPAS = {
	"vagante": roupa_vagante, "guerreiro": roupa_guerreiro, "mago": roupa_mago,
	"arqueiro": roupa_arqueiro, "curador": roupa_curador, "invocador": roupa_invocador,
}
CABECAS = {
	"cabelo_curto": cabeca_cabelo_curto, "cabelo_longo": cabeca_cabelo_longo, "elmo": cabeca_elmo,
	"chapeu_mago": cabeca_chapeu_mago, "capuz_verde": cabeca_capuz_verde, "capuz_roxo": cabeca_capuz_roxo,
}
ARMAS = {
	"porrete": (arma_porrete, "vagante"), "espada_escudo": (arma_espada_escudo, "guerreiro"),
	"cajado": (arma_cajado, "mago"), "arco": (arma_arco, "arqueiro"),
	"cajado_folha": (arma_cajado_folha, "curador"), "livro": (arma_livro, "invocador"),
	"machado": (arma_machado, "vagante"), "lanca": (arma_lanca, "vagante"), "besta": (arma_besta, "vagante"),
	"adagas": (arma_adagas, "vagante"), "orbe": (arma_orbe, "mago"),
}


# --- NPCs (sheet única, só andar) -------------------------------------------------------

def npc_mestre(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "braco": "manto", "manga_larga": True, "braco_fator": {-1: 0.2}})
	cabeca_chapeu_mago(c, "grisalho")
	b.add("barba", c.T(union(ellipsoid((0, 75.4, 3.6), (3.2, 3.4, 2.0)), round_cone((0, 75.0, 4.0), (0, 63.0, 4.8), 2.4, 0.8))), "grisalho", "barba", vies=0.1, textura=_fios)
	_cajado(c, "orbe", "ouro", 64.0)


def npc_ferreiro(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "camisa", "braco": "pele", "antebraco": "pele", "braco_fator": {-1: 0.4}})
	b.add("barba", c.T(ellipsoid((0, 75.6, 3.4), (3.4, 2.8, 2.0))), "cabelo", "barba", textura=_fios)
	b.add("avental", c.T(intersect(ellipsoid((0, 52.0, 1.0), (7.6, 18.0, 5.4)), halfspace((0, 0, 1), 1.6), halfspace((0, -1, 0), -68.0))), "avental", "avental", textura=_dobras)
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 1.0, mz + 0.4), (mx, my + 10.0, mz + 2.0), 0.6, 0.6)), "madeira", "martelo")
	b.add("cabeca_martelo", c.na_mao(-1, box((mx, my + 10.6, mz + 2.0), (1.4, 1.6, 3.0), 0.3)), "metal", "martelo")


def npc_camponesa(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "vestido", "braco": "camisa", "manto_longo": True, "cinto": "lenco", "braco_fator": {1: 0.2}, "braco_base": {1: -40.0}})
	cabeca_cabelo_longo(c)
	k = c.k
	b.add("lenco", c.T(intersect(ellipsoid((0, 82.0 * k, -0.4), (5.2, 5.6, 5.6)), halfspace((0, 1, -0.2), 80.4 * k))), "lenco", "lenco", textura=_dobras)
	b.add("avental", c.T(intersect(round_cone((0, 48.0 * k, 1.6), (0, 10.0 * k, 3.0), 5.4, 8.0), halfspace((0, 0, 1), 3.4))), "lenco", "avental", textura=_dobras)
	ex, ey, ez = c.mao(1)
	cesta = subtract(round_cone((ex + 0.6, ey - 2.0, ez + 4.4), (ex + 0.6, ey + 2.2, ez + 4.4), 3.2, 3.8), round_cone((ex + 0.6, ey, ez + 4.4), (ex + 0.6, ey + 3.0, ez + 4.4), 2.6, 3.2))
	b.add("cesta", c.na_mao(1, cesta), "madeira", "cesta", textura=_faixa(0.6, 0.12))
	b.add("macas", c.na_mao(1, union(sphere((ex, ey + 2.0, ez + 4.2), 1.3), sphere((ex + 1.6, ey + 2.1, ez + 5.0), 1.3))), "maca", "macas", vies=0.1)


def npc_mercador(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "tunica_mercador", "braco": "tunica_mercador", "saia": "tunica_mercador", "saia_y": 34.0})
	cabeca_cabelo_curto(c)
	b.add("barriga", c.T(ellipsoid((0, 52.0, 2.2), (6.8, 7.0, 5.0))), "tunica_mercador", "tronco", textura=_dobras)
	b.add("aba", c.T(ellipsoid((0, 84.0, -0.3), (7.0, 0.9, 6.8))), "capa_vermelha", "chapeu")
	b.add("copa", c.T(round_cone((0, 84.0, -0.3), (0, 87.4, -0.4), 4.8, 4.2)), "capa_vermelha", "chapeu", textura=_dobras)
	b.add("pena", c.T(round_cone((3.4, 86.0, -1.6), (5.6, 90.4, -4.0), 0.8, 0.35)), "branco", "pena")
	b.add("bigode", c.T(union(ellipsoid((-1.2, 77.4, 4.2), (1.5, 0.6, 0.7)), ellipsoid((1.2, 77.4, 4.2), (1.5, 0.6, 0.7)))), "cabelo", "bigode")
	b.add("bolsa_moedas", c.T(sphere((6.6, 44.0, 3.8), 2.0)), "couro", "bolsa")


def npc_guarda(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "capa_vermelha", "braco": "calca", "mao": "couro", "bota": "metal", "cano": "metal", "braco_fator": {-1: 0.15}})
	b.add("cota", c.T(intersect(ellipsoid((0, 58.0, 0.4), (8.4, 13.0, 5.6)), halfspace((0, 1, 0), 44.0))), "metal", "cota", textura=_anel)
	b.add("tabardo", c.T(intersect(box((0, 52.0, 4.8), (3.0, 14.0, 1.2), 0.4), halfspace((0, 0, 1), 3.6))), "capa_vermelha", "tabardo")
	cabeca_elmo(c)
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, 1.0, mz + 0.6), (mx, 92.0, mz + 0.6), 0.95, 0.95)), "madeira", "lanca")
	b.add("ponta", c.na_mao(-1, round_cone((mx, 92.0, mz + 0.6), (mx, 99.0, mz + 0.6), 1.5, 0.2)), "metal", "lanca", vies=0.15)


def npc_crianca(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "tunica_crianca", "braco": "tunica_crianca", "saia": "tunica_crianca", "saia_y": 38.0})
	cabeca_cabelo_longo(c, "loiro")


def npc_barbeira(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "roxo", "braco": "camisa", "manto_longo": True, "cinto": "lenco", "braco_fator": {-1: 0.3, 1: 0.3}, "braco_base": {1: -25.0}})
	cabeca_cabelo_curto(c, "esquilo")
	k = c.k
	b.add("coque", c.T(sphere((0, 86.0 * k, -3.2), 2.6)), "esquilo", "cabelo", textura=_fios)
	b.add("avental", c.T(intersect(round_cone((0, 50.0 * k, 1.6), (0, 10.0 * k, 3.0), 5.6, 8.2), halfspace((0, 0, 1), 3.4))), "lenco", "avental", textura=_dobras)
	mx, my, mz = c.mao(-1)
	for dx in (-0.6, 0.6):
		b.add("lamina", c.na_mao(-1, round_cone((mx, my - 0.6, mz + 1.6), (mx + dx * 3.4, my - 1.2, mz + 6.4), 0.45, 0.2)), "aco_claro", "tesoura", vies=0.1)
	ex, ey, ez = c.mao(1)
	b.add("pente", c.na_mao(1, box((ex + 0.4, ey + 1.0, ez + 3.0), (0.4, 1.0, 2.4), 0.2)), "madeira", "pente", textura=_faixa(0.5, 0.15))


def npc_curandeira(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "creme", "braco": "creme", "manto_longo": True, "cinto": "folha", "braco_fator": {-1: 0.25, 1: 0.2}, "braco_base": {1: -32.0}})
	cabeca_cabelo_curto(c, "grisalho")
	k = c.k
	b.add("veu", c.T(intersect(ellipsoid((0, 82.0 * k, -0.8), (5.3, 5.8, 5.8)), halfspace((0, 1, -0.3), 78.6 * k))), "lenco", "lenco", textura=_dobras)
	for s in (1, -1):
		b.add("estola", c.T(round_cone((s * 2.6, 68.0 * k, 3.6), (s * 2.8, 16.0 * k, 6.8), 1.0, 1.0)), "folha", "estola")
	b.add("broche", c.T(sphere((0, 62.0 * k, 5.0), 0.9)), "ouro", "broche", vies=0.15)
	b.add("bolsa_ervas", c.T(sphere((-6.4, 44.0 * k, 2.6), 2.1)), "couro", "bolsa")
	ex, ey, ez = c.mao(1)
	b.add("frasco", c.na_mao(1, round_cone((ex + 0.4, ey - 0.6, ez + 3.2), (ex + 0.4, ey + 2.6, ez + 3.2), 1.5, 0.7)), "vidro", "frasco", vies=0.2)
	b.add("extrato", c.na_mao(1, sphere((ex + 0.4, ey + 0.2, ez + 3.2), 1.2)), "cristal_verde", "extrato", vies=0.25)


def npc_coveiro(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "capote", "braco": "capote", "saia": "capote", "saia_y": 34.0, "cinto": "couro_escuro", "braco_fator": {-1: 0.15}})
	cabeca_cabelo_curto(c, "grisalho")
	b.add("barba", c.T(ellipsoid((0, 75.4, 3.4), (3.0, 2.4, 1.8))), "grisalho", "barba", textura=_fios)
	b.add("aba_chapeu", c.T(ellipsoid((0, 84.0, -0.2), (7.2, 0.85, 7.0))), "preto_feltro", "chapeu")
	b.add("copa_chapeu", c.T(round_cone((0, 84.0, -0.2), (0, 88.2, -0.4), 4.8, 4.1)), "preto_feltro", "chapeu", textura=_dobras)
	b.add("lanterna", c.T(box((6.6, 42.0, 3.4), (1.3, 2.2, 1.3), 0.3)), "latao", "lanterna")
	b.add("vidro_lanterna", c.T(box((6.6, 42.0, 3.4), (1.0, 1.4, 1.45), 0.2)), "ouro", "vidro", vies=0.25)
	mx, my, mz = c.mao(-1)
	b.add("cabo_pa", c.na_mao(-1, round_cone((mx, 10.0, mz + 0.8), (mx, 78.0, mz + 0.8), 0.85, 0.85)), "madeira", "pa")
	b.add("alca_pa", c.na_mao(-1, round_cone((mx - 2.0, 78.2, mz + 0.8), (mx + 2.0, 78.2, mz + 0.8), 0.65, 0.65)), "madeira", "pa")
	b.add("lamina_pa", c.na_mao(-1, intersect(ellipsoid((mx, 7.5, mz + 0.8), (3.4, 6.2, 0.9)), halfspace((0, -1, 0), -11.5))), "ferro", "pa")


def npc_pescador(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "azul_oficial", "braco": "camisa", "perna": "calca", "cinto": "couro", "bota": "couro_escuro", "braco_fator": {-1: 0.15}})
	cabeca_cabelo_curto(c, "cabelo")
	b.add("barba", c.T(ellipsoid((0, 75.6, 3.4), (3.0, 2.2, 1.8))), "cabelo", "barba", textura=_fios)
	b.add("aba_chapeu", c.T(ellipsoid((0, 84.0, -0.2), (7.4, 0.9, 7.0))), "caqui", "chapeu", textura=_faixa(0.8, 0.08))
	b.add("copa_chapeu", c.T(round_cone((0, 84.0, -0.2), (0, 87.6, -0.4), 4.7, 4.0)), "caqui", "chapeu")
	b.add("fita_chapeu", c.T(round_cone((0, 84.2, -0.2), (0, 85.4, -0.2), 4.9, 4.8)), "couro", "chapeu")
	b.add("cesto", c.T(box((6.8, 43.0, 2.4), (2.0, 2.8, 2.4), 0.6)), "madeira", "cesto", textura=_faixa(0.7, 0.10))
	mx, my, mz = c.mao(-1)
	b.add("vara", c.na_mao(-1, round_cone((mx, my - 4.0, mz + 0.6), (mx, 88.0, mz + 5.2), 0.75, 0.30)), "madeira", "vara")
	b.add("linha", c.na_mao(-1, round_cone((mx, 88.0, mz + 5.2), (mx, 64.0, mz + 6.4), 0.22, 0.22)), "branco", "linha")
	b.add("boia", c.na_mao(-1, sphere((mx, 63.0, mz + 6.4), 0.9)), "capa_vermelha", "boia", vies=0.1)


def npc_carpinteiro(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "camisa", "braco": "pele", "antebraco": "pele", "perna": "calca", "cinto": "couro", "braco_fator": {-1: 0.35, 1: 0.25}})
	cabeca_cabelo_curto(c, "cabelo")
	b.add("avental", c.T(intersect(ellipsoid((0, 50.0, 1.0), (7.4, 17.0, 5.2)), halfspace((0, 0, 1), 1.8), halfspace((0, -1, 0), -66.0))), "couro", "avental", textura=_dobras)
	b.add("bolso_ferramentas", c.T(box((0, 46.0, 5.4), (3.4, 2.2, 1.0), 0.4)), "couro_escuro", "bolsa")
	mx, my, mz = c.mao(-1)
	b.add("cabo_serrote", c.na_mao(-1, box((mx, my + 0.6, mz + 1.2), (0.8, 1.8, 1.4), 0.3)), "madeira", "serrote")
	b.add("lamina_serrote", c.na_mao(-1, box((mx, my + 0.4, mz + 6.2), (0.35, 1.4, 4.4), 0.1)), "aco_claro", "serrote", vies=0.15)
	ex, ey, ez = c.mao(1)
	b.add("cabo_macete", c.na_mao(1, round_cone((ex, ey - 1.0, ez + 0.4), (ex, ey + 7.4, ez + 1.8), 0.55, 0.55)), "madeira", "macete")
	b.add("cabeca_macete", c.na_mao(1, box((ex, ey + 8.0, ez + 1.8), (1.3, 1.5, 2.6), 0.3)), "madeira", "macete")


def npc_passante(b, pose):
	c = Manequim(b, "m", pose, {"tronco": "oliva", "braco": "caqui", "saia": "oliva", "saia_y": 36.0, "cinto": "couro", "braco_fator": {-1: 0.25}})
	_capa(c, "lona", curta=True)
	cabeca_cabelo_curto(c, "cabelo")
	b.add("boina", c.T(ellipsoid((0, 84.4, -0.4), (5.6, 1.9, 5.8))), "caqui", "chapeu", textura=_dobras)
	b.add("mochila", c.T(box((0, 55.0, -7.2), (5.2, 7.6, 3.2), 1.0)), "couro", "mochila", textura=_dobras)
	b.add("rolo_cobertor", c.T(round_cone((-5.4, 64.2, -7.2), (5.4, 64.2, -7.2), 2.1, 2.1)), "lona", "mochila", textura=_faixa(0.9, 0.08))
	mx, my, mz = c.mao(-1)
	b.add("bordao", c.na_mao(-1, round_cone((mx, 2.0, mz + 0.6), (mx, 74.0, mz + 0.6), 0.85, 0.85)), "madeira", "bordao")


def npc_viuva(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "preto_feltro", "braco": "preto_feltro", "manto_longo": True, "cinto": "couro_escuro", "braco_fator": {-1: 0.2, 1: 0.2}})
	cabeca_cabelo_longo(c, "grisalho")
	k = c.k
	b.add("xale", c.T(intersect(ellipsoid((0, 65.0 * k, -0.6), (9.8, 7.6, 6.2)), halfspace((0, 1, 0), 56.0 * k))), "roxo_escuro", "xale", textura=_dobras)
	b.add("veu", c.T(intersect(ellipsoid((0, 82.0 * k, -0.6), (5.3, 5.7, 5.8)), halfspace((0, 1, -0.22), 80.4 * k))), "preto_feltro", "veu", textura=_dobras)
	b.add("lenco_gola", c.T(ellipsoid((0, 68.4 * k, 3.4), (3.0, 1.4, 1.8))), "lenco", "lenco")


def npc_herbolaria(b, pose):
	c = Manequim(b, "f", pose, {"tronco": "oliva", "braco": "creme", "manto_longo": True, "cinto": "couro", "braco_fator": {1: 0.2}, "braco_base": {1: -36.0}})
	cabeca_cabelo_longo(c, "cabelo")
	k = c.k
	b.add("lenco", c.T(intersect(ellipsoid((0, 82.0 * k, -0.4), (5.2, 5.6, 5.6)), halfspace((0, 1, -0.2), 80.2 * k))), "capuz_verde", "lenco", textura=_dobras)
	b.add("avental", c.T(intersect(round_cone((0, 48.0 * k, 1.6), (0, 10.0 * k, 3.0), 5.4, 8.0), halfspace((0, 0, 1), 3.4))), "lona", "avental", textura=_dobras)
	ex, ey, ez = c.mao(1)
	cesta = subtract(round_cone((ex + 0.6, ey - 2.0, ez + 4.4), (ex + 0.6, ey + 2.2, ez + 4.4), 3.2, 3.8), round_cone((ex + 0.6, ey, ez + 4.4), (ex + 0.6, ey + 3.0, ez + 4.4), 2.6, 3.2))
	b.add("cesta", c.na_mao(1, cesta), "madeira", "cesta", textura=_faixa(0.6, 0.12))
	b.add("ervas", c.na_mao(1, union(sphere((ex - 0.2, ey + 2.2, ez + 4.2), 1.4), sphere((ex + 1.4, ey + 2.4, ez + 4.8), 1.3))), "folha", "ervas", vies=0.1)
	b.add("flores", c.na_mao(1, union(sphere((ex + 0.8, ey + 3.2, ez + 4.0), 0.9), sphere((ex - 0.5, ey + 3.0, ez + 5.0), 0.85))), "flor", "flores", vies=0.15)


# NPC -> (fábrica, escala)
NPCS = {
	"mestre_de_classes": (npc_mestre, 1.0), "aldeao_ferreiro": (npc_ferreiro, 1.0),
	"aldeao_camponesa": (npc_camponesa, 1.0), "aldeao_mercador": (npc_mercador, 1.0),
	"aldeao_guarda": (npc_guarda, 1.0), "aldeao_crianca": (npc_crianca, 0.68),
	"aldeao_barbeira": (npc_barbeira, 1.0),
	"aldeao_curandeira": (npc_curandeira, 1.0), "aldeao_coveiro": (npc_coveiro, 1.0),
	"aldeao_pescador": (npc_pescador, 1.0), "aldeao_carpinteiro": (npc_carpinteiro, 1.0),
	"aldeao_passante": (npc_passante, 1.0), "aldeao_viuva": (npc_viuva, 1.0),
	"aldeao_herbolaria": (npc_herbolaria, 1.0),
}
PADRAO = {
	"vagante": ({"m": "cabelo_curto", "f": "cabelo_longo"}, "porrete"),
	"guerreiro": ({"m": "elmo", "f": "elmo"}, "espada_escudo"),
	"mago": ({"m": "chapeu_mago", "f": "chapeu_mago"}, "cajado"),
	"arqueiro": ({"m": "capuz_verde", "f": "capuz_verde"}, "arco"),
	"curador": ({"m": "cabelo_curto", "f": "cabelo_longo"}, "cajado_folha"),
	"invocador": ({"m": "capuz_roxo", "f": "capuz_roxo"}, "livro"),
}


def montar(tipo, nome, sexo, pose):
	"""tipo: corpo | cabeca | arma | npc. Cabeça e arma vêm com um corpo para a oclusão."""
	b = Boneco(fusao=1.2)
	if tipo == "npc":
		NPCS[nome][0](b, pose)
		for p in b.pecas:
			p.camada = "corpo"
		return b
	if tipo == "corpo":
		ROUPAS[nome](b, sexo, pose)
	elif tipo == "cabeca":
		CABECAS[nome](roupa_vagante(b, sexo, pose))
	else:
		fn, classe = ARMAS[nome]
		fn(ROUPAS[classe](b, sexo, pose))
	b.camada_atual = "corpo"
	return b


def quadro(tipo, nome, sexo, ang, pose):
	"""(img hex, Render) do quadro, recortado para a camada; cor sem luz direcional."""
	import paleta
	b = montar(tipo, nome, sexo, pose)
	escala = ESCALA * (NPCS[nome][1] if tipo == "npc" else 1.0)
	r = R.render(b, ang, W, H, BASE_Y, escala=escala, elevacao=ELEV, limiares=LIMIARES, ao_forca=0.8, luz_pintada=False)
	img = R.compor(r, b, paleta.rampas_hd(), paleta.CONTORNO, borda_interna=BORDA, tom_borda=TOM_BORDA)
	if tipo in ("cabeca", "arma"):
		img = R.recortar_camada(img, r, b, tipo, paleta.CONTORNO, BORDA)
		r.mat = np.where(img != "", r.mat, -1)
	return img, r


def tarefas(tipo, nome, sexo="m"):
	acoes = [("andar", ANDAR)] if tipo == "npc" else [("andar", ANDAR), ("atacar", ATACAR)]
	saida = []
	for acao, poses in acoes:
		for d, ang in R.DIRECOES:
			saida.append((f"{acao}_{d}", [(tipo, nome, sexo, ang, p) for p in poses]))
	return saida
