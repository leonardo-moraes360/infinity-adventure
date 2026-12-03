"""Minimapa do HUD com o relógio de dia e noite dentro: uma faixa curva na metade de
cima do círculo mostra o céu do momento, e o sol (de dia) ou a lua (de noite) anda
por ela da esquerda (nascer) para a direita (pôr).

Camadas (ampliadas 3× com nearest pelo HUD):
	ui/minimapa_mascara.png   80×80, disco branco: recorta o mapa em círculo
	ui/minimapa_ceu.png       8 frames 80×80: a faixa do céu (madrugada ... noite)
	ui/minimapa_sol.png, minimapa_lua.png   7×7
	ui/minimapa_moldura.png   80×80, aro de madeira com cravos e o filete dourado que
	                          separa a faixa do céu do mapa
	ui/minimapa_seta.png      8 frames de 9×9 (s, so, o, no, n, nl, l, sl: ordem de Dir8)
	ui/minimapa_icones.png    5 frames de 5×5: aldeão, animal manso, animal bravo, lobo,
	                          outro jogador (o Mestre usa a estrela da moldura em ouro)
O mapa em si é gerado no jogo a partir dos dados do mundo (src/client/minimap.gd).
"""
from __future__ import annotations

import numpy as np

import paleta
import relogio as Rl

W, H = 80, 80
CX, CY = 40, 40  # centro do círculo
R = 35.0  # raio da janela do mapa
R_FAIXA = 28.0  # a faixa do céu vai de R_FAIXA a R, na metade de cima
R_ASTRO = 31.5  # trajeto do sol e da lua no meio da faixa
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
	# cravos nos quatro pontos cardeais
	for ang in (0, 90, 180, 270):
		a = np.radians(ang)
		x = int(round(CX + np.cos(a) * (R + 1.8) - 0.5))
		y = int(round(CY - np.sin(a) * (R + 1.8) - 0.5))
		for dx, dy, k in ((0, 0, 0), (1, 0, 1), (0, 1, 1), (1, 1, 2)):
			_put(img, x + dx, y + dy, o[k])
	# filete que separa a faixa do céu do mapa, com tampas douradas no horizonte
	for y in range(H):
		for x in range(W):
			dd = d[y, x]
			if yy[y, x] < CY and R_FAIXA - 1.4 <= dd < R_FAIXA:
				_put(img, x, y, CONT)
			elif yy[y, x] < CY and R_FAIXA - 2.4 <= dd < R_FAIXA - 1.4:
				_put(img, x, y, o[2])
	for lado in (-1, 1):
		x0 = int(CX + lado * (R_FAIXA + R) / 2)
		for dx in range(-4, 4):
			_put(img, x0 + dx, CY - 1, CONT)
			_put(img, x0 + dx, CY, o[1] if dx % 2 else o[2])
			_put(img, x0 + dx, CY + 1, CONT)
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


def _faixa():
	yy, xx = np.mgrid[0:H, 0:W] + 0.5
	d = np.hypot(xx - CX, yy - CY)
	return (d >= R_FAIXA) & (d <= R) & (yy < CY), d


def ceus():
	"""A faixa do céu nos 8 momentos de relogio.CEUS: do alto (borda de fora) ao horizonte
	(borda de dentro), com estrelas à noite e nuvens pequenas de dia."""
	faixa, d = _faixa()
	saida = []
	for nome, _f, _t, _h, estrelas, nuvens in Rl.CEUS:
		cores = Rl.RAMPAS[f"rel_ceu_{nome}"]
		img = np.zeros((H, W, 4), np.uint8)
		rng = np.random.default_rng(5)
		for y in range(H):
			for x in range(W):
				if not faixa[y, x]:
					continue
				t = (R - d[y, x]) / (R - R_FAIXA) * len(cores)
				k = int(np.clip(t, 0, len(cores) - 1))
				if t - k < 0.25 and k > 0 and (x + y) % 2 == 0:
					k -= 1
				_put(img, x, y, cores[k])
		if estrelas:
			for _ in range(int(26 * estrelas)):
				a = rng.uniform(0.05, np.pi - 0.05)
				r = rng.uniform(R_FAIXA + 1, R - 1)
				x, y = int(CX + np.cos(a) * r), int(CY - np.sin(a) * r)
				if faixa[y, x]:
					_put(img, x, y, Rl.RAMPAS["rel_estrela"][int(rng.integers(0, 2))])
		if nuvens:
			for a0 in (0.7, 2.2):
				for k in range(5):
					a = a0 + k * 0.035
					for r in (R - 2.5, R - 3.5):
						x, y = int(CX + np.cos(a) * r), int(CY - np.sin(a) * r)
						if faixa[y, x]:
							_put(img, x, y, Rl.RAMPAS["rel_nuvem"][0 if r > R - 3 else 1])
		saida.append(img)
	return saida


def sol():
	img = np.zeros((7, 7, 4), np.uint8)
	r = Rl.RAMPAS["rel_sol"]
	for y in range(7):
		for x in range(7):
			dd = np.hypot(x - 3, y - 3)
			if dd <= 2.2:
				_put(img, x, y, r[0] if x + y < 5 else r[1] if dd < 1.6 else r[2])
	for x, y in ((3, 0), (3, 6), (0, 3), (6, 3)):
		_put(img, x, y, r[3])
	return img


def lua():
	img = np.zeros((7, 7, 4), np.uint8)
	r = Rl.RAMPAS["rel_lua"]
	for y in range(7):
		for x in range(7):
			if np.hypot(x - 3, y - 3) <= 2.8 and np.hypot(x - 4.6, y - 2.2) > 2.2:
				_put(img, x, y, r[0] if x < 3 else r[1])
	return img
