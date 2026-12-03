"""Minimapa do HUD, preso embaixo do relógio de dia e noite.

Camadas (ampliadas 3× com nearest pelo HUD):
	ui/minimapa_mascara.png   72×68, disco branco: recorta o mapa em círculo
	ui/minimapa_moldura.png   72×68, aro de madeira com cravos, rosa dos ventos (N) e o
	                          encaixe de cima que continua a base do arco do relógio
	ui/minimapa_seta.png      8 frames de 9×9 (s, so, o, no, n, nl, l, sl: ordem de Dir8)
	ui/minimapa_icones.png    5 frames de 5×5: aldeão, animal manso, animal bravo, lobo,
	                          outro jogador (o Mestre usa a estrela da moldura em ouro)
O mapa em si é gerado no jogo a partir dos dados do mundo (src/client/minimap.gd).
"""
from __future__ import annotations

import numpy as np

import paleta
import relogio as Rl

W, H = 72, 68
CX, CY = 36, 35  # centro do círculo
R = 30.5  # raio da janela do mapa
CONT = paleta.CONTORNO
RAMPAS = {
	"mm_seta": ["#fff4c0", "#f0d060", "#a87a30"],
	"mm_aldeao": ["#f4ecdc", "#a89c88"],
	"mm_manso": ["#a8e07a", "#5c9a3a"],
	"mm_bravo": ["#ffb050", "#c06a20"],
	"mm_lobo": ["#ff6a5a", "#a8302c"],
	"mm_jogador": ["#8cc4ff", "#3a64d8"],
}
paleta.RAMPAS.update(RAMPAS)


def _rgb(h):
	return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _put(img, x, y, cor):
	if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
		img[y, x] = (*_rgb(cor), 255)


def mascara():
	img = np.zeros((H, W, 4), np.uint8)
	yy, xx = np.mgrid[0:H, 0:W] + 0.5
	img[np.hypot(xx - CX, yy - CY) <= R] = (255, 255, 255, 255)
	return img


def moldura():  # noqa: C901
	img = np.zeros((H, W, 4), np.uint8)
	yy, xx = np.mgrid[0:H, 0:W] + 0.5
	d = np.hypot(xx - CX, yy - CY)
	mad = Rl.RAMPAS["rel_madeira"]
	anel = (d > R) & (d <= R + 3.6)
	for y in range(H):
		for x in range(W):
			if anel[y, x]:
				k = 0 if d[y, x] < R + 1.0 else 1 if d[y, x] < R + 2.6 else 2
				# luz do alto-esquerda no aro
				if k == 1 and (x - CX) + (y - CY) > 20:
					k = 2
				_put(img, x, y, mad[k])
	op = img[..., 3] > 0
	viz = np.zeros_like(op)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz |= np.roll(np.roll(op, dy, 0), dx, 1)
	janela = d <= R
	img[viz & ~op & ~janela] = (*_rgb(CONT), 255)
	o = Rl.RAMPAS["rel_ouro"]
	# cravos a leste, sul e oeste
	for ang in (0, 180, 270):
		a = np.radians(ang)
		x = int(round(CX + np.cos(a) * (R + 1.8) - 0.5))
		y = int(round(CY - np.sin(a) * (R + 1.8) - 0.5))
		for dx, dy, k in ((0, 0, 0), (1, 0, 1), (0, 1, 1), (1, 1, 2)):
			_put(img, x + dx, y + dy, o[k])
	# encaixe no topo: continua a base do arco do relógio
	for x in range(CX - 6, CX + 6):
		for y in range(0, 3):
			_put(img, x, y, mad[1] if y < 2 else mad[2])
	for x in (CX - 7, CX + 6):
		for y in range(0, 3):
			_put(img, x, y, CONT)
	return img


def seta():
	"""Seta do jogador em 8 direções (ordem de Dir8: s, so, o, no, n, nl, l, sl)."""
	frames = []
	angulos = {"s": 90, "so": 135, "o": 180, "no": 225, "n": 270, "nl": 315, "l": 0, "sl": 45}
	s = RAMPAS["mm_seta"]
	for nome in ("s", "so", "o", "no", "n", "nl", "l", "sl"):
		img = np.zeros((9, 9, 4), np.uint8)
		a = np.radians(angulos[nome])
		f = np.array([np.cos(a), np.sin(a)])  # para onde aponta (y para baixo)
		lado = np.array([-f[1], f[0]])
		pts = [f * 3.6, -f * 2.6 + lado * 3.0, -f * 1.0, -f * 2.6 - lado * 3.0]  # ponta, asa, entalhe, asa

		# polígono côncavo: une os dois triângulos (ponta, asa, entalhe)
		tri = [(pts[0], pts[1], pts[2]), (pts[0], pts[2], pts[3])]

		def em_tri(p, t):
			s1 = (t[1][0] - t[0][0]) * (p[1] - t[0][1]) - (t[1][1] - t[0][1]) * (p[0] - t[0][0])
			s2 = (t[2][0] - t[1][0]) * (p[1] - t[1][1]) - (t[2][1] - t[1][1]) * (p[0] - t[1][0])
			s3 = (t[0][0] - t[2][0]) * (p[1] - t[2][1]) - (t[0][1] - t[2][1]) * (p[0] - t[2][0])
			return (s1 >= -0.3 and s2 >= -0.3 and s3 >= -0.3) or (s1 <= 0.3 and s2 <= 0.3 and s3 <= 0.3)
		for y in range(9):
			for x in range(9):
				p = np.array([x - 4.0, y - 4.0])
				if em_tri(p, tri[0]) or em_tri(p, tri[1]):
					v = p @ lado
					_put(img, x, y, s[0] if v < -0.5 else s[1] if v < 0.8 else s[2])
		op = img[..., 3] > 0
		viz = np.zeros_like(op)
		for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
			viz |= np.roll(np.roll(op, dy, 0), dx, 1)
		img[viz & ~op] = (*_rgb(CONT), 255)
		frames.append(img)
	return frames


def icones():
	"""Pontos 5×5 com contorno: aldeão, animal manso, animal bravo, lobo, outro jogador."""
	frames = []
	for nome in ("mm_aldeao", "mm_manso", "mm_bravo", "mm_lobo", "mm_jogador"):
		r = RAMPAS[nome]
		img = np.zeros((5, 5, 4), np.uint8)
		for y in range(5):
			for x in range(5):
				d = abs(x - 2) + abs(y - 2)
				if d <= 1:
					_put(img, x, y, r[0] if (x, y) in ((2, 1), (1, 2), (2, 2)) else r[1])
				elif d == 2 and abs(x - 2) < 2 and abs(y - 2) < 2:
					_put(img, x, y, CONT)
				elif d == 2:
					_put(img, x, y, CONT)
		frames.append(img)
	return frames
