"""Marcador de hora do HUD: janela em arco com o céu do momento, sol ou lua cruzando e a
silhueta da vila na frente, numa moldura de madeira com cravos dourados.

Camadas (todas 68×38, empilhadas nesta ordem pelo HUD, ampliadas 3× com nearest):
	ui/relogio_ceu.png        8 céus lado a lado (madrugada, nascer, manhã, meio-dia,
	                          tarde, pôr, anoitecer, noite), só dentro do arco
	ui/relogio_sol.png        11×11
	ui/relogio_lua.png        9×9
	ui/relogio_paisagem.png   morros, casas e pinheiros na base do arco
	ui/relogio_moldura.png    moldura
O sol e a lua andam num arco de raio RAIO em volta de (CX, CY).
"""
from __future__ import annotations

import numpy as np

import paleta

W, H = 68, 38
CX, CY = 34, 34  # centro do arco (na base)
R_JANELA = 29.5
RAIO = 21.0  # trajeto do sol e da lua

# (nome, fase de referência, cor do alto, cor do horizonte, estrelas, nuvens)
CEUS = [
	("madrugada", 0.94, "#1a1e48", "#3c3c72", 1.0, False),
	("nascer", 0.02, "#4a5a9a", "#f2a070", 0.2, False),
	("manha", 0.10, "#6aa8e8", "#c0e0f6", 0.0, True),
	("meio_dia", 0.25, "#4a8ee0", "#a8d4f8", 0.0, True),
	("tarde", 0.40, "#5a96d6", "#ead2a2", 0.0, True),
	("por", 0.49, "#5a4a8a", "#f28a50", 0.0, False),
	("anoitecer", 0.56, "#2a2a62", "#8c4a6a", 0.5, False),
	("noite", 0.75, "#0e1230", "#262a5c", 1.0, False),
]
SOMBRA = paleta.CONTORNO
RAMPAS = {
	"rel_madeira": ["#a87a4a", "#86603a", "#5e422a", "#3e2c1e"],
	"rel_ouro": ["#f8e890", "#f0d060", "#c09030"],
	"rel_morro": ["#3e5a40", "#2e4632", "#223424"],
	"rel_casa": ["#5a4a44", "#c8a868", "#3a2e2a"],
	"rel_sol": ["#fff8d0", "#ffe070", "#f8b040", "#e08a30"],
	"rel_lua": ["#f4f4ff", "#c8ccec", "#9098c8"],
	"rel_nuvem": ["#ffffff", "#dce8f4"],
	"rel_estrela": ["#ffffff", "#c8d0ff"],
}


def _rgb(h):
	return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _mix(a, b, t):
	ra, rb = _rgb(a), _rgb(b)
	return "#" + "".join("%02x" % int(round(x + (y - x) * t)) for x, y in zip(ra, rb))


def _faixas(topo, horizonte, n=5):
	return [_mix(topo, horizonte, i / (n - 1)) for i in range(n)]


# cores dos céus entram na paleta mestre como rampas próprias
for _nome, _f, _t, _h, _e, _n in CEUS:
	RAMPAS[f"rel_ceu_{_nome}"] = _faixas(_t, _h)
paleta.RAMPAS.update(RAMPAS)


def _janela():
	yy, xx = np.mgrid[0:H, 0:W] + 0.5
	return (np.hypot(xx - CX, yy - CY) <= R_JANELA) & (yy < CY)


def _img():
	return np.zeros((H, W, 4), np.uint8)


def _put(img, x, y, cor):
	if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
		img[y, x] = (*_rgb(cor), 255)


