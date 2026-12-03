"""As 6 classes na diretriz medieval + dieselpunk (proposta, 2026-12-03).

Sem Graça (estamina + circuitos): roupa de trincheira, ferro rebitado, lona, couro.
  - Guerreiro: couraça, ombreiras pintadas, mangas de malha, tassetes; capacete de aba com
    máscara de grade; espada larga e escudo de trincheira com visor.
  - Arqueiro: batedor de capuz e capa curta de lona, colete de couro, braçadeiras; arco
    composto de ferro e madeira com polias de latão; aljava cilíndrica de latão.
  - Vagante: em pseudo_px.py (aprovado).
Com Graça (mana): medieval ornamentado com corte de sobrecasaca de oficial do séc. XIX.
  - Mago: sobrecasaca azul da Academia, dragonas de latão, cartola; cajado de ferro com
    gaiola de latão em volta de um cristal da Corrente.
  - Curador: jaleco de campanha creme, avental de couro, braçadeira com a folha; bastão
    com lanterna de cristal verde.
  - Invocador: ocultista de dólmã roxo justo, mozeta debruada, cauda curta, meia-máscara de
    porcelana; livro acorrentado no quadril e orbe com anel de latão na mão (sem roupão).

Interface: montar(b, classe, sexo, pose) -> (Manequim, mão esquerda livre para o cinto?).
"""
from __future__ import annotations

import numpy as np

import manequim as P
from rig3d import box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union


def _segura(b, lado, desde):
	for p in b.pecas[desde:]:
		p.lado = lado


def _casaca(c, mat, baixo=18.0, aberta=2.2):
	"""Sobrecasaca/capote: casca aberta na frente, do ombro até `baixo`."""
	b, k = c.b, c.k
	topo = 69.5
	cy, ry = (topo + baixo) / 2 * k, (topo - baixo) / 2 * k + 1.0
	casca = intersect(ellipsoid((0, cy, -1.0), (10.6, ry, 7.0)), halfspace((0, 0, -1), -aberta), halfspace((0, -1, 0), -topo * k),
		halfspace((0.08, 1.0, -0.10), (baixo + 2.5) * k))
	casca = subtract(casca, ellipsoid((0, cy, -1.0), (9.8, ry - 0.8, 6.2)))
	b.add("capote", c.T(casca), mat, "capote", textura=lambda Pm: P._dobras(Pm) * 0.7)
	b.add("gola", c.T(ellipsoid((0, 69.8 * k, -0.6), (7.4, 2.8, 5.6))), mat, "gola")


# --- Guerreiro --------------------------------------------------------------------------

