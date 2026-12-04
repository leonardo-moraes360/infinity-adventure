"""Pseudo pixel art detalhada (brief de 2026-12-03): leitura de pixel art em alta resolução.

Personagem-base de teste: o Vagante (homem, cabelo curto) no corpo esguio já aprovado,
vestido na diretriz medieval + dieselpunk (capote de trincheira, arreio, acumulador de
Corrente, óculos de proteção, clava rebitada), renderizado no dobro da densidade da arte de 96 px. O mundo não muda de tamanho:
o JSON declara pixelsPerUnit = 128 e o cliente (`sprite_sheet.gd`) lê esse valor.

Diferenças para a arte de 96 px (ver docs/arte/GUIA_DE_ESTILO.md):
- frame 128×224, pivô (64, 208), homem com ~172 px de altura (cabeça ~23 px);
- rampas de 7 tons por material, interpoladas das rampas de 4 tons de `paleta.py` com um
  brilho quente e uma sombra funda (pele e cabelo: paleta.rampas_hd(), remapeáveis);
- luz de forma pintada a 85 % (planos grandes de luz e sombra), normal map para a luz do jogo;
- contorno seletivo: do lado da luz, o tom mais escuro do próprio material; do lado da
  sombra e embaixo, o contorno escuro da paleta;
- textura só em dobras grandes, fios de cabelo, faixas e tinta lascada, sem dithering;
- alfa continua binário (0 ou 255).

Uso (Python com numpy e Pillow):
	python3 tools/art/pseudo_px.py teste [saida_dir]   # vista s parada + 8 direções + andar_s
	python3 tools/art/pseudo_px.py camadas [nome|tipo]  # camadas do jogo em assets/art/personagens
	                                                    # (ex.: camadas corpo, camadas machado elmo)
"""
from __future__ import annotations

import json
import math
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import manequim as P  # noqa: E402
import paleta  # noqa: E402
import rig3d as R  # noqa: E402

FATOR = 2  # densidade em relação à arte de 96 px
W, H, BASE_Y = P.W * FATOR, P.H * FATOR, P.BASE_Y * FATOR
PPU = 64 * FATOR
TONS = 7
LUZ_FORMA = 0.85
LIMIARES = tuple(np.linspace(0.86, 0.36, TONS - 1))
CONTORNO = "#17100f"  # quase preto quente, como nas referências de pixel art

# micro-textura por material: (tipo, força em degraus de rampa)
TEXTURAS = {
	"cabelo": "fios",
	"lona": "faixa",
	"tinta_vermelha": "lasca", "malha": "anel",
}


# ---------------------------------------------------------------------------
# Rampas de 11 tons
# ---------------------------------------------------------------------------

def _hex2rgb(h):
	return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def _rgb2hex(c):
	c = np.clip(np.round(c), 0, 255).astype(int)
	return "#%02x%02x%02x" % tuple(c)


def rampa_longa(r4: list[str], n: int = TONS) -> list[str]:
	"""Interpola a rampa de 4 tons em n tons e estende 1 degrau para a luz (mais quente)."""
	cores = [_hex2rgb(c) for c in r4]
	if len(cores) == 1:
		return [r4[0]] * n
	luz = cores[0] + (np.array([255, 244, 214]) - cores[0]) * 0.28  # brilho quente, não branco
	funda = cores[-1] * 0.55 + _hex2rgb(CONTORNO) * 0.45  # sombra funda puxada para o contorno
	cores = [luz] + cores + [funda]
	pos = np.linspace(0, len(cores) - 1, n)
	out = []
	for p in pos:
		i = min(int(p), len(cores) - 2)
		t = p - i
		# interpolação em gama 2,2 (mais próxima do olho que em sRGB direto)
		a, b = (cores[i] / 255) ** 2.2, (cores[i + 1] / 255) ** 2.2
		out.append(_rgb2hex(((a + (b - a) * t) ** (1 / 2.2)) * 255))
	return out


# pele e cabelo ficam nas rampas de 7 tons de paleta.rampas_hd(): o cliente troca a cor
# delas na composição (Appearance.expand_ramp faz a mesma expansão) e só acha cores exatas
REMAPEAVEIS = ("pele", "cabelo")


def rampas() -> dict[str, list[str]]:
	hd = paleta.rampas_hd()
	return {k: (hd[k] if k in REMAPEAVEIS else rampa_longa(v)) for k, v in paleta.RAMPAS.items()}


# ---------------------------------------------------------------------------
# Micro-textura (em espaço do modelo, para acompanhar o corpo nas 8 direções)
# ---------------------------------------------------------------------------

