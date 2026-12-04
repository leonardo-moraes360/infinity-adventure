"""Fauna definitiva em pseudo pixel art detalhada: corvo, coruja e raposa (bestiário §3.5).

Mesmo acabamento aprovado para os personagens (`pseudo_px.py`, GUIA_DE_ESTILO.md): rampas
de 7 tons, luz de forma pintada a 85 % do alto-esquerda, contorno seletivo `#17100f`, sem
dithering, alfa binário, normal map OpenGL. O mundo não muda de tamanho: os bichos têm a
mesma altura em unidades de mundo da arte de 96 px (`animais.py`), só com o dobro de
pixels (JSON com pixelsPerUnit = 128).

Modelos refeitos com a anatomia de cada espécie:
- corvo: bico pesado com cerdas nasais, penas eriçadas na garganta, cauda em cunha,
  primárias passando da cauda; em voo, as pontas das asas abrem em "dedos";
- coruja (bufo): corpo em barril de pé, disco facial claro com aro escuro, tufos, olhos
  laranja (o único acento saturado), estrias no peito e barras nas asas e na cauda, pés
  emplumados com garras;
- raposa: corpo esguio (largo o bastante para não virar coluna de frente), focinho longo, orelhas grandes de dorso preto, bochechas e peito
  brancos, meias pretas, cauda cheia de ponta branca.

Animação cartum (V9): o corvo anda aos saltos (agacha, impulso, ar, pouso com squash), a
coruja balança de um pé para o outro, a raposa trota com a cauda em contrapeso; as aves
batem as asas em 4 quadros (alto, meio, baixo com as penas abertas, recolhe).

Tags (mesmas do contrato e de `animal.gd`): `andar_<dir>` (quadro 0 = parado) e, nas aves,
`voar_<dir>`; 8 direções desenhadas.

Uso (Python com numpy e Pillow):
	python3 tools/art/fauna_px.py                 # as três espécies em assets/art/animais
	python3 tools/art/fauna_px.py corvo raposa    # só algumas
	python3 tools/art/fauna_px.py --saida DIR     # noutro diretório (revisão)
"""
from __future__ import annotations

import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import pseudo_px as X  # noqa: E402
import rig3d as R  # noqa: E402
from rig3d import Boneco, ellipsoid, round_cone, sphere, transformed, union  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
K = 4  # pixels por unidade de modelo (o modelo de animais.py tem 32 unidades por tile)
PPU = 32 * K  # 128, igual aos personagens em pseudo pixel art
ELEV = 28.0  # a mesma elevação dos outros animais
LAMA_ATE = 0.0  # bicho não tem barro de trincheira
BORDA = 3.0 * K * 0.5


def _penas(forca=0.08, f=1.3):
	"""Camadas de pena: escamas escuras que seguem o corpo (sem ruído fino).

	Texturas do rig3d deslocam o valor de luz (positivo clareia), antes da quantização."""
	def t(P):
		o = np.sin(P[:, 2] * f + np.sin(P[:, 0] * 1.1) * 1.2) + 0.6 * np.sin(P[:, 1] * f * 1.3 + P[:, 0] * 0.7)
		return np.where(o < -1.0, -forca, 0.0)
	return t


def _pelo(forca=0.09, f=1.2):
	"""Mechas de pelo: faixas longas no sentido do corpo (de frente para trás)."""
	def t(P):
		o = np.sin(P[:, 0] * f * 2.1 + np.sin(P[:, 2] * 0.45) * 2.0 + P[:, 1] * 0.5)
		return np.where(o < -0.85, -forca, np.where(o > 0.95, forca * 0.5, 0.0))
	return t


# ---------------------------------------------------------------------------
# Corvo
# ---------------------------------------------------------------------------