def ceu(nome, topo, horiz, estrelas, nuvens, semente=3):
	"""Céu em 5 faixas do alto ao horizonte, com transição pontilhada de 1 linha."""
	img = _img()
	jan = _janela()
	faixas = RAMPAS[f"rel_ceu_{nome}"]
	y0 = CY - R_JANELA
	alt = CY - y0
	for y in range(H):
		for x in range(W):
			if not jan[y, x]:
				continue
			t = (y - y0) / alt * len(faixas)
			k = int(np.clip(t, 0, len(faixas) - 1))
			frac = t - k
			if frac < 0.22 and k > 0 and (x + y) % 2 == 0:
				k -= 1  # pontilhado na borda entre faixas
			_put(img, x, y, faixas[k])
	rng = np.random.default_rng(semente)
	if estrelas:
		for _ in range(int(18 * estrelas)):
			x, y = int(rng.integers(6, W - 6)), int(rng.integers(6, CY - 8))
			if jan[y, x]:
				_put(img, x, y, RAMPAS["rel_estrela"][int(rng.integers(0, 2))])
		if estrelas >= 1.0:  # duas estrelas maiores em cruz
			for x, y in ((18, 12), (47, 9)):
				for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
					if jan[y + dy, x + dx]:
						_put(img, x + dx, y + dy, RAMPAS["rel_estrela"][0 if (dx, dy) == (0, 0) else 1])
	if nuvens:
		for cx, cy, w in ((16, 14, 9), (46, 19, 11)):
			for x in range(cx - w // 2, cx + w // 2 + 1):
				for y in (cy, cy + 1):
					if jan[y, x]:
						_put(img, x, y, RAMPAS["rel_nuvem"][1 if y == cy + 1 else 0])
			for x in range(cx - w // 4, cx + w // 4 + 1):
				if jan[cy - 1, x]:
					_put(img, x, cy - 1, RAMPAS["rel_nuvem"][0])
	return img


def ceus():
	return [ceu(n, t, h, e, nv) for n, _f, t, h, e, nv in CEUS]


def sol():
	img = np.zeros((11, 11, 4), np.uint8)
	r = RAMPAS["rel_sol"]
	c = 5
	for y in range(11):
		for x in range(11):
			d = np.hypot(x - c, y - c)
			if d <= 3.2:
				k = 0 if (x - c) + (y - c) < -2 else 1 if d < 2.4 else 2
				_put(img, x, y, r[k])
	for dx, dy in ((0, -5), (0, 5), (-5, 0), (5, 0), (-4, -4), (4, -4), (-4, 4), (4, 4)):
		_put(img, c + dx, c + dy, r[3])
		_put(img, c + int(dx * 0.8), c + int(dy * 0.8), r[2])
	return img


def lua():
	img = np.zeros((9, 9, 4), np.uint8)
	r = RAMPAS["rel_lua"]
	for y in range(9):
		for x in range(9):
			d1 = np.hypot(x - 4, y - 4)
			d2 = np.hypot(x - 6, y - 3)
			if d1 <= 3.6 and d2 > 3.0:
				_put(img, x, y, r[0] if d1 < 2.2 and x < 4 else r[1] if d1 < 3.0 else r[2])
	_put(img, 2, 5, r[2])  # cratera
	return img


def paisagem():
	"""Morros, três casinhas com janela acesa e pinheiros, recortados pela janela do arco."""
	img = _img()
	jan = _janela()
	m = RAMPAS["rel_morro"]
	xs = np.arange(W)
	morro1 = CY - 6 - 3 * np.sin((xs - 8) / 10.0)
	morro2 = CY - 4 - 2 * np.sin((xs + 6) / 7.0)
	for x in range(W):
		for y in range(H):
			if not jan[y, x]:
				continue
			if y >= morro2[x]:
				_put(img, x, y, m[1] if y > morro2[x] + 1 else m[0])
			elif y >= morro1[x]:
				_put(img, x, y, m[2])
	c = RAMPAS["rel_casa"]
	for hx, hy in ((24, 27), (31, 28), (40, 27)):
		for y in range(hy, hy + 4):
			for x in range(hx, hx + 5):
				_put(img, x, y, c[0])
		for k in range(3):  # telhado
			for x in range(hx - 1 + k, hx + 6 - k):
				_put(img, x, hy - 1 - k, c[2])
		_put(img, hx + 2, hy + 1, c[1])  # janela acesa
	for px in (12, 16, 52, 56):
		base = int(morro2[px]) - 1
		for k in range(6):
			for x in range(px - (5 - k) // 2, px + (5 - k) // 2 + 1):
				_put(img, x, base - k, m[2])
	img[~jan] = 0
	return img


def moldura():
	img = _img()
	yy, xx = np.mgrid[0:H, 0:W] + 0.5
	d = np.hypot(xx - CX, yy - CY)
	mad = RAMPAS["rel_madeira"]
	anel = (d > R_JANELA) & (d <= R_JANELA + 3.6) & (yy < CY)
	base = (yy >= CY) & (yy < CY + 4) & (xx > CX - R_JANELA - 3.6) & (xx < CX + R_JANELA + 3.6)
	for y in range(H):
		for x in range(W):
			if anel[y, x]:
				k = 0 if d[y, x] < R_JANELA + 1.0 else 1 if d[y, x] < R_JANELA + 2.6 else 2
				_put(img, x, y, mad[k])
			elif base[y, x]:
				_put(img, x, y, mad[0] if y == CY else mad[1] if y < CY + 3 else mad[3])
	# contorno externo
	op = img[..., 3] > 0
	viz = np.zeros_like(op)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz |= np.roll(np.roll(op, dy, 0), dx, 1)
	borda = viz & ~op & ~_janela()
	img[borda] = (*_rgb(SOMBRA), 255)
	# cravos dourados: nas pontas, no alto e a 45°
	o = RAMPAS["rel_ouro"]
	for ang in (0, 45, 90, 135, 180):
		a = np.radians(ang)
		x = int(round(CX + np.cos(a) * (R_JANELA + 1.8)))
		y = int(round(CY - np.sin(a) * (R_JANELA + 1.8)))
		if ang in (0, 180):
			y = CY + 1
		_put(img, x, y, o[0])
		_put(img, x + 1, y, o[1])
		_put(img, x, y + 1, o[1])
		_put(img, x + 1, y + 1, o[2])
	return img
