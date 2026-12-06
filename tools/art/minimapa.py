"""Minimapa do HUD com o relógio de dia e noite dentro: uma faixa curva na metade de
cima do círculo mostra o céu do momento, e o sol (de dia) ou a lua (de noite) anda
por ela da esquerda (nascer) para a direita (pôr). Na metade de baixo, o aro circular
integrado exibe o medalhão de Clima e os medalhões de Status ativos.

Camadas (ampliadas 2× com nearest pelo HUD — mesma densidade de pixel de UiKit.SCALE = 2):
	ui/minimapa_mascara.png       120×120, disco branco: recorta o mapa em círculo
	ui/minimapa_ceu.png           8 frames 120×120: a faixa do céu (madrugada ... noite)
	ui/minimapa_sol.png, lua.png  11×11
	ui/minimapa_moldura.png       120×120, aro de madeira com cravos e filete dourado
	ui/minimapa_seta.png          8 frames de 13×13 (s, so, o, no, n, nl, l, sl: Dir8)
	ui/minimapa_icones.png        5 frames de 7×7: aldeão, manso, bravo, lobo, jogador
	ui/minimapa_aro_inferior.png  126×48, aro curvo de couro e latão acoplado à base
	ui/minimapa_medalhao.png      5 frames de 19×19: clima, clima+efeito, buff, debuff, hover
	ui/clima_icones.png           7 frames de 13×13: os 7 climas de data/cenario/clima.json
O mapa em si é gerado no jogo a partir dos dados do mundo (src/client/minimap.gd).
"""
from __future__ import annotations

import numpy as np

import paleta
import relogio as Rl

W, H = 120, 120
CX, CY = 60, 60  # centro do círculo
R = 52.5  # raio da janela do mapa (52.5 × 2 = 105 px de tela)
R_FAIXA = 42.0  # a faixa do céu vai de R_FAIXA a R, na metade de cima
R_ASTRO = 47.25  # trajeto do sol e da lua no meio da faixa
ARROW_SZ = 13
ICON_SZ = 7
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


def _outline4(img: np.ndarray) -> np.ndarray:
	op = img[..., 3] > 0
	viz = np.zeros_like(op)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		sh = np.zeros_like(op)
		ys = slice(max(dy, 0), op.shape[0] + min(dy, 0))
		yd = slice(max(-dy, 0), op.shape[0] + min(-dy, 0))
		xs = slice(max(dx, 0), op.shape[1] + min(dx, 0))
		xd = slice(max(-dx, 0), op.shape[1] + min(-dx, 0))
		sh[yd, xd] = op[ys, xs]
		viz |= sh
	img[viz & ~op] = (*_rgb(CONT), 255)
	return img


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
	o = Rl.RAMPAS["rel_ouro"]
	anel = (d > R) & (d <= R + 5.4)
	for y in range(H):
		for x in range(W):
			if anel[y, x]:
				dd = d[y, x]
				# filete interno fino de latão na borda do vidro + corpo de madeira biselada
				if dd < R + 1.1:
					lit_in = (x - CX) + (y - CY) < 8
					_put(img, x, y, o[1] if lit_in else o[2])
					continue
				k = 0 if dd < R + 2.1 else 1 if dd < R + 4.1 else 2
				# luz do alto-esquerda no aro
				if k == 1 and (x - CX) + (y - CY) > 26:
					k = 2
				elif k == 0 and (x - CX) + (y - CY) > 36:
					k = 1
				_put(img, x, y, mad[k])
	op = img[..., 3] > 0
	viz = np.zeros_like(op)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		sh = np.zeros_like(op)
		ys = slice(max(dy, 0), op.shape[0] + min(dy, 0))
		yd = slice(max(-dy, 0), op.shape[0] + min(-dy, 0))
		xs = slice(max(dx, 0), op.shape[1] + min(dx, 0))
		xd = slice(max(-dx, 0), op.shape[1] + min(-dx, 0))
		sh[yd, xd] = op[ys, xs]
		viz |= sh
	janela = d <= R
	img[viz & ~op & ~janela] = (*_rgb(CONT), 255)
	# cravos de latão 3×3 nos quatro pontos cardeais
	for ang in (0, 90, 180, 270):
		a = np.radians(ang)
		cx_r = int(round(CX + np.cos(a) * (R + 3.1) - 0.5))
		cy_r = int(round(CY - np.sin(a) * (R + 3.1) - 0.5))
		for dy in (-1, 0, 1):
			for dx in (-1, 0, 1):
				if abs(dx) + abs(dy) == 2:
					_put(img, cx_r + dx, cy_r + dy, CONT)
				else:
					k = 0 if (dx + dy < 0) else 1 if (dx == 0 and dy == 0) else 2
					_put(img, cx_r + dx, cy_r + dy, o[k])
	# filete que separa a faixa do céu do mapa, com tampas douradas no horizonte
	for y in range(H):
		for x in range(W):
			dd = d[y, x]
			if yy[y, x] < CY:
				if R_FAIXA - 1.1 <= dd < R_FAIXA:
					_put(img, x, y, CONT)
				elif R_FAIXA - 2.3 <= dd < R_FAIXA - 1.1:
					_put(img, x, y, o[1] if (x < CX) else o[2])
				elif R_FAIXA - 3.3 <= dd < R_FAIXA - 2.3:
					_put(img, x, y, CONT)
	for lado in (-1, 1):
		x0 = int(round(CX + lado * (R_FAIXA + R) / 2))
		for dx in range(-6, 6):
			_put(img, x0 + dx, CY - 2, CONT)
			_put(img, x0 + dx, CY - 1, o[0] if dx % 2 == 0 else o[1])
			_put(img, x0 + dx, CY, o[1] if dx % 2 == 0 else o[2])
			_put(img, x0 + dx, CY + 1, CONT)
	return img