def _pata_ave(b, x, y0, z, mat, garra_mat=None, comp=1.2, r=0.32, bal=0.0, dobra=0.0):
	"""Canela e quatro dedos (três à frente, um atrás) a partir do joelho em (x, y0, z)."""
	pe = (x, 0.35 + dobra, z + bal)
	g = f"pata{x:+.1f}"  # cada dedo no próprio grupo: a fusão não vira bola
	b.add("canela", round_cone((x, y0, z), pe, r * 1.25, r), mat, g)
	for i, ang in enumerate((-28.0, 0.0, 28.0)):
		d = np.radians(ang)
		ponta = (x + np.sin(d) * comp, 0.3, pe[2] + np.cos(d) * comp)
		b.add("dedo", round_cone(pe, ponta, r, r * 0.7), mat, f"{g}d{i}")
		if garra_mat:
			b.add("garra", round_cone(ponta, (ponta[0] + np.sin(d) * 0.4, 0.15, ponta[2] + np.cos(d) * 0.45), r * 0.6, r * 0.25), garra_mat, "garra")
	b.add("dedo", round_cone(pe, (x, 0.3, pe[2] - comp * 0.75), r, r * 0.7), mat, f"{g}t")


def _asa_aberta(s, raiz, envergadura, corda, dedos, mat, ang, textura=None, b=None, nome="asa", pintura=None, T=lambda f: f):
	"""Asa aberta em voo: braço, mão e `dedos` primárias separadas na ponta (0 = asa redonda
	da coruja); gira em z."""
	x0, y0, z0 = raiz
	e = envergadura
	braco = ellipsoid((x0 + s * e * 0.28, y0, z0 - corda * 0.12), (e * 0.30, 0.55, corda * 0.55))
	mao = ellipsoid((x0 + s * e * 0.62, y0, z0 - corda * 0.22), (e * (0.24 if dedos else 0.36), 0.45, corda * (0.45 if dedos else 0.5)))
	pecas = [braco, mao]
	for i in range(dedos):
		t = i / max(dedos - 1, 1)
		zc = z0 + corda * 0.12 - t * corda * 0.75
		pecas.append(round_cone((x0 + s * e * 0.74, y0, zc), (x0 + s * e * (1.0 - t * 0.12), y0, zc - 0.3 - t * 0.6), 0.55, 0.22))
	asa = T(transformed(union(*pecas), pivot=raiz, rot_z=ang * s))
	b.add(nome, asa, mat, nome, vies=-0.04, textura=textura, pintura=pintura)


