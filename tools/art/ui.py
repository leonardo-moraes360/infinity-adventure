"""Itens e HUD: ícones de poção (16×16) e barras de vida, mana, estamina e XP.

Poções: frasco redondo de vidro com rolha, líquido com menisco e brilho do vidro no
alto-esquerda; contorno completo. Barras: moldura em 9-slice (margem 3 px) e
preenchimentos que repetem na horizontal, com ícone 9×9 de cada recurso.
"""
from __future__ import annotations

import numpy as np

import paleta

CONT = paleta.CONTORNO
RAMPAS = {
	"vida": ["#ff8a7a", "#ff6a5a", "#d8342c", "#8e1c1c"],
	"mana": ["#a8c8ff", "#7aa8ff", "#3a64d8", "#22388e"],
	"estamina": ["#d0f890", "#a6ec6a", "#5cbc36", "#2e7a22"],
	"xp": ["#fff0a0", "#f0d060", "#c09030", "#80581e"],
	"vidro": ["#f4fbff", "#bcd8e6", "#86a8bc"],
	"rolha": ["#b88a5a", "#8a5a30", "#5e3a20"],
	"moldura": ["#6a5a4a", "#4a3e34", "#2e2620"],
	"ouro_ui": ["#f8e890", "#f0d060", "#c09030"],
	"vazio": ["#2a2230", "#1e1824"],
}
paleta.RAMPAS.update({f"ui_{k}": v for k, v in RAMPAS.items()})


def _hex(h):
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def _contorno(img):
	op = img[..., 3] > 0
	out = np.zeros_like(op)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		sh = np.zeros_like(op)
		ys = slice(max(dy, 0), op.shape[0] + min(dy, 0))
		yd = slice(max(-dy, 0), op.shape[0] + min(-dy, 0))
		xs = slice(max(dx, 0), op.shape[1] + min(dx, 0))
		xd = slice(max(-dx, 0), op.shape[1] + min(-dx, 0))
		sh[yd, xd] = op[ys, xs]
		out |= sh
	out &= ~op
	img[out] = _hex(CONT)
	return img


def pocao(tipo: str) -> np.ndarray:
	liq = RAMPAS[tipo]
	vid = RAMPAS["vidro"]
	rol = RAMPAS["rolha"]
	img = np.zeros((16, 16, 4), np.uint8)
	cx, cy, r = 7.5, 10.0, 5.2
	luz = np.array([-0.6, -0.65, 0.45])
	luz /= np.linalg.norm(luz)
	for y in range(16):
		for x in range(16):
			dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
			d2 = dx * dx + dy * dy
			if d2 <= 1.0:
				nz = np.sqrt(max(0.0, 1 - d2))
				lam = np.dot([dx, dy, nz], luz)
				if y + 0.5 < 7.6:  # ar no topo do frasco: vidro
					img[y, x] = _hex(vid[1] if lam > 0.2 else vid[2])
				else:
					k = 0 if lam > 0.75 else 1 if lam > 0.35 else 2 if lam > -0.1 else 3
					img[y, x] = _hex(liq[k])
	# menisco claro na superfície do líquido
	for x in range(4, 12):
		if img[8, x, 3]:
			img[8, x] = _hex(liq[0])
	# gargalo e rolha
	for y in range(3, 6):
		for x in range(6, 10):
			img[y, x] = _hex(vid[1] if x < 8 else vid[2])
	for y in range(1, 3):
		for x in range(6, 10):
			img[y, x] = _hex(rol[0] if (x == 6 or y == 1) else rol[1] if x < 9 else rol[2])
	img[5, 5] = img[5, 10] = _hex(vid[2])  # aba do gargalo
	# brilho do vidro (alto-esquerda) e reflexo pequeno embaixo à direita
	for x, y in ((4, 8), (4, 9), (5, 7), (5, 8), (6, 4)):
		img[y, x] = _hex(vid[0])
	img[12, 10] = _hex(liq[0])
	return _contorno(img)


def icone(tipo: str) -> np.ndarray:
	"""Ícones 9×9 (sem contorno extra: já desenhados com contorno)."""
	desenhos = {
		"vida": [".oo...oo.", "oAAo.oAao", "oAaaoaaao", "oaaaaaaso", ".oaaaaso.", "..oaaso..", "...oso...", "....o....", "........."],
		"mana": ["....o....", "...oAo...", "..oAao...", "..oAaao..", ".oAaaaso.", ".oaaaaso.", ".oaaasso.", "..ossso..", "...ooo..."],
		"estamina": ["....ooo..", "...oAao..", "..oAao...", ".oAaaooo.", "oaaaaaao.", ".oooaao..", "...oao...", "..oao....", "..oo....."],
		"xp": ["....o....", "...oAo...", "ooooAaooo", "oAAAaaaso", ".oAaaaso.", "..oaaso..", ".oaoooso.", ".ooo.ooo.", "........."],
	}
	r = RAMPAS[tipo]
	leg = {"o": CONT, "A": r[0], "a": r[1], "s": r[2]}
	img = np.zeros((9, 9, 4), np.uint8)
	for y, linha in enumerate(desenhos[tipo]):
		for x, ch in enumerate(linha):
			if ch in leg:
				img[y, x] = _hex(leg[ch])
	return img


def barra_moldura(w=52, h=8) -> np.ndarray:
	"""Moldura 9-slice (margem 3 px): madeira escura com cantos dourados e fundo vazio."""
	m = RAMPAS["moldura"]
	o = RAMPAS["ouro_ui"]
	v = RAMPAS["vazio"]
	img = np.zeros((h, w, 4), np.uint8)
	img[:, :] = _hex(CONT)
	img[1:-1, 1:-1] = _hex(m[1])
	img[1, 1:-1] = _hex(m[0])
	img[-2, 1:-1] = _hex(m[2])
	img[2:-2, 2:-2] = _hex(v[0])
	img[2, 2:-2] = _hex(v[1])
	for (y, x) in ((1, 1), (1, w - 2), (h - 2, 1), (h - 2, w - 2)):
		img[y, x] = _hex(o[0])
	for (y, x) in ((1, 2), (2, 1), (1, w - 3), (2, w - 2), (h - 2, 2), (h - 3, 1), (h - 2, w - 3), (h - 3, w - 2)):
		img[y, x] = _hex(o[2])
	return img


def barra_preenchimento(tipo: str, w=8, h=4) -> np.ndarray:
	"""Faixa que repete na horizontal: brilho em cima, base, sombra embaixo."""
	r = RAMPAS[tipo]
	img = np.zeros((h, w, 4), np.uint8)
	img[:, :] = _hex(r[1])
	img[0, :] = _hex(r[0])
	img[-1, :] = _hex(r[3])
	if h > 3:
		img[-2, :] = _hex(r[2])
	img[1, ::4] = _hex(r[0])  # brilho pontilhado
	return img
