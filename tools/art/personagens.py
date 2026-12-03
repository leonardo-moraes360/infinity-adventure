"""Personagens em 96 px (frame 64×96, 64 px por tile), em camadas.

Visual híbrido (docs/design/sistemas-de-personagem.md, D1/D2):
- corpo: corpo-base por sexo (m/f) + roupa/armadura da classe;
- cabeca: cabelo ou elmo/chapéu/capuz;
- arma: arma e escudo/aljava, nomeada pelo tipo de arma.
Cada camada é renderizada junto do corpo (para a oclusão) e recortada: nas direções de
costas a arma já sai escondida onde o corpo fica na frente, então o jogo só empilha
corpo, arma e cabeça. NPCs (Mestre, aldeões) saem numa sheet única.

Rampas remapeáveis por shader (tier e customização): metal e capa_vermelha (armadura),
pele e cabelo (customização).

Parâmetros: chibi estilizado, ~3 cabeças, cabeça ~32 px · 8 direções · luz alto-esquerda ·
rampas de 7 tons (paleta.rampas_hd) · contorno completo · rosto pintado na superfície
(íris, brilho, sobrancelha, boca; cílios e lábios na versão f).
"""
from __future__ import annotations

import numpy as np

import rig3d as R
from rig3d import Boneco, box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union

W, H, BASE_Y = 64, 96, 89
ESCALA = 1.78
ELEV = 16.0
LIMIARES = (0.90, 0.80, 0.66, 0.50, 0.37, 0.24)
BORDA = 4.0
TOM_BORDA = 4

# poses: (balanço das pernas, sobe-desce, ângulo do braço direito no ataque)
ANDAR = [(0.0, 0, None), (26.0, 0, None), (0.0, 1, None), (-26.0, 0, None)]
ATACAR = [(0.0, 0, 120.0), (-14.0, 0, -75.0), (-8.0, 0, -45.0), (0.0, 0, -10.0)]


# ---------------------------------------------------------------------------
# Texturas e pinturas de superfície
# ---------------------------------------------------------------------------

def _rosto(sexo: str, up):
	off = np.array(up, float)

	def f(P):
		P = P - off
		x, y = np.abs(P[:, 0]), P[:, 1]
		m = np.full(len(P), "", dtype=object)
		frente = P[:, 2] > 2.0

		def el(cx, cy, rx, ry):
			return frente & (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1)
		m[el(4.9, 33.9, 1.5, 0.9)] = "bochecha"
		m[el(3.0, 36.0, 1.6, 1.9)] = "olho_branco"
		m[el(2.85, 35.9, 1.15, 1.75)] = "iris"
		m[el(2.85, 36.2, 0.75, 1.35)] = "olho"
		m[frente & (np.abs(x - 3.0) < 1.8) & (np.abs(y - 37.8) < 0.35)] = "olho"
		if sexo == "f":
			m[frente & (np.abs(x - 4.7) < 0.5) & (np.abs(y - 37.5 - (x - 4.2) * 0.6) < 0.4)] = "olho"  # cílios
			m[frente & (x < 1.2) & (np.abs(y - 32.4 - x * 0.25) < 0.42)] = "labio"
			m[frente & (np.abs(x - 3.1) < 1.6) & (np.abs(y - 39.3 + np.abs(x - 2.8) * 0.2) < 0.25)] = "sobrancelha"
		else:
			m[frente & (x < 1.3) & (np.abs(y - 32.4 - x * 0.25) < 0.36)] = "boca"
			m[frente & (np.abs(x - 3.1) < 1.8) & (np.abs(y - 39.1 + np.abs(x - 2.8) * 0.18) < 0.38)] = "sobrancelha"
		m[frente & (np.abs(P[:, 0] - np.sign(P[:, 0]) * 2.85 + 0.45) < 0.35) & (np.abs(y - 36.9) < 0.35)] = "olho_branco"
		return m
	return f


def _dobras(P):
	ang = np.arctan2(P[:, 0], P[:, 2])
	y = P[:, 1]
	s = np.sin(ang * 7 + np.sin(y * 0.5) * 0.9)
	forca = np.clip(np.abs(y - 16.5) / 5, 0.35, 1.0) * np.where(y > 23, 0.5, 1.0)
	return np.where(s > 0.65, 0.07, np.where(s < -0.6, -0.12, 0.0)) * forca


def _fios(P):
	ang = np.arctan2(P[:, 0], P[:, 2] + 0.7)
	s = np.sin(ang * 15 + P[:, 1] * 0.35)
	return np.where(s > 0.72, 0.09, np.where(s < -0.7, -0.10, 0.0))


def _la(P):
	s = np.sin(P[:, 1] * 2.2 + np.sin(P[:, 0] * 1.1) * 0.8)
	return np.where(s < -0.75, -0.07, 0.0)


def _anel(P):
	"""Elos de cota de malha."""
	return np.where(((P[:, 0] * 1.3 + P[:, 1] * 1.3).astype(int) % 2 == 0), -0.08, 0.0)


def _faixa(passo, forca):
	def f(P):
		return np.where((P[:, 1] / passo).astype(int) % 2 == 0, -forca, 0.0)
	return f


# ---------------------------------------------------------------------------
# Corpo-base
# ---------------------------------------------------------------------------

