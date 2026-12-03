"""Personagens jogáveis em 8 direções (32×48, pivô nos pés), gerados por rig3d.

Parâmetros: realismo=chibi estilizado (~3 cabeças) · res=cabeça ~16 px, 48 px em pé ·
tipo=2.5D billboard 3/4 para câmera iso fixa · 8 direções · luz alto-esquerda ·
paleta=paleta.py · contorno completo · criatividade=baixa.

Cada classe é o mesmo corpo-base com roupa e acessórios próprios.
"""
from __future__ import annotations

import math

import numpy as np

import rig3d as R
from rig3d import Boneco, ellipsoid, round_cone, sphere, box, intersect, halfspace, transformed, union, subtract

W, H = 32, 48
BASE_Y = 44  # linha do chão (y=0 do modelo) no frame
ESCALA = 0.88
ELEV = 16.0  # graus: personagem quase de frente, como no pixel art 3/4 clássico

# poses da caminhada: (balanço das pernas em graus, sobe-desce do corpo)
ANDAR = [(0.0, 0), (26.0, 0), (0.0, 1), (-26.0, 0)]
# ataque com a mão direita (lado -x): ângulo do braço em x (+ para trás, - para a frente)
ATACAR = [(0.0, 0, 120.0), (-14.0, 0, -75.0), (-8.0, 0, -45.0), (0.0, 0, -10.0)]