def _trama(Pm):
	# trama de tecido: fios cruzados finos, ~0,5 unidade de modelo = 1 px na arte 2x
	a = np.sin(Pm[:, 0] * 6.0 + Pm[:, 2] * 6.0) * np.sin(Pm[:, 1] * 6.0)
	return np.where(a > 0.35, -1, np.where(a < -0.55, 1, 0))


def _fios(Pm):
	s = np.sin(np.arctan2(Pm[:, 0], Pm[:, 2] + 0.5) * 34 + Pm[:, 1] * 0.9)
	return np.where(s > 0.6, -2, np.where(s < -0.7, 2, 0))


def _veio(Pm):
	s = np.sin(Pm[:, 1] * 2.2 + np.sin(Pm[:, 0] * 3.0) * 1.5)
	return np.where(s > 0.75, 1, np.where(s < -0.8, -1, 0))


def _grao(Pm):
	h = np.sin(Pm[:, 0] * 12.9898 + Pm[:, 1] * 78.233 + Pm[:, 2] * 37.719) * 43758.5453
	f = h - np.floor(h)
	return np.where(f > 0.88, 1, np.where(f < 0.10, -1, 0))


def _faixa(Pm):
	# perneira enrolada: faixas diagonais de ~1,2 unidade
	s = np.sin((Pm[:, 1] + Pm[:, 0] * 0.6) * 2.6)
	return np.where(s > 0.55, -1, np.where(s < -0.75, 2, 0))


def _lasca(Pm):
	# tinta lascada: manchas onde aparece o metal (tom bem mais escuro) e arranhões claros
	h = np.sin(Pm[:, 0] * 3.1 + np.sin(Pm[:, 2] * 2.3) * 2.0) * np.sin(Pm[:, 1] * 2.7)
	return np.where(h > 0.7, 3, np.where(h < -0.8, -1, 0))


def _anel(Pm):
	# cota de malha: fileiras de elos alternadas (~0,6 unidade)
	f = np.sin(Pm[:, 1] * 5.2) * np.sin((Pm[:, 0] + Pm[:, 2]) * 5.2 + np.floor(Pm[:, 1] * 1.65) * 1.57)
	return np.where(f > 0.3, -1, np.where(f < -0.4, 1, 0))


FUNCS = {"trama": _trama, "fios": _fios, "veio": _veio, "grao": _grao, "faixa": _faixa, "lasca": _lasca, "anel": _anel}
LAMA_ATE = 16.0  # altura (unidades de modelo) até onde barro e poeira escurecem a roupa
BAYER = np.array([[0, 2], [3, 1]]) / 4.0
DITHER = 0.0  # referências de pixel art (ref5, ref6): planos limpos, sem dithering


# ---------------------------------------------------------------------------
# Montagem e composição
# ---------------------------------------------------------------------------

