"""Kit de interface V13 ("Ofício de Guerra"): couro escuro, latão gasto, papel de ofício e carimbos.

Peças em 9-slice (o jogo estica só o miolo; as bordas ficam com o pixel exato):
	ui/kit_painel.png        48×48, margem 9: janelas (couro costurado + cantoneiras de latão)
	ui/kit_papel.png         32×32, margem 6: papel de ofício (tooltips, diálogos, rastreador, toasts)
	ui/kit_titulo.png        32×14, margem 6: plaquinha de latão rebitada
	ui/kit_slot.png          18×18, margem 4: bolso de couro afundado
	ui/kit_slot_equip.png    18×18, margem 4: bolso de equipamento com aro de latão gasto
	ui/kit_botao.png         24×12, margem 4: botão secundário (couro com aro de latão)
	ui/kit_botao_pri.png     24×12, margem 4: botão principal (latão maciço)
	ui/kit_botao_perigo.png  24×12, margem 4: botão de perigo (couro com aro carimbo)
	ui/ic_*.png              16×16: micro-ícones de estado (cadeado, quebrado, aviso, clima)
	ui/status_*.png          16×16: 10 ícones de efeito de status (StatusView)

Usadas por src/client/ui_kit.gd e src/client/status_view.gd, ampliadas com nearest.
"""
from __future__ import annotations

import numpy as np

import paleta

RAMPAS = {
	"ui_contorno": ["#17100f"],
	"ui_couro": ["#7a5a40", "#5a402e", "#3e2c21", "#30221a", "#281d17", "#221910"],
	"ui_latao": ["#ecdcb8", "#d8bc7c", "#a98a4c", "#76602f", "#4c3d20"],
	"ui_ferro": ["#9a9c98", "#6d706c", "#4a4c49"],
	"ui_papel": ["#f4ecdc", "#efe4c8", "#e9dfc6", "#e6dbba", "#cbbd9a", "#a89670", "#2a1e16"],
	"ui_carimbo": ["#bc785c", "#a85a44", "#874232", "#5e2e20"],
	"ui_corrente": ["#e6fff8", "#7ef0e0", "#2fb8b4", "#1a6e78"],
	"ui_st_ouro": ["#ffe27a", "#e0a830", "#a86a1c"],
	"ui_st_roxo": ["#c8a0ff", "#8a5cd0", "#5a3894"],
	"ui_st_gelo": ["#a8d8ff", "#5a9ae0", "#2f5fa8"],
	"ui_st_fogo": ["#ffb04a", "#f06a20", "#b8361c"],
	"ui_st_presa": ["#ff7a6a", "#d03a30", "#8a1e20"],
	"ui_st_verde": ["#a8f0a0", "#4ac05a", "#2a7836"],
}
paleta.RAMPAS.update(RAMPAS)

C = {
	"cont": "#17100f",
	"couro_300": "#7a5a40",
	"couro_500": "#5a402e",
	"couro_700": "#3e2c21",
	"couro_800": "#30221a",
	"couro_900": "#281d17",
	"couro_950": "#221910",
	"latao_100": "#ecdcb8",
	"latao_300": "#d8bc7c",
	"latao_500": "#a98a4c",
	"latao_700": "#76602f",
	"latao_900": "#4c3d20",
	"ferro_300": "#9a9c98",
	"ferro_500": "#6d706c",
	"ferro_700": "#4a4c49",
	"papel_50": "#f4ecdc",
	"papel_75": "#efe4c8",
	"papel_100": "#e9dfc6",
	"papel_150": "#e6dbba",
	"papel_300": "#cbbd9a",
	"papel_500": "#a89670",
	"tinta_900": "#2a1e16",
	"carimbo_300": "#bc785c",
	"carimbo_500": "#a85a44",
	"carimbo_700": "#874232",
	"carimbo_900": "#5e2e20",
	"corrente_100": "#e6fff8",
	"corrente_300": "#7ef0e0",
	"corrente_500": "#2fb8b4",
	"corrente_700": "#1a6e78",
}


def _rgb(h: str) -> tuple[int, int, int]:
	h = C.get(h, h)
	return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16))