def corvo(pose) -> Boneco:
	"""pose: dict(bob, squash, salto, voo, asa, cab)."""
	b = Boneco(fusao=0.5)
	voo = pose.get("voo", 0)
	bob = pose.get("bob", 0.0) + (14.0 if voo else 0.0)
	sq = pose.get("squash", 0.0)  # + achata, - estica
	inc = 32.0 if voo else 0.0  # em voo o corpo deita
	T = lambda f: transformed(f, pivot=(0, 6.8, 0), rot_x=inc, offset=(0, bob, 0))
	pen = _penas(0.08, 1.4)
	ry = 1.0 - sq * 0.12
	rx = 1.0 + sq * 0.08
	b.add("corpo", T(ellipsoid((0, 6.9, -0.6), (2.9 * rx, 3.0 * ry, 4.5))), "corvo", "corpo", textura=pen)
	b.add("peito", T(ellipsoid((0, 6.5, 1.8), (2.5 * rx, 2.8 * ry, 2.6))), "corvo", "corpo", textura=pen)
	cab_y = 6.9 + 3.6 * ry
	cab = pose.get("cab", 0.0)  # cabeça adianta no salto
	H = lambda f: T(transformed(f, offset=(0, 0, cab)))
	b.add("garganta", H(round_cone((0, cab_y - 0.8, 3.3), (0, cab_y - 3.2, 3.2), 1.85, 1.6)), "corvo", "corpo", textura=_penas(0.12, 2.6))
	b.add("nuca", H(round_cone((0, cab_y - 0.2, 2.2), (0, cab_y - 2.8, 0.6), 1.7, 2.1)), "corvo", "corpo")
	b.add("cabeca", H(ellipsoid((0, cab_y, 3.7), (2.1, 2.0, 2.75))), "corvo", "corpo")
	b.add("cerdas", H(ellipsoid((0, cab_y + 0.3, 5.9), (1.05, 0.8, 1.25))), "corvo", "corpo")
	b.add("bico", H(union(round_cone((0, cab_y - 0.2, 5.6), (0, cab_y - 0.8, 9.3), 1.2, 0.34),
		round_cone((0, cab_y - 0.6, 8.7), (0, cab_y - 1.35, 9.5), 0.38, 0.2))), "corvo_bico", "bico")
	for s in (1, -1):
		b.add("olho", H(sphere((s * 1.6, cab_y + 0.5, 4.8), 0.5)), "olho_corvo", "olho")
	if voo:
		ang = pose.get("asa", 0.0)
		for s in (1, -1):
			_asa_aberta(s, (s * 1.8, 7.6, 0.4), 10.5, 5.2, 5, "corvo", ang, textura=pen, b=b, T=T)
		# cauda em cunha aberta
		cauda = union(ellipsoid((0, 6.4, -7.6), (2.2, 0.45, 3.0)), ellipsoid((0, 6.4, -8.8), (1.2, 0.45, 2.6)))
		b.add("cauda", T(cauda), "corvo", "cauda", vies=-0.06)
		for s in (1, -1):
			b.add("pata", T(round_cone((s * 0.8, 4.4, -2.5), (s * 0.7, 4.2, -5.0), 0.38, 0.3)), "corvo_bico", "pata")
		return b
	# asas fechadas: cobertura no flanco e primárias passando da cauda
	for s in (1, -1):
		b.add("asa", T(ellipsoid((s * 2.45, 7.2, -1.2), (0.95, 2.5 * ry, 4.4))), "corvo", "asa", vies=-0.08, textura=pen)
		b.add("primarias", T(round_cone((s * 2.0, 6.8, -4.6), (s * 0.9, 5.6 + sq * 0.3, -9.4), 1.05, 0.35)), "corvo", "asa", vies=-0.08)
	cauda = union(ellipsoid((0, 5.6, -7.6), (1.7, 0.5, 2.8)), ellipsoid((0, 5.3, -8.6), (0.9, 0.5, 2.5)))
	b.add("cauda", T(transformed(cauda, pivot=(0, 6, -5), rot_x=-8.0 + sq * 10.0)), "corvo", "cauda", vies=-0.06)
	salto = pose.get("salto", 0.0)  # pernas recolhidas no ar
	joelho = 4.2 + bob - sq * 0.6
	for s in (1, -1):
		x = s * 1.0
		if salto:
			b.add("canela", round_cone((x, joelho, 0.4), (x, joelho - 2.2, -0.6), 0.42, 0.34), "corvo_bico", "pata")
			b.add("dedo", round_cone((x, joelho - 2.2, -0.6), (x, joelho - 2.6, 0.6), 0.34, 0.24), "corvo_bico", "pata")
		else:
			_pata_ave(b, x, joelho, 0.4, "corvo_bico", comp=1.3, r=0.34, bal=0.15)
	return b


CORVO_ANDAR = [  # saltos: parado, agacha, no ar, pousa
	{},
	{"bob": -0.7, "squash": 1.0, "cab": -0.3},
	{"bob": 2.4, "squash": -0.8, "salto": 1, "cab": 0.5},
	{"bob": -0.4, "squash": 0.7, "cab": 0.2},
]
CORVO_VOAR = [{"voo": 1, "asa": 48.0, "bob": 0.0}, {"voo": 1, "asa": 12.0, "bob": 0.6},
	{"voo": 1, "asa": -30.0, "bob": 1.2}, {"voo": 1, "asa": 6.0, "bob": 0.6}]


# ---------------------------------------------------------------------------
# Coruja (bufo)
# ---------------------------------------------------------------------------

def _estrias(P):
	"""Peito: estrias verticais escuras no alto, barrado fino na barriga."""
	m = np.full(len(P), "", dtype=object)
	y, x = P[:, 1], P[:, 0]
	cel = np.floor(x / 1.05 + np.floor(y / 2.2) * 0.5)
	alto = (y > 6.6) & (np.abs(x / 1.05 - cel - 0.5) < 0.17) & ((y / 2.2) % 1 > 0.2)
	m[alto] = "coruja_listra"
	barra = (y <= 6.6) & (y > 2.2) & ((y * 1.35 + np.sin(x * 1.3) * 0.25) % 1.0 < 0.22)
	m[barra] = "coruja_listra"
	return m