class Corpo:
	"""Monta o corpo-base e guarda os ossos dos braços para prender objetos às mãos."""

	def __init__(self, b: Boneco, balanco: float, bob: float, roupa: dict, ataque: float | None = None):
		self.b = b
		self.up = (0, bob, 0)
		up = self.up

		def T(f, **kw):
			return transformed(f, offset=up, **kw)
		self.T = T
		pele = roupa.get("pele", "pele")
		# cabeça
		b.add("cabeca", T(ellipsoid((0, 37.5, 0), (8.0, 7.8, 7.5))), pele, "pele", vies=0.12)
		if roupa.get("orelhas", True):
			b.add("orelha_e", T(sphere((7.7, 35.8, 0.2), 1.5)), pele, "pele")
			b.add("orelha_d", T(sphere((-7.7, 35.8, 0.2), 1.5)), pele, "pele")
		b.add("nariz", T(sphere((0, 34.4, 7.2), 0.8)), pele, "pele", vies=0.12)
		for sx in (2.9, -2.9):
			b.add("olho", T(ellipsoid((sx, 36.4, 6.4), (1.05, 1.75, 0.8))), "olho", "olho")
			b.add("brilho", T(sphere((sx - 0.35, 37.2, 7.0), 0.55)), "olho_branco", "brilho")
		if roupa.get("cabelo", True):
			cab = intersect(ellipsoid((0, 38.7, -0.7), (8.7, 8.3, 8.4)), halfspace((0, 1, -0.6), 35.0))
			cab = subtract(cab, box((0, 34.0, 7.6), (9.5, 5.2, 4.2)))  # rosto livre também de perfil
			franja = union(*(ellipsoid((x, 40.0 - abs(x) * 0.15, 6.3 - abs(x) * 0.25), (2.3, 1.7, 1.8)) for x in (-4.6, -1.5, 1.7, 4.7)))
			b.add("cabelo", T(union(cab, franja)), roupa.get("cabelo_mat", "cabelo"), "cabelo")

		# tronco e saia
		b.add("tronco", T(ellipsoid((0, 21.5, 0), (6.0, 7.5, 4.3))), roupa["tronco"], "tronco")
		if roupa.get("manto_longo"):
			# túnica até os pés: cone que abre para baixo, cobrindo as pernas
			b.add("saia", T(round_cone((0, 18.0, 0), (0, 2.2, 0.3), 5.2, 7.2)), roupa.get("saia", roupa["tronco"]), "tronco")
		else:
			b.add("saia", T(round_cone((0, 17.5, 0), (0, 13.6, 0), 5.0, 5.6)), roupa.get("saia", roupa["tronco"]), "tronco")
		if roupa.get("cinto", "couro"):
			b.add("cinto", T(intersect(ellipsoid((0, 21.5, 0), (6.5, 7.9, 4.8)), halfspace((0, 1, 0), 15.6), halfspace((0, -1, 0), -17.0))), roupa.get("cinto", "couro"), "cinto")

		# braços: o direito (lado -x) pode atacar; braços com objeto balançam menos
		self.ossos = {}
		fator = roupa.get("braco_fator", {})
		for lado, sx in ((1, 6.2), (-1, -6.2)):
			ang = -balanco * 0.8 * lado * fator.get(lado, 1.0) + roupa.get("braco_base", {}).get(lado, 0.0)
			if ataque is not None and lado == -1:
				ang = ataque
			ombro = (sx, 26.5, 0)
			self.ossos[lado] = (ombro, ang)
			braco = round_cone(ombro, (sx * 1.18, 18.6, 0.5), 2.1, 1.75)
			mao = sphere((sx * 1.21, 17.2, 0.7), 1.95)
			b.add("braco", transformed(braco, pivot=ombro, rot_x=ang, offset=up), roupa.get("braco", roupa["tronco"]), "tronco")
			b.add("mao", transformed(mao, pivot=ombro, rot_x=ang, offset=up), roupa.get("mao", pele), "mao")

		# pernas e botas
		for lado, sx in ((1, 2.5), (-1, -2.5)):
			ang = balanco * lado
			quadril = (sx, 13.5, 0)
			perna = round_cone(quadril, (sx * 1.04, 4.5, 0), 2.45, 2.05)
			bota = union(round_cone((sx * 1.04, 5.6, 0), (sx * 1.04, 1.7, 0.4), 2.3, 2.2),
				ellipsoid((sx * 1.04, 1.7, 1.3), (2.2, 1.7, 3.0)))
			off = (0, bob * 0.5, 0)
			if not roupa.get("manto_longo"):
				b.add("perna", transformed(perna, pivot=quadril, rot_x=ang, offset=off), roupa.get("perna", "calca"), "perna")
			b.add("bota", transformed(bota, pivot=quadril, rot_x=ang, offset=off), roupa.get("bota", "couro"), "bota")

	def mao(self, lado: int):
		"""Ponto da mão (antes do giro do braço)."""
		sx = 6.2 * lado
		return (sx * 1.21, 17.2, 0.7)

	def na_mao(self, lado: int, f):
		"""Prende uma forma ao braço `lado`: ela acompanha o balanço e o ataque."""
		ombro, ang = self.ossos[lado]
		return transformed(f, pivot=ombro, rot_x=ang, offset=self.up)


def _capa(c: Corpo, mat: str, longa: bool = False):
	baixo = 6.0 if longa else 11.0
	cy = (29.0 + baixo) / 2
	ry = (29.0 - baixo) / 2 + 0.8
	capa = intersect(ellipsoid((0, cy, -0.6), (7.4, ry, 5.4)), halfspace((0, 0, -1), -0.8), halfspace((0, -1, 0), -29.0))
	capa = subtract(capa, ellipsoid((0, cy, -0.6), (6.6, ry - 0.8, 4.6)))
	c.b.add("capa", c.T(capa), mat, "capa")
	c.b.add("gola", c.T(ellipsoid((0, 28.0, -0.6), (6.9, 2.0, 5.2))), mat, "capa")


