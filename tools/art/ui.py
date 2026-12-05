"""Itens e HUD: ícones de poção (16×16) e barras V13 ("Ofício de Guerra").

Barras: moldura 9-slice (margem 3 px) em couro escuro e latão gasto, preenchimentos que
repetem na horizontal (vida, mana, estamina, XP, barra-fantasma e peso), e ícones 9×9.
"""
from __future__ import annotations

import numpy as np

import paleta

CONT = "#17100f"
RAMPAS = {
	"vida": ["#e46a54", "#c8402e", "#a42e22", "#741e18"],
	"mana": ["#7c9cf0", "#4a6ad0", "#344ea8", "#223474"],
	"estamina": ["#9ed266", "#6fa83e", "#52842e", "#365c1e"],
	"xp": ["#efe0b4", "#d8bc7c", "#a98a4c", "#76602f"],
	"fantasma": ["#f4ecdc", "#e9dfc6", "#cbbd9a", "#a89670"],
	"peso": ["#d8bc7c", "#a98a4c", "#76602f", "#4c3d20"],
	"peso_pesado": ["#e0a858", "#c48438", "#8f5c24", "#5c3a18"],
	"peso_travado": ["#c8725a", "#a85a44", "#874232", "#5a2a20"],
	"vidro": ["#f4fbff", "#bcd8e6", "#86a8bc"],
	"rolha": ["#b88a5a", "#8a5a30", "#5e3a20"],
	"moldura": ["#a98a4c", "#76602f", "#4c3d20"],
	"ouro_ui": ["#efe0b4", "#d8bc7c", "#a98a4c"],
	"vazio": ["#281d17", "#1f1611"],
	"contorno_ui": [CONT],
}
paleta.RAMPAS.update({f"ui_{k}": v for k, v in RAMPAS.items()})


def _hex(h: str) -> tuple[int, int, int, int]:
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def _contorno(img: np.ndarray) -> np.ndarray:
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
				if y + 0.5 < 7.6:
					img[y, x] = _hex(vid[1] if lam > 0.2 else vid[2])
				else:
					k = 0 if lam > 0.75 else 1 if lam > 0.35 else 2 if lam > -0.1 else 3
					img[y, x] = _hex(liq[k])
	for x in range(4, 12):
		if img[8, x, 3]:
			img[8, x] = _hex(liq[0])
	for y in range(3, 6):
		for x in range(6, 10):
			img[y, x] = _hex(vid[1] if x < 8 else vid[2])
	for y in range(1, 3):
		for x in range(6, 10):
			img[y, x] = _hex(rol[0] if (x == 6 or y == 1) else rol[1] if x < 9 else rol[2])
	img[5, 5] = img[5, 10] = _hex(vid[2])
	for x, y in ((4, 8), (4, 9), (5, 7), (5, 8), (6, 4)):
		img[y, x] = _hex(vid[0])
	img[12, 10] = _hex(liq[0])
	return _contorno(img)


def icone(tipo: str) -> np.ndarray:
	"""Ícones 9×9 (já desenhados com contorno)."""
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


def barra_moldura(w: int = 52, h: int = 8) -> np.ndarray:
	"""Moldura 9-slice (margem 3 px): latão gasto com cantos iluminados e trilho couro_900."""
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
		img[y, x] = _hex(o[1] if y == 1 else m[1])
	for (y, x) in ((1, 2), (2, 1), (1, w - 3), (2, w - 2), (h - 2, 2), (h - 3, 1), (h - 2, w - 3), (h - 3, w - 2)):
		img[y, x] = _hex(o[2])
	return img


def barra_preenchimento(tipo: str, w: int = 8, h: int = 4) -> np.ndarray:
	"""Faixa que repete na horizontal: brilho em cima, base, sombra embaixo."""
	r = RAMPAS[tipo]
	img = np.zeros((h, w, 4), np.uint8)
	img[:, :] = _hex(r[1])
	img[0, :] = _hex(r[0])
	img[-1, :] = _hex(r[3])
	if h > 3:
		img[-2, :] = _hex(r[2])
	img[1, ::4] = _hex(r[0])
	return img