def guerreiro(b, sexo, pose):
	c = P.Manequim(b, sexo, pose, {"tronco": "lona", "braco": "malha", "mao": "couro_escuro", "perna": "oliva",
		"canela": "lona", "bota": "couro_escuro", "cinto": "couro_escuro", "pelve": "oliva"})
	k, f = c.k, sexo == "f"
	b.add("peitoral", c.T(intersect(ellipsoid((0, 59.0 * k, 0.6), (7.6 if f else 8.6, 11.8, 5.8)), halfspace((0, 1, 0), 49.0 * k))), "ferro", "peitoral")
	b.add("quilha", c.T(round_cone((0, 67.0 * k, 5.4), (0, 51.0 * k, 5.6), 0.6, 0.6)), "ferro", "peitoral", vies=0.12)
	for x in (-5.4, 5.4):
		for y in (64.0, 53.0):
			b.add("rebite", c.T(sphere((x, y * k, 4.6), 0.45)), "latao", "rebite_g", vies=0.1)
	for s in (1, -1):
		sx = c.ombro_x * s
		lams = union(*(intersect(ellipsoid((sx * (1.02 + 0.03 * i), (69.4 - i * 2.0) * k, 0), (4.0 - i * 0.2, 2.7, 4.1 - i * 0.2)),
			halfspace((0, 1, 0), (67.0 - i * 2.0) * k)) for i in range(3)))
		b.add("ombreira", c.T(lams), "tinta_vermelha", "ombreira")
	tassetes = intersect(round_cone((0, 48.0 * k, 0), (0, 33.0 * k, 0.4), 7.4, 8.6), halfspace((0, -1, 0), -48.0 * k),
		subtract(halfspace((0, 0, 1), -20.0), box((0, 38.0 * k, 6.0), (1.0, 8.0, 4.0))))
	b.add("tassete", c.T(tassetes), "ferro", "tassete", textura=lambda Pm: np.where(np.abs(np.sin(Pm[:, 1] * 0.9)) < 0.18, 2, 0))
	for lado, ang in ((1, pose[0]), (-1, pose[2])):  # joelheiras seguem a coxa
		b.add("joelheira", transformed(sphere((3.65 * lado, 22.0 * k, 2.4), 2.5), pivot=(3.8 * lado, 41.5 * k, 0.0), rot_x=ang,
			offset=(0, pose[4] * 0.6, 0)), "ferro", "joelheira")
	# capacete de aba (camada cabeça) com máscara de grade
	b.camada_atual = "cabeca"
	b.add("capacete", c.T(intersect(ellipsoid((0, 83.0 * k, -0.3), (5.3, 5.2, 5.8)), halfspace((0, 1, 0), 81.2 * k))), "ferro", "capacete")
	b.add("aba", c.T(subtract(intersect(ellipsoid((0, 81.4 * k, -0.3), (8.4, 0.8, 8.8)), halfspace((0, 1, 0), 80.9 * k)),
		ellipsoid((0, 81.4 * k, -0.3), (4.9, 2.0, 5.4)))), "ferro", "capacete", vies=-0.05)
	grade = intersect(ellipsoid((0, 78.2 * k, 1.2), (4.4, 4.2, 4.4)), halfspace((0, 0, 1), 3.2))
	b.add("mascara_gas", c.T(grade), "lona", "mascara_g")
	for s in (1, -1):  # lentes redondas e filtro: máscara de gás
		b.add("lente_m", c.T(sphere((s * 1.9, 80.0 * k, 5.0), 1.15)), "vidro", "lente_m", vies=0.1)
		b.add("aro_m", c.T(subtract(sphere((s * 1.9, 80.0 * k, 4.8), 1.5), sphere((s * 1.9, 80.0 * k, 5.4), 1.2))), "latao", "aro_m")
	b.add("filtro_m", c.T(round_cone((0, 76.4 * k, 5.0), (0, 74.6 * k, 6.6), 1.4, 1.5)), "ferro", "filtro_m")
	# espada larga (mão direita) e escudo de trincheira (mão esquerda)
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	b.add("guarda", c.na_mao(-1, round_cone((mx, my + 2.0, mz - 1.6), (mx, my + 2.0, mz + 3.6), 0.6, 0.6)), "latao", "guarda")
	b.add("lamina", c.na_mao(-1, round_cone((mx, my + 2.6, mz + 1.0), (mx - 1.6, my + 19.0, mz + 7.0), 1.3, 0.4)), "ferro", "lamina", vies=0.15)
	b.add("pomo", c.na_mao(-1, sphere((mx, my - 1.4, mz - 0.4), 0.7)), "latao", "pomo")
	_segura(b, -1, i0)
	i1 = len(b.pecas)
	ex, ey, ez = c.mao(1)
	cen = (ex + 0.6, ey + 5.0, ez + 3.6)  # escudo de trincheira à frente do corpo, de face para a câmera
	b.add("escudo", c.na_mao(1, box(cen, (5.0, 9.0, 0.8), 0.6)), "ferro", "escudo")
	b.add("faixa_escudo", c.na_mao(1, box((cen[0], cen[1] - 2.4, cen[2] + 0.5), (5.1, 1.5, 0.5), 0.3)), "tinta_vermelha", "faixa_e")
	b.add("visor_escudo", c.na_mao(1, box((cen[0], cen[1] + 4.6, cen[2] + 0.8), (2.2, 0.45, 0.4), 0.1)), "preto_feltro", "visor_e")
	for dx in (-4.0, 4.0):
		for dy in (-7.6, 7.6):
			b.add("rebite_e", c.na_mao(1, sphere((cen[0] + dx, cen[1] + dy, cen[2] + 0.8), 0.45)), "latao", "rebite_e", vies=0.1)
	_segura(b, 1, i1)
	b.camada_atual = "corpo"
	return c, False