def seta():
	"""Seta do jogador 13×13 em 8 direções (ordem de Dir8: s, so, o, no, n, nl, l, sl)."""
	frames = []
	angulos = {"s": 90, "so": 135, "o": 180, "no": 225, "n": 270, "nl": 315, "l": 0, "sl": 45}
	s = RAMPAS["mm_seta"]
	half = (ARROW_SZ - 1) / 2.0
	for nome in ("s", "so", "o", "no", "n", "nl", "l", "sl"):
		img = np.zeros((ARROW_SZ, ARROW_SZ, 4), np.uint8)
		a = np.radians(angulos[nome])
		f = np.array([np.cos(a), np.sin(a)])  # para onde aponta (y para baixo)
		lado = np.array([-f[1], f[0]])
		pts = [f * 4.4, -f * 3.5 + lado * 3.8, -f * 1.2, -f * 3.5 - lado * 3.8]
		tri = [(pts[0], pts[1], pts[2]), (pts[0], pts[2], pts[3])]

		def em_tri(p, t):
			s1 = (t[1][0] - t[0][0]) * (p[1] - t[0][1]) - (t[1][1] - t[0][1]) * (p[0] - t[0][0])
			s2 = (t[2][0] - t[1][0]) * (p[1] - t[1][1]) - (t[2][1] - t[1][1]) * (p[0] - t[1][0])
			s3 = (t[0][0] - t[2][0]) * (p[1] - t[2][1]) - (t[0][1] - t[2][1]) * (p[0] - t[2][0])
			return (s1 >= -0.35 and s2 >= -0.35 and s3 >= -0.35) or (s1 <= 0.35 and s2 <= 0.35 and s3 <= 0.35)

		for y in range(1, ARROW_SZ - 1):
			for x in range(1, ARROW_SZ - 1):
				p = np.array([x - half, y - half])
				if em_tri(p, tri[0]) or em_tri(p, tri[1]):
					v = p @ lado
					_put(img, x, y, s[0] if v < -0.6 else s[1] if v < 1.1 else s[2])
		frames.append(_outline4(img))
	return frames