class Corpo:
	"""Corpo por sexo com roupa trocável; guarda os ossos dos braços para prender armas."""

	def __init__(self, b: Boneco, sexo: str, pose, roupa: dict):
		balanco, bob, ataque = pose
		self.b, self.sexo = b, sexo
		self.up = up = (0, bob, 0)
		self.T = T = lambda f, **kw: transformed(f, offset=up, **kw)
		f = sexo == "f"
		pele = roupa.get("pele", "pele")
		rosto = _rosto(sexo, up)
		b.camada_atual = "corpo"
		b.add("cabeca", T(ellipsoid((0, 38.0, 0), (7.9, 7.6, 7.5))), pele, "pele", vies=0.10, pintura=rosto)
		b.add("queixo", T(ellipsoid((0, 33.6, 0.9), (5.6 if f else 5.9, 3.9, 5.9))), pele, "pele", vies=0.10, pintura=rosto)
		for s in (1, -1):
			b.add("orelha", T(ellipsoid((s * 7.9, 35.8, -0.2), (1.0, 1.8, 1.3))), pele, "pele")
		b.add("nariz", T(ellipsoid((0, 34.4, 7.0), (0.7 if f else 0.75, 0.75, 0.85))), pele, "nariz", vies=0.14)
		b.add("pescoco", T(round_cone((0, 27, 0), (0, 31, 0), 2.3 if f else 2.6, 2.3 if f else 2.6)), pele, "pele")
		ombro_x = 5.6 if f else 6.2
		self.ombro_x = ombro_x
		tex = roupa.get("tex_tronco", _dobras)
		b.add("tronco", T(ellipsoid((0, 21.5, 0), (5.3 if f else 5.9, 7.5, 4.2))), roupa["tronco"], "tronco", textura=tex)
		if f:
			b.add("busto", T(ellipsoid((0, 22.8, 2.4), (4.4, 2.6, 2.6))), roupa["tronco"], "tronco", textura=tex)
		if roupa.get("manto_longo"):
			b.add("saia", T(round_cone((0, 18.0, 0), (0, 2.2, 0.3), 5.2, 7.6 if f else 7.2)), roupa.get("saia", roupa["tronco"]), "tronco", textura=_dobras)
		else:
			b.add("saia", T(round_cone((0, 17.5, 0), (0, 13.2 if f else 13.4, 0), 4.9, 6.3 if f else 5.7)), roupa.get("saia", roupa["tronco"]), "tronco", textura=_dobras)
		cinto = roupa.get("cinto", "couro")
		if cinto:
			b.add("cinto", T(intersect(ellipsoid((0, 16.4, 0), (5.9, 4.0, 5.9)), halfspace((0, 0, 1), -4.5), halfspace((0, 1, 0), 15.5), halfspace((0, -1, 0), -17.3))), cinto, "cinto")
			if roupa.get("fivela", True):
				b.add("fivela", T(subtract(box((0.6, 16.4, 5.4), (1.5, 1.3, 0.9), 0.2), box((0.6, 16.4, 6.2), (0.7, 0.5, 0.9)))), "ouro", "fivela", vies=0.1)
		self.ossos = {}
		fator = roupa.get("braco_fator", {})
		base = roupa.get("braco_base", {})
		for lado in (1, -1):
			sx = ombro_x * lado
			ang = -balanco * 0.8 * lado * fator.get(lado, 1.0) + base.get(lado, 0.0)
			if ataque is not None and lado == -1:
				ang = ataque
			ombro = (sx, 26.3, 0)
			self.ossos[lado] = (ombro, ang)
			A = lambda g, o=ombro, a=ang: transformed(g, pivot=o, rot_x=a, offset=up)
			k = sx * 1.18
			larga = 2.4 if roupa.get("manga_larga") else 2.0
			b.add("manga", A(union(round_cone(ombro, (sx * 1.1, 22.4, 0), 2.3, 2.0), round_cone((sx * 1.1, 22.4, 0), (k, 19.2, 0.6), 2.0, larga))), roupa.get("braco", roupa["tronco"]), "manga", textura=_la)
			b.add("punho", A(round_cone((k, 18.9, 0.6), (k, 18.2, 0.65), 1.95, 1.9)), roupa.get("punho", "couro"), "punho")
			s = np.sign(sx)
			mao = [ellipsoid((k, 16.8, 0.8), (1.25, 1.5, 1.6))]
			for i in range(4):
				mao.append(round_cone((k + s * 0.1, 15.9, -0.4 + i * 0.8), (k - s * 0.25, 14.2 + (i == 0) * 0.4, -0.2 + i * 0.75), 0.48, 0.42))
			mao.append(round_cone((k - s * 0.6, 17.0, 2.0), (k - s * 1.2, 15.4, 2.7), 0.6, 0.45))
			b.add("mao", A(union(*mao)), roupa.get("mao", pele), "mao", vies=0.05)
		for lado in (1, -1):
			sx = (2.8 if f else 2.6) * lado
			ang = balanco * lado
			quadril = (sx, 13.5, 0)
			off = (0, bob * 0.5, 0)
			L = lambda g, q=quadril, a=ang: transformed(g, pivot=q, rot_x=a, offset=off)
			if not roupa.get("manto_longo"):
				b.add("perna", L(round_cone(quadril, (sx, 5.5, 0), 2.3 if f else 2.4, 1.85 if f else 1.95)), roupa.get("perna", "calca"), "perna", textura=_la)
			bota = roupa.get("bota", "couro")
			b.add("bota", L(union(round_cone((sx, 5.6, 0), (sx, 2.0, 0.2), 2.15, 1.95), ellipsoid((sx, 1.8, 1.4), (2.0, 1.6, 3.0)))), bota, "bota")
			b.add("cano", L(round_cone((sx, 6.4, 0), (sx, 5.8, 0), 2.5, 2.6)), roupa.get("cano", bota), "cano")
			b.add("sola", L(intersect(ellipsoid((sx, 1.2, 1.4), (2.3, 1.4, 3.3)), halfspace((0, -1, 0), -0.8))), "casca", "sola", vies=-0.15)

	def mao(self, lado: int):
		sx = self.ombro_x * lado
		return (sx * 1.18, 16.6, 0.9)

	def na_mao(self, lado: int, f):
		ombro, ang = self.ossos[lado]
		return transformed(f, pivot=ombro, rot_x=ang, offset=self.up)