def _barras(periodo=1.6, eixo=2, largura=0.3):
	"""Barras claras/escuras atravessadas (asas e cauda)."""
	def p(P):
		m = np.full(len(P), "", dtype=object)
		v = P[:, eixo] / periodo + np.sin(P[:, 0] * 0.9) * 0.12
		m[(v % 1.0) < largura] = "coruja_listra"
		m[((v + 0.5) % 1.0) < largura * 0.6] = "coruja_peito"
		return m
	return p


def _manchas_dorso(P):
	m = np.full(len(P), "", dtype=object)
	c = np.sin(P[:, 0] * 2.3 + P[:, 1] * 1.1) * np.sin(P[:, 2] * 1.9 - P[:, 1] * 0.8)
	m[c > 0.55] = "coruja_listra"
	m[c < -0.7] = "coruja_peito"
	return m


def _manchas_asa(P):
	"""Asa fechada: manchas escuras em gota e algumas barras claras nas primárias."""
	m = np.full(len(P), "", dtype=object)
	c = np.sin(P[:, 1] * 2.2 + np.sin(P[:, 2] * 1.6) * 1.5) * np.sin(P[:, 2] * 2.0 + P[:, 1] * 0.4)
	m[c > 0.5] = "coruja_listra"
	m[(P[:, 1] < 6.0) & ((P[:, 1] * 1.1) % 1.0 < 0.18)] = "coruja_peito"
	return m


def _asa_voo(P):
	"""Asa aberta: coberteiras com manchas (como a asa fechada) e barras finas só nas primárias."""
	m = _manchas_asa(P)
	m[(m == "coruja_peito")] = ""
	prim = np.abs(P[:, 0]) > 7.0
	m[prim & (((P[:, 0] / 1.5) + np.sin(P[:, 2]) * 0.2) % 1.0 < 0.2)] = "coruja_listra"
	m[prim & (np.abs(P[:, 0]) > 10.5)] = "coruja_listra"
	return m