def _img(w: int, h: int) -> np.ndarray:
	return np.zeros((h, w, 4), np.uint8)


def _put(img: np.ndarray, x: int, y: int, cor: str) -> None:
	if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
		img[y, x] = (*_rgb(cor), 255)


def _rect(img: np.ndarray, x0: int, y0: int, x1: int, y1: int, cor: str) -> None:
	y0c, y1c = max(0, y0), min(img.shape[0], y1)
	x0c, x1c = max(0, x0), min(img.shape[1], x1)
	if y0c < y1c and x0c < x1c:
		img[y0c:y1c, x0c:x1c] = (*_rgb(cor), 255)


def _hline(img: np.ndarray, x0: int, x1: int, y: int, cor: str) -> None:
	_rect(img, x0, y, x1, y + 1, cor)


def _vline(img: np.ndarray, x: int, y0: int, y1: int, cor: str) -> None:
	_rect(img, x, y0, x + 1, y1, cor)


def _ascii(grid: list[str], pal: dict[str, str]) -> np.ndarray:
	img = _img(len(grid[0]), len(grid))
	for y, row in enumerate(grid):
		for x, ch in enumerate(row):
			if ch in pal:
				_put(img, x, y, pal[ch])
	return img


def _hash2(x: int, y: int, seed: int) -> int:
	n = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return n ^ (n >> 16)


def painel(w: int = 64, h: int = 64) -> np.ndarray:
	"""Moldura de couro escuro costurado com cantoneiras de latão gasto e miolo texturizado #281d17."""
	img = _img(w, h)
	_rect(img, 1, 0, w - 1, h, "cont")
	_rect(img, 0, 1, w, h - 1, "cont")
	_rect(img, 1, 1, w - 1, h - 1, "couro_700")
	_hline(img, 2, w - 2, 1, "couro_500")
	_vline(img, 1, 2, h - 2, "couro_500")
	_hline(img, 2, w - 2, h - 2, "couro_900")
	_vline(img, w - 2, 2, h - 2, "couro_900")
	# Costura repetível (período 3 px alinhado ao miolo 9..w-9)
	for x in range(9, w - 9, 3):
		_put(img, x, 3, "couro_300")
		_put(img, x + 1, 3, "couro_900")
		_put(img, x, h - 4, "couro_500")
		_put(img, x + 1, h - 4, "couro_950")
	for y in range(9, h - 9, 3):
		_put(img, 3, y, "couro_300")
		_put(img, 3, y + 1, "couro_900")
		_put(img, w - 4, y, "couro_500")
		_put(img, w - 4, y + 1, "couro_950")
	_rect(img, 5, 5, w - 5, h - 5, "latao_700")
	_hline(img, 5, w - 5, 5, "latao_500")
	_vline(img, 5, 5, h - 5, "latao_500")
	_hline(img, 5, w - 5, h - 6, "latao_900")
	_vline(img, w - 6, 5, h - 5, "latao_900")
	_rect(img, 6, 6, w - 6, h - 6, "cont")
	_rect(img, 7, 7, w - 7, h - 7, "couro_900")
	_hline(img, 7, w - 7, 7, "couro_950")
	_vline(img, 7, 7, h - 7, "couro_950")
	_hline(img, 8, w - 7, 8, "couro_950")
	_vline(img, 8, 8, h - 7, "couro_950")
	_hline(img, 8, w - 7, h - 8, "couro_800")
	_vline(img, w - 8, 8, h - 7, "couro_800")
	# Grão calmo de couro batido (tileável em 9..w-9, <10% dos pixels para contraste WCAG AAA)
	for y in range(9, h - 9):
		for x in range(9, w - 9):
			hval = _hash2(x - 9, y - 9, 17) % 100
			if hval < 5:
				_put(img, x, y, "couro_950")
				if x + 1 < w - 9 and (hval % 2 == 0):
					_put(img, x + 1, y, "couro_950")
			elif hval == 5:
				_put(img, x, y, "couro_800")
	# Cantoneiras em L de latão gasto com micro-rebites de ferro
	_rect(img, 1, 1, 8, 5, "latao_500")
	_rect(img, 1, 1, 5, 8, "latao_500")
	_hline(img, 2, 8, 1, "latao_300")
	_vline(img, 1, 2, 8, "latao_300")
	_put(img, 2, 2, "latao_100")
	_hline(img, 5, 8, 4, "latao_700")
	_vline(img, 4, 5, 8, "latao_700")
	_put(img, 3, 3, "ferro_300")
	_put(img, 4, 3, "ferro_700")
	_put(img, 3, 4, "ferro_700")
	_rect(img, w - 8, 1, w - 1, 5, "latao_500")
	_rect(img, w - 5, 1, w - 1, 8, "latao_500")
	_hline(img, w - 8, w - 2, 1, "latao_300")
	_vline(img, w - 2, 2, 8, "latao_700")
	_hline(img, w - 8, w - 5, 4, "latao_700")
	_vline(img, w - 5, 5, 8, "latao_900")
	_put(img, w - 4, 3, "ferro_300")
	_put(img, w - 3, 3, "ferro_700")
	_put(img, w - 4, 4, "ferro_700")
	_rect(img, 1, h - 5, 8, h - 1, "latao_700")
	_rect(img, 1, h - 8, 5, h - 1, "latao_700")
	_vline(img, 1, h - 8, h - 2, "latao_500")
	_hline(img, 2, 8, h - 2, "latao_900")
	_hline(img, 5, 8, h - 5, "latao_500")
	_put(img, 3, h - 4, "ferro_500")
	_put(img, 4, h - 3, "ferro_700")
	_rect(img, w - 8, h - 5, w - 1, h - 1, "latao_700")
	_rect(img, w - 5, h - 8, w - 1, h - 1, "latao_700")
	_hline(img, w - 8, w - 2, h - 2, "latao_900")
	_vline(img, w - 2, h - 8, h - 2, "latao_900")
	_put(img, w - 4, h - 4, "ferro_500")
	_put(img, w - 3, h - 3, "ferro_700")
	return img