def _capa(c: Corpo, mat: str, longa: bool = False):
	baixo = 6.0 if longa else 10.0
	cy = (29.0 + baixo) / 2
	ry = (29.0 - baixo) / 2 + 0.8
	capa = intersect(ellipsoid((0, cy, -0.6), (7.4, ry, 5.6)), halfspace((0, 0, -1), -0.8), halfspace((0, -1, 0), -29.0))
	capa = subtract(capa, ellipsoid((0, cy, -0.6), (6.6, ry - 0.8, 4.8)))
	c.b.add("capa", c.T(capa), mat, "capa", textura=lambda P: _dobras(P) * 1.3)
	gola = union(round_cone((-4.6, 28.2, 1.6), (0.0, 26.8, 4.3), 1.5, 1.2), round_cone((4.6, 28.2, 1.6), (0.0, 26.8, 4.3), 1.5, 1.2),
		ellipsoid((0, 28.2, -1.6), (6.4, 1.9, 4.6)), ellipsoid((0, 26.4, -5.2), (4.2, 2.8, 1.8)))
	c.b.add("gola", c.T(gola), mat, "gola", textura=_la)
	c.b.add("broche", c.T(sphere((0, 26.8, 5.5), 0.95)), "ouro", "broche", vies=0.15)


# ---------------------------------------------------------------------------
# Roupas das classes (camada corpo)
# ---------------------------------------------------------------------------

def roupa_vagante(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "tunica", "braco": "camisa", "cano": "capa"})
	_capa(c, "capa")
	alca = union(round_cone((4.4, 26.6, 3.0), (0.0, 21.4, 4.6), 0.6, 0.6), round_cone((0.0, 21.4, 4.6), (-5.4, 16.4, 3.0), 0.6, 0.6))
	b.add("alca", c.T(alca), "couro", "alca")
	b.add("bolsa", c.T(box((-6.5, 14.2, 2.0), (1.5, 2.3, 2.4), 0.7)), "couro", "bolsa")
	b.add("aba_bolsa", c.T(box((-6.8, 15.6, 2.1), (1.6, 1.2, 2.6), 0.6)), "avental", "bolsa_aba")
	b.add("botao", c.T(sphere((-8.4, 14.6, 2.2), 0.5)), "ouro", "botao", vies=0.1)
	return c


def roupa_guerreiro(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "calca", "braco": "calca", "mao": "couro", "bota": "metal",
		"cano": "metal", "braco_fator": {1: 0.3}})
	_capa(c, "capa_vermelha")
	b.add("couraca", c.T(intersect(ellipsoid((0, 21.8, 0.2), (6.4 if sexo == "m" else 5.8, 7.0, 4.9)), halfspace((0, 1, 0), 17.4))), "metal", "couraca")
	b.add("quilha", c.T(round_cone((0, 27.0, 4.6), (0, 18.2, 5.0), 0.6, 0.6)), "metal", "couraca", vies=0.2)
	b.add("faixa", c.T(intersect(ellipsoid((0, 18.0, 0.2), (6.6, 1.2, 5.1)), halfspace((0, 1, 0), 17.0))), "metal", "faixa", vies=-0.1)
	for s in (1, -1):
		sx = c.ombro_x * s
		ombreira = union(*(intersect(ellipsoid((sx * (1.04 + 0.04 * i), 26.8 - i * 1.4, 0), (3.2 - i * 0.2, 2.4, 3.4 - i * 0.2)), halfspace((0, 1, 0), 25.3 - i * 1.4)) for i in range(3)))
		b.add("ombreira", c.T(ombreira), "metal", "ombreira", textura=_faixa(1.4, 0.1))
	b.add("saiote", c.T(intersect(round_cone((0, 17.0, 0), (0, 12.6, 0), 5.6, 6.4), halfspace((0, -1, 0), -17.0))), "metal", "saiote", textura=_anel)
	return c


def _barra_manto(sexo):
	"""Faixa na barra do manto longo: a mesma forma da saia, um pouco por fora."""
	return round_cone((0, 18.0, 0), (0, 2.2, 0.3), 5.35, (7.6 if sexo == "f" else 7.2) + 0.2)


def roupa_mago(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "fivela": False,
		"braco": "manto", "manga_larga": True, "braco_fator": {-1: 0.25}})
	b.add("gola", c.T(ellipsoid((0, 28.4, 0.0), (6.4, 1.8, 4.9))), "ouro", "gola")
	b.add("barra", c.T(intersect(_barra_manto(sexo), halfspace((0, -1, 0), -3.6))), "ouro", "barra")
	return c


def roupa_arqueiro(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "couro", "braco": "capuz_verde", "perna": "calca", "braco_fator": {1: 0.4}})
	b.add("capinha", c.T(intersect(ellipsoid((0, 25.5, -0.4), (8.0, 4.6, 5.6)), halfspace((0, 1, 0), 22.5))), "capuz_verde", "capinha", textura=_la)
	b.add("laco", c.T(union(round_cone((-3.0, 21.5, 4.2), (3.0, 21.5, 4.2), 0.4, 0.4), round_cone((-2.8, 19.0, 4.4), (2.8, 19.0, 4.4), 0.4, 0.4))), "lenco", "laco")
	return c


def roupa_curador(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "branco", "manto_longo": True, "cinto": "ouro", "fivela": False,
		"braco": "branco", "manga_larga": True, "braco_fator": {-1: 0.25}})
	b.add("estola", c.T(union(round_cone((2.6, 27.5, 3.8), (2.4, 9.0, 6.3), 1.1, 1.1), round_cone((-2.6, 27.5, 3.8), (-2.4, 9.0, 6.3), 1.1, 1.1))), "ouro", "estola")
	b.add("simbolo", c.T(sphere((0, 22.0, 4.7), 0.9)), "folha", "simbolo", vies=0.1)
	return c


