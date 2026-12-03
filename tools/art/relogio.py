"""Céus do ciclo de dia e noite (cores e momentos) e rampas comuns do relógio.

Usados pela faixa do céu dentro do minimapa (minimapa.py). A ordem de CEUS é a ordem
dos frames de ui/minimapa_ceu.png e de DayClock.SKY_PHASES no jogo.
"""
from __future__ import annotations

import paleta

# (nome, fase de referência, cor do alto, cor do horizonte, estrelas, nuvens)
CEUS = [
	("madrugada", 0.94, "#1a1e48", "#3c3c72", 1.0, False),
	("nascer", 0.02, "#4a5a9a", "#f2a070", 0.2, False),
	("manha", 0.10, "#6aa8e8", "#c0e0f6", 0.0, True),
	("meio_dia", 0.25, "#4a8ee0", "#a8d4f8", 0.0, True),
	("tarde", 0.40, "#5a96d6", "#ead2a2", 0.0, True),
	("por", 0.49, "#5a4a8a", "#f28a50", 0.0, False),
	("anoitecer", 0.56, "#2a2a62", "#8c4a6a", 0.5, False),
	("noite", 0.75, "#0e1230", "#262a5c", 1.0, False),
]
SOMBRA = paleta.CONTORNO
RAMPAS = {
	"rel_madeira": ["#a87a4a", "#86603a", "#5e422a", "#3e2c1e"],
	"rel_ouro": ["#f8e890", "#f0d060", "#c09030"],
	"rel_morro": ["#3e5a40", "#2e4632", "#223424"],
	"rel_casa": ["#5a4a44", "#c8a868", "#3a2e2a"],
	"rel_sol": ["#fff8d0", "#ffe070", "#f8b040", "#e08a30"],
	"rel_lua": ["#f4f4ff", "#c8ccec", "#9098c8"],
	"rel_nuvem": ["#ffffff", "#dce8f4"],
	"rel_estrela": ["#ffffff", "#c8d0ff"],
}


def _rgb(h):
	return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _mix(a, b, t):
	ra, rb = _rgb(a), _rgb(b)
	return "#" + "".join("%02x" % int(round(x + (y - x) * t)) for x, y in zip(ra, rb))


def _faixas(topo, horizonte, n=5):
	return [_mix(topo, horizonte, i / (n - 1)) for i in range(n)]


# cores dos céus entram na paleta mestre como rampas próprias
for _nome, _f, _t, _h, _e, _n in CEUS:
	RAMPAS[f"rel_ceu_{_nome}"] = _faixas(_t, _h)
paleta.RAMPAS.update(RAMPAS)