def icones():
	"""Pontos 7×7 com contorno: aldeão, animal manso, animal bravo, lobo, outro jogador."""
	frames = []
	for nome in ("mm_aldeao", "mm_manso", "mm_bravo", "mm_lobo", "mm_jogador"):
		r = RAMPAS[nome]
		img = np.zeros((ICON_SZ, ICON_SZ, 4), np.uint8)
		c = (ICON_SZ - 1) / 2.0
		for y in range(1, ICON_SZ - 1):
			for x in range(1, ICON_SZ - 1):
				d = np.hypot(x - c, y - c)
				if d <= 2.1:
					_put(img, x, y, r[0] if (x + y <= int(2 * c)) else r[1])
		frames.append(_outline4(img))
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
				if t - k < 0.22 and k > 0 and (x + y) % 2 == 0:
					k -= 1
				_put(img, x, y, cores[k])
		if estrelas:
			for _ in range(int(38 * estrelas)):
				a = rng.uniform(0.05, np.pi - 0.05)
				r = rng.uniform(R_FAIXA + 1.5, R - 1.5)
				x, y = int(CX + np.cos(a) * r), int(CY - np.sin(a) * r)
				if faixa[y, x]:
					_put(img, x, y, Rl.RAMPAS["rel_estrela"][int(rng.integers(0, 2))])
		if nuvens:
			for a0 in (0.65, 1.55, 2.35):
				for k in range(8):
					a = a0 + k * 0.028
					for dr, ci in ((2.6, 0), (3.8, 0), (5.0, 1)):
						if dr == 2.6 and (k < 2 or k > 5):
							continue
						r = R - dr
						x, y = int(CX + np.cos(a) * r), int(CY - np.sin(a) * r)
						if faixa[y, x]:
							_put(img, x, y, Rl.RAMPAS["rel_nuvem"][ci])
		saida.append(img)
	return saida


def sol():
	"""Sol 11×11 com raios cardeais e disco em 3 tons."""
	img = np.zeros((11, 11, 4), np.uint8)
	r = Rl.RAMPAS["rel_sol"]
	for y in range(11):
		for x in range(11):
			dd = np.hypot(x - 5.0, y - 5.0)
			if dd <= 3.1:
				_put(img, x, y, r[0] if x + y < 9 else r[1] if dd < 2.2 else r[2])
	for x, y in ((5, 0), (5, 1), (5, 9), (5, 10), (0, 5), (1, 5), (9, 5), (10, 5)):
		_put(img, x, y, r[3] if (x in (0, 10) or y in (0, 10)) else r[2])
	for x, y in ((2, 2), (8, 2), (2, 8), (8, 8)):
		_put(img, x, y, r[3])
	return img


def lua():
	"""Lua crescente 11×11 com sombreado suave."""
	img = np.zeros((11, 11, 4), np.uint8)
	r = Rl.RAMPAS["rel_lua"]
	for y in range(11):
		for x in range(11):
			if np.hypot(x - 5.0, y - 5.0) <= 4.1 and np.hypot(x - 7.3, y - 3.7) > 3.2:
				_put(img, x, y, r[0] if (x + y < 10) else r[1])
	return img


# --- Aro circular inferior (Clima + Status integrados, V13) --------------------
# Espelha o arco do relógio no topo: segue o contorno inferior da moldura (R_out=57.9)
# em 126×48 px nativos (ampliado 2× = 252×96 px), com 100% de cores na paleta mestre.
ARO_W, ARO_H = 126, 48
ARO_OX, ARO_OY = -3, 93  # posição em pixels de arte relativa ao (0, 0) do minimapa 120×120
ARO_R_IN = 57.3
ARO_R_OUT = 76.8
ARO_R_MID = 67.05
ARO_A1, ARO_A2 = 43.0, 137.0  # graus (90° = baixo, simétrico)
MEDAL_CELL = 19  # 17×17 disco + 1 px respiro por lado (ampliado 2× = 38×38 px)
WEATHER_CELL = 13  # 11×11 ícone + 1 px respiro por lado (ampliado 2× = 26×26 px)

# Cores presentes em docs/arte/itens_v2/paleta_itens.gpl (Síntese 5)
_COURO = ("#4c3628", "#3e2c21", "#281d17", "#221910")
_LATAO = ("#ecdcb8", "#d8bc7c", "#a98a4c", "#76602f")
_CIANO = ("#7ef0e0", "#2fb8b4", "#1f6e6c")
_CARIMBO = ("#e46a54", "#c8402e", "#741e18")
_CLIMA_SOL = ("#fff4c0", "#f0d060", "#c09030")
_CLIMA_NUV = ("#f4ecdc", "#cbbd9a", "#8e8679", "#5a544c")
_CLIMA_AGUA = ("#bcd8e6", "#7c9cf0", "#4a6ad0")
_CLIMA_VENTO = ("#f4ecdc", "#bcd8e6", "#86a8bc")
_CLIMA_CINZA = ("#8e8679", "#5a544c", "#e46a54")