def _cajado(c: Corpo, lado: int, topo_mat: str, topo: str = "orbe", alto: float = 31.0):
	"""Cajado vertical na mão; o topo pode ser orbe, folha ou gancho."""
	mx, my, mz = c.mao(lado)
	haste = round_cone((mx, 2.0, mz + 0.4), (mx, alto, mz + 0.4), 0.85, 0.85)
	c.b.add("cajado", c.na_mao(lado, haste), "madeira", "cajado")
	if topo == "orbe":
		c.b.add("orbe", c.na_mao(lado, sphere((mx, alto + 2.2, mz + 0.4), 2.3)), topo_mat, "orbe", vies=0.25)
		garra = union(round_cone((mx - 1.6, alto - 0.5, mz + 0.4), (mx - 1.9, alto + 2.6, mz + 0.4), 0.55, 0.4),
			round_cone((mx + 1.6, alto - 0.5, mz + 0.4), (mx + 1.9, alto + 2.6, mz + 0.4), 0.55, 0.4))
		c.b.add("garra", c.na_mao(lado, garra), "madeira", "cajado")
	elif topo == "folha":
		folhas = union(ellipsoid((mx - 1.6, alto + 1.6, mz + 0.4), (1.5, 2.4, 0.9)), ellipsoid((mx + 1.6, alto + 1.6, mz + 0.4), (1.5, 2.4, 0.9)),
			ellipsoid((mx, alto + 3.0, mz + 0.4), (1.3, 2.4, 0.9)))
		c.b.add("folhas", c.na_mao(lado, folhas), topo_mat, "folhas", vies=0.1)
		c.b.add("joia", c.na_mao(lado, sphere((mx, alto + 0.6, mz + 1.0), 1.1)), "ouro", "joia", vies=0.2)


def vagante(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "tunica", "braco": "camisa", "cinto": "couro"}, ataque)
	_capa(c, "capa")
	# alça da bolsa cruzando o peito e a bolsa no quadril
	alca = union(round_cone((4.6, 27.2, 2.6), (0.0, 21.8, 4.55), 0.75, 0.75),
		round_cone((0.0, 21.8, 4.55), (-5.2, 16.4, 3.0), 0.75, 0.75))
	b.add("alca", c.T(alca), "couro", "alca")
	b.add("bolsa", c.T(box((-6.6, 15.2, 1.6), (1.5, 2.1, 2.3), 0.8)), "couro", "bolsa")
	# porrete simples na mão direita
	mx, my, mz = c.mao(-1)
	b.add("porrete", c.na_mao(-1, round_cone((mx, my, mz + 0.8), (mx, my - 0.5, mz + 8.0), 0.8, 1.3)), "madeira", "arma")
	return b


def guerreiro(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "calca", "braco": "calca", "cinto": "couro", "cabelo": True,
		"mao": "couro", "bota": "metal", "braco_fator": {1: 0.3}}, ataque)
	_capa(c, "capa_vermelha", longa=False)
	# couraça sobre o tronco, com quilha no meio
	b.add("couraca", c.T(intersect(ellipsoid((0, 21.8, 0.2), (6.5, 7.0, 4.9)), halfspace((0, 1, 0), 17.2))), "metal", "couraca")
	b.add("quilha", c.T(round_cone((0, 27.0, 4.6), (0, 18.0, 5.0), 0.6, 0.6)), "metal", "couraca", vies=0.2)
	# ombreiras
	for sx in (6.4, -6.4):
		b.add("ombreira", c.T(intersect(ellipsoid((sx, 26.6, 0), (3.2, 2.6, 3.4)), halfspace((0, 1, 0), 24.8))), "metal", "ombreira")
	# elmo: cúpula de metal sobre o cabelo, com aba e protetor de nariz
	elmo = intersect(ellipsoid((0, 38.9, -0.4), (8.9, 8.5, 8.6)), halfspace((0, 1, -0.15), 38.6))
	b.add("elmo", c.T(elmo), "metal", "elmo")
	b.add("aba", c.T(intersect(ellipsoid((0, 39.0, -0.4), (9.3, 1.3, 9.0)), halfspace((0, 1, 0), 38.2))), "metal", "elmo", vies=-0.1)
	b.add("crista", c.T(intersect(ellipsoid((0, 46.2, -1.0), (0.9, 2.2, 7.0)), halfspace((0, 1, 0), 45.0))), "capa_vermelha", "crista")
	# espada na mão direita (apontando para a frente/baixo) e escudo redondo no braço esquerdo
	mx, my, mz = c.mao(-1)
	# espada erguida e inclinada para a frente: lê em todas as direções
	lamina = round_cone((mx - 1.0, my + 1.8, mz + 2.2), (mx - 3.4, my + 12.5, mz + 6.0), 0.85, 0.4)
	b.add("guarda", c.na_mao(-1, round_cone((mx - 0.6, my + 1.2, mz - 0.2), (mx - 1.2, my + 1.6, mz + 3.6), 0.65, 0.65)), "ouro", "guarda")
	b.add("lamina", c.na_mao(-1, lamina), "metal", "lamina", vies=0.15)
	ex, ey, ez = c.mao(1)
	escudo = intersect(ellipsoid((ex + 1.8, ey + 3.5, ez + 1.0), (1.2, 5.4, 5.4)), halfspace((1, 0, 0), ex + 0.9))
	b.add("escudo", c.na_mao(1, escudo), "capa_vermelha", "escudo")
	b.add("bossa", c.na_mao(1, sphere((ex + 3.0, ey + 3.5, ez + 1.0), 1.5)), "ouro", "escudo_b", vies=0.15)
	b.add("aro", c.na_mao(1, subtract(ellipsoid((ex + 1.9, ey + 3.5, ez + 1.0), (1.3, 5.8, 5.8)), ellipsoid((ex + 1.9, ey + 3.5, ez + 1.0), (2.0, 4.8, 4.8)))), "metal", "escudo_a")
	return b