# --- Arqueiro ---------------------------------------------------------------------------

def arqueiro(b, sexo, pose):
	c = P.Manequim(b, sexo, pose, {"tronco": "couro_escuro", "braco": "lona", "antebraco": "couro_escuro", "mao": "couro",
		"perna": "caqui", "canela": "lona", "bota": "couro_escuro", "cinto": "couro_escuro", "pelve": "caqui"})
	k = c.k
	capinha = intersect(ellipsoid((0, 64.0 * k, -0.6), (10.8, 8.0, 6.8)), halfspace((0, 1, 0), 58.0 * k), halfspace((0.15, 1, 0.2), 56.0 * k))
	b.add("capinha", c.T(capinha), "oliva", "capinha", textura=lambda Pm: P._dobras(Pm) * 0.7)
	for y in (61.0, 56.5, 52.0):
		b.add("presilha", c.T(box((0, y * k, 4.9), (2.2, 0.4, 0.4), 0.15)), "latao", "presilha", vies=0.1)
	b.add("aljava", c.T(round_cone((-4.0, 44.0 * k, -6.2), (4.0, 66.0 * k, -6.8), 2.0, 2.2)), "latao", "aljava")
	for dx in (-1.0, 0.0, 1.0):
		b.add("haste_flecha", c.T(round_cone((4.2 + dx, 66.0 * k, -6.8), (5.0 + dx, 71.0 * k, -7.0), 0.35, 0.35)), "madeira", "haste_f")
		b.add("pena", c.T(round_cone((5.0 + dx, 70.0 * k, -7.0), (5.4 + dx, 72.4 * k, -7.1), 0.7, 0.4)), "creme", "pena")
	b.camada_atual = "cabeca"
	capuz = intersect(ellipsoid((0, 81.0 * k, -0.6), (5.7, 6.4, 6.0)), halfspace((0, 1, -0.25), 72.0 * k))
	capuz = subtract(capuz, box((0, 79.0 * k, 5.0), (3.6, 4.6, 3.0)))
	b.add("capuz", c.T(capuz), "oliva", "capuz", textura=lambda Pm: P._dobras(Pm) * 0.7)
	b.add("cachecol", c.T(intersect(ellipsoid((0, 75.6 * k, 0.8), (4.6, 2.6, 5.0)), halfspace((0, 1, 0), 73.6 * k))), "lona", "cachecol", textura=lambda Pm: np.zeros(len(Pm)))
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	ex, ey, ez = c.mao(1)
	pts = [(ex + 0.5, ey + (-1.0 + i / 3.0) * 17.0, ez + 1.4 + (1 - (-1.0 + i / 3.0) ** 2) * 4.0) for i in range(7)]
	gira = lambda g: c.na_mao(1, transformed(g, pivot=(ex, ey, ez + 1.4), rot_y=55.0))  # arco aberto para a câmera
	b.add("arco", gira(union(*(round_cone(pts[i], pts[i + 1], 0.8, 0.8) for i in range(6)))), "ferro", "arco")
	b.add("empunhadura", gira(round_cone(pts[2], pts[4], 1.05, 1.05)), "madeira", "arco_m")
	for q in (pts[0], pts[-1]):
		b.add("polia", gira(sphere(q, 1.2)), "latao", "polia", vies=0.1)
	b.add("corda", gira(round_cone(pts[0], pts[-1], 0.28, 0.28)), "creme", "corda")
	_segura(b, 1, i0)
	b.camada_atual = "corpo"
	return c, False


# --- Mago -------------------------------------------------------------------------------

