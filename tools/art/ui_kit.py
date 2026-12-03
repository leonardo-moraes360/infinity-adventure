"""Kit de interface no estilo do minimapa: madeira com cravos dourados e filete de ouro.

Peças em 9-slice (o jogo estica só o miolo; as bordas ficam com o pixel exato):
	ui/kit_painel.png        48×48, margem 9: janelas (inventário, diálogos, painéis)
	ui/kit_titulo.png        32×14, margem 6: plaquinha de título
	ui/kit_slot.png          18×18, margem 4: slot afundado
	ui/kit_slot_equip.png    18×18, margem 4: slot de equipamento, com aro dourado
	ui/kit_botao.png         24×12, margem 4: botão / faixa (ex.: largar no chão)
Usadas por src/client/ui_kit.gd, ampliadas com nearest.
"""
from __future__ import annotations

import numpy as np

import paleta
import relogio as Rl

CONT = paleta.CONTORNO
MAD = Rl.RAMPAS["rel_madeira"]  # 4 tons
OURO = Rl.RAMPAS["rel_ouro"]  # 3 tons
RAMPAS = {
	"kit_fundo": ["#2c2434", "#241e2a", "#1c1722"],
	"kit_poco": ["#14101a", "#1c1722", "#3a3242", "#4c4256"],
	"kit_placa": ["#c8a070", "#a87e52", "#86603a"],
}
paleta.RAMPAS.update(RAMPAS)


def _rgb(h):
	return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _img(w, h):
	return np.zeros((h, w, 4), np.uint8)


def _put(img, x, y, cor):
	if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
		img[y, x] = (*_rgb(cor), 255)


def _rect(img, x0, y0, x1, y1, cor):
	for y in range(y0, y1):
		for x in range(x0, x1):
			_put(img, x, y, cor)


def _cravo(img, x, y):
	_put(img, x, y, OURO[0])
	_put(img, x + 1, y, OURO[1])
	_put(img, x, y + 1, OURO[1])
	_put(img, x + 1, y + 1, OURO[2])


def painel(w=48, h=48):
	"""Moldura de madeira (5 px), filete dourado e cravos nos cantos; miolo escuro."""
	img = _img(w, h)
	_rect(img, 0, 0, w, h, CONT)
	_rect(img, 1, 1, w - 1, h - 1, MAD[1])
	for x in range(1, w - 1):  # luz em cima e à esquerda, sombra embaixo e à direita
		_put(img, x, 1, MAD[0])
		_put(img, x, h - 2, MAD[2])
	for y in range(1, h - 1):
		_put(img, 1, y, MAD[0])
		_put(img, w - 2, y, MAD[2])
	# veio da madeira na moldura (traços curtos)
	for k in range(4, w - 4, 7):
		_put(img, k, 3, MAD[2])
		_put(img, k + 1, h - 4, MAD[3])
	for k in range(5, h - 4, 7):
		_put(img, 3, k, MAD[2])
		_put(img, w - 4, k + 1, MAD[3])
	# filete dourado e sombra para dentro
	_rect(img, 5, 5, w - 5, h - 5, OURO[2])
	_rect(img, 6, 6, w - 6, h - 6, CONT)
	_rect(img, 7, 7, w - 7, h - 7, RAMPAS["kit_fundo"][1])
	for x in range(7, w - 7):
		_put(img, x, 7, RAMPAS["kit_fundo"][2])
	for y in range(7, h - 7):
		_put(img, 7, y, RAMPAS["kit_fundo"][2])
	for x, y in ((2, 2), (w - 4, 2), (2, h - 4), (w - 4, h - 4)):
		_cravo(img, x, y)
	return img


def titulo(w=32, h=14):
	"""Plaquinha de madeira clara com borda dourada, para o nome da janela."""
	img = _img(w, h)
	_rect(img, 0, 0, w, h, CONT)
	_rect(img, 1, 1, w - 1, h - 1, OURO[2])
	_rect(img, 2, 2, w - 2, h - 2, RAMPAS["kit_placa"][1])
	for x in range(2, w - 2):
		_put(img, x, 2, RAMPAS["kit_placa"][0])
		_put(img, x, h - 3, RAMPAS["kit_placa"][2])
	for x, y in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
		_put(img, x, y, OURO[0])
	return img


def slot(equip=False, w=18, h=18):
	"""Poço afundado: sombra no alto-esquerda, luz embaixo-direita (inverso do relevo)."""
	img = _img(w, h)
	borda = OURO[1] if equip else MAD[2]
	_rect(img, 0, 0, w, h, CONT)
	_rect(img, 1, 1, w - 1, h - 1, borda)
	if equip:
		for x, y in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
			_put(img, x, y, OURO[0])
	p = RAMPAS["kit_poco"]
	_rect(img, 2, 2, w - 2, h - 2, p[1])
	for x in range(2, w - 2):
		_put(img, x, 2, p[0])
		_put(img, x, h - 3, p[2])
	for y in range(2, h - 2):
		_put(img, 2, y, p[0])
		_put(img, w - 3, y, p[2])
	return img


def botao(w=24, h=12):
	img = _img(w, h)
	_rect(img, 0, 0, w, h, CONT)
	_rect(img, 1, 1, w - 1, h - 1, MAD[1])
	for x in range(1, w - 1):
		_put(img, x, 1, MAD[0])
		_put(img, x, h - 2, MAD[3])
	for y in range(1, h - 1):
		_put(img, 1, y, MAD[0])
		_put(img, w - 2, y, MAD[2])
	_cravo(img, 2, 2)
	_cravo(img, w - 4, h - 4)
	return img


PECAS = {
	"kit_painel": painel, "kit_titulo": titulo, "kit_slot": slot,
	"kit_slot_equip": lambda: slot(True), "kit_botao": botao,
}