def papel(w: int = 48, h: int = 48) -> np.ndarray:
	"""Folha de papel de ofício (#e9dfc6) com borda pixelada, cantoneiras timbradas e fibra calma."""
	img = _img(w, h)
	_rect(img, 1, 0, w - 1, h, "tinta_900")
	_rect(img, 0, 1, w, h - 1, "tinta_900")
	_rect(img, 1, 1, w - 1, h - 1, "papel_100")
	# Chanfro de luz alto-esquerda e sombra de dobra baixo-direita (pixels secos, sem gradiente)
	_hline(img, 2, w - 2, 1, "papel_50")
	_vline(img, 1, 2, h - 2, "papel_50")
	_hline(img, 2, w - 3, 2, "papel_75")
	_vline(img, 2, 2, h - 3, "papel_75")
	_hline(img, 2, w - 2, h - 2, "papel_500")
	_vline(img, w - 2, 2, h - 2, "papel_500")
	_hline(img, 2, w - 2, h - 3, "papel_300")
	_vline(img, w - 3, 2, h - 2, "papel_300")
	# Filete timbrado interno (margem 3) com micro-desgaste tileável em 6..w-6
	_hline(img, 4, w - 4, 3, "papel_500")
	_hline(img, 4, w - 4, h - 4, "papel_500")
	_vline(img, 3, 4, h - 4, "papel_500")
	_vline(img, w - 4, 4, h - 4, "papel_500")
	for x in range(8, w - 6, 9):
		_put(img, x, 3, "papel_300")
		_put(img, x + 3, h - 4, "papel_300")
	for y in range(8, h - 6, 9):
		_put(img, 3, y, "papel_300")
		_put(img, w - 4, y + 3, "papel_300")
	# Realce interno sutil junto ao filete
	_hline(img, 5, w - 5, 4, "papel_50")
	_vline(img, 4, 5, h - 5, "papel_50")
	_hline(img, 5, w - 5, h - 5, "papel_300")
	_vline(img, w - 5, 5, h - 5, "papel_300")
	# Ornamentos pixelados nos 4 cantos (dentro da margem 6×6)
	for cx, cy in ((3, 3), (w - 4, 3), (3, h - 4), (w - 4, h - 4)):
		_put(img, cx, cy, "couro_500")
	for cx, cy in ((4, 4), (w - 5, 4), (4, h - 5), (w - 5, h - 5)):
		_put(img, cx, cy, "papel_500")
	_put(img, 2, 2, "papel_50")
	_put(img, w - 3, 2, "papel_300")
	_put(img, 2, h - 3, "papel_300")
	_put(img, w - 3, h - 3, "papel_500")
	# Fibras horizontais ultra-calmas de pergaminho no centro tileável (6..w-6, ΔL<=4, zero ruído no texto)
	for y in range(6, h - 6):
		for x in range(6, w - 6):
			hval = _hash2(x - 6, y - 6, 41) % 120
			if hval == 0:
				_put(img, x, y, "papel_75")
				if x + 1 < w - 6:
					_put(img, x + 1, y, "papel_75")
				if x + 2 < w - 6:
					_put(img, x + 2, y, "papel_75")
			elif hval == 1 or hval == 2:
				_put(img, x, y, "papel_150")
				if x + 1 < w - 6:
					_put(img, x + 1, y, "papel_150")
	return img