def mago(b, sexo, pose):
	c = P.Manequim(b, sexo, pose, {"tronco": "creme", "braco": "azul_oficial", "mao": "preto_feltro", "perna": "preto_feltro",
		"canela": "preto_feltro", "bota": "preto_feltro", "cano": "preto_feltro", "cinto": "latao", "pelve": "azul_oficial"})
	k = c.k
	_casaca(c, "azul_oficial", 16.0, 1.6)
	for s in (1, -1):
		sx = c.ombro_x * s
		b.add("dragona", c.T(intersect(ellipsoid((sx * 1.02, 69.2 * k, 0), (3.8, 1.6, 3.8)), halfspace((0, 1, 0), 68.2 * k))), "latao", "dragona")
		b.add("franja", c.T(intersect(ellipsoid((sx * 1.02, 67.6 * k, 0), (4.0, 1.6, 4.0)), halfspace((0, -1, 0), -68.2 * k))), "latao", "franja",
			textura=lambda Pm: np.where(np.sin(np.arctan2(Pm[:, 0], Pm[:, 2]) * 18) > 0, 2, 0))
	for y in (63.0, 59.0, 55.0, 51.0):
		for x in (-2.2, 2.2):
			b.add("botao", c.T(sphere((x, y * k, 5.0), 0.5)), "latao", "botao_m", vies=0.1)
	b.add("faixa", c.T(round_cone((6.4, 68.0 * k, 3.6), (-5.6, 47.0 * k, 4.2), 1.0, 1.0)), "tinta_vermelha", "faixa", textura=lambda Pm: np.zeros(len(Pm)))
	P.cabeca_cabelo_curto(c)
	b.camada_atual = "cabeca"
	b.add("aba_cartola", c.T(intersect(ellipsoid((0, 84.4 * k, -0.3), (6.6, 0.8, 6.8)), halfspace((0, 1, 0), 83.9 * k))), "preto_feltro", "cartola", vies=-0.05)
	b.add("cartola", c.T(round_cone((0, 84.4 * k, -0.4), (0, 93.0 * k, -0.6), 4.4, 4.7)), "preto_feltro", "cartola")
	b.add("faixa_cartola", c.T(intersect(round_cone((0, 84.4 * k, -0.4), (0, 93.0 * k, -0.6), 4.55, 4.85), halfspace((0, 1, 0), 85.0 * k),
		halfspace((0, -1, 0), -86.4 * k))), "latao", "faixa_c")
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	t = 64.0 * k
	b.add("haste", c.na_mao(-1, round_cone((mx, 2.0, mz + 0.5), (mx, t, mz + 0.5), 0.8, 0.8)), "ferro", "cajado")
	b.add("cristal", c.na_mao(-1, ellipsoid((mx, t + 3.2, mz + 0.5), (1.6, 2.8, 1.6))), "cristal", "cristal_m", vies=0.3)
	gaiola = union(*(round_cone((mx + dx, t, mz + 0.5 + dz), (mx + dx * 1.1, t + 6.2, mz + 0.5 + dz * 1.1), 0.4, 0.35)
		for dx, dz in ((2.1, 0), (-2.1, 0), (0, 2.1), (0, -2.1))))
	b.add("gaiola", c.na_mao(-1, gaiola), "latao", "gaiola")
	b.add("tampa_g", c.na_mao(-1, sphere((mx, t + 6.6, mz + 0.5), 1.2)), "latao", "gaiola")
	_segura(b, -1, i0)
	b.camada_atual = "corpo"
	return c, True


# --- Curador ----------------------------------------------------------------------------