def roupa_vagante_diesel(b, sexo, pose):
	"""Vagante sem Graça, medieval + dieselpunk: capote de trincheira, colete de lona,
	arreio de couro com fivelas de latão, cartucheiras, acumulador de Corrente e perneiras."""
	from rig3d import box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, union
	c = P.Manequim(b, sexo, pose, {"tronco": "lona", "braco": "capote", "perna": "oliva", "canela": "lona",
		"bota": "couro_escuro", "cinto": "couro_escuro", "pelve": "caqui", "mao": "couro"})
	k = c.k
	# capote: casca aberta na frente, do ombro até abaixo do joelho
	topo, baixo = 69.5, 20.0
	cy, ry = (topo + baixo) / 2 * k, (topo - baixo) / 2 * k + 1.0
	casca = intersect(ellipsoid((0, cy, -1.0), (10.8, ry, 7.2)), halfspace((0, 0, -1), -2.4), halfspace((0, -1, 0), -topo * k),
		halfspace((0.10, 1.0, -0.12), (baixo + 3.0) * k))  # barra torta, mais curta atrás de um lado
	casca = subtract(casca, ellipsoid((0, cy, -1.0), (10.0, ry - 0.8, 6.4)))
	b.add("capote", c.T(casca), "capote", "capote", textura=lambda Pm: P._dobras(Pm) * 0.7)
	b.add("gola", c.T(ellipsoid((0, 69.8 * k, -0.6), (7.6, 3.0, 5.8))), "capote", "gola")
	for s in (1, -1):  # lapelas dobradas
		b.add("lapela", c.T(round_cone((s * 5.6, 68.0 * k, 3.4), (s * 4.0, 58.0 * k, 4.6), 1.3, 0.6)), "capote", "lapela", vies=0.08)
	# peitoral de ferro sobre o colete (placa medieval na roupa de trincheira)
	b.add("peitoral", c.T(intersect(ellipsoid((0, 60.0 * k, 0.9), (7.4, 10.0, 5.4)), halfspace((0, 1, 0), 52.0 * k), halfspace((0, 0, 1), 1.0))), "ferro", "peitoral")
	for x in (-5.0, 5.0):
		b.add("rebite", c.T(sphere((x, 64.6 * k, 4.4), 0.4)), "latao", "rebite_p", vies=0.1)
	# ombreira de ferro pintada (tinta lascada) no ombro esquerdo, em lâminas
	sx = c.ombro_x
	lams = union(*(intersect(ellipsoid((sx * (1.02 + 0.03 * i), (69.2 - i * 2.0) * k, 0), (3.9 - i * 0.2, 2.6, 4.0 - i * 0.2)), halfspace((0, 1, 0), (67.0 - i * 2.0) * k)) for i in range(3)))
	b.add("ombreira", c.T(lams), "tinta_vermelha", "ombreira")
	for i in range(3):
		b.add("rebite", c.T(sphere((sx * 1.02 + (i - 1) * 1.6, 70.6 * k, 2.7), 0.45)), "latao", "rebite", vies=0.1)
	# joelheira de ferro na perna esquerda (segue a coxa)
	ce = pose[0]
	q = (3.8, 41.5 * k, 0.0)
	b.add("joelheira", R.transformed(sphere((3.65, 22.0 * k, 2.2), 2.4), pivot=q, rot_x=ce, offset=(0, pose[4] * 0.6, 0)), "ferro", "joelheira", vies=0.05)
	# respirador pendurado no quadril direito: máscara de lona e filtro de ferro
	b.add("mascara", c.T(ellipsoid((6.2, 42.5 * k, 3.6), (1.9, 2.4, 1.3))), "lona", "mascara")
	b.add("filtro", c.T(round_cone((6.4, 40.4 * k, 4.2), (6.6, 38.2 * k, 4.6), 1.1, 1.1)), "ferro", "filtro")
	# arreio cruzado e cinto com cartucheiras
	alca = union(round_cone((6.4, 68.0 * k, 3.6), (-2.0, 52.0 * k, 5.0), 0.8, 0.8), round_cone((-2.0, 52.0 * k, 5.0), (-6.6, 46.0 * k, 3.6), 0.8, 0.8))
	b.add("arreio", c.T(alca), "couro_escuro", "arreio")
	b.add("fivela_peito", c.T(box((1.8, 60.4 * k, 5.4), (0.9, 0.9, 0.4), 0.15)), "latao", "fivela2", vies=0.1)
	for i, x in enumerate((-3.6, -1.4, 3.0)):
		b.add("cartucheira", c.T(box((x, 46.0 * k, 4.6), (0.95, 1.4, 0.9), 0.3)), "couro_escuro" if i != 1 else "lona", "cartucheira")
		b.add("tampa", c.T(sphere((x, 47.2 * k, 5.4), 0.35)), "latao", "botao", vies=0.1)
	# acumulador de Corrente: cilindro de ferro com janela de cristal, preso no quadril
	b.add("acumulador", c.T(round_cone((-7.8, 46.0 * k, 1.6), (-7.8, 39.6 * k, 1.8), 1.7, 1.7)), "ferro", "acumulador")
	b.add("aro", c.T(union(round_cone((-7.8, 46.4 * k, 1.6), (-7.8, 45.6 * k, 1.6), 1.95, 1.95), round_cone((-7.8, 40.0 * k, 1.8), (-7.8, 39.2 * k, 1.8), 1.95, 1.95))), "latao", "aro_acum")
	b.add("janela", c.T(box((-7.8, 42.8 * k, 3.3), (0.7, 2.0, 0.4), 0.2)), "cristal", "janela", vies=0.25)
	return c


def oculos(c):
	"""Óculos de proteção na testa, com tira de couro em volta da cabeça.

	Ficam na camada corpo: a camada cabeça do Vagante é o cabelo escolhido na criação."""
	from rig3d import ellipsoid, halfspace, intersect, sphere, subtract
	b, k = c.b, c.k
	b.camada_atual = "corpo"
	y0 = 84.4 * k
	tira = intersect(ellipsoid((0, y0, -0.6), (5.25, 1.2, 5.75)), halfspace((0, 1, 0), y0 - 0.55), halfspace((0, -1, 0), -(y0 + 0.55)))
	b.add("tira", c.T(subtract(tira, ellipsoid((0, y0, -0.6), (4.7, 2.0, 5.2)))), "couro_escuro", "tira")
	for s in (1, -1):
		b.add("aro_oculos", c.T(sphere((s * 1.9, y0, 4.5), 1.35)), "latao", "aro_oc")
		b.add("lente", c.T(sphere((s * 1.9, y0 + 0.1, 5.25), 0.95)), "vidro", "lente", vies=0.15)