def mago(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "braco": "manto",
		"bota": "couro", "braco_fator": {-1: 0.25}}, ataque)
	# chapéu pontudo com a ponta caída para trás
	b.add("aba_chapeu", c.T(ellipsoid((0, 41.8, -0.4), (11.0, 1.2, 10.4))), "manto", "chapeu", vies=-0.05)
	cone = union(round_cone((0, 41.6, -0.6), (0, 47.6, -2.6), 8.8, 4.4), round_cone((0, 47.6, -2.6), (0, 49.6, -7.4), 4.4, 0.8))
	b.add("chapeu", c.T(cone), "manto", "chapeu")
	b.add("faixa", c.T(intersect(round_cone((0, 41.6, -0.6), (0, 47.6, -2.6), 9.1, 4.7), halfspace((0, 1, 0), 42.4), halfspace((0, -1, 0), -43.8))), "ouro", "faixa")
	b.add("gola", c.T(ellipsoid((0, 28.4, 0.0), (6.6, 1.8, 4.9))), "ouro", "gola")
	_cajado(c, -1, "orbe", "orbe", 30.0)
	return b


def arqueiro(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "couro", "braco": "capuz_verde", "cinto": "couro", "perna": "calca",
		"cabelo": False, "braco_fator": {1: 0.4}}, ataque)
	# capuz: casca sobre a cabeça, aberta no rosto, com bico atrás
	capuz = intersect(ellipsoid((0, 38.4, -0.8), (9.0, 8.7, 8.8)), halfspace((0, 1, -0.25), 30.0))
	capuz = subtract(capuz, box((0, 34.6, 8.0), (6.4, 5.6, 4.4)))
	b.add("capuz", c.T(capuz), "capuz_verde", "capuz")
	b.add("bico", c.T(round_cone((0, 42.0, -6.5), (0, 37.5, -10.5), 3.0, 0.8)), "capuz_verde", "capuz")
	b.add("franja", c.T(union(ellipsoid((-2.2, 39.6, 6.6), (2.6, 1.6, 1.6)), ellipsoid((2.4, 39.8, 6.5), (2.4, 1.6, 1.6)))), "cabelo", "cabelo")
	b.add("capinha", c.T(intersect(ellipsoid((0, 25.5, -0.4), (8.0, 4.6, 5.6)), halfspace((0, 1, 0), 22.5))), "capuz_verde", "capuz")
	# aljava nas costas com penas das flechas
	aljava = round_cone((-3.0, 15.0, -5.2), (3.2, 29.0, -5.6), 1.9, 2.2)
	b.add("aljava", c.T(aljava), "couro", "aljava")
	for dx in (-0.8, 0.8):
		b.add("pena", c.T(round_cone((3.4 + dx, 29.5, -5.6), (4.2 + dx, 32.6, -5.8), 0.7, 0.5)), "branco", "pena")
	# arco na mão esquerda: arco de círculo em segmentos
	ex, ey, ez = c.mao(1)
	pts = []
	for k in range(7):
		t = -1.0 + k / 3.0
		pts.append((ex + 0.4, ey + t * 9.0, ez + 1.2 + (1 - t * t) * 3.2))
	arco = union(*(round_cone(pts[i], pts[i + 1], 0.75, 0.75) for i in range(6)))
	b.add("arco", c.na_mao(1, arco), "madeira", "arco")
	b.add("corda", c.na_mao(1, round_cone(pts[0], pts[-1], 0.3, 0.3)), "branco", "corda")
	return b