def curador(b, sexo, pose):
	c = P.Manequim(b, sexo, pose, {"tronco": "creme", "braco": "creme", "mao": "couro", "perna": "caqui",
		"canela": "caqui", "bota": "couro_escuro", "cano": "couro_escuro", "cinto": "couro_escuro", "pelve": "caqui"})
	k = c.k
	_casaca(c, "creme", 18.0, 2.0)
	avental = intersect(round_cone((0, 52.0 * k, 0.6), (0, 24.0 * k, 1.6), 6.2, 7.6), halfspace((0, 0, 1), 2.6), halfspace((0, -1, 0), -52.0 * k),
		halfspace((0, 1, 0), 24.0 * k))
	b.add("avental_med", c.T(avental), "couro", "avental_med", textura=lambda Pm: P._dobras(Pm) * 0.6)
	b.add("bracadeira", c.T(round_cone((c.ombro_x * 1.04, 61.0 * k, 0.2), (c.ombro_x * 1.05, 58.4 * k, 0.4), 2.55, 2.4)), "creme", "bracadeira", vies=0.12)
	b.add("simbolo", c.T(ellipsoid((c.ombro_x * 1.04 + 1.6, 59.7 * k, 1.8), (0.6, 1.0, 0.8))), "cristal_verde", "simbolo", vies=0.2)
	b.add("bolsa_med", c.T(box((7.6, 44.0 * k, 1.4), (1.8, 2.6, 2.8), 0.6)), "couro_escuro", "bolsa_med")
	b.add("fecho", c.T(box((8.3, 45.6 * k, 4.0), (0.6, 0.5, 0.3), 0.1)), "latao", "fecho", vies=0.1)
	P.cabeca_cabelo_curto(c) if sexo == "m" else P.cabeca_cabelo_longo(c)
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	t = 58.0 * k
	b.add("haste", c.na_mao(-1, round_cone((mx, 2.0, mz + 0.5), (mx, t, mz + 0.5), 0.8, 0.8)), "madeira", "bastao")
	b.add("gancho", c.na_mao(-1, round_cone((mx, t, mz + 0.5), (mx, t + 1.6, mz + 2.6), 0.5, 0.5)), "latao", "gancho")
	b.add("lanterna", c.na_mao(-1, round_cone((mx, t - 3.0, mz + 3.2), (mx, t + 0.6, mz + 3.2), 1.5, 1.5)), "cristal_verde", "lanterna", vies=0.3)
	b.add("aros_l", c.na_mao(-1, union(round_cone((mx, t - 3.2, mz + 3.2), (mx, t - 2.6, mz + 3.2), 1.8, 1.8),
		round_cone((mx, t + 0.4, mz + 3.2), (mx, t + 1.0, mz + 3.2), 1.8, 1.8))), "latao", "aros_l")
	_segura(b, -1, i0)
	b.camada_atual = "corpo"
	return c, True


# --- Invocador --------------------------------------------------------------------------