def arma_chave(c):
	"""Clava de trincheira: cabo de madeira, cabeça de ferro com rebites e cinta de latão."""
	from rig3d import round_cone, sphere
	c.b.camada_atual = "arma"
	mx, my, mz = c.mao(-1)
	c.b.add("cabo", c.na_mao(-1, round_cone((mx, my + 1.4, mz + 0.4), (mx, my - 1.0, mz + 7.2), 0.65, 0.75)), "madeira", "arma")
	c.b.add("cinta", c.na_mao(-1, round_cone((mx, my - 1.0, mz + 7.0), (mx, my - 1.2, mz + 7.8), 1.05, 1.05)), "latao", "cinta")
	c.b.add("cabeca_clava", c.na_mao(-1, round_cone((mx, my - 1.2, mz + 8.0), (mx, my - 1.8, mz + 11.6), 1.5, 1.8)), "ferro", "cabeca_clava")
	for dz in (8.9, 10.7):
		for dx in (-1.6, 1.6):
			c.b.add("cravo", c.na_mao(-1, sphere((mx + dx, my - 1.4, mz + dz), 0.45)), "ferro", "cravo", vies=0.15)


# parado em contraposto: peso na perna direita, esquerda solta com o joelho dobrado à frente
PARADO = (-7.0, 16.0, 2.0, 3.0, -0.5, None)

CABECA_CORPO = {"cranio", "mandibula", "nariz", "orelha", "tira", "aro_oculos", "lente"}
BRACO = ("deltoide", "braco", "antebraco", "mao")
ANTEBRACO = {"antebraco", "mao"}
ARMA = {"cabo", "cinta", "cabeca_clava", "cravo"}  # clava do Vagante (mão direita)
# o que fica com o quadril no contraposto; o resto gira com o tronco
QUADRIL = {"pelve", "cinto", "fivela", "cartucheira", "tampa", "acumulador", "aro", "janela", "mascara", "filtro",
	"coxa", "joelho", "canela", "bota", "sola", "cano", "joelheira", "manto", "saia", "barra", "tassete", "avental_med"}


def segura(b: R.Boneco, lado: int, desde: int):
	"""Marca as peças adicionadas desde o índice `desde` como presas à mão `lado`."""
	for p in b.pecas[desde:]:
		p.lado = lado


def _mover(p, **kw):
	"""Move a peça inteira (forma, textura e pintura juntas, para o rosto seguir a cabeça)."""
	p.sdf = R.transformed(p.sdf, **kw)
	if p.textura is not None:
		p.textura = R.transformed(p.textura, **kw)
	if p.pintura is not None:
		p.pintura = R.transformed(p.pintura, **kw)


def relaxar(b: R.Boneco, k: float = 1.0, forca: float = 1.0, mao_quadril: bool = True):
	"""Tira a rigidez do manequim: cotovelos dobrados, braços junto ao corpo, tronco
	girado e inclinado contra o quadril (contraposto) e cabeça levemente virada.
	mao_quadril: no parado, a mão esquerda vazia apoia no cinto."""
	vistos: dict[str, int] = {}
	for p in b.pecas:
		lado = getattr(p, "lado", None)
		preso = lado is not None
		if p.nome in BRACO and not preso:
			lado = 1 if vistos.get(p.nome, 0) == 0 else -1
			vistos[p.nome] = vistos.get(p.nome, 0) + 1
		elif p.nome in ARMA and not preso:
			lado, preso = -1, True
		if lado is not None:
			sx = 9.2 * lado
			no_quadril = mao_quadril and lado == 1 and forca >= 1.0
			if p.nome in ANTEBRACO or preso:
				if no_quadril:  # parado: mão esquerda apoiada no cinto, cotovelo para fora
					_mover(p, pivot=(sx * 1.06, 53.5 * k, 0.2), rot_z=-62.0, rot_x=-14.0)
				else:
					dobra = (-22.0 if lado == 1 else -14.0) * forca
					_mover(p, pivot=(sx * 1.06, 53.5 * k, 0.2), rot_x=dobra)
			abre = 18.0 if no_quadril else 3.5 * lado * forca
			_mover(p, pivot=(sx, 68.0 * k, 0.0), rot_z=abre, rot_x=-4.0 * forca)
		if p.nome not in QUADRIL:
			_mover(p, pivot=(0.0, 44.0 * k, 0.0), rot_z=-2.5 * forca, rot_y=7.0 * forca, rot_x=4.0)  # ombros caídos à frente
		if p.nome in CABECA_CORPO or (p.camada == "cabeca" and not preso):
			_mover(p, pivot=(0.0, 71.0 * k, 0.0), rot_z=4.0 * forca, rot_y=-10.0 * forca, rot_x=1.5)  # cabeça um pouco baixa