def curador(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "branco", "manto_longo": True, "cinto": "ouro", "braco": "branco",
		"cabelo_mat": "loiro", "bota": "couro", "braco_fator": {-1: 0.25}}, ataque)
	b.add("estola", c.T(union(round_cone((2.6, 27.5, 3.8), (2.4, 9.0, 6.3), 1.1, 1.1), round_cone((-2.6, 27.5, 3.8), (-2.4, 9.0, 6.3), 1.1, 1.1))), "ouro", "estola")
	b.add("tiara", c.T(intersect(ellipsoid((0, 40.6, -0.3), (8.9, 0.9, 8.6)), halfspace((0, 1, 0), 40.0))), "ouro", "tiara", vies=0.1)
	_cajado(c, -1, "folha", "folha", 29.0)
	return b


def invocador(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "roxo", "manto_longo": True, "cinto": "ouro", "braco": "roxo",
		"cabelo": False, "braco_fator": {1: 0.2}, "braco_base": {1: -35.0}}, ataque)
	capuz = intersect(ellipsoid((0, 38.6, -0.8), (9.2, 8.9, 9.0)), halfspace((0, 1, -0.25), 29.0))
	capuz = subtract(capuz, box((0, 34.4, 8.2), (6.2, 5.4, 4.4)))
	b.add("capuz", c.T(capuz), "roxo", "capuz")
	b.add("sombra_rosto", c.T(intersect(ellipsoid((0, 37.8, 0.2), (8.2, 8.0, 7.9)), halfspace((0, 1, 0), 39.2))), "cabelo", "cabelo")
	b.add("bico", c.T(round_cone((0, 42.0, -6.5), (0, 36.0, -11.0), 3.2, 0.8)), "roxo", "capuz")
	# livro na mão esquerda e orbe flutuando acima dele
	ex, ey, ez = c.mao(1)
	b.add("livro", c.na_mao(1, box((ex + 0.2, ey + 0.6, ez + 2.6), (2.4, 0.9, 2.8), 0.3)), "capa_vermelha", "livro")
	b.add("paginas", c.na_mao(1, box((ex + 0.2, ey + 1.5, ez + 2.6), (2.1, 0.3, 2.5), 0.1)), "branco", "paginas")
	b.add("orbe", c.T(sphere((ex + 2.4, ey + 13.0 + bob * 0.8, ez + 3.0), 2.7)), "orbe_roxo", "orbe", vies=0.3)
	return b