def roupa_invocador(b, sexo, pose):
	c = Corpo(b, sexo, pose, {"tronco": "roxo", "manto_longo": True, "cinto": "ouro", "fivela": False,
		"braco": "roxo", "manga_larga": True, "braco_fator": {1: 0.2}, "braco_base": {1: -35.0}})
	b.add("runas", c.T(intersect(_barra_manto(sexo), halfspace((0, -1, 0), -3.8))), "orbe_roxo", "runas", vies=0.05,
		textura=lambda P: np.where((np.arctan2(P[:, 0], P[:, 2]) * 4).astype(int) % 2 == 0, -0.2, 0.0))
	return c


# ---------------------------------------------------------------------------
# Cabeças (camada cabeca)
# ---------------------------------------------------------------------------

def _casca_cabelo():
	casca = intersect(ellipsoid((0, 39.0, -0.8), (8.6, 8.0, 8.3)), halfspace((0, 1, -0.6), 35.2))
	return subtract(casca, box((0, 34.4, 7.8), (9.5, 5.2, 4.4)))


def cabeca_cabelo_curto(c: Corpo, mat="cabelo"):
	b = c.b
	b.camada_atual = "cabeca"
	b.add("cabelo", c.T(_casca_cabelo()), mat, "cabelo", textura=_fios)
	mechas = []
	for x0, x1, y1 in ((-2.5, -6.4, 37.6), (-1.5, -3.6, 39.0), (0.0, -0.6, 39.6), (1.6, 2.6, 38.8), (3.2, 5.6, 38.2), (4.6, 7.6, 36.8)):
		mechas.append(round_cone((x0, 43.4, 3.6), (x1, y1 + 1.4, 7.9 - abs(x1) * 0.45), 2.0, 0.55))
	for a in range(-3, 4):
		x, z = np.sin(a * 0.42) * 7.6, -np.cos(a * 0.42) * 7.6
		mechas.append(round_cone((x, 35.5, z), (x * 1.02, 31.2 + (a % 2) * 0.9, z * 0.98), 1.9, 0.5))
	mechas.append(round_cone((1.0, 45.5, -1.5), (3.6, 48.2, -3.0), 1.5, 0.4))
	b.add("mechas", c.T(union(*mechas)), mat, "cabelo", textura=_fios)


def cabeca_cabelo_longo(c: Corpo, mat="cabelo"):
	b = c.b
	b.camada_atual = "cabeca"
	b.add("cabelo", c.T(_casca_cabelo()), mat, "cabelo", textura=_fios)
	franja = [round_cone((x0, 43.0, 4.0), (x1, 38.6, 7.6 - abs(x1) * 0.4), 2.2, 0.6) for x0, x1 in ((-3.0, -5.6), (-1.0, -2.2), (1.2, 1.0), (3.0, 4.6))]
	b.add("franja", c.T(union(*franja)), mat, "cabelo", textura=_fios)
	costas = [round_cone((np.sin(a * 0.45) * 7.4, 36.0, -np.cos(a * 0.45) * 7.2), (np.sin(a * 0.45) * 7.0, 22.5 + abs(a) * 0.6, -np.cos(a * 0.45) * 6.2 - 0.8), 2.4, 1.3) for a in range(-3, 4)]
	b.add("costas", c.T(union(*costas)), mat, "cabelo", textura=_fios)
	for s in (1, -1):
		b.add("lado", c.T(round_cone((s * 7.2, 36.0, 1.2), (s * 6.4, 25.0, 3.0), 1.9, 1.0)), mat, "cabelo", textura=_fios)
	b.add("laco", c.T(sphere((5.8, 41.5, -4.8), 1.3)), "vestido", "laco", vies=0.05)


def cabeca_elmo(c: Corpo):
	b = c.b
	b.camada_atual = "cabeca"
	elmo = intersect(ellipsoid((0, 38.9, -0.4), (8.9, 8.5, 8.6)), halfspace((0, 1, -0.15), 38.6))
	b.add("elmo", c.T(elmo), "metal", "elmo")
	b.add("aba", c.T(intersect(ellipsoid((0, 39.0, -0.4), (9.4, 1.4, 9.0)), halfspace((0, 1, 0), 38.0))), "metal", "elmo", vies=-0.1)
	b.add("rebites", c.T(union(*(sphere((np.sin(a) * 9.2, 39.2, np.cos(a) * 8.8), 0.45) for a in np.linspace(-2.6, 2.6, 9)))), "ouro", "rebite", vies=0.1)
	b.add("nasal", c.T(round_cone((0, 39.5, 8.4), (0, 35.4, 8.3), 0.7, 0.55)), "metal", "nasal", vies=0.1)
	b.add("crista", c.T(intersect(ellipsoid((0, 46.4, -1.0), (1.0, 2.6, 7.4)), halfspace((0, 1, 0), 45.0))), "capa_vermelha", "crista", textura=_faixa(0.8, 0.12))


def cabeca_chapeu_mago(c: Corpo, cabelo="cabelo"):
	cabeca_cabelo_curto(c, cabelo)
	b = c.b
	b.add("aba_chapeu", c.T(ellipsoid((0, 41.8, -0.4), (11.4, 1.3, 10.8))), "manto", "chapeu", vies=-0.05)
	cone = union(round_cone((0, 41.6, -0.6), (0, 47.6, -2.6), 9.0, 4.4), round_cone((0, 47.6, -2.6), (0, 50.0, -7.8), 4.4, 0.8))
	b.add("chapeu", c.T(cone), "manto", "chapeu", textura=_dobras)
	b.add("faixa_chapeu", c.T(intersect(round_cone((0, 41.6, -0.6), (0, 47.6, -2.6), 9.3, 4.7), halfspace((0, 1, 0), 42.4), halfspace((0, -1, 0), -44.0))), "ouro", "faixa")
	b.add("estrela", c.T(sphere((3.0, 45.0, 5.4), 0.95)), "ouro", "estrela", vies=0.2)