def coruja(pose) -> Boneco:
	"""pose: dict(bob, peso (-1..1, pé de apoio), cab (giro da cabeça), voo, asa)."""
	b = Boneco(fusao=0.6)
	voo = pose.get("voo", 0)
	bob = pose.get("bob", 0.0) + (14.0 if voo else 0.0)
	peso = pose.get("peso", 0.0)
	inc = 38.0 if voo else 0.0
	T = lambda f: transformed(f, pivot=(0, 7.0, 0), rot_x=inc, rot_z=peso * 5.0, offset=(peso * 0.35, bob, 0))
	b.add("corpo", T(ellipsoid((0, 7.3, -0.4), (3.3, 4.5, 3.2))), "coruja", "corpo", pintura=_manchas_dorso)
	b.add("peito", T(ellipsoid((0, 6.9, 1.2), (2.9, 4.0, 2.4))), "coruja_peito", "corpo", pintura=_estrias)
	cy = 12.0
	G = lambda f: T(transformed(f, pivot=(0, cy, 0.5), rot_y=pose.get("cab", 0.0)))
	b.add("cabeca", G(ellipsoid((0, cy, 0.5), (3.05, 2.75, 2.7))), "coruja", "cabeca", pintura=_manchas_dorso)
	b.add("aro", G(ellipsoid((0, cy - 0.2, 2.05), (2.85, 2.45, 1.05))), "coruja_listra", "disco")
	b.add("disco", G(ellipsoid((0, cy - 0.25, 2.35), (2.5, 2.1, 1.0))), "coruja_disco", "disco")
	for s in (1, -1):
		b.add("sobrancelha", G(round_cone((s * 0.25, cy + 0.2, 3.2), (s * 1.9, cy + 1.45, 2.7), 0.42, 0.3)), "coruja_peito", "sobrancelha")
		b.add("olho", G(sphere((s * 1.12, cy + 0.35, 2.85), 0.88)), "olho_coruja", "olho")
		b.add("pupila", G(sphere((s * 1.12, cy + 0.38, 3.55), 0.42)), "olho", "pupila")
		b.add("tufo", G(union(round_cone((s * 1.6, cy + 2.0, 0.9), (s * 2.55, cy + 4.3, 0.3), 0.8, 0.22),
			round_cone((s * 1.9, cy + 1.9, 0.6), (s * 2.9, cy + 3.6, 0.0), 0.55, 0.18))), "coruja", "tufo", pintura=_barras(0.9, 1, 0.35))
	b.add("bico", G(round_cone((0, cy + 0.0, 3.1), (0, cy - 1.15, 3.7), 0.5, 0.18)), "corvo_bico", "bico")
	b.add("barba", G(ellipsoid((0, cy - 0.9, 3.0), (0.9, 0.6, 0.5))), "coruja_disco", "disco")
	if voo:
		ang = pose.get("asa", 0.0)
		for s in (1, -1):
			_asa_aberta(s, (s * 2.2, 8.2, 0.0), 11.0, 6.4, 0, "coruja", ang, b=b, pintura=_asa_voo, T=T)
		b.add("cauda", T(ellipsoid((0, 3.2, -3.2), (2.1, 0.55, 2.4))), "coruja", "cauda", pintura=_barras(1.0, 2))
		for s in (1, -1):
			b.add("pe", T(ellipsoid((s * 1.2, 2.6, 0.4), (0.8, 1.1, 0.9))), "coruja_peito", "pe")
		return b
	for s in (1, -1):
		b.add("asa", T(ellipsoid((s * 2.95, 7.9, -1.2), (0.95, 3.2, 2.3))), "coruja", "asa", vies=-0.08, pintura=_manchas_asa)
	b.add("cauda", T(transformed(ellipsoid((0, 3.2, -3.0), (1.6, 0.5, 1.9)), pivot=(0, 4, -1.5), rot_x=-35.0)), "coruja", "cauda", pintura=_barras(0.9, 2))
	for s in (1, -1):
		ergue = max(0.0, -peso * s) * 0.9  # o pé sem peso sobe um pouco
		x = s * 1.35 + peso * 0.35
		b.add("pe", ellipsoid((x, 1.55 + ergue, 0.9), (0.95, 1.35, 1.05)), "coruja_peito", "pe")
		for dx in (-0.45, 0.0, 0.45):
			b.add("garra", round_cone((x + dx, 0.5 + ergue, 1.75), (x + dx * 1.3, 0.15 + ergue, 2.3), 0.22, 0.1), "corvo_bico", f"garra{s}{dx}")
	return b


CORUJA_ANDAR = [{}, {"peso": 1.0, "bob": 0.2, "cab": 10.0}, {"bob": -0.3}, {"peso": -1.0, "bob": 0.2, "cab": -10.0}]
CORUJA_VOAR = [{"voo": 1, "asa": 42.0}, {"voo": 1, "asa": 10.0, "bob": 0.6},
	{"voo": 1, "asa": -26.0, "bob": 1.1}, {"voo": 1, "asa": 4.0, "bob": 0.6}]


# ---------------------------------------------------------------------------
# Raposa
# ---------------------------------------------------------------------------

def _barriga(limite):
	def p(P):
		m = np.full(len(P), "", dtype=object)
		m[P[:, 1] < limite + np.sin(P[:, 2] * 0.8) * 0.3] = "pelo_claro"
		return m
	return p


def _meia(altura):
	def p(P):
		m = np.full(len(P), "", dtype=object)
		m[P[:, 1] < altura] = "raposa_meia"
		return m
	return p


def _orelha_dorso(base_z, ponta_y):
	"""Dorso da orelha preto; a parte da frente fica no pelo."""
	def p(P):
		m = np.full(len(P), "", dtype=object)
		m[(P[:, 2] < base_z - 0.15) | (P[:, 1] > ponta_y)] = "raposa_meia"
		return m
	return p


