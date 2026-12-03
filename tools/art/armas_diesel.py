"""Armas extras na diretriz medieval + dieselpunk (camada arma, renderizadas no Vagante).

As armas das classes estão em classes_diesel.py (e a clava do Vagante em pseudo_px.py).
Estas são as que caem como item e qualquer classe equipa: todas na mão direita (lado -1),
para não depender da pose da mão esquerda, que no parado apoia no cinto em algumas classes.
As adagas são a exceção: uma em cada mão, como no item.

Materiais só de rampas de paleta.py: ferro fosco, latão sem brilho, madeira, couro, lona e
o cristal da Corrente como único acento saturado.
"""
from __future__ import annotations

import numpy as np

from rig3d import box, ellipsoid, halfspace, intersect, round_cone, sphere, subtract, transformed, union


def _segura(b, lado, desde):
	for p in b.pecas[desde:]:
		p.lado = lado


def machado(c):
	"""Machado de sapador: cabo de freixo com cintas de latão, cabeça de ferro rebitada."""
	b = c.b
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	b.add("cabo", c.na_mao(-1, round_cone((mx, my - 3.0, mz + 0.2), (mx, my + 15.0, mz + 5.2), 0.8, 0.85)), "madeira", "cabo")
	for t in (0.15, 0.85):
		q = (mx, my - 3.0 + 18.0 * t, mz + 0.2 + 5.0 * t)
		b.add("cinta", c.na_mao(-1, sphere(q, 1.05)), "latao", "cinta", vies=0.05)
	cab = (mx, my + 14.0, mz + 7.6)
	cunha = intersect(ellipsoid(cab, (0.75, 4.2, 3.6)), halfspace((0, 0, 1), mz + 5.4))
	b.add("lamina", c.na_mao(-1, cunha), "ferro", "lamina")
	b.add("fio", c.na_mao(-1, intersect(ellipsoid(cab, (0.8, 4.3, 3.7)), halfspace((0, 0, -1), -(mz + 10.2)))), "ferro", "fio", vies=0.22)
	b.add("olho", c.na_mao(-1, box((mx, my + 14.6, mz + 5.4), (1.15, 1.6, 1.0), 0.3)), "ferro", "olho", vies=-0.05)
	for dy in (-1.6, 1.6):
		b.add("rebite", c.na_mao(-1, sphere((mx + 0.8, my + 14.0 + dy, mz + 7.2), 0.4)), "latao", "rebite_m", vies=0.1)
	_segura(b, -1, i0)


def lanca(c):
	"""Lança de trincheira: haste longa, virola de latão e lâmina de baioneta com fita de lona."""
	b = c.b
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	b.add("haste", c.na_mao(-1, round_cone((mx, my - 14.0, mz - 3.0), (mx, my + 34.0, mz + 7.0), 0.85, 0.85)), "madeira", "haste")
	b.add("virola", c.na_mao(-1, round_cone((mx, my + 31.6, mz + 6.5), (mx, my + 34.4, mz + 7.1), 1.15, 1.15)), "latao", "virola", vies=0.05)
	b.add("ponta", c.na_mao(-1, round_cone((mx, my + 34.0, mz + 7.0), (mx, my + 42.0, mz + 8.8), 1.3, 0.12)), "ferro", "ponta", vies=0.18)
	b.add("fita", c.na_mao(-1, round_cone((mx, my + 30.6, mz + 6.4), (mx + 2.2, my + 26.6, mz + 4.8), 0.55, 0.3)), "lona", "fita")
	b.add("talabarte", c.na_mao(-1, round_cone((mx, my + 6.0, mz + 1.0), (mx, my + 14.0, mz + 2.6), 1.0, 1.0)), "couro_escuro", "talabarte")
	_segura(b, -1, i0)