def _capuz(c: Corpo, mat):
	b = c.b
	b.camada_atual = "cabeca"
	capuz = intersect(ellipsoid((0, 38.6, -0.8), (9.2, 8.9, 9.0)), halfspace((0, 1, -0.25), 29.0))
	capuz = subtract(capuz, box((0, 34.4, 8.2), (6.2, 5.4, 4.4)))
	b.add("capuz", c.T(capuz), mat, "capuz", textura=_dobras)
	b.add("bico", c.T(round_cone((0, 42.0, -6.5), (0, 36.0, -11.0), 3.2, 0.8)), mat, "capuz")


def cabeca_capuz_verde(c: Corpo):
	cabeca_cabelo_curto(c)  # a franja aparece sob o capuz
	_capuz(c, "capuz_verde")


def cabeca_capuz_roxo(c: Corpo):
	_capuz(c, "roxo")
	c.b.add("sombra_rosto", c.T(intersect(ellipsoid((0, 37.8, 0.2), (8.2, 8.0, 7.9)), halfspace((0, 1, 0), 39.2))), "pelo_escuro", "sombra")


# ---------------------------------------------------------------------------
# Armas (camada arma), nomeadas pelo tipo
# ---------------------------------------------------------------------------

def arma_porrete(c: Corpo):
	c.b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	c.b.add("porrete", c.na_mao(-1, round_cone((mx, my, mz + 0.8), (mx, my - 0.6, mz + 8.0), 0.8, 1.4)), "madeira", "arma", textura=_faixa(1.2, 0.08))


def arma_espada_escudo(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("guarda", c.na_mao(-1, round_cone((mx - 0.6, my + 1.2, mz - 0.4), (mx - 1.2, my + 1.6, mz + 3.4), 0.65, 0.65)), "ouro", "guarda")
	b.add("lamina", c.na_mao(-1, round_cone((mx - 1.0, my + 1.8, mz + 2.2), (mx - 3.6, my + 13.5, mz + 6.4), 0.9, 0.35)), "metal", "lamina", vies=0.15)
	b.add("pomo", c.na_mao(-1, sphere((mx + 0.2, my - 1.2, mz - 0.8), 0.7)), "ouro", "pomo")
	ex, ey, ez = c.mao(1)
	cen = (ex + 1.9, ey + 3.5, ez + 1.0)
	escudo = intersect(ellipsoid(cen, (1.2, 5.6, 5.6)), halfspace((1, 0, 0), ex + 1.0))
	b.add("escudo", c.na_mao(1, escudo), "capa_vermelha", "escudo")
	b.add("bossa", c.na_mao(1, sphere((ex + 3.1, ey + 3.5, ez + 1.0), 1.4)), "metal", "bossa", vies=0.15)
	b.add("aro", c.na_mao(1, subtract(ellipsoid((ex + 1.95, ey + 3.5, ez + 1.0), (1.3, 6.0, 6.0)), ellipsoid((ex + 1.95, ey + 3.5, ez + 1.0), (2.0, 5.0, 5.0)))), "metal", "aro")


def _cajado(c: Corpo, topo: str, mat: str, alto: float = 31.0):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, 2.0, mz + 0.4), (mx, alto, mz + 0.4), 0.85, 0.85)), "madeira", "cajado", textura=_faixa(2.0, 0.06))
	if topo == "orbe":
		b.add("orbe", c.na_mao(-1, sphere((mx, alto + 2.4, mz + 0.4), 2.4)), mat, "orbe", vies=0.25)
		garra = union(*(round_cone((mx + dx, alto - 0.5, mz + 0.4 + dz), (mx + dx * 1.2, alto + 2.8, mz + 0.4 + dz * 1.2), 0.55, 0.35) for dx, dz in ((1.7, 0), (-1.7, 0), (0, 1.7), (0, -1.7))))
		b.add("garra", c.na_mao(-1, garra), "madeira", "cajado")
	else:
		folhas = union(ellipsoid((mx - 1.6, alto + 1.6, mz + 0.4), (1.5, 2.4, 0.9)), ellipsoid((mx + 1.6, alto + 1.6, mz + 0.4), (1.5, 2.4, 0.9)),
			ellipsoid((mx, alto + 3.0, mz + 0.4), (1.3, 2.4, 0.9)))
		b.add("folhas", c.na_mao(-1, folhas), "folha", "folhas", vies=0.1, textura=_faixa(0.7, 0.08))
		b.add("joia", c.na_mao(-1, sphere((mx, alto + 0.6, mz + 1.0), 1.1)), "ouro", "joia", vies=0.2)


def arma_cajado(c: Corpo):
	_cajado(c, "orbe", "orbe")


def arma_cajado_folha(c: Corpo):
	_cajado(c, "folha", "folha", 29.0)