def raposa(pose) -> Boneco:
	"""pose: dict(bal (balanço das pernas, graus), bob, cauda (graus))."""
	b = Boneco(fusao=0.8)
	bal, bob = pose.get("bal", 0.0), pose.get("bob", 0.0)
	T = lambda f: transformed(f, offset=(0, bob, 0))
	px = _pelo(0.08, 1.1)
	b.add("corpo", T(ellipsoid((0, 9.8, -0.6), (3.0, 3.0, 6.5))), "raposa_pelo", "corpo", textura=px, pintura=_barriga(8.2))
	b.add("peito", T(ellipsoid((0, 9.3, 4.3), (2.5, 3.0, 2.5))), "pelo_claro", "corpo")
	b.add("pescoco", T(round_cone((0, 11.0, 4.0), (0, 13.0, 6.6), 2.0, 1.7)), "raposa_pelo", "corpo", textura=px)
	b.add("garganta", T(round_cone((0, 10.2, 5.4), (0, 12.2, 7.4), 1.45, 1.2)), "pelo_claro", "corpo")
	b.add("cabeca", T(ellipsoid((0, 13.7, 7.4), (2.45, 2.15, 2.35))), "raposa_pelo", "cabeca")
	for s in (1, -1):
		b.add("bochecha", T(ellipsoid((s * 1.55, 12.9, 8.3), (1.1, 1.0, 1.4))), "pelo_claro", "cabeca")
	b.add("focinho", T(round_cone((0, 13.2, 8.8), (0, 12.75, 12.7), 1.25, 0.5)), "raposa_pelo", "cabeca")
	b.add("labio", T(round_cone((0, 12.35, 9.0), (0, 12.3, 12.1), 0.9, 0.42)), "pelo_claro", "cabeca")
	b.add("nariz", T(sphere((0, 12.85, 12.95), 0.5)), "nariz", "nariz")
	for s in (1, -1):
		# olho pequeno e escuro (rodada paralela, PR #94: o olho amarelo grande lia como "+")
		b.add("olho", T(ellipsoid((s * 1.35, 14.05, 9.2), (0.36, 0.32, 0.36))), "olho_corvo", "olho")
		b.add("lagrima", T(round_cone((s * 1.15, 13.65, 9.75), (s * 0.95, 13.1, 10.6), 0.22, 0.18)), "raposa_meia", "olho")
		ob, oy = (s * 1.5, 15.0, 6.7), 18.3
		b.add("orelha", T(round_cone(ob, (s * 2.45, 19.4, 6.0), 1.4, 0.18)), "raposa_pelo", "orelha", pintura=_orelha_dorso(6.6, oy))
		b.add("dentro", T(round_cone((s * 1.55, 15.4, 7.35), (s * 2.3, 18.3, 6.75), 0.7, 0.15)), "pelo_claro", "orelha")
	ang = pose.get("cauda", 0.0)
	cauda = union(round_cone((0, 10.6, -6.6), (0, 9.4, -10.2), 1.3, 2.5),
		round_cone((0, 9.4, -10.2), (0, 8.2, -14.0), 2.5, 2.0))
	C = lambda f: T(transformed(f, pivot=(0, 10.4, -6.4), rot_y=ang))
	b.add("cauda", C(cauda), "raposa_pelo", "cauda", textura=_pelo(0.11, 1.4))
	b.add("ponta", C(ellipsoid((0, 7.8, -15.2), (1.6, 1.5, 1.7))), "pelo_claro", "cauda")
	# pernas finas em pares diagonais (trote), meias pretas até o joelho
	for i, z in enumerate((4.3, -4.9)):
		for lado in (1, -1):
			a = bal * lado * (1 if i == 0 else -1)
			q = (lado * 1.55, 9.0, z)
			joelho = (lado * 1.55, 4.6, z + (0.5 if i == 0 else -1.3))
			perna = union(round_cone(q, joelho, 1.25 if i else 1.05, 0.62), round_cone(joelho, (lado * 1.55, 0.9, z + 0.25), 0.62, 0.52))
			pe = ellipsoid((lado * 1.55, 0.75, z + 0.8), (0.75, 0.72, 1.1))
			g = lambda f: transformed(f, pivot=q, rot_x=a, offset=(0, bob * 0.5, 0))
			b.add("perna", g(perna), "raposa_pelo", "perna", pintura=_meia(5.6 + (0.8 if i else 0.0)))
			b.add("pe", g(pe), "raposa_meia", "pe")
	return b