def mestre_de_classes(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "braco": "manto",
		"cabelo_mat": "grisalho", "braco_fator": {-1: 0.2}}, ataque)
	barba = union(ellipsoid((0, 30.8, 5.6), (4.6, 4.6, 2.6)), round_cone((0, 31.0, 5.8), (0, 24.0, 6.0), 3.2, 1.0))
	b.add("barba", c.T(barba), "grisalho", "barba", vies=0.1)
	b.add("bigode", c.T(union(ellipsoid((-1.7, 33.4, 7.3), (2.0, 0.9, 1.0)), ellipsoid((1.7, 33.4, 7.3), (2.0, 0.9, 1.0)))), "grisalho", "barba")
	b.add("aba_chapeu", c.T(ellipsoid((0, 41.8, -0.4), (10.6, 1.1, 10.0))), "manto", "chapeu", vies=-0.05)
	cone = union(round_cone((0, 41.6, -0.6), (0, 47.2, -2.4), 8.6, 4.2), round_cone((0, 47.2, -2.4), (0, 49.2, -6.8), 4.2, 0.8))
	b.add("chapeu", c.T(cone), "manto", "chapeu")
	b.add("estrela", c.T(sphere((2.6, 45.0, 4.4), 1.0)), "ouro", "estrela", vies=0.2)
	_cajado(c, -1, "ouro", "orbe", 30.0)
	return b


def ferreiro(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "camisa", "braco": "pele", "cinto": "couro", "cabelo": False,
		"braco_fator": {-1: 0.4}}, ataque)
	b.add("barba", c.T(union(ellipsoid((0, 31.6, 5.2), (4.8, 3.8, 2.6)), ellipsoid((0, 34.0, 6.6), (3.6, 1.0, 1.0)))), "cabelo", "barba")
	b.add("sobrancelha", c.T(ellipsoid((0, 38.4, 6.7), (4.2, 0.6, 0.8))), "cabelo", "barba")
	b.add("avental", c.T(intersect(ellipsoid((0, 19.5, 0.6), (6.3, 9.0, 4.6)), halfspace((0, 0, 1), 1.2), halfspace((0, -1, 0), -26.5))), "avental", "avental")
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 1.0, mz + 0.4), (mx, my + 6.0, mz + 1.4), 0.6, 0.6)), "madeira", "martelo")
	b.add("cabeca_martelo", c.na_mao(-1, box((mx, my + 6.6, mz + 1.4), (1.2, 1.4, 2.6), 0.3)), "metal", "martelo")
	return b


def camponesa(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "vestido", "braco": "camisa", "manto_longo": True, "cinto": "lenco",
		"cabelo_mat": "cabelo", "braco_fator": {1: 0.2}, "braco_base": {1: -40.0}}, ataque)
	lenco = intersect(ellipsoid((0, 39.4, -0.6), (9.0, 8.4, 8.6)), halfspace((0, 1, -0.2), 37.0))
	b.add("lenco", c.T(lenco), "lenco", "lenco")
	b.add("no", c.T(sphere((0, 35.2, -8.2), 1.6)), "lenco", "lenco")
	ex, ey, ez = c.mao(1)
	cesta = subtract(round_cone((ex + 0.6, ey - 1.5, ez + 3.8), (ex + 0.6, ey + 1.8, ez + 3.8), 2.8, 3.4), round_cone((ex + 0.6, ey, ez + 3.8), (ex + 0.6, ey + 2.5, ez + 3.8), 2.2, 2.8))
	b.add("cesta", c.na_mao(1, cesta), "madeira", "cesta", textura=lambda P: np.where((P[:, 1] * 2).astype(int) % 2 == 0, -0.12, 0.0))
	b.add("macas", c.na_mao(1, union(sphere((ex, ey + 1.6, ez + 3.6), 1.2), sphere((ex + 1.4, ey + 1.7, ez + 4.4), 1.2))), "maca", "macas", vies=0.1)
	return b


def mercador(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "tunica_mercador", "braco": "tunica_mercador", "cinto": "couro",
		"cabelo_mat": "cabelo"}, ataque)
	b.add("barriga", c.T(ellipsoid((0, 19.5, 1.6), (6.4, 6.0, 4.6))), "tunica_mercador", "tronco")
	b.add("aba", c.T(ellipsoid((0, 42.0, -0.4), (9.6, 1.1, 9.2))), "capa_vermelha", "chapeu")
	b.add("copa", c.T(round_cone((0, 42.0, -0.4), (0, 45.2, -0.6), 6.4, 5.6)), "capa_vermelha", "chapeu")
	b.add("pena", c.T(round_cone((4.6, 44.0, -2.0), (7.4, 48.0, -5.0), 0.9, 0.4)), "branco", "pena")
	b.add("bigode", c.T(union(ellipsoid((-1.8, 33.4, 7.3), (2.2, 0.9, 1.0)), ellipsoid((1.8, 33.4, 7.3), (2.2, 0.9, 1.0)))), "cabelo", "bigode")
	b.add("bolsa_moedas", c.T(sphere((5.6, 15.4, 3.2), 1.9)), "couro", "bolsa")
	return b