def aro_inferior() -> np.ndarray:
	"""Aro circular curvo em couro e latão (126×48 px nativos) acoplado à base do minimapa."""
	img = np.zeros((ARO_H, ARO_W, 4), np.uint8)
	cx = CX - ARO_OX  # 63.0
	cy = CY - ARO_OY  # -33.0
	cap_r = (ARO_R_OUT - ARO_R_IN) / 2.0
	a1_rad, a2_rad = np.radians(ARO_A1), np.radians(ARO_A2)
	c1 = (cx + ARO_R_MID * np.cos(a1_rad), cy + ARO_R_MID * np.sin(a1_rad))
	c2 = (cx + ARO_R_MID * np.cos(a2_rad), cy + ARO_R_MID * np.sin(a2_rad))

	for y in range(ARO_H):
		for x in range(ARO_W):
			px, py = x + 0.5, y + 0.5
			dx, dy = px - cx, py - cy
			d = np.hypot(dx, dy)
			ang = np.degrees(np.arctan2(dy, dx))
			in_band = (ARO_A1 <= ang <= ARO_A2) and (ARO_R_IN <= d <= ARO_R_OUT)
			d_cap1 = np.hypot(px - c1[0], py - c1[1])
			d_cap2 = np.hypot(px - c2[0], py - c2[1])
			in_cap1 = d_cap1 <= cap_r
			in_cap2 = d_cap2 <= cap_r
			if not (in_band or in_cap1 or in_cap2):
				continue

			if in_band:
				edge = min(d - ARO_R_IN, ARO_R_OUT - d)
			else:
				edge = cap_r - min(d_cap1, d_cap2)

			lit = (dx + dy * 0.35) < 0.0
			if edge < 2.0:
				# filete de latão em 2 px com bisel de luz alto-esquerda
				if in_band and (d - ARO_R_IN) < 2.0:
					cor = _LATAO[0] if (lit and edge < 1.1) else _LATAO[1] if lit else _LATAO[2]
				else:
					cor = _LATAO[1] if (lit and edge < 1.1) else _LATAO[2] if (dx < 22.0) else _LATAO[3]
			elif edge < 3.1:
				# sulco escuro que separa o latão do couro
				cor = _COURO[3]
			else:
				# miolo em couro escuro com sombreado radial suave
				if in_band and d < ARO_R_MID - 1.8:
					cor = _COURO[1] if lit else _COURO[2]
				elif in_band and d > ARO_R_MID + 2.4:
					cor = _COURO[3] if not lit else _COURO[2]
				else:
					cor = _COURO[1] if (lit and (x + y) % 2 == 0) else _COURO[2]
			_put(img, x, y, cor)

	# Rebite divisor em latão 3×3 entre o medalhão de Clima (esq.) e os Status (dir.)
	rad = np.radians(112.0)
	rx = int(round(cx + ARO_R_MID * np.cos(rad) - 0.5))
	ry = int(round(cy + ARO_R_MID * np.sin(rad) - 0.5))
	for dy in (-1, 0, 1):
		for dx in (-1, 0, 1):
			if abs(dx) + abs(dy) == 2:
				_put(img, rx + dx, ry + dy, CONT)
			else:
				k = 0 if (dx + dy < 0) else 1 if (dx == 0 and dy == 0) else 3
				_put(img, rx + dx, ry + dy, _LATAO[k])

	return _outline4(img)