def titulo(w: int = 40, h: int = 14) -> np.ndarray:
	"""Plaquinha de latão escovado com rebites de ferro laterais."""
	img = _img(w, h)
	_rect(img, 1, 0, w - 1, h, "cont")
	_rect(img, 0, 1, w, h - 1, "cont")
	_rect(img, 1, 1, w - 1, h - 1, "latao_500")
	_hline(img, 2, w - 2, 1, "latao_100")
	_hline(img, 2, w - 2, 2, "latao_300")
	_vline(img, 1, 2, h - 2, "latao_300")
	_hline(img, 2, w - 2, h - 2, "latao_900")
	_hline(img, 2, w - 2, h - 3, "latao_700")
	_vline(img, w - 2, 2, h - 2, "latao_700")
	# Brilho escovado discreto apenas na borda superior/inferior (fora do texto central)
	for x in range(8, w - 8, 8):
		_put(img, x, 2, "latao_100")
		_put(img, x + 4, h - 3, "latao_900")
	for rx in (3, w - 5):
		_put(img, rx, h // 2 - 1, "ferro_300")
		_put(img, rx + 1, h // 2 - 1, "ferro_500")
		_put(img, rx, h // 2, "ferro_500")
		_put(img, rx + 1, h // 2, "ferro_700")
	return img


def slot(equip: bool = False, w: int = 18, h: int = 18) -> np.ndarray:
	"""Bolso de couro afundado; `equip` ganha aro de latão gasto iluminado."""
	img = _img(w, h)
	_rect(img, 1, 0, w - 1, h, "cont")
	_rect(img, 0, 1, w, h - 1, "cont")
	if equip:
		_rect(img, 1, 1, w - 1, h - 1, "latao_500")
		_hline(img, 2, w - 2, 1, "latao_300")
		_vline(img, 1, 2, h - 2, "latao_300")
		_hline(img, 2, w - 2, h - 2, "latao_700")
		_vline(img, w - 2, 2, h - 2, "latao_700")
		for x, y in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
			_put(img, x, y, "latao_100" if y == 1 else "latao_900")
	else:
		_rect(img, 1, 1, w - 1, h - 1, "latao_700")
		_hline(img, 2, w - 2, 1, "latao_500")
		_vline(img, 1, 2, h - 2, "latao_500")
		_hline(img, 2, w - 2, h - 2, "latao_900")
		_vline(img, w - 2, 2, h - 2, "latao_900")
	_rect(img, 2, 2, w - 2, h - 2, "couro_900")
	_hline(img, 2, w - 2, 2, "cont")
	_vline(img, 2, 2, h - 2, "cont")
	_hline(img, 3, w - 2, 3, "couro_950")
	_vline(img, 3, 3, h - 2, "couro_950")
	_hline(img, 3, w - 2, h - 3, "couro_700")
	_vline(img, w - 3, 3, h - 2, "couro_700")
	# Micro-grão sutil de bolso em couro no interior (4..w-4)
	for gx, gy in ((6, 6), (11, 7), (8, 11), (12, 12)):
		_put(img, gx, gy, "couro_950")
	for gx, gy in ((10, 5), (5, 10), (9, 13)):
		_put(img, gx, gy, "couro_800")
	return img


def botao(kind: str = "normal", w: int = 32, h: int = 12) -> np.ndarray:
	"""Botão 9-slice: normal (couro+latão), primary (latão cheio), danger (couro+carimbo)."""
	img = _img(w, h)
	_rect(img, 1, 0, w - 1, h, "cont")
	_rect(img, 0, 1, w, h - 1, "cont")
	if kind == "primary":
		_rect(img, 1, 1, w - 1, h - 1, "latao_500")
		_hline(img, 2, w - 2, 1, "latao_100")
		_vline(img, 1, 2, h - 2, "latao_300")
		_hline(img, 2, w - 2, h - 2, "latao_900")
		_vline(img, w - 2, 2, h - 2, "latao_700")
		_rect(img, 2, 2, w - 2, h - 2, "latao_500")
		_hline(img, 2, w - 2, 2, "latao_300")
		_hline(img, 2, w - 2, h - 3, "latao_700")
		for rx in (2, w - 3):
			_put(img, rx, 2, "latao_100")
			_put(img, rx, h - 3, "latao_900")
	elif kind == "danger":
		_rect(img, 1, 1, w - 1, h - 1, "carimbo_500")
		_hline(img, 2, w - 2, 1, "carimbo_300")
		_hline(img, 2, w - 2, h - 2, "carimbo_700")
		_rect(img, 2, 2, w - 2, h - 2, "couro_900")
		_hline(img, 2, w - 2, 2, "carimbo_900")
		_hline(img, 2, w - 2, h - 3, "couro_950")
		for rx in (2, w - 3):
			_put(img, rx, 2, "carimbo_300")
			_put(img, rx, h - 3, "carimbo_900")
	else:
		_rect(img, 1, 1, w - 1, h - 1, "latao_500")
		_hline(img, 2, w - 2, 1, "latao_300")
		_hline(img, 2, w - 2, h - 2, "latao_700")
		_rect(img, 2, 2, w - 2, h - 2, "couro_700")
		_hline(img, 2, w - 2, 2, "couro_500")
		_hline(img, 2, w - 2, h - 3, "couro_900")
		for rx in (2, w - 3):
			_put(img, rx, 2, "latao_300")
			_put(img, rx, h - 3, "latao_900")
	return img


def ic_cadeado() -> np.ndarray:
	return _ascii([
		"................",
		".....oooooo.....",
		"....oFFffFFo....",
		"...oFf....fFo...",
		"...oFo....oFo...",
		"...oFo....oFo...",
		"..ooLooooooLoo..",
		".oLLLLLLLLLLlLo.",
		".oLLllLooLllLlo.",
		".oLllLo..olLllo.",
		".oLllLoLLolLllo.",
		".oLlllLooLllllo.",
		".oLllllllLllllo.",
		".oddddddddddddo.",
		"..oooooooooooo..",
		"................",
	], {"o": "cont", "F": "ferro_300", "f": "ferro_500", "L": "latao_300", "l": "latao_500", "d": "latao_700"})


def ic_quebrado() -> np.ndarray:
	return _ascii([
		"................",
		"..oooooooooooo..",
		".oFFffFFooFFffo.",
		".oFffffo..offFo.",
		".oFfffoo..ofFfo.",
		".oFffo..ooofffo.",
		".oFffo.oC.offfo.",
		".oFffooC..offfo.",
		"..oFfoC..ooffo..",
		"..oFfo..oCoffo..",
		"...oFo.oC.ofo...",
		"...oFooC..ofo...",
		"....ooC..ooo....",
		".....o..o.......",
		"......oo........",
		"................",
	], {"o": "cont", "F": "ferro_300", "f": "ferro_500", "C": "carimbo_300"})


def ic_aviso() -> np.ndarray:
	return _ascii([
		"................",
		".......oo.......",
		"......oCCo......",
		".....oCccCo.....",
		".....oCLLCo.....",
		"....oCcLLcCo....",
		"....oCcLLcCo....",
		"...oCccLLccCo...",
		"...oCccLLccCo...",
		"..oCcccddcccCo..",
		"..oCcccLLcccCo..",
		".oCccccLLccccCo.",
		".oCccccccccddCo.",
		".oddddddddddddo.",
		"..oooooooooooo..",
		"................",
	], {"o": "cont", "C": "carimbo_300", "c": "carimbo_500", "d": "carimbo_700", "L": "papel_50"})


def ic_clima() -> np.ndarray:
	return _ascii([
		"................",
		"......oooo......",
		"....ooPPPPoo....",
		"...oPPppppPPo...",
		"..oPpppppPppPo..",
		".oPppppppppppPo.",
		".oPppdddddddppPo",
		"..ooddddddddooo.",
		"....oooooooo....",
		"...oCo..oCo.oCo.",
		"..oCo..oCo.oCo..",
		"..oo...oo..oo...",
		"....oCo..oCo....",
		"...oCo..oCo.....",
		"...oo...oo......",
		"................",
	], {"o": "cont", "P": "papel_50", "p": "papel_100", "d": "papel_300", "C": "corrente_300"})


# 10 ícones de status 16×16 (migração dos antigos 9×9 ASCII de status_view.gd)
_STATUS_SPECS: dict[str, tuple[list[str], dict[str, str]]] = {
	"atordoado": ([
		"................",
		"...oo......oo...",
		"..oAAo....oAAo..",
		".oABBAo..oABBAo.",
		"..oBBo....oBBo..",
		"...oo......oo...",
		".......oo.......",
		"......oAAo......",
		".....oABBAo.....",
		"......oBBo......",
		"....oo.oo.oo....",
		"...oCCooooCCo...",
		"....ooCCCCoo....",
		"......oooo......",
		"................",
		"................",
	], {"o": "cont", "A": "#ffe27a", "B": "#e0a830", "C": "#a86a1c"}),
	"preso": ([
		"................",
		"..ooo......ooo..",
		".oAAao....oAAao.",
		".oAaBAo..oABaAo.",
		"..ooABaooaBAoo..",
		"....oABooBAo....",
		"....ooAAAAoo....",
		".....oABBAo.....",
		"....ooABBAoo....",
		"....oABooBAo....",
		"..ooABaooaBAoo..",
		".oAaBAo..oABaAo.",
		".oABao....oaBAo.",
		"..ooo......ooo..",
		"................",
		"................",
	], {"o": "cont", "A": "#c8a0ff", "B": "#8a5cd0", "a": "#5a3894"}),
	"lento": ([
		"................",
		".......oo.......",
		"......oAAo......",
		".....oABBAo.....",
		"....oABCCBAo....",
		"...oABCaaCBAo...",
		"..oABCaAAaCBAo..",
		"..oABCaAAaCBAo..",
		"...oABCaaCBAo...",
		"....oABCCBAo....",
		".....oABBAo.....",
		"......oCCo......",
		".......oo.......",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "#a8d8ff", "B": "#5a9ae0", "C": "#2f5fa8", "a": "#e6fff8"}),
	"desequilibrado": ([
		"................",
		"..oo........oo..",
		".oAAo......oBBo.",
		"..oAAo....oBBo..",
		"...oAAo..oBBo...",
		"....oAAooBBo....",
		".....oAAAAo.....",
		".....oABBAo.....",
		"....oBBoAAo.....",
		"...oBBo..oAAo...",
		"..oBBo....oAAo..",
		".oCCo......oCCo.",
		"..oo........oo..",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "papel_50", "B": "latao_300", "C": "latao_700"}),
	"em_brasa": ([
		"................",
		".......oo.......",
		"......oAAo......",
		".....oABBAo.....",
		".....oABBAo.....",
		"....oABCCBAo....",
		"...oABCCCCBAo...",
		"...oABCaACBAo...",
		"..oABCaAAAaBAo..",
		"..oABCAAAAaBAo..",
		"..oABCCAAaCBAo..",
		"...oABCCCCBAo...",
		"....oBCCCCBo....",
		".....oooooo.....",
		"................",
		"................",
	], {"o": "cont", "A": "#ffb04a", "B": "#f06a20", "C": "#b8361c", "a": "#ffe27a"}),
	"presa": ([
		"................",
		".....oooooo.....",
		"...ooAAAAAAoo...",
		"..oAAooooooAAo..",
		".oAAo..oo..oAAo.",
		".oAo..oCCo..oAo.",
		".oAo.oCAaCo.oAo.",
		".oAo.oCaaCo.oAo.",
		".oAo..oCCo..oAo.",
		".oAAo..oo..oAAo.",
		"..oBBo....oBBo..",
		"...ooBBBBBBoo...",
		".....oooooo.....",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "#ff7a6a", "B": "#d03a30", "C": "#8a1e20", "a": "papel_50"}),
	"defesa": ([
		"................",
		"..oooooooooooo..",
		".oAAAAAAAAAAAAo.",
		".oAAABBBBBBBBAo.",
		".oAAABBBBBBBBAo.",
		".oAAABBCCBBBBAo.",
		"..oAABCCCCBBAo..",
		"..oAABCCCCBBAo..",
		"...oABBCCBBAo...",
		"...oABBBBBBAo...",
		"....oABBBBAo....",
		".....oABBAo.....",
		"......oBBo......",
		".......oo.......",
		"................",
		"................",
	], {"o": "cont", "A": "ferro_300", "B": "ferro_500", "C": "papel_50"}),
	"ataque": ([
		"................",
		"...........ooo..",
		"..........oAAo..",
		".........oABAo..",
		"........oABAo...",
		".......oABAo....",
		"..oo..oABAo.....",
		".oCCooABAo......",
		"..oCCABAo.......",
		"...oCCCo........",
		"..oCCoCCo.......",
		".oDDo..oo.......",
		".ooo............",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "#ff7a6a", "B": "carimbo_500", "C": "latao_300", "D": "latao_700"}),
	"escudo": ([
		"................",
		".....oooooo.....",
		"...ooAAAAAAoo...",
		"..oAABBBBBBAao..",
		".oAABCCCCCCBAao.",
		".oABCCaaaaCCBAo.",
		".oABCCaaaaCCBAo.",
		".oABCCaaaaCCBAo.",
		".oAABCCCCCCBAAo.",
		"..oAABBBBBBAao..",
		"...ooBBBBBBoo...",
		".....oooooo.....",
		"................",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "corrente_100", "B": "corrente_300", "C": "corrente_500", "a": "corrente_100"}),
	"regenera": ([
		"................",
		"......oooo......",
		"......oAAo......",
		"......oABo......",
		"...ooooABoooo...",
		"..oAAAABBBAAAo..",
		"..oABBBBBBBBBo..",
		"...ooooBBoooo...",
		"......oBBo......",
		".....oBCCBo.....",
		"....oBCo.oBCo...",
		"...oBCo...oBCo..",
		"...ooo.....ooo..",
		"................",
		"................",
		"................",
	], {"o": "cont", "A": "#a8f0a0", "B": "#4ac05a", "C": "#2a7836"}),
}


def status_icon(name: str) -> np.ndarray:
	grid, pal = _STATUS_SPECS[name]
	return _ascii(grid, pal)


PECAS: dict[str, object] = {
	"kit_painel": painel,
	"kit_papel": papel,
	"kit_titulo": titulo,
	"kit_slot": slot,
	"kit_slot_equip": lambda: slot(True),
	"kit_botao": lambda: botao("normal"),
	"kit_botao_pri": lambda: botao("primary"),
	"kit_botao_perigo": lambda: botao("danger"),
	"ic_cadeado": ic_cadeado,
	"ic_quebrado": ic_quebrado,
	"ic_aviso": ic_aviso,
	"ic_clima": ic_clima,
	**{f"status_{n}": (lambda k=n: status_icon(k)) for n in _STATUS_SPECS},
}


if __name__ == "__main__":
	from pathlib import Path
	from PIL import Image

	out_dir = Path(__file__).resolve().parents[2] / "assets" / "art" / "ui"
	out_dir.mkdir(parents=True, exist_ok=True)
	for nome, fn in PECAS.items():
		if not nome.startswith("kit_"):
			continue
		arr = fn()
		Image.fromarray(arr, "RGBA").save(out_dir / f"{nome}.png")
		print(f"{nome}.png -> {arr.shape[1]}x{arr.shape[0]}")