RAPOSA_ANDAR = [{}, {"bal": 26.0, "bob": 0.0, "cauda": 8.0}, {"bal": 0.0, "bob": 0.8, "cauda": 0.0},
	{"bal": -26.0, "bob": 0.0, "cauda": -8.0}]

# nome -> (fábrica, largura, altura, linha do chão (unid. de modelo), {ação: poses})
ESPECIES = {
	"corvo": (corvo, 36, 52, 43, {"andar": CORVO_ANDAR, "voar": CORVO_VOAR}),
	"coruja": (coruja, 36, 52, 43, {"andar": CORUJA_ANDAR, "voar": CORUJA_VOAR}),
	"raposa": (raposa, 48, 48, 37, {"andar": RAPOSA_ANDAR}),
}
DURACAO = {"corvo": 120, "coruja": 180, "raposa": 120}  # salto curto, coruja pesada


def quadro(spec):
	nome, ang, pose = spec
	fab, w, h, base, _ = ESPECIES[nome]
	b = fab(pose)
	r = R.render(b, ang, w * K, h * K, base * K + K - 1, escala=float(K), elevacao=ELEV, limiares=X.LIMIARES,
		ao_forca=0.8, luz_pintada=X.LUZ_FORMA, alcance=24.0 * K, passo=0.25 * K, esfera=True)
	cor = tapar_furos(X.compor(r, b, X.rampas(), lama_ate=LAMA_ATE, borda=BORDA))
	return cor, X.normal_map(r, cor)


def tapar_furos(cor: np.ndarray, maximo: int = 3) -> np.ndarray:
	"""Furo de render (transparente de até `maximo` px cercado pela silhueta) vira contorno."""
	import checar_sprite as C
	s = cor[..., 3] > 0
	for comp in C.componentes(~s & ~C._fora(s)):
		if len(comp) <= maximo:
			for y, x in comp:
				cor[y, x, :3] = X._hex2rgb(X.CONTORNO)
				cor[y, x, 3] = 255
	return cor


def plano(nome):
	_, _, _, _, acoes = ESPECIES[nome]
	specs, tags = [], []
	for acao, poses in acoes.items():
		for d, ang in R.DIRECOES:
			tags.append({"name": f"{acao}_{d}", "from": len(specs), "to": len(specs) + len(poses) - 1, "direction": "forward"})
			specs += [(nome, ang, p) for p in poses]
	return specs, tags


def salvar(nome, quadros, tags, pasta: Path):
	_, w, h, base, _ = ESPECIES[nome]
	fw, fh = w * K, h * K
	pasta.mkdir(parents=True, exist_ok=True)
	cor = np.concatenate([q[0] for q in quadros], axis=1)
	nm = np.concatenate([q[1] for q in quadros], axis=1)
	Image.fromarray(cor, "RGBA").save(pasta / f"{nome}.png")
	Image.fromarray(nm, "RGBA").save(pasta / f"{nome}_n.png")
	n = len(quadros)
	meta = {
		"frameSize": {"w": fw, "h": fh}, "image": f"{nome}.png", "scale": 1, "size": {"w": fw * n, "h": fh},
		"frames": [{"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": DURACAO[nome]} for i in range(n)],
		"tags": tags, "pivot": {"x": fw // 2, "y": base * K + K - 1}, "pixelsPerUnit": PPU,
	}
	(pasta / f"{nome}.json").write_text(json.dumps(meta, indent="\t") + "\n")


def main(argv):
	saida = RAIZ / "assets/art/animais"
	if "--saida" in argv:
		i = argv.index("--saida")
		saida = Path(argv[i + 1])
		argv = argv[:i] + argv[i + 2:]
	nomes = argv or list(ESPECIES)
	with Pool() as pool:
		for nome in nomes:
			specs, tags = plano(nome)
			salvar(nome, pool.map(quadro, specs), tags, saida)
			print(saida / f"{nome}.png", len(specs), "quadros")


if __name__ == "__main__":
	main(sys.argv[1:])
