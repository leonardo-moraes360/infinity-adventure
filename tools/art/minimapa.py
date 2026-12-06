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


# --- Aro circular inferior (Clima + Status integrados, V13) --------------------
# Espelha o arco do relógio no topo: segue o contorno inferior da moldura (R_out=38.6)
# em 84×32 px nativos (ampliado 3× = 252×96 px), com 100% de cores na paleta mestre.
ARO_W, ARO_H = 84, 32
ARO_OX, ARO_OY = -2, 62  # posição em pixels de arte relativa ao (0, 0) do minimapa 80×80
ARO_R_IN = 38.2
ARO_R_OUT = 51.2
ARO_R_MID = 44.7
ARO_A1, ARO_A2 = 43.0, 137.0  # graus (90° = baixo, simétrico)

# Cores já presentes em docs/arte/itens_v2/paleta_itens.gpl (Síntese 5)
_COURO = ("#4c3628", "#3e2c21", "#281d17", "#1f1611")
_LATAO = ("#efe0b4", "#d8bc7c", "#a98a4c", "#76602f")
_CIANO = ("#7ef0e0", "#2fb8b4", "#1f6e6c")
_CARIMBO = ("#e46a54", "#c8402e", "#741e18")
_CLIMA_SOL = ("#fff4c0", "#f0d060", "#c09030")
_CLIMA_NUV = ("#f4ecdc", "#cbbd9a", "#8e8679", "#5a544c")
_CLIMA_AGUA = ("#bcd8e6", "#7c9cf0", "#4a6ad0")
_CLIMA_VENTO = ("#f4ecdc", "#bcd8e6", "#86a8bc")
_CLIMA_CINZA = ("#8e8679", "#5a544c", "#e46a54")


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


def aro_inferior() -> np.ndarray:
	"""Aro circular curvo em couro e latão (84×32 px nativos) acoplado à base do minimapa."""
	img = np.zeros((ARO_H, ARO_W, 4), np.uint8)
	cx = CX - ARO_OX  # 42.0
	cy = CY - ARO_OY  # -22.0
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

			# distância assinada da borda externa do aro (para filete de latão uniforme)
			if in_band:
				edge = min(d - ARO_R_IN, ARO_R_OUT - d)
			else:
				edge = cap_r - min(d_cap1, d_cap2)

			# direção da luz alto-esquerda (ang > 95 = lado esquerdo iluminado)
			lit = (dx + dy * 0.35) < 0.0
			if edge < 1.35:
				# filete de latão com brilho na borda interna/esquerda e sombra na externa/direita
				if in_band and (d - ARO_R_IN) < 1.35:
					cor = _LATAO[0] if lit else _LATAO[1]
				else:
					cor = _LATAO[1] if lit else _LATAO[2] if (dx < 16.0) else _LATAO[3]
			elif edge < 2.2:
				# sulco escuro que separa o latão do couro
				cor = _COURO[3]
			else:
				# miolo em couro escuro com gradiente radial (iluminado no topo/esquerda, sombra na base)
				if in_band and d < ARO_R_MID - 1.5:
					cor = _COURO[1] if lit else _COURO[2]
				elif in_band and d > ARO_R_MID + 2.5:
					cor = _COURO[3] if not lit else _COURO[2]
				else:
					cor = _COURO[1] if (lit and (x + y) % 2 == 0) else _COURO[2]
			_put(img, x, y, cor)

	# Rebite divisor em latão entre o medalhão de Clima (esq.) e os Status (dir.)
	rad = np.radians(112.0)
	rx = int(round(cx + ARO_R_MID * np.cos(rad) - 0.5))
	ry = int(round(cy + ARO_R_MID * np.sin(rad) - 0.5))
	_put(img, rx, ry, _LATAO[0])
	_put(img, rx + 1, ry, _LATAO[2])
	_put(img, rx, ry + 1, _LATAO[2])
	_put(img, rx + 1, ry + 1, _LATAO[3])

	return _outline4(img)