def guarda(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	c = Corpo(b, balanco, bob, {"tronco": "capa_vermelha", "braco": "calca", "cinto": "couro", "mao": "couro",
		"bota": "metal", "braco_fator": {-1: 0.15}}, ataque)
	b.add("cota", c.T(intersect(ellipsoid((0, 21.8, 0.1), (6.4, 7.6, 4.8)), halfspace((0, 1, 0), 19.0))), "metal", "cota",
		textura=lambda P: np.where(((P[:, 0] + P[:, 1]) * 1.2).astype(int) % 2 == 0, -0.1, 0.0))
	b.add("tabardo", c.T(intersect(box((0, 18.0, 4.0), (2.6, 8.0, 1.2), 0.4), halfspace((0, 0, 1), 3.0))), "capa_vermelha", "tabardo")
	elmo = intersect(ellipsoid((0, 39.2, -0.3), (8.8, 8.6, 8.6)), halfspace((0, 1, 0), 38.0))
	b.add("elmo", c.T(elmo), "metal", "elmo")
	b.add("aba", c.T(intersect(ellipsoid((0, 38.4, -0.3), (10.6, 1.0, 10.2)), halfspace((0, 1, 0), 37.6))), "metal", "elmo", vies=-0.08)
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, 1.0, mz + 0.6), (mx, 44.0, mz + 0.6), 0.95, 0.95)), "madeira", "lanca")
	b.add("ponta", c.na_mao(-1, round_cone((mx, 44.0, mz + 0.6), (mx, 49.0, mz + 0.6), 1.3, 0.2)), "metal", "lanca", vies=0.15)
	return b


def crianca(balanco: float = 0.0, bob: float = 0.0, ataque: float | None = None) -> Boneco:
	b = Boneco()
	Corpo(b, balanco * 1.2, bob, {"tronco": "tunica_crianca", "braco": "tunica_crianca", "cinto": "couro",
		"cabelo_mat": "loiro"}, ataque)
	return b


crianca.escala = 0.66  # menor no mesmo frame


CLASSES = {
	"vagante": vagante, "guerreiro": guerreiro, "mago": mago, "arqueiro": arqueiro,
	"curador": curador, "invocador": invocador,
}
NPCS = {"mestre_de_classes": mestre_de_classes}
# aldeões: só andar_<dir> (o frame 0 é o parado)
ALDEOES = {
	"aldeao_ferreiro": ferreiro, "aldeao_camponesa": camponesa, "aldeao_mercador": mercador,
	"aldeao_guarda": guarda, "aldeao_crianca": crianca,
}


def frames(classe: str):
	"""Lista de (tag, [(Render, Boneco), ...]) com andar_<dir> e atacar_<dir>."""
	fab = CLASSES.get(classe) or NPCS.get(classe) or ALDEOES[classe]
	escala = ESCALA * getattr(fab, "escala", 1.0)
	saida = []
	for prefixo, poses in (("andar", [(bal, bob, None) for bal, bob in ANDAR]), ("atacar", ATACAR)):
		if classe not in CLASSES and prefixo == "atacar":
			continue
		for nome, ang in R.DIRECOES:
			quadros = []
			for bal, bob, at in poses:
				b = fab(bal, bob, at)
				quadros.append((R.render(b, ang, W, H, BASE_Y, escala=escala, elevacao=ELEV), b))
			saida.append((f"{prefixo}_{nome}", quadros))
	return saida