def besta(c):
	"""Besta de cerco: coronha de madeira, arco de ferro em lâminas, manivela de latão."""
	b = c.b
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	b.add("coronha", c.na_mao(-1, box((mx, my + 1.2, mz + 4.4), (1.0, 1.1, 5.4), 0.3)), "madeira", "coronha")
	b.add("trilho", c.na_mao(-1, box((mx, my + 2.3, mz + 6.0), (0.55, 0.35, 4.0), 0.1)), "ferro", "trilho")
	pts = [(mx + dx, my + 1.8, mz + 9.4 - abs(dx) * 0.4) for dx in (-6.4, -3.2, 0.0, 3.2, 6.4)]
	b.add("arco", c.na_mao(-1, union(*(round_cone(pts[i], pts[i + 1], 0.75, 0.6) for i in range(4)))), "ferro", "arco")
	b.add("corda", c.na_mao(-1, union(round_cone(pts[0], (mx, my + 1.8, mz + 5.6), 0.22, 0.22),
		round_cone(pts[-1], (mx, my + 1.8, mz + 5.6), 0.22, 0.22))), "creme", "corda")
	b.add("virote", c.na_mao(-1, round_cone((mx, my + 2.7, mz + 5.6), (mx, my + 2.7, mz + 11.0), 0.3, 0.3)), "ferro", "virote", vies=0.1)
	b.add("manivela", c.na_mao(-1, union(sphere((mx + 1.4, my + 1.0, mz + 1.4), 0.9),
		round_cone((mx + 1.4, my + 1.0, mz + 1.4), (mx + 2.6, my - 0.6, mz + 1.0), 0.35, 0.35))), "latao", "manivela", vies=0.1)
	_segura(b, -1, i0)


def adagas(c):
	"""Facas de trincheira, uma em cada mão: soqueira de latão e lâmina curta de ferro."""
	b = c.b
	b.camada_atual = "arma"
	for lado in (-1, 1):
		i0 = len(b.pecas)
		mx, my, mz = c.mao(lado)
		b.add("cabo_f", c.na_mao(lado, round_cone((mx, my + 0.8, mz + 0.2), (mx, my - 1.6, mz + 1.4), 0.55, 0.55)), "madeira", "cabo_f")
		soq = subtract(ellipsoid((mx + 0.9 * -lado, my - 0.4, mz + 0.8), (0.7, 2.2, 1.6)), ellipsoid((mx + 0.9 * -lado, my - 0.4, mz + 0.8), (1.2, 1.6, 1.0)))
		b.add("soqueira", c.na_mao(lado, soq), "latao", "soqueira", vies=0.05)
		b.add("lamina", c.na_mao(lado, round_cone((mx, my - 2.2, mz + 2.0), (mx, my - 3.4, mz + 8.6), 0.8, 0.18)), "ferro", "lamina_f", vies=0.18)
		_segura(b, lado, i0)


def orbe(c):
	"""Orbe da Corrente: cristal ciano numa gaiola de latão, sobre um punho curto de ferro."""
	b = c.b
	b.camada_atual = "arma"
	i0 = len(b.pecas)
	mx, my, mz = c.mao(-1)
	b.add("punho", c.na_mao(-1, round_cone((mx, my + 1.2, mz + 0.6), (mx, my - 1.4, mz + 3.4), 0.7, 0.8)), "ferro", "punho")
	o = (mx, my - 3.2, mz + 6.4)
	b.add("orbe", c.na_mao(-1, sphere(o, 2.6)), "cristal", "orbe", vies=0.3)
	gaiola = union(*(transformed(subtract(ellipsoid(o, (3.05, 3.05, 0.45)), ellipsoid(o, (2.6, 2.6, 1.0))), pivot=o, rot_y=a) for a in (0.0, 60.0, 120.0)))
	b.add("gaiola", c.na_mao(-1, gaiola), "latao", "gaiola", vies=0.05)
	_segura(b, -1, i0)


ARMAS = {"machado": machado, "lanca": lanca, "besta": besta, "adagas": adagas, "orbe": orbe}