def montar(pose, sexo="m", classe="vagante", cabelo=None, arma=None):
	"""Boneco completo da classe. Só o Vagante troca cabelo e arma: é nele que as camadas
	de cabelo e das armas extras (armas_diesel.py) são renderizadas."""
	b = R.Boneco(fusao=1.2)
	parado = pose[5] is None and pose == PARADO
	if classe == "vagante":
		c = roupa_vagante_diesel(b, sexo, pose)
		cabelo = cabelo or ("cabelo_curto" if sexo == "m" else "cabelo_longo")
		getattr(P, f"cabeca_{cabelo}")(c)
		oculos(c)
		if arma is None:
			arma_chave(c)
		else:
			import armas_diesel as AD
			AD.ARMAS[arma](c)
		quadril = True
	else:
		import classes_diesel as CD
		c, quadril = CD.montar(b, classe, sexo, pose)
	b.camada_atual = "corpo"
	# na caminhada o balanço já solta o corpo: metade da torção
	relaxar(b, c.k, 1.0 if parado else 0.5, quadril)
	return b


def compor(r: R.Render, b: R.Boneco, rp: dict, lama_ate: float = LAMA_ATE, borda: float | None = None) -> np.ndarray:
	"""(H, W, 4) uint8: rampa longa, textura, bordas internas e contorno seletivo.

	`lama_ate` (unidades de modelo; 0 desliga) e `borda` (profundidade da borda interna,
	padrão P.BORDA × FATOR) deixam a fauna (`fauna_px.py`) usar o mesmo acabamento.
	"""
	borda = P.BORDA * FATOR if borda is None else borda
	Hh, Ww = r.mat.shape
	mats = [p.material for p in b.pecas]
	tom = r.tom.astype(float)
	# dithering ordenado: meio degrau de ruído antes de arredondar, só em tecido/cabelo/couro
	ys, xs = np.mgrid[0:Hh, 0:Ww]
	troca = np.full((Hh, Ww), "", dtype=object)
	for k, p in enumerate(b.pecas):
		sel = r.mat == k
		if not sel.any():
			continue
		if p.pintura is not None:
			troca[sel] = p.pintura(r.pos[sel])
		tipo = TEXTURAS.get(p.material)
		if tipo:
			tom[sel] += FUNCS[tipo](r.pos[sel])
			tom[sel] += (BAYER[ys[sel] % 2, xs[sel] % 2] - 0.375) * DITHER
	# barro de trincheira: escurece de baixo para cima, em manchas, até LAMA_ATE
	alvo = r.mat >= 0
	yv = r.pos[..., 1]
	mancha = np.sin(r.pos[..., 0] * 1.7 + yv * 0.9) * np.sin(r.pos[..., 2] * 1.3 - yv * 0.6)
	lama = np.clip((lama_ate - yv) / lama_ate, 0, 1) * (1.4 + mancha) if lama_ate > 0 else np.zeros_like(yv)
	tom = np.where(alvo, tom + np.clip(lama, 0, 2.2), tom)
	# borda interna: atrás de uma peça mais próxima escurece 3 degraus (linha de 1 px)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz = np.roll(np.roll(r.prof, dy, 0), dx, 1)
		vm = np.roll(np.roll(r.mat, dy, 0), dx, 1)
		with np.errstate(invalid="ignore"):
			dif = np.nan_to_num(viz - r.prof, nan=0.0, neginf=0.0, posinf=0.0)
		atras = (r.mat >= 0) & (vm >= 0) & (dif > borda)
		tom = np.where(atras, tom + 2, tom)
	tom = np.clip(np.round(tom), 0, TONS - 1).astype(int)
	out = np.zeros((Hh, Ww, 4), np.uint8)
	cache = {k: np.array([_hex2rgb(c) for c in v]) for k, v in rp.items()}
	for y, x in zip(*np.nonzero(r.mat >= 0)):
		nome = troca[y, x] or mats[r.mat[y, x]]
		ramp = cache[nome]
		out[y, x, :3] = ramp[min(tom[y, x], len(ramp) - 1)]
		out[y, x, 3] = 255
	# contorno seletivo fora da silhueta
	sil = r.mat >= 0
	cont = _hex2rgb(CONTORNO)
	for y in range(Hh):
		for x in range(Ww):
			if sil[y, x]:
				continue
			viz = [(y + dy, x + dx) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0))
				if 0 <= y + dy < Hh and 0 <= x + dx < Ww and sil[y + dy, x + dx]]
			if not viz:
				continue
			# vizinho à direita/abaixo do contorno = contorno do lado da luz (alto-esquerda)
			lado_luz = any(vy > y or vx > x for vy, vx in viz) and not any(vy < y for vy, vx in viz)
			vy, vx = viz[0]
			nome = troca[vy, vx] or mats[r.mat[vy, vx]]
			escuro = cache[nome][-1]
			if nome in REMAPEAVEIS:  # tom exato da rampa, para a troca de cor da pele/cabelo pegar
				cor = escuro if lado_luz else cont
			else:
				cor = escuro * 0.8 if lado_luz else escuro * 0.15 + cont * 0.85
			out[y, x, :3] = np.clip(cor, 0, 255)
			out[y, x, 3] = 255
	return out