def invocador(b, sexo, pose):
	"""Ocultista da Corrente dos sonhos: dólmã justo de gola alta, capinha (mozeta) nos ombros,
	casaca de cauda curta atrás, meia-máscara de porcelana; livro acorrentado no quadril e
	orbe na mão esquerda. Sem roupão."""
	c = P.Manequim(b, sexo, pose, {"tronco": "preto_feltro", "braco": "roxo_escuro", "mao": "preto_feltro",
		"perna": "preto_feltro", "canela": "preto_feltro", "bota": "preto_feltro", "cano": "preto_feltro",
		"cinto": "couro_escuro", "pelve": "preto_feltro"})
	k = c.k
	# cauda da casaca só atrás, até o joelho
	topo, baixo = 52.0, 18.0
	cy, ry = (topo + baixo) / 2 * k, (topo - baixo) / 2 * k + 1.0
	cauda = intersect(ellipsoid((0, cy, -1.2), (8.6, ry, 6.0)), halfspace((0, 0, -1), 0.6), halfspace((0, -1, 0), -topo * k))
	cauda = subtract(cauda, ellipsoid((0, cy, -1.2), (7.8, ry - 0.8, 5.2)))
	b.add("cauda", c.T(cauda), "roxo_escuro", "cauda", textura=lambda Pm: P._dobras(Pm) * 0.6)
	# mozeta: capinha curta sobre os ombros, debruada de latão
	abertura = box((0, 62.0 * k, 6.0), (3.0, 9.0, 3.6), 0.5)  # aberta na frente: o dólmã aparece
	moz = subtract(intersect(ellipsoid((0, 65.4 * k, -0.4), (11.6, 7.4, 7.4)), halfspace((0, 1, 0), 59.6 * k)), abertura)
	b.add("mozeta", c.T(moz), "roxo_escuro", "mozeta", vies=0.05, textura=lambda Pm: P._dobras(Pm) * 0.5)
	borda = subtract(intersect(ellipsoid((0, 65.4 * k, -0.4), (11.9, 7.7, 7.7)), halfspace((0, 1, 0), 59.2 * k), halfspace((0, -1, 0), -60.2 * k)),
		ellipsoid((0, 65.4 * k, -0.4), (9.4, 9.0, 5.6)))
	for sx in (-3.3, 3.3):
		borda = union(borda, round_cone((sx, 66.6 * k, 5.6), (sx, 59.8 * k, 6.6), 0.45, 0.45))
	b.add("debrum", c.T(subtract(borda, box((0, 62.0 * k, 6.0), (2.8, 9.0, 3.6), 0.5))), "latao", "debrum", vies=0.05)
	b.add("gola_alta", c.T(round_cone((0, 69.0 * k, -0.2), (0, 73.4 * k, -0.2), 3.0, 2.8)), "preto_feltro", "gola_alta")
	for y in (64.0, 60.0, 56.0, 52.0):  # botões do dólmã, em fila lateral
		b.add("botao", c.T(sphere((2.6, y * k, 4.9), 0.45)), "latao", "botao_i", vies=0.1)
	corrente = union(*(sphere((-6.6 + i * 1.15, (49.5 - i * 0.55) * k, 4.2 + np.sin(i * 0.5) * 0.4), 0.5) for i in range(8)))
	b.add("corrente", c.T(corrente), "latao", "corrente", vies=0.1)
	# livro acorrentado no quadril direito
	b.add("livro", c.T(box((-7.9, 41.0 * k, 1.6), (1.2, 3.2, 2.6), 0.3)), "preto_feltro", "livro")
	b.add("cantos", c.T(union(*(sphere((-8.9, (41.0 + sy * 2.9) * k, 1.6 + sz * 2.3), 0.55) for sy in (-1, 1) for sz in (-1, 1)))), "latao", "cantos", vies=0.1)
	b.add("selo", c.T(sphere((-9.1, 41.0 * k, 1.6), 0.9)), "cristal_roxo", "selo", vies=0.2)
	# cabeça: cabelo + meia-máscara de porcelana com olhos escuros
	(P.cabeca_cabelo_curto if sexo == "m" else P.cabeca_cabelo_longo)(c, "cabelo")
	b.camada_atual = "cabeca"
	masc = intersect(ellipsoid((0, 81.2 * k, 0.7), (4.6, 3.6, 4.7)), halfspace((0, 0, 1), 1.8), halfspace((0, -1, 0), -83.6 * k))
	b.add("mascara_p", c.T(masc), "creme", "mascara_p", vies=0.1)
	for s in (1, -1):
		b.add("olho_m", c.T(ellipsoid((s * 1.9, 80.6 * k, 4.9), (1.0, 0.55, 0.6))), "preto_feltro", "olho_m")
	b.add("risco", c.T(round_cone((1.9, 82.6 * k, 5.0), (2.2, 78.4 * k, 4.9), 0.22, 0.22)), "cristal_roxo", "risco", vies=0.2)
	# orbe flutuando acima da mão esquerda aberta
	b.camada_atual = "arma"
	ex, ey, ez = c.mao(1)
	o = (ex + 0.6, ey + 9.0, ez + 4.0)
	i0 = len(b.pecas)
	b.add("orbe", c.na_mao(1, sphere(o, 3.0)), "cristal_roxo", "orbe", vies=0.3)
	b.add("anel_o", c.na_mao(1, transformed(subtract(ellipsoid(o, (4.8, 0.7, 4.8)), ellipsoid(o, (4.1, 1.2, 4.1))), pivot=o, rot_z=18.0)), "latao", "anel_o", vies=0.1)
	_segura(b, 1, i0)
	b.camada_atual = "corpo"
	return c, False


CLASSES = {"guerreiro": guerreiro, "arqueiro": arqueiro, "mago": mago, "curador": curador, "invocador": invocador}


def montar(b, classe, sexo, pose):
	return CLASSES[classe](b, sexo, pose)