def medalhoes() -> list[np.ndarray]:
	"""5 medalhões circulares em células 19×19 (disco 17×17 + 1 px respiro, ampliados 2×):
	0=clima neutro (latão), 1=clima com efeito (gema bordô), 2=buff (ciano),
	3=debuff (carmim), 4=anel de hover ciano."""
	frames = []
	c = (MEDAL_CELL - 1) / 2.0  # 9.0
	for idx in range(5):
		img = np.zeros((MEDAL_CELL, MEDAL_CELL, 4), np.uint8)
		for y in range(1, MEDAL_CELL - 1):
			for x in range(1, MEDAL_CELL - 1):
				dx, dy = x - c, y - c
				d = np.hypot(dx, dy)
				lit = (dx + dy) < 0.0
				if idx == 4:
					if 6.4 <= d <= 7.8:
						_put(img, x, y, _CIANO[0] if lit else _CIANO[1])
					continue
				if d > 7.1:
					continue
				if d <= 5.2:
					# disco interno escuro com leve brilho alto-esquerda
					if idx in (0, 1):
						_put(img, x, y, _COURO[1] if (lit and d < 3.4) else _COURO[2])
					else:
						_put(img, x, y, _COURO[2] if (lit and d < 3.6) else _COURO[3])
				else:
					# aro metálico/colorido biselado de ~2 px
					outer = d > 6.1
					if idx in (0, 1):
						cor = _LATAO[0] if (dx + dy < -3.0 and not outer) else _LATAO[1] if lit else _LATAO[2] if not outer else _LATAO[3]
					elif idx == 2:
						cor = _CIANO[0] if (lit and not outer) else _CIANO[1] if dy < 3.2 else _CIANO[2]
					else:
						cor = _CARIMBO[0] if (lit and not outer) else _CARIMBO[1] if dy < 3.2 else _CARIMBO[2]
					_put(img, x, y, cor)
		if idx < 4:
			img = _outline4(img)
		if idx == 1:
			# Gema bordô de efeito ativo 5×5 no canto superior direito do medalhão de clima
			gx, gy = 14, 4
			for dy in (-2, -1, 0, 1, 2):
				for dx in (-2, -1, 0, 1, 2):
					md = abs(dx) + abs(dy)
					if md == 2:
						_put(img, gx + dx, gy + dy, CONT)
					elif md < 2:
						k = 0 if (dx + dy < 0) else 1 if (dx == 0 and dy == 0) else 2
						_put(img, gx + dx, gy + dy, _CARIMBO[k])
		frames.append(img)
	return frames


def clima_icones() -> list[np.ndarray]:
	"""7 ícones 11×11 em células 13×13 (1 px respiro por lado, ampliados 2×) para os
	7 climas de data/cenario/clima.json: 0=limpo, 1=nublado, 2=garoa, 3=neblina,
	4=chuva, 5=vento, 6=cinza."""
	desenhos = [
		# 0: limpo (sol dourado 11×11)
		(
			[
				".....a.....",
				"..b..a..b..",
				"...b.A.b...",
				"....AAA....",
				"..bAAaAAb..",
				"aaAAaaaAAaa",
				"..bAaaaAb..",
				"....aaa....",
				"...b.b.b...",
				"..b..b..b..",
				".....b.....",
			],
			{"A": _CLIMA_SOL[0], "a": _CLIMA_SOL[1], "b": _CLIMA_SOL[2]},
		),
		# 1: nublado (nuvem volumosa em 3 tons)
		(
			[
				"...........",
				"....AAA....",
				"...AAaaA...",
				"..AAaaaaAA.",
				".AAaaaaaAAa",
				"AAaaaaaaaab",
				"Aaaaaaabbbb",
				".abbbbbbbb.",
				"..bbbbbbb..",
				"...........",
				"...........",
			],
			{"A": _CLIMA_NUV[0], "a": _CLIMA_NUV[1], "b": _CLIMA_NUV[2]},
		),
		# 2: garoa (nuvem + gotas diagonais finas)
		(
			[
				"...AAA.....",
				"..AAaaAA...",
				".AAaaaaAAa.",
				"AAaaaaaabbb",
				".abbbbbbbb.",
				"..bbbbbbb..",
				"...........",
				"..G...G..G.",
				".g...g..g..",
				"...G...G...",
				"..g...g....",
			],
			{"A": _CLIMA_NUV[1], "a": _CLIMA_NUV[2], "b": _CLIMA_NUV[3], "G": _CLIMA_AGUA[0], "g": _CLIMA_AGUA[1]},
		),
		# 3: neblina (nuvem clara + 3 faixas de bruma)
		(
			[
				"...AAA.....",
				"..AAaaAA...",
				".AAaaaaAA..",
				"AAaaaaaab..",
				".abbbbbb...",
				"...........",
				".AAAaaaa...",
				"...........",
				"...aaaAAA..",
				"...........",
				".aaAAAa....",
			],
			{"A": _CLIMA_NUV[0], "a": _CLIMA_NUV[1], "b": _CLIMA_NUV[2]},
		),
		# 4: chuva (nuvem pesada + 4 riscos de chuva)
		(
			[
				"...aaa.....",
				"..aabbaa...",
				".aabbbbba..",
				"aabbbbbbbb.",
				".bbbbbbbbb.",
				"...........",
				"..G..g..G..",
				".G..g..G.g.",
				".g..G..g...",
				"..g..b..g..",
				".....b.....",
			],
			{"a": _CLIMA_NUV[2], "b": _CLIMA_NUV[3], "G": _CLIMA_AGUA[0], "g": _CLIMA_AGUA[1]},
		),
		# 5: vento (rajadas curvadas elegantes)
		(
			[
				"......AAA..",
				".....A...A.",
				".AAAA....A.",
				"........A..",
				"AAAaaa.....",
				".....aaaa..",
				"........aa.",
				"..bbbb...a.",
				".b....bbb..",
				"...........",
				"...........",
			],
			{"A": _CLIMA_VENTO[0], "a": _CLIMA_VENTO[1], "b": _CLIMA_VENTO[2]},
		),
		# 6: cinza (nuvem escura + brasas/cinzas caindo)
		(
			[
				"...aaa.....",
				"..aabbaa...",
				".aabbbbba..",
				"aabbbbbbbb.",
				".bbbbbbbbb.",
				"...........",
				"..e...a..a.",
				"....a...e..",
				".a....e....",
				"...e....a..",
				"......a....",
			],
			{"a": _CLIMA_CINZA[0], "b": _CLIMA_CINZA[1], "e": _CLIMA_CINZA[2]},
		),
	]
	frames = []
	for linhas, leg in desenhos:
		img = np.zeros((WEATHER_CELL, WEATHER_CELL, 4), np.uint8)
		for y, linha in enumerate(linhas):
			for x, ch in enumerate(linha):
				if ch in leg:
					_put(img, x + 1, y + 1, leg[ch])
		frames.append(img)
	return frames