def arma_arco(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	b.add("aljava", c.T(round_cone((-3.0, 15.0, -5.4), (3.2, 29.0, -5.8), 1.9, 2.2)), "couro", "aljava", textura=_faixa(2.0, 0.08))
	for dx in (-0.8, 0.0, 0.8):
		b.add("pena", c.T(round_cone((3.4 + dx, 29.5, -5.8), (4.2 + dx, 32.8, -6.0), 0.7, 0.5)), "branco", "pena")
	ex, ey, ez = c.mao(1)
	pts = [(ex + 0.4, ey + (-1.0 + k / 3.0) * 9.0, ez + 1.2 + (1 - (-1.0 + k / 3.0) ** 2) * 3.2) for k in range(7)]
	b.add("arco", c.na_mao(1, union(*(round_cone(pts[i], pts[i + 1], 0.75, 0.75) for i in range(6)))), "madeira", "arco")
	b.add("empunhadura", c.na_mao(1, round_cone(pts[2], pts[4], 0.95, 0.95)), "couro", "arco")
	b.add("corda", c.na_mao(1, round_cone(pts[0], pts[-1], 0.3, 0.3)), "branco", "corda")


def arma_livro(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	ex, ey, ez = c.mao(1)
	b.add("livro", c.na_mao(1, box((ex + 0.2, ey + 0.6, ez + 2.6), (2.4, 0.9, 2.8), 0.3)), "capa_vermelha", "livro")
	b.add("paginas", c.na_mao(1, box((ex + 0.2, ey + 1.5, ez + 2.6), (2.1, 0.3, 2.5), 0.1)), "branco", "paginas", textura=_faixa(0.35, 0.06))
	o = (ex + 2.4, ey + 13.0 + c.up[1] * 0.8, ez + 3.0)
	b.add("orbe", c.T(sphere(o, 2.7)), "orbe_roxo", "orbe", vies=0.3)
	b.add("aura", c.T(subtract(sphere(o, 3.6), sphere(o, 3.1))), "orbe_roxo", "aura", vies=0.4)


def arma_machado(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 2.0, mz + 0.2), (mx, my + 9.5, mz + 4.0), 0.75, 0.75)), "madeira", "cabo", textura=_faixa(1.6, 0.06))
	lamina = intersect(ellipsoid((mx, my + 9.6, mz + 6.6), (0.55, 3.2, 2.6)), halfspace((0, 0, 1), mz + 4.6))
	b.add("lamina", c.na_mao(-1, lamina), "metal", "lamina", vies=0.12)
	b.add("fio", c.na_mao(-1, intersect(ellipsoid((mx, my + 9.6, mz + 6.6), (0.6, 3.3, 2.7)), halfspace((0, 0, 1), mz + 8.4))), "aco_claro", "fio", vies=0.2)
	b.add("esporao", c.na_mao(-1, round_cone((mx, my + 9.8, mz + 3.4), (mx, my + 9.3, mz + 1.6), 0.7, 0.2)), "metal", "lamina")


def arma_lanca(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, my - 9.0, mz - 2.5), (mx, my + 22.0, mz + 5.5), 0.8, 0.8)), "madeira", "haste", textura=_faixa(2.4, 0.06))
	b.add("ponta", c.na_mao(-1, round_cone((mx, my + 22.0, mz + 5.5), (mx, my + 27.0, mz + 6.8), 1.3, 0.15)), "metal", "ponta", vies=0.15)
	b.add("fita", c.na_mao(-1, round_cone((mx, my + 21.0, mz + 5.2), (mx + 1.6, my + 19.0, mz + 4.0), 0.5, 0.3)), "capa_vermelha", "fita")