def medalhoes() -> list[np.ndarray]:
	"""5 medalhões circulares em células 13×13 (disco 11×11 + 1 px respiro, ampliados 3×):
	0=clima neutro (latão), 1=clima com efeito (gema bordô), 2=buff (ciano),
	3=debuff (carmim), 4=anel de hover ciano."""
	frames = []
	for idx in range(5):
		img = np.zeros((13, 13, 4), np.uint8)
		for y in range(1, 12):
			for x in range(1, 12):
				dx, dy = x - 6.0, y - 6.0
				d = np.hypot(dx, dy)
				lit = (dx + dy) < 0.0
				if idx == 4:
					if 4.1 <= d <= 5.2:
						_put(img, x, y, _CIANO[0] if lit else _CIANO[1])
					continue
				if d > 4.6:
					continue
				if d <= 3.35:
					if idx in (0, 1):
						_put(img, x, y, _COURO[1] if (lit and d < 2.2) else _COURO[2])
					else:
						_put(img, x, y, _COURO[2] if lit else _COURO[3])
				else:
					if idx in (0, 1):
						_put(img, x, y, _LATAO[0] if (dx + dy < -2.0) else _LATAO[1] if lit else _LATAO[2])
					elif idx == 2:
						_put(img, x, y, _CIANO[0] if lit else _CIANO[1] if dy < 2.5 else _CIANO[2])
					else:
						_put(img, x, y, _CARIMBO[0] if lit else _CARIMBO[1] if dy < 2.5 else _CARIMBO[2])
		if idx < 4:
			img = _outline4(img)
		if idx == 1:
			# Gema bordô de efeito ativo no canto superior direito do medalhão de clima
			_put(img, 9, 2, CONT)
			_put(img, 10, 2, CONT)
			_put(img, 8, 3, CONT)
			_put(img, 11, 3, CONT)
			_put(img, 9, 3, _CARIMBO[0])
			_put(img, 10, 3, _CARIMBO[1])
			_put(img, 9, 4, _CARIMBO[1])
			_put(img, 10, 4, _CARIMBO[2])
		frames.append(img)
	return frames


def clima_icones() -> list[np.ndarray]:
	"""7 ícones 7×7 em pixel art para os 7 climas de data/cenario/clima.json:
	0=limpo, 1=nublado, 2=garoa, 3=neblina, 4=chuva, 5=vento, 6=cinza."""
	desenhos = [
		# 0: limpo (sol dourado)
		(
			[
				"...a...",
				".b.a.b.",
				"..AAA..",
				"aAAaAAa",
				"..Aaa..",
				".b.b.b.",
				"...b...",
			],
			{"A": _CLIMA_SOL[0], "a": _CLIMA_SOL[1], "b": _CLIMA_SOL[2]},
		),
		# 1: nublado (nuvem em 3 tons)
		(
			[
				".......",
				"..AA...",
				".AAaa..",
				"AAaaaA.",
				"Aaaabbb",
				".bbbbb.",
				".......",
			],
			{"A": _CLIMA_NUV[0], "a": _CLIMA_NUV[1], "b": _CLIMA_NUV[2]},
		),
		# 2: garoa (nuvem + gotas diagonais)
		(
			[
				"..AA...",
				".AAaa..",
				"Aaaabb.",
				".bbbbb.",
				".......",
				".g..g..",
				"g..g...",
			],
			{"A": _CLIMA_NUV[1], "a": _CLIMA_NUV[2], "b": _CLIMA_NUV[3], "g": _CLIMA_AGUA[0]},
		),
		# 3: neblina (nuvem clara + faixas de bruma)
		(
			[
				"..AA...",
				".AAaa..",
				"AAaaab.",
				".......",
				"AAaaa..",
				".......",
				".aaaAA.",
			],
			{"A": _CLIMA_NUV[0], "a": _CLIMA_NUV[1], "b": _CLIMA_NUV[2]},
		),
		# 4: chuva (nuvem escura + 3 riscos de chuva)
		(
			[
				"..aa...",
				".aabb..",
				"abbbbb.",
				".......",
				".G.g.G.",
				"g.G.g..",
				".g.b...",
			],
			{"a": _CLIMA_NUV[2], "b": _CLIMA_NUV[3], "G": _CLIMA_AGUA[0], "g": _CLIMA_AGUA[1]},
		),
		# 5: vento (rajadas curvadas)
		(
			[
				"....AA.",
				".AAA..A",
				".....A.",
				"AAaa...",
				"...aaa.",
				".bbb..a",
				"....bb.",
			],
			{"A": _CLIMA_VENTO[0], "a": _CLIMA_VENTO[1], "b": _CLIMA_VENTO[2]},
		),
		# 6: cinza (nuvem cinzenta + fagulhas/cinzas)
		(
			[
				"..aa...",
				".aabb..",
				"abbbbb.",
				".......",
				".e..a..",
				"..a..e.",
				".a..a..",
			],
			{"a": _CLIMA_CINZA[0], "b": _CLIMA_CINZA[1], "e": _CLIMA_CINZA[2]},
		),
	]
	frames = []
	for linhas, leg in desenhos:
		img = np.zeros((9, 9, 4), np.uint8)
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
	# distância euclidiana RGB simples (as cores já vêm das rampas da paleta)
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

	aro = _quantize_master(aro_inferior(), gpl)
	Image.fromarray(aro, "RGBA").save(out_dir / "minimapa_aro_inferior.png")

	meds = np.concatenate([_quantize_master(f, gpl) for f in medalhoes()], axis=1)
	Image.fromarray(meds, "RGBA").save(out_dir / "minimapa_medalhao.png")

	climas = np.concatenate([_quantize_master(f, gpl) for f in clima_icones()], axis=1)
	Image.fromarray(climas, "RGBA").save(out_dir / "clima_icones.png")

	print("Gerados em", out_dir, ":", aro.shape, meds.shape, climas.shape)