def _quantize_master(img: np.ndarray, gpl_path) -> np.ndarray:
	"""Encaixa 100% dos pixels opacos na paleta mestre docs/arte/itens_v2/paleta_itens.gpl."""
	pal = []
	for line in gpl_path.read_text(encoding="utf-8").splitlines():
		p = line.strip().split()
		if len(p) >= 3 and p[0].isdigit():
			pal.append((int(p[0]), int(p[1]), int(p[2])))
	arr = np.array(pal, dtype=np.int32)
	out = img.copy()
	mask = out[..., 3] > 0
	if not np.any(mask):
		return out
	rgb = out[mask, :3].astype(np.int32)
	d2 = ((rgb[:, None, :] - arr[None, :, :]) ** 2).sum(axis=2)
	nearest = arr[d2.argmin(axis=1)].astype(np.uint8)
	out[mask, :3] = nearest
	out[mask, 3] = 255
	return out


if __name__ == "__main__":
	from pathlib import Path
	from PIL import Image

	root = Path(__file__).resolve().parents[2]
	out_dir = root / "assets" / "art" / "ui"
	gpl = root / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"

	Image.fromarray(mascara(), "RGBA").save(out_dir / "minimapa_mascara.png")
	Image.fromarray(_quantize_master(moldura(), gpl), "RGBA").save(out_dir / "minimapa_moldura.png")
	Image.fromarray(
		np.concatenate([_quantize_master(f, gpl) for f in ceus()], axis=1), "RGBA"
	).save(out_dir / "minimapa_ceu.png")
	Image.fromarray(_quantize_master(sol(), gpl), "RGBA").save(out_dir / "minimapa_sol.png")
	Image.fromarray(_quantize_master(lua(), gpl), "RGBA").save(out_dir / "minimapa_lua.png")
	Image.fromarray(
		np.concatenate([_quantize_master(f, gpl) for f in seta()], axis=1), "RGBA"
	).save(out_dir / "minimapa_seta.png")
	Image.fromarray(
		np.concatenate([_quantize_master(f, gpl) for f in icones()], axis=1), "RGBA"
	).save(out_dir / "minimapa_icones.png")

	aro = _quantize_master(aro_inferior(), gpl)
	Image.fromarray(aro, "RGBA").save(out_dir / "minimapa_aro_inferior.png")

	meds = np.concatenate([_quantize_master(f, gpl) for f in medalhoes()], axis=1)
	Image.fromarray(meds, "RGBA").save(out_dir / "minimapa_medalhao.png")

	climas = np.concatenate([_quantize_master(f, gpl) for f in clima_icones()], axis=1)
	Image.fromarray(climas, "RGBA").save(out_dir / "clima_icones.png")

	print("Gerados 120x120 @2x em", out_dir, ":", aro.shape, meds.shape, climas.shape)