def arma_besta(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	b.add("coronha", c.na_mao(-1, box((mx, my + 0.8, mz + 3.6), (0.9, 0.9, 4.2), 0.3)), "madeira", "coronha", textura=_faixa(1.0, 0.05))
	pts = [(mx + dx, my + 1.4, mz + 7.2 - abs(dx) * 0.35) for dx in (-4.5, -2.2, 0.0, 2.2, 4.5)]
	b.add("arco", c.na_mao(-1, union(*(round_cone(pts[i], pts[i + 1], 0.55, 0.55) for i in range(4)))), "metal", "arco")
	b.add("corda", c.na_mao(-1, round_cone(pts[0], (mx, my + 1.4, mz + 4.4), 0.22, 0.22)), "branco", "corda")
	b.add("corda2", c.na_mao(-1, round_cone(pts[-1], (mx, my + 1.4, mz + 4.4), 0.22, 0.22)), "branco", "corda")
	b.add("virote", c.na_mao(-1, round_cone((mx, my + 1.9, mz + 4.4), (mx, my + 1.9, mz + 8.6), 0.3, 0.3)), "metal", "virote")


def arma_adagas(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	for lado in (-1, 1):
		mx, my, mz = c.mao(lado)
		b.add("cabo", c.na_mao(lado, round_cone((mx, my + 0.6, mz + 0.2), (mx, my - 1.2, mz + 1.2), 0.5, 0.5)), "couro", "cabo")
		b.add("guarda", c.na_mao(lado, round_cone((mx - 1.0, my - 1.3, mz + 1.3), (mx + 1.0, my - 1.3, mz + 1.3), 0.4, 0.4)), "ouro", "guarda")
		b.add("lamina", c.na_mao(lado, round_cone((mx, my - 1.6, mz + 1.6), (mx, my - 2.8, mz + 7.6), 0.8, 0.2)), "aco_claro", "lamina", vies=0.1)


def arma_orbe(c: Corpo):
	b = c.b
	b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	o = (mx, my + 6.4 + c.up[1] * 0.6, mz + 2.6)
	b.add("orbe", c.T(sphere(o, 2.9)), "orbe", "orbe", vies=0.3)
	anel = subtract(ellipsoid(o, (4.4, 0.8, 4.4)), ellipsoid(o, (3.7, 1.3, 3.7)))
	b.add("anel", c.T(transformed(anel, pivot=o, rot_z=20.0)), "ouro", "anel", vies=0.1)
	b.add("faisca", c.T(sphere((o[0] + 2.6, o[1] + 2.2, o[2] + 0.6), 0.6)), "orbe", "faisca", vies=0.4)


ROUPAS = {
	"vagante": roupa_vagante, "guerreiro": roupa_guerreiro, "mago": roupa_mago,
	"arqueiro": roupa_arqueiro, "curador": roupa_curador, "invocador": roupa_invocador,
}
CABECAS = {
	"cabelo_curto": cabeca_cabelo_curto, "cabelo_longo": cabeca_cabelo_longo, "elmo": cabeca_elmo,
	"chapeu_mago": cabeca_chapeu_mago, "capuz_verde": cabeca_capuz_verde, "capuz_roxo": cabeca_capuz_roxo,
}
# arma -> (função, classe cuja pose segura a arma)
ARMAS = {
	"porrete": (arma_porrete, "vagante"), "espada_escudo": (arma_espada_escudo, "guerreiro"),
	"cajado": (arma_cajado, "mago"), "arco": (arma_arco, "arqueiro"),
	"cajado_folha": (arma_cajado_folha, "curador"), "livro": (arma_livro, "invocador"),
	# tipos novos (sem classe padrão ainda): usam a pose do Vagante ou do Mago
	"machado": (arma_machado, "vagante"), "lanca": (arma_lanca, "vagante"), "besta": (arma_besta, "vagante"),
	"adagas": (arma_adagas, "vagante"), "orbe": (arma_orbe, "mago"),
}
# padrão de cada classe: (cabeça por sexo, arma)
PADRAO = {
	"vagante": ({"m": "cabelo_curto", "f": "cabelo_longo"}, "porrete"),
	"guerreiro": ({"m": "elmo", "f": "elmo"}, "espada_escudo"),
	"mago": ({"m": "chapeu_mago", "f": "chapeu_mago"}, "cajado"),
	"arqueiro": ({"m": "capuz_verde", "f": "capuz_verde"}, "arco"),
	"curador": ({"m": "cabelo_curto", "f": "cabelo_longo"}, "cajado_folha"),
	"invocador": ({"m": "capuz_roxo", "f": "capuz_roxo"}, "livro"),
}


# ---------------------------------------------------------------------------
# NPCs (sheet única, só andar)
# ---------------------------------------------------------------------------

def npc_mestre(b, pose):
	c = Corpo(b, "m", pose, {"tronco": "manto", "manto_longo": True, "cinto": "ouro", "fivela": False, "braco": "manto", "manga_larga": True, "braco_fator": {-1: 0.2}})
	cabeca_chapeu_mago(c, "grisalho")
	b.add("barba", c.T(union(ellipsoid((0, 31.0, 5.6), (4.8, 4.6, 2.6)), round_cone((0, 31.0, 5.8), (0, 23.0, 6.2), 3.4, 1.0))), "grisalho", "barba", vies=0.1, textura=_fios)
	b.add("bigode", c.T(union(ellipsoid((-1.8, 33.3, 7.3), (2.2, 0.9, 1.0)), ellipsoid((1.8, 33.3, 7.3), (2.2, 0.9, 1.0)))), "grisalho", "barba")
	_cajado(c, "orbe", "ouro", 30.0)


def npc_ferreiro(b, pose):
	c = Corpo(b, "m", pose, {"tronco": "camisa", "braco": "pele", "punho": "pele", "braco_fator": {-1: 0.4}})
	b.add("barba", c.T(union(ellipsoid((0, 31.6, 5.2), (4.8, 3.8, 2.6)), ellipsoid((0, 34.0, 6.6), (3.6, 1.0, 1.0)))), "cabelo", "barba", textura=_fios)
	b.add("avental", c.T(intersect(ellipsoid((0, 19.0, 0.8), (6.3, 9.6, 4.6)), halfspace((0, 0, 1), 1.2), halfspace((0, -1, 0), -26.5))), "avental", "avental", textura=_dobras)
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 1.0, mz + 0.4), (mx, my + 6.0, mz + 1.4), 0.6, 0.6)), "madeira", "martelo")
	b.add("cabeca_martelo", c.na_mao(-1, box((mx, my + 6.6, mz + 1.4), (1.2, 1.4, 2.6), 0.3)), "metal", "martelo")


def npc_camponesa(b, pose):
	c = Corpo(b, "f", pose, {"tronco": "vestido", "braco": "camisa", "manto_longo": True, "cinto": "lenco", "fivela": False,
		"braco_fator": {1: 0.2}, "braco_base": {1: -40.0}})
	cabeca_cabelo_longo(c)
	b.add("lenco", c.T(intersect(ellipsoid((0, 39.6, -0.6), (9.0, 8.4, 8.6)), halfspace((0, 1, -0.2), 37.2))), "lenco", "lenco", textura=_dobras)
	b.add("avental", c.T(intersect(round_cone((0, 18.0, 1.4), (0, 4.0, 2.2), 4.6, 6.4), halfspace((0, 0, 1), 3.0))), "lenco", "avental", textura=_dobras)
	ex, ey, ez = c.mao(1)
	cesta = subtract(round_cone((ex + 0.6, ey - 1.5, ez + 3.8), (ex + 0.6, ey + 1.8, ez + 3.8), 2.8, 3.4), round_cone((ex + 0.6, ey, ez + 3.8), (ex + 0.6, ey + 2.5, ez + 3.8), 2.2, 2.8))
	b.add("cesta", c.na_mao(1, cesta), "madeira", "cesta", textura=_faixa(0.5, 0.12))
	b.add("macas", c.na_mao(1, union(sphere((ex, ey + 1.6, ez + 3.6), 1.2), sphere((ex + 1.4, ey + 1.7, ez + 4.4), 1.2))), "maca", "macas", vies=0.1)


def npc_mercador(b, pose):
	c = Corpo(b, "m", pose, {"tronco": "tunica_mercador", "braco": "tunica_mercador"})
	cabeca_cabelo_curto(c)
	b.add("barriga", c.T(ellipsoid((0, 19.5, 1.6), (6.4, 6.0, 4.6))), "tunica_mercador", "tronco", textura=_dobras)
	b.add("aba", c.T(ellipsoid((0, 42.0, -0.4), (9.8, 1.2, 9.4))), "capa_vermelha", "chapeu")
	b.add("copa", c.T(round_cone((0, 42.0, -0.4), (0, 45.4, -0.6), 6.6, 5.8)), "capa_vermelha", "chapeu", textura=_dobras)
	b.add("pena", c.T(round_cone((4.6, 44.0, -2.0), (7.6, 48.4, -5.2), 0.95, 0.4)), "branco", "pena")
	b.add("bigode", c.T(union(ellipsoid((-1.8, 33.4, 7.3), (2.2, 0.9, 1.0)), ellipsoid((1.8, 33.4, 7.3), (2.2, 0.9, 1.0)))), "cabelo", "bigode")
	b.add("bolsa_moedas", c.T(sphere((5.6, 15.4, 3.2), 1.9)), "couro", "bolsa")