def normal_map(r: R.Render, rgba: np.ndarray) -> np.ndarray:
	nm = R.normal_map(r, np.where(rgba[..., 3] > 0, "x", ""))
	return nm


def quadro(args):
	ang, pose = args[:2]
	classe = args[2] if len(args) > 2 else "vagante"
	sexo = args[3] if len(args) > 3 else "m"
	b = montar(pose, sexo, classe)
	r = R.render(b, ang, W, H, BASE_Y, escala=FATOR, elevacao=P.ELEV, limiares=LIMIARES,
		ao_forca=0.8, luz_pintada=LUZ_FORMA, alcance=40.0 * FATOR, passo=0.25 * FATOR, esfera=True)
	cor = compor(r, b, rampas())
	return cor, normal_map(r, cor)


def sheet(frames, tags, nome, pasta: Path):
	pasta.mkdir(parents=True, exist_ok=True)
	n = len(frames)
	cor = np.concatenate([f[0] for f in frames], axis=1)
	nm = np.concatenate([f[1] for f in frames], axis=1)
	Image.fromarray(cor, "RGBA").save(pasta / f"{nome}.png")
	Image.fromarray(nm, "RGBA").save(pasta / f"{nome}_n.png")
	meta = {
		"frameSize": {"w": W, "h": H}, "image": f"{nome}.png", "scale": 1,
		"size": {"w": W * n, "h": H},
		"frames": [{"x": i * W, "y": 0, "w": W, "h": H, "duration": 160} for i in range(n)],
		"tags": tags, "pivot": {"x": W // 2, "y": BASE_Y}, "pixelsPerUnit": PPU,
	}
	(pasta / f"{nome}.json").write_text(json.dumps(meta, indent=1))


def teste(pasta: Path):
	parado = PARADO
	jobs = [(ang, parado) for _, ang in R.DIRECOES] + [(0.0, p) for p in P.ANDAR]
	with Pool() as pool:
		res = pool.map(quadro, jobs)
	direcoes = res[:8]
	tags = [{"name": f"parado_{d}", "from": i, "to": i, "direction": "forward"} for i, (d, _) in enumerate(R.DIRECOES)]
	sheet(direcoes, tags, "vagante_m_direcoes", pasta)
	sheet(res[8:], [{"name": "andar_s", "from": 0, "to": 3, "direction": "forward"}], "vagante_m_andar_s", pasta)


# ---------------------------------------------------------------------------
# Rosto: a passada à mão do teste vira regra, ancorada nos olhos e no nariz de cada quadro
# ---------------------------------------------------------------------------

ESCLERA, BRILHO_OLHO, CILIO = "#f1e6d6", "#fff8ec", "#2c1a1a"


def rosto(img: np.ndarray, r: R.Render, b: R.Boneco) -> np.ndarray:
	"""Cílios, esclera, brilho, pálpebra, sobrancelha, narinas e boca sobre a pele.

	Âncoras: a íris (tom EYE_SOURCE da pintura do crânio) e a peça `nariz` do render, então
	vale para qualquer direção e quadro em que o rosto aparece. Só pinta sobre pixels de
	pele e usa tons das rampas de pele e cabelo, para a troca de cor da aparência pegar."""
	out = img.copy()
	hd = paleta.rampas_hd()
	pele = [_hex2rgb(c) for c in hd["pele"]]
	cab = _hex2rgb(hd["cabelo"][4])
	Hh, Ww = img.shape[:2]
	cor = img[..., :3].astype(int)
	e_pele = np.zeros((Hh, Ww), bool)
	for c in pele:
		e_pele |= np.all(cor == c, -1)
	e_pele &= img[..., 3] > 0

	def pt(x, y, c):
		if 0 <= y < Hh and 0 <= x < Ww and e_pele[y, x]:
			out[y, x, :3] = c if not isinstance(c, str) else _hex2rgb(c)

	iris = np.all(cor == _hex2rgb(paleta.RAMPAS["iris"][0]), -1) & (img[..., 3] > 0)
	ys, xs = np.nonzero(iris)
	olhos = []
	if xs.size:
		ordem = np.sort(np.unique(xs))
		cortes = np.nonzero(np.diff(ordem) > 1)[0]
		for grupo in np.split(ordem, cortes + 1):
			sel = (xs >= grupo[0]) & (xs <= grupo[-1])
			yy, xx = ys[sel], xs[sel]
			er = int(np.argmax(np.bincount(yy)))
			linha = xx[yy == er]
			olhos.append((int(linha.min()), int(linha.max()), er))
	# olhos: a íris continua no tom EYE_SOURCE no meio; esclera nas pontas, brilho no alto
	for i, (x0, x1, er) in enumerate(olhos):
		for x in range(x0 - 1, x1 + 1):
			pt(x, er - 1, CILIO)
		for x in range(x0 - 1, x1 + 2):
			pt(x, er - 3, cab)  # sobrancelha (rampa do cabelo: troca com a cor do cabelo)
		for x in range(x0, x1 + 1):
			pt(x, er + 2, pele[3])  # pálpebra de baixo
		if x1 - x0 >= 2:
			out[er, x0, :3] = _hex2rgb(ESCLERA)
			out[er, x1, :3] = _hex2rgb(ESCLERA) if i == 0 else pele[1]
			out[er, x0 + 1, :3] = _hex2rgb(BRILHO_OLHO)
	# nariz e boca a partir da peça nariz
	ids = [k for k, p in enumerate(b.pecas) if p.nome == "nariz"]
	cranio = [k for k, p in enumerate(b.pecas) if p.nome == "cranio"]
	if not ids or not olhos:
		return out
	m = np.isin(r.mat, ids) & (img[..., 3] > 0)
	if not m.any():
		return out
	ny, nx = np.nonzero(m)
	cx = int(round(nx.mean()))
	base = int(ny.max())
	cy, cxs = np.nonzero(np.isin(r.mat, cranio))
	centro = cxs.mean() if cxs.size else cx
	pt(cx - 1, base + 1, pele[4])  # narinas
	pt(cx + 1, base + 1, pele[5])
	bx = int(round(cx + (centro - cx) * 0.3))  # de perfil a boca fica mais para trás que o nariz
	by = base + 4
	larg = 2 if len(olhos) > 1 else 1
	for x in range(bx - larg, bx + larg):
		pt(x, by, pele[6])
	pt(bx - larg - 1, by, pele[4])
	pt(bx + larg, by, pele[5])
	pt(bx - 1, by + 1, pele[2])  # lábio de baixo pega luz
	return out


# ---------------------------------------------------------------------------
# Camadas do jogo: corpo, cabeça e arma, todas no mesmo layout (assets/art/personagens)
# ---------------------------------------------------------------------------

CLASSES = ("vagante", "guerreiro", "mago", "arqueiro", "curador", "invocador")
# camada cabeça: nome usado pelo jogo -> (classe em que é renderizada, opções de montar)
CABECAS = {
	"cabelo_curto": ("vagante", {"cabelo": "cabelo_curto"}), "cabelo_longo": ("vagante", {"cabelo": "cabelo_longo"}),
	"elmo": ("guerreiro", {}), "chapeu_mago": ("mago", {}), "capuz_verde": ("arqueiro", {}), "capuz_roxo": ("invocador", {}),
}
ARMAS = {
	"porrete": ("vagante", {}), "espada_escudo": ("guerreiro", {}), "cajado": ("mago", {}), "arco": ("arqueiro", {}),
	"cajado_folha": ("curador", {}), "livro": ("invocador", {}),
	**{n: ("vagante", {"arma": n}) for n in ("machado", "lanca", "besta", "adagas", "orbe")},
}
# parado (contraposto, 1 quadro), andar (P.ANDAR, o quadro 0 é o passo neutro) e atacar
ACOES = (("parado", [PARADO]), ("andar", P.ANDAR), ("atacar", P.ATACAR))


def cortar(img: np.ndarray, r: R.Render, b: R.Boneco, camada: str) -> np.ndarray:
	"""Do quadro completo fica só o visível da camada, mais o contorno dela (fora da
	silhueta e sobre o corpo onde a camada está na frente)."""
	Hh, Ww = r.mat.shape
	da = np.array([p.camada == camada for p in b.pecas] + [False])
	m = da[r.mat]
	out = np.zeros_like(img)
	out[m] = img[m]
	anel = np.zeros_like(m)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz = np.zeros_like(m)
		pv = np.full((Hh, Ww), -np.inf)
		ys = slice(max(dy, 0), Hh + min(dy, 0))
		yd = slice(max(-dy, 0), Hh + min(-dy, 0))
		xs = slice(max(dx, 0), Ww + min(dx, 0))
		xd = slice(max(-dx, 0), Ww + min(-dx, 0))
		viz[yd, xd] = m[ys, xs]
		pv[yd, xd] = np.where(m[ys, xs], r.prof[ys, xs], -np.inf)
		with np.errstate(invalid="ignore"):
			atras = (r.mat < 0) | (pv - r.prof > P.BORDA * FATOR)
		anel |= viz & ~m & atras
	fora = anel & (r.mat < 0) & (img[..., 3] > 0)  # já era contorno seletivo: mantém a cor
	out[fora] = img[fora]
	dentro = anel & ~fora
	out[dentro, :3] = _hex2rgb(CONTORNO)
	out[dentro, 3] = 255
	return out


def quadro_camada(spec):
	"""spec = (tipo, nome, sexo, ang, pose) -> (cor RGBA, normal RGBA) de um quadro."""
	tipo, nome, sexo, ang, pose = spec
	kw = dict(escala=FATOR, elevacao=P.ELEV, limiares=LIMIARES, ao_forca=0.8, luz_pintada=LUZ_FORMA,
		alcance=40.0 * FATOR, passo=0.25 * FATOR, esfera=True)
	if tipo == "corpo":
		b = montar(pose, sexo, nome).so({"corpo"})
		r = R.render(b, ang, W, H, BASE_Y, **kw)
		cor = rosto(compor(r, b, rampas()), r, b)
		return cor, normal_map(r, cor)
	classe, opc = (CABECAS if tipo == "cabeca" else ARMAS)[nome]
	b = montar(pose, sexo, classe, **opc)
	r = R.render(b, ang, W, H, BASE_Y, **kw)
	cor = cortar(compor(r, b, rampas()), r, b, tipo)
	return cor, normal_map(r, cor)


def plano_camadas(filtro=None):
	"""[(pasta, nome do arquivo, [spec])] de todas as camadas (ou só as de `filtro`)."""
	itens = []
	for sexo in ("m", "f"):
		for tipo, nomes in (("corpo", CLASSES), ("cabeca", CABECAS), ("arma", ARMAS)):
			for nome in nomes:
				if filtro and nome not in filtro and tipo not in filtro:
					continue
				specs = [(tipo, nome, sexo, ang, pose) for _, poses in ACOES for _, ang in R.DIRECOES for pose in poses]
				itens.append((tipo, f"{nome}_{sexo}", specs))
	return itens


def tags_camadas():
	tags, i = [], 0
	for acao, poses in ACOES:
		for d, _ in R.DIRECOES:
			tags.append({"name": f"{acao}_{d}", "from": i, "to": i + len(poses) - 1, "direction": "forward"})
			i += len(poses)
	return tags


def camadas(destino: Path, filtro=None, nucleos=None):
	import os
	itens = plano_camadas(filtro)
	todas = [s for _, _, specs in itens for s in specs]
	print(f"{len(itens)} sheets, {len(todas)} quadros", flush=True)
	with Pool(nucleos or os.cpu_count()) as pool:
		res = iter(pool.imap(quadro_camada, todas, chunksize=1))
		for tipo, nome, specs in itens:
			frames = [next(res) for _ in specs]
			sheet(frames, tags_camadas(), nome, destino / tipo)
			print(f"{tipo}/{nome}.png ({len(frames)})", flush=True)


if __name__ == "__main__":
	if len(sys.argv) >= 2 and sys.argv[1] == "camadas":
		camadas(Path(__file__).resolve().parents[2] / "assets/art/personagens", set(sys.argv[2:]) or None)
		sys.exit(0)
	if len(sys.argv) < 2 or sys.argv[1] != "teste":
		print(__doc__)
		sys.exit(1)
	destino = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[2] / "docs/arte/pseudo_px"
	teste(destino)
