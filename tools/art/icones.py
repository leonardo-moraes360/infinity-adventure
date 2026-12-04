"""Ícones de item 16×16 (inventário e item no chão): materiais e equipamentos.

Uso: python3 tools/art/icones.py [id ...]   (grava assets/art/itens/<id>.png + .json;
sem ids, grava todos)

Cada ícone é montado com formas simples (linhas grossas, discos, polígonos) num mapa de
materiais; o tom sai da posição na forma: borda voltada para o alto-esquerda clara,
borda de baixo/direita escura, miolo no tom base. Depois vem o contorno completo.
Cores das rampas de paleta.py (as mesmas das camadas de personagem e dos animais).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import paleta  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "art" / "itens"
N = 16
EXTRA = {
	"carne": ["#e8846a", "#c85a48", "#8e3430"],
	"osso": ["#f4f0e4", "#d4ccb8", "#a8a090"],
	"aco": ["#ffffff", "#c8d4dc", "#8a96a2"],
	"runa": ["#f4d8ff"],
	"ouro2": ["#f8e890", "#e0b848", "#a87a28"],
}


class Icone:
	def __init__(self, n=None):
		self.n = n or N
		self.m = np.full((self.n, self.n), "", dtype=object)

	def _set(self, x, y, mat):
		if 0 <= x < self.n and 0 <= y < self.n:
			self.m[y, x] = mat

	def linha(self, x0, y0, x1, y1, mat, esp=1.0):
		n = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
		for t in np.linspace(0, 1, n):
			x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
			r = esp / 2
			for yy in range(int(np.floor(y - r)), int(np.ceil(y + r)) + 1):
				for xx in range(int(np.floor(x - r)), int(np.ceil(x + r)) + 1):
					if (xx + 0.5 - x - 0.5) ** 2 + (yy + 0.5 - y - 0.5) ** 2 <= r * r + 0.15:
						self._set(xx, yy, mat)
		return self

	def disco(self, cx, cy, rx, mat, ry=None):
		ry = ry or rx
		for y in range(self.n):
			for x in range(self.n):
				if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
					self._set(x, y, mat)
		return self

	def poli(self, pts, mat):
		pts = np.array(pts, float)
		for y in range(self.n):
			for x in range(self.n):
				px, py = x + 0.5, y + 0.5
				dentro = False
				j = len(pts) - 1
				for i in range(len(pts)):
					xi, yi = pts[i]
					xj, yj = pts[j]
					if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
						dentro = not dentro
					j = i
				if dentro:
					self._set(x, y, mat)
		return self

	def ponto(self, x, y, mat):
		self._set(x, y, mat)
		return self

	def rgba(self):
		rampas = {**paleta.RAMPAS, **EXTRA}
		img = np.zeros((self.n, self.n, 4), np.uint8)
		m = self.m
		for y in range(self.n):
			for x in range(self.n):
				mat = m[y, x]
				if not mat:
					continue
				r = rampas[mat]
				if len(r) == 1:
					k = 0
				else:
					cima = y == 0 or m[y - 1, x] != mat
					esq = x == 0 or m[y, x - 1] != mat
					baixo = y == self.n - 1 or m[y + 1, x] != mat
					dir_ = x == self.n - 1 or m[y, x + 1] != mat
					k = 1
					if cima or esq:
						k = 0
					if baixo or dir_:
						k = 2 if not (cima or esq) else 1
					k = min(k, len(r) - 1)
				h = r[k]
				img[y, x] = (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)
		op = img[..., 3] > 0
		borda = np.zeros_like(op)
		for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
			sh = np.zeros_like(op)
			sh[max(dy, 0):self.n + min(dy, 0), max(dx, 0):self.n + min(dx, 0)] = op[max(-dy, 0):self.n + min(-dy, 0), max(-dx, 0):self.n + min(-dx, 0)]
			borda |= sh
		c = paleta.CONTORNO
		img[borda & ~op] = (int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16), 255)
		return img


# --- Materiais ------------------------------------------------------------------

def carne():
	return Icone().linha(4, 11, 7, 8, "osso", 2).disco(3, 12, 1.4, "osso").disco(4.5, 13.2, 1.3, "osso").disco(9.5, 6.5, 4.6, "carne", 3.8)


def couro():
	i = Icone().poli([(2, 4), (13, 2), (14, 12), (3, 14)], "couro")
	for t in range(3, 13, 2):  # costura na borda de cima
		i.ponto(int(2 + t * 0.9), int(4 - t * 0.15), "camisa")
	return i


def _pelt(i, mat, escuro, cabeca):
	i.poli([(3, 4), (12, 4), (13, 12), (2, 12)], mat)
	for x, y in ((1, 3), (14, 3), (1, 13), (14, 13)):  # patas
		i.linha(x, y, 7.5 + (x - 7.5) * 0.4, 8, mat, 2)
	i.linha(7.5, 4, 7.5, 12, escuro, 2)
	if cabeca:
		i.disco(7.8, 2.6, 2.4, mat, 2.0).ponto(6, 2, "olho").ponto(9, 2, "olho")
	return i


def pele_lobo():
	return _pelt(Icone(), "pelo", "pelo_escuro", False).linha(7.5, 12, 8.5, 15, "pelo", 2)


def pele_urso():
	return _pelt(Icone(), "urso", "urso_focinho", True)


def pele_raposa():
	return _pelt(Icone(), "raposa", "pelo_claro", False).linha(7.5, 12, 10, 15, "raposa", 2.4).ponto(10, 15, "pelo_claro")


def presa_javali():
	"""Presa curva de javali, raiz escura."""
	i = Icone().linha(4, 13, 6, 8, "osso", 3).linha(6, 8, 10, 4, "osso", 2.4).linha(10, 4, 13, 3, "osso", 1.4)
	return i.disco(4, 13.5, 1.8, "chifre")


def bolota():
	return Icone().disco(8, 10, 4.2, "couro", 4.8).poli([(3, 7), (13, 7), (12, 4), (4, 4)], "urso").linha(8, 4, 9, 1, "urso", 1.4)


def unguento_resina():
	"""Pote de barro com tampa de couro e resina dourada na borda."""
	i = Icone().disco(8, 10, 5.0, "couro", 4.2).poli([(3, 6), (13, 6), (12, 4), (4, 4)], "urso")
	return i.linha(4, 7, 12, 7, "bico", 1).ponto(6, 11, "chifre")


def carne_assada():
	return Icone().linha(4, 11, 7, 8, "osso", 2).disco(3, 12, 1.4, "osso").disco(4.5, 13.2, 1.3, "osso").disco(9.5, 6.5, 4.6, "urso", 3.8).ponto(9, 5, "bico").ponto(11, 7, "bico")


def peixe_brasa():
	i = _peixe("urso", True)
	return i.linha(2, 13, 14, 13, "couro", 1).ponto(6, 7, "bico").ponto(9, 8, "bico")


def atadura_couro():
	i = Icone().disco(7, 9, 4.6, "pelo_claro", 4.6).disco(7, 9, 1.6, "couro")
	return i.linha(11, 9, 15, 13, "pelo_claro", 2)


def pena():
	return Icone().poli([(13, 2), (9, 4), (4, 10), (3, 13), (6, 12), (11, 7)], "penas").linha(13, 2, 2, 14, "branco", 1)


# --- Coleta e pesca (D23) ---------------------------------------------------------

def madeira():
	"""Duas toras empilhadas, com o anel da ponta à mostra."""
	i = Icone()
	for y in (11, 6):
		i.linha(2, y, 12, y - 2, "casca", 3.6)
		i.disco(12.5, y - 2, 2.0, "madeira", 1.9).ponto(12, y - 2, "casca")
	return i


def erva():
	i = Icone()
	for x0, x1, y1 in ((8, 4, 3), (8, 8, 2), (8, 12, 4), (8, 5, 8), (8, 11, 7)):
		i.linha(x0, 14, x1, y1, "folha", 1.6)
	return i.linha(6, 13, 10, 13, "camisa", 1.2)  # amarrado


def fruta_silvestre():
	i = Icone().linha(8, 2, 8, 6, "casca", 1).poli([(8, 4), (12, 2), (11, 6)], "folha")
	for x, y in ((6, 9), (10, 9), (8, 12), (5, 13), (11, 13)):
		i.disco(x, y, 2.2, "amora")
	return i


def maca():
	return Icone().disco(8, 9.5, 5.6, "maca", 5.0).linha(8, 5, 9, 2, "casca", 1.2).poli([(9, 3), (13, 1), (12, 5)], "folha")


def _peixe(corpo, comprido):
	cx = 7 if comprido else 7.5
	i = Icone().disco(cx, 8, 6.2 if comprido else 5.0, corpo, 2.6 if comprido else 3.2)
	i.poli([(12, 8), (15, 4), (15, 12)], corpo)
	return i.ponto(3 if comprido else 4, 7, "olho")


def peixe_lambari():
	return _peixe("aco_claro", False).linha(4, 9, 11, 9, "ouro", 1)


def peixe_truta():
	i = _peixe("tunica", True)
	for x in (5, 8, 10):
		i.ponto(x, 7, "pelo_escuro")
	return i.linha(3, 9, 12, 9, "flor", 1)


def machado_lenhador():
	i = Icone().linha(3, 14, 11, 4, "madeira", 1.6)
	return i.poli([(9, 2), (14, 3), (13, 8), (10, 6)], "metal").linha(14, 3, 13, 8, "aco_claro", 1)


def foice():
	i = Icone().linha(4, 15, 7, 8, "madeira", 1.6)
	pts = [(7, 8), (6, 5), (8, 2), (12, 2), (14, 4)]
	for a, b in zip(pts, pts[1:]):
		i.linha(*a, *b, "metal", 1.6)
	return i.linha(8, 2, 12, 2, "aco_claro", 1)


def vara_pesca():
	i = Icone().linha(2, 14, 13, 2, "madeira", 1.3).linha(13, 2, 13, 10, "branco", 1)
	return i.disco(13, 11, 1.2, "capa_vermelha").disco(4, 12, 1.8, "metal")  # boia e molinete


# --- Circuitos e Carga (D24) -----------------------------------------------------

def cristal_corrente():
	i = Icone().poli([(8, 1), (12, 6), (8, 15), (4, 6)], "orbe")
	return i.linha(8, 1, 8, 15, "orbe_roxo", 1).ponto(6, 5, "runa").ponto(7, 4, "aco_claro")


def _placa(traco):
	"""Placa de cobre com trilhas de prata; `traco` desenha o padrão do circuito."""
	i = Icone().poli([(2, 3), (14, 3), (14, 13), (2, 13)], "couro")
	traco(i)
	for x, y in ((3, 4), (13, 4), (3, 12), (13, 12)):
		i.ponto(x, y, "metal")
	return i


def circuito_lamina():
	return _placa(lambda i: i.linha(4, 11, 12, 5, "aco_claro", 1).disco(12, 5, 1.3, "orbe").disco(4, 11, 1.1, "ouro"))


def circuito_descarga():
	def t(i):
		i.disco(8, 8, 1.8, "orbe")
		for x, y in ((4, 5), (12, 5), (4, 11), (12, 11)):
			i.linha(8, 8, x, y, "aco_claro", 1)
	return _placa(t)


def circuito_vaso():
	def t(i):
		i.disco(8, 9, 3.0, "orbe", 2.4).linha(8, 6, 8, 4, "aco_claro", 1).linha(4, 4, 12, 4, "aco_claro", 1)
	return _placa(t)


# --- Armas ----------------------------------------------------------------------

def porrete(cravos=False):
	i = Icone().linha(3, 13, 8, 8, "madeira", 1.6).linha(8, 8, 12, 4, "madeira", 3.2).disco(12, 4, 2.4, "madeira")
	i.linha(2, 14, 4, 12, "couro", 2)
	if cravos:
		for x, y in ((14, 2), (10, 2), (14, 6), (9, 5), (12, 1), (15, 4)):
			i.ponto(x, y, "aco")
	return i


def espada(aco=False):
	i = Icone().disco(5, 11, 4.2, "capa_vermelha" if not aco else "manto").disco(5, 11, 1.4, "ouro" if aco else "metal")
	lam = "aco" if aco else "metal"
	i.linha(6, 10, 14, 2, lam, 2).linha(3.5, 8.5, 7.5, 12.5, "ouro" if aco else "couro", 1.4)
	i.linha(4, 12, 2, 14, "couro", 1.4).ponto(1, 15, "ouro")
	return i


def cajado(teixo=False):
	i = Icone().linha(2, 15, 11, 6, "casca" if teixo else "madeira", 1.6)
	i.disco(12.5, 3.5, 2.6, "orbe_roxo" if teixo else "orbe")
	if teixo:
		for x, y in ((10, 3), (12, 6), (15, 4), (12, 1)):
			i.ponto(x, y, "ouro")
	else:
		i.ponto(10, 5, "madeira").ponto(14, 5, "madeira")
	return i


def arco(longo=False):
	i = Icone()
	pts = [(3, 1), (7, 3), (10, 7), (12, 11), (13, 15)] if longo else [(4, 2), (8, 4), (10, 8), (11, 12), (11, 14)]
	for a, b in zip(pts, pts[1:]):
		i.linha(*a, *b, "madeira", 1.6)
	i.linha(*pts[0], *pts[-1], "branco", 1)
	i.linha(*pts[1], *pts[3], "couro", 1) if False else None
	mid = pts[2]
	i.linha(mid[0] - 1, mid[1] - 1, mid[0] + 1, mid[1] + 1, "couro", 2)
	if longo:
		i.ponto(*pts[0], "ouro").ponto(*pts[-1], "ouro")
	i.linha(13, 3, 4, 12, "madeira", 1).ponto(13, 3, "metal").ponto(3, 13, "branco")  # flecha
	return i


def cajado_folha(antigo=False):
	i = Icone().linha(2, 15, 10, 7, "madeira", 1.6)
	i.disco(11, 4.5, 2.2, "folha", 3.2).disco(13.5, 6.5, 1.6, "folha").disco(8.5, 5, 1.5, "folha")
	i.ponto(10, 7, "ouro" if antigo else "folha")
	if antigo:
		i.disco(11, 6, 1.2, "ouro").linha(4, 13, 7, 9, "folha_clara", 1)
	return i


def grimorio(antigo=False):
	capa = "roxo" if antigo else "capa_vermelha"
	i = Icone().poli([(3, 3), (12, 2), (13, 13), (4, 14)], capa)
	i.linha(4, 14, 13, 13, "branco", 1).linha(13, 2, 13.5, 13, "branco", 1)  # folhas
	i.linha(3, 3, 4, 14, "couro", 1.4)  # lombada
	if antigo:
		for x, y in ((3, 3), (12, 2), (4, 13), (12, 12)):
			i.ponto(x, y, "ouro")
		i.disco(8.4, 8, 1.8, "orbe_roxo").ponto(8, 7, "runa")
	else:
		i.linha(11, 7, 14, 7, "ouro", 1)  # fecho
	return i


# --- Cabeça e corpo ---------------------------------------------------------------

def elmo_ferro():
	i = Icone().poli([(3, 13), (3, 7), (5, 4), (8, 3), (11, 4), (13, 7), (13, 13), (10, 13), (10, 9), (6, 9), (6, 13)], "metal")
	i.linha(8, 1, 8, 6, "capa_vermelha", 2).linha(2, 9, 14, 9, "metal", 1.4).linha(8, 9, 8, 12, "metal", 1.2)
	return i


def chapeu_mago():
	i = Icone().disco(8, 12.5, 7, "manto", 2).poli([(4, 12), (8, 2), (13, 1), (10, 4), (12, 12)], "manto")
	return i.linha(4, 11, 12, 11, "ouro", 1).ponto(9, 7, "ouro")


def _capuz(mat):
	i = Icone().poli([(3, 14), (2, 8), (4, 4), (8, 2), (12, 4), (14, 9), (13, 14)], mat)
	i.poli([(5, 13), (5, 8), (8, 6), (11, 8), (11, 13)], "pelo_escuro")
	return i.linha(12, 4, 15, 2, mat, 1.6)


def capuz_pele_lobo():
	return _capuz("pelo").linha(4, 4, 6, 1, "pelo", 1.6).linha(12, 4, 10, 1, "pelo", 1.6)


def capa_encerada():
	i = Icone().poli([(5, 2), (11, 2), (14, 14), (2, 14)], "couro")
	return i.linha(8, 3, 8, 13, "urso", 1).linha(5, 3, 11, 3, "bico", 1)


def capuz_cacador():
	return _capuz("capuz_verde")


def capuz_sombrio():
	return _capuz("roxo").ponto(7, 10, "orbe_roxo").ponto(9, 10, "orbe_roxo")


def gibao_couro():
	i = Icone().poli([(2, 4), (5, 2), (7, 4), (9, 4), (11, 2), (14, 4), (13, 8), (12, 8), (12, 14), (4, 14), (4, 8), (3, 8)], "couro")
	for y in (6, 8, 10, 12):
		i.ponto(7, y, "camisa").ponto(9, y, "camisa")
	return i.linha(4, 11, 12, 11, "avental", 1)


def cota_malha():
	i = Icone().poli([(1, 6), (4, 2), (7, 3), (9, 3), (12, 2), (15, 6), (13, 8), (12, 7), (12, 14), (4, 14), (4, 7), (3, 8)], "metal")
	for y in range(4, 14):
		for x in range(2, 15):
			if i.m[y, x] == "metal" and (x + y * 2) % 3 == 0:
				i.m[y, x] = "pelo_escuro"
	return i.linha(4, 13, 12, 13, "couro", 1)


def machado(aco=False):
	lam = "aco" if aco else "metal"
	i = Icone().linha(2, 15, 11, 5, "casca" if aco else "madeira", 1.6)
	i.poli([(9, 2), (13, 1), (15, 5), (14, 9), (11, 7)], lam)
	i.linha(13, 1, 15, 6, "aco_claro", 1)
	if aco:
		i.ponto(10, 6, "ouro").ponto(3, 14, "ouro")
	return i


def lanca(aco=False):
	i = Icone().linha(1, 15, 11, 5, "madeira", 1.4)
	i.poli([(10, 4), (14, 1), (12, 6)], "aco" if aco else "metal").poli([(10.5, 5.5), (15, 1), (11.5, 5)], "aco" if aco else "metal")
	i.linha(9, 7, 7, 9, "capa_vermelha" if aco else "couro", 1.4)
	if aco:
		i.ponto(10, 6, "ouro")
	return i


def besta(pesada=False):
	"""Besta vista de cima: coronha na diagonal, arco curvo atravessado na ponta."""
	i = Icone().linha(2, 14, 10, 6, "casca" if pesada else "madeira", 2.4)
	arco = "aco" if pesada else "madeira"
	pts = [(5, 2), (8, 3), (10, 6), (13, 8), (14, 11)]
	for a, b in zip(pts, pts[1:]):
		i.linha(*a, *b, arco, 1.4)
	i.linha(5, 2, 8, 8, "branco", 1).linha(14, 11, 8, 8, "branco", 1)
	i.linha(9, 7, 13, 3, "metal", 1).ponto(13, 3, "aco_claro")  # virote
	i.ponto(5, 11, "metal")  # gatilho
	if pesada:
		i.ponto(5, 2, "ouro").ponto(14, 11, "ouro").ponto(3, 13, "ouro")
	return i


def adagas(aco=False):
	lam = "aco" if aco else "metal"
	i = Icone()
	for (x0, y0, x1, y1, gx, gy) in ((3, 13, 11, 5, 4.5, 11.5), (13, 13, 5, 5, 11.5, 11.5)):
		i.linha(x0, y0, x1, y1, lam, 1.6)
	for (x0, y0, x1, y1) in ((2, 14, 4, 12), (14, 14, 12, 12)):
		i.linha(x0, y0, x1, y1, "couro", 1.6)
	for (x0, y0, x1, y1) in ((3, 10, 6, 13), (13, 10, 10, 13)):
		i.linha(x0, y0, x1, y1, "ouro" if aco else "metal", 1)
	return i


def orbe(arcano=False):
	mat = "orbe_roxo" if arcano else "orbe"
	i = Icone().disco(8, 7, 5, mat)
	i.disco(8, 13.5, 4.5, "ouro" if arcano else "madeira", 1.6)
	i.ponto(6, 4, "runa" if arcano else "aco_claro").ponto(5, 5, "aco_claro")
	if arcano:
		i.ponto(10, 9, "runa").ponto(8, 6, "runa")
	return i


def ouro():
	"""Pilha de moedas com uma moeda de pé na frente (materiais alternados marcam as bordas)."""
	i = Icone()
	for k, y in enumerate((13, 11, 9, 7)):
		i.disco(6.0, y, 4.6, "ouro" if k % 2 == 0 else "ouro2", 1.7)
	i.disco(11.5, 10.0, 3.6, "ouro2", 4.2).disco(11.5, 10.0, 2.0, "ouro", 2.6)
	i.ponto(11, 9, "aco_claro")
	return i


ICONES = {
	"carne": carne, "couro": couro, "pele_lobo": pele_lobo, "pele_urso": pele_urso, "pena": pena,
	"pele_raposa": pele_raposa, "unguento_resina": unguento_resina, "carne_assada": carne_assada,
	"peixe_brasa": peixe_brasa, "atadura_couro": atadura_couro, "presa_javali": presa_javali, "bolota": bolota,
	"porrete": porrete, "porrete_cravejado": lambda: porrete(True),
	"espada_ferro": espada, "espada_aco": lambda: espada(True),
	"cajado_carvalho": cajado, "cajado_teixo": lambda: cajado(True),
	"arco_curto": arco, "arco_longo": lambda: arco(True),
	"cajado_folha": cajado_folha, "cajado_folha_antigo": lambda: cajado_folha(True),
	"grimorio": grimorio, "grimorio_antigo": lambda: grimorio(True),
	"elmo_ferro": elmo_ferro, "chapeu_mago": chapeu_mago, "capuz_cacador": capuz_cacador, "capuz_sombrio": capuz_sombrio,
	"gibao_couro": gibao_couro, "capuz_pele_lobo": capuz_pele_lobo, "capa_encerada": capa_encerada, "cota_malha": cota_malha,
	"machado_ferro": machado, "machado_aco": lambda: machado(True),
	"lanca_ferro": lanca, "lanca_aco": lambda: lanca(True),
	"besta_leve": besta, "besta_pesada": lambda: besta(True),
	"adagas_ferro": adagas, "adagas_aco": lambda: adagas(True),
	"orbe_cristal": orbe, "orbe_arcano": lambda: orbe(True),
	"ouro": ouro,
	"madeira": madeira, "erva": erva, "fruta_silvestre": fruta_silvestre, "maca": maca,
	"peixe_lambari": peixe_lambari, "peixe_truta": peixe_truta,
	"machado_lenhador": machado_lenhador, "foice": foice, "vara_pesca": vara_pesca,
	"cristal_corrente": cristal_corrente, "circuito_lamina": circuito_lamina,
	"circuito_descarga": circuito_descarga, "circuito_vaso": circuito_vaso,
}


def meta(id_: str) -> dict:
	return {"frameSize": {"w": N, "h": N}, "frames": [{"frame": 0, "x": 0, "y": 0, "w": N, "h": N, "duration": 140}],
		"image": f"{id_}.png", "scale": 1, "size": {"w": N, "h": N}, "tags": []}


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	ids = sys.argv[1:] or list(ICONES)
	for id_ in ids:
		fab = ICONES[id_]
		img = fab().rgba()
		Image.fromarray(img, "RGBA").save(OUT / f"{id_}.png")
		(OUT / f"{id_}.json").write_text(json.dumps(meta(id_), indent="\t", ensure_ascii=False) + "\n")
		print(f"itens/{id_}.png")


if __name__ == "__main__":
	main()