def npc_guarda(b, pose):
	c = Corpo(b, "m", pose, {"tronco": "capa_vermelha", "braco": "calca", "mao": "couro", "bota": "metal", "cano": "metal", "braco_fator": {-1: 0.15}})
	b.add("cota", c.T(intersect(ellipsoid((0, 21.8, 0.1), (6.4, 7.6, 4.8)), halfspace((0, 1, 0), 19.0))), "metal", "cota", textura=_anel)
	b.add("tabardo", c.T(intersect(box((0, 18.0, 4.0), (2.6, 8.0, 1.2), 0.4), halfspace((0, 0, 1), 3.0))), "capa_vermelha", "tabardo")
	cabeca_elmo(c)
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, 1.0, mz + 0.6), (mx, 44.0, mz + 0.6), 0.95, 0.95)), "madeira", "lanca")
	b.add("ponta", c.na_mao(-1, round_cone((mx, 44.0, mz + 0.6), (mx, 49.5, mz + 0.6), 1.4, 0.2)), "metal", "lanca", vies=0.15)


def npc_crianca(b, pose):
	bal, bob, at = pose
	c = Corpo(b, "f", (bal * 1.2, bob, at), {"tronco": "tunica_crianca", "braco": "tunica_crianca"})
	cabeca_cabelo_longo(c, "loiro")


def npc_barbeira(b, pose):
	"""Barbeira Rosa: vestido lilás, avental com bolso, coque ruivo, tesoura e pente."""
	c = Corpo(b, "f", pose, {"tronco": "roxo", "braco": "camisa", "manto_longo": True, "cinto": "lenco", "fivela": False,
		"braco_fator": {-1: 0.3, 1: 0.3}, "braco_base": {1: -25.0}})
	cabeca_cabelo_curto(c, "esquilo")
	b.add("coque", c.T(sphere((0, 44.6, -4.8), 3.4)), "esquilo", "cabelo", textura=_fios)
	b.add("grampo", c.T(round_cone((-3.0, 45.6, -4.2), (3.2, 46.6, -5.0), 0.45, 0.45)), "ouro", "grampo")
	b.add("avental", c.T(intersect(round_cone((0, 19.5, 1.4), (0, 4.5, 2.2), 4.8, 6.6), halfspace((0, 0, 1), 3.0))), "lenco", "avental", textura=_dobras)
	b.add("bolso", c.T(box((2.2, 12.0, 6.0), (1.8, 1.6, 0.5), 0.3)), "lenco", "bolso", vies=-0.15)
	mx, my, mz = c.mao(-1)
	for dx in (-0.5, 0.5):  # tesoura aberta
		b.add("lamina", c.na_mao(-1, round_cone((mx, my - 0.5, mz + 1.4), (mx + dx * 3.0, my - 1.0, mz + 5.6), 0.4, 0.2)), "aco_claro", "tesoura", vies=0.1)
	b.add("argola", c.na_mao(-1, sphere((mx, my - 0.3, mz + 0.9), 0.9)), "metal", "tesoura")
	ex, ey, ez = c.mao(1)
	b.add("pente", c.na_mao(1, box((ex + 0.3, ey + 0.8, ez + 2.6), (0.4, 0.9, 2.2), 0.2)), "madeira", "pente", textura=_faixa(0.5, 0.15))


NPCS = {
	"mestre_de_classes": (npc_mestre, 1.0), "aldeao_ferreiro": (npc_ferreiro, 1.0),
	"aldeao_camponesa": (npc_camponesa, 1.0), "aldeao_mercador": (npc_mercador, 1.0),
	"aldeao_guarda": (npc_guarda, 1.0), "aldeao_crianca": (npc_crianca, 0.66),
	"aldeao_barbeira": (npc_barbeira, 1.0),
}


# ---------------------------------------------------------------------------
# Renderização
# ---------------------------------------------------------------------------

def montar(tipo: str, nome: str, sexo: str, pose) -> Boneco:
	"""tipo: corpo | cabeca | arma | npc. Cabeça e arma vêm com um corpo para a oclusão."""
	b = Boneco(fusao=0.5)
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
	return b


def quadro(tipo: str, nome: str, sexo: str, ang: float, pose):
	"""Retorna (img hex (H, W), Render) do quadro, já recortado para a camada."""
	import paleta
	b = montar(tipo, nome, sexo, pose)
	escala = ESCALA * (NPCS[nome][1] if tipo == "npc" else 1.0)
	r = R.render(b, ang, W, H, BASE_Y, escala=escala, elevacao=ELEV, limiares=LIMIARES, ao_forca=0.8)
	img = R.compor(r, b, paleta.rampas_hd(), paleta.CONTORNO, borda_interna=BORDA, tom_borda=TOM_BORDA)
	if tipo in ("cabeca", "arma"):
		img = R.recortar_camada(img, r, b, tipo, paleta.CONTORNO, BORDA)
		r.mat = np.where(img != "", r.mat, -1)
	return img, r


def tarefas(tipo: str, nome: str, sexo: str = "m"):
	"""Lista de (tag, [(tipo, nome, sexo, ângulo, pose), ...]) da sheet."""
	acoes = [("andar", ANDAR)] if tipo == "npc" else [("andar", ANDAR), ("atacar", ATACAR)]
	saida = []
	for acao, poses in acoes:
		for d, ang in R.DIRECOES:
			saida.append((f"{acao}_{d}", [(tipo, nome, sexo, ang, p) for p in poses]))
	return saida
