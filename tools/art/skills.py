"""Ícones de skill 32×32 (assets/art/skills/<id>.png + .json) e o livro da Fúria do Urso.

Uso: python3 tools/art/skills.py

Cada ícone tem um fundo arredondado na cor da classe (cinza para as gerais, vermelho
Guerreiro, verde Arqueiro, azul Mago, dourado Curador, roxo Invocador, marrom especial),
com brilho no alto-esquerda, e o símbolo da skill por cima, no mesmo traço dos ícones de
item (formas simples, luz do alto-esquerda, contorno).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import icones as I  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "art" / "skills"
N = 32
FUNDOS = {
	"geral": ["#6a6474", "#4e4858", "#363040"],
	"guerreiro": ["#a84a40", "#7e3030", "#52201e"],
	"arqueiro": ["#5a8a40", "#3e6a2e", "#284a22"],
	"mago": ["#4a6ac0", "#34509a", "#22346a"],
	"curador": ["#c8a050", "#a07c34", "#6e5422"],
	"invocador": ["#7a4aa8", "#58328a", "#3a2060"],
	"graca": ["#5e6a7e", "#444e60", "#2f3746"],
	"especial": ["#8a5a3a", "#684228", "#46301c"],
}
I.EXTRA.update({f"fundo_{k}": v for k, v in FUNDOS.items()})
I.EXTRA.update({
	"fogo": ["#fff0a0", "#ffb040", "#e05a20"],
	"gelo": ["#f0fcff", "#a8e0f4", "#5aa8d0"],
	"graca_ciano": ["#e6fff8", "#7ef0e0", "#2fb8b4"],
	"cura": ["#d8ffb0", "#7ad84a", "#3e9a2e"],
	"luz": ["#fffbe0", "#ffe070", "#d8a030"],
	"sombra": ["#c8a0f0", "#8a50c0", "#4a2a7a"],
	"sangue": ["#ff8a7a", "#d03030", "#8a1c1c"],
	"vento": ["#f4fff0", "#c8f0d8", "#8ac8a8"],
	"brilho": ["#ffffff"],
})


def _base(classe):
	"""Fundo 32×32 arredondado com brilho no alto-esquerda."""
	i = I.Icone(N)
	r = FUNDOS[classe]
	mat = f"fundo_{classe}"
	for y in range(1, N - 1):
		for x in range(1, N - 1):
			cx, cy = min(max(x, 4), N - 5), min(max(y, 4), N - 5)
			if (x - cx) ** 2 + (y - cy) ** 2 <= 12:
				i.m[y, x] = mat
	return i


def _rgba_com_fundo(i: I.Icone, classe: str):
	"""Pinta o fundo em degradê (o sombreamento por borda do Icone fica para os símbolos)."""
	img = i.rgba()
	r = [tuple(int(h[k:k + 2], 16) for k in (1, 3, 5)) for h in FUNDOS[classe]]
	for y in range(N):
		for x in range(N):
			if i.m[y, x] == f"fundo_{classe}":
				t = (x + y) / (2 * N)
				k = 0 if t < 0.28 else 1 if t < 0.62 else 2
				img[y, x, :3] = r[k]
	return img


def _estrela(i, cx, cy, r, mat):
	for a in np.linspace(0, 2 * np.pi, 8, endpoint=False):
		i.linha(cx, cy, cx + np.cos(a) * r * (1 if int(a * 4 / np.pi) % 2 == 0 else 0.55), cy + np.sin(a) * r * (1 if int(a * 4 / np.pi) % 2 == 0 else 0.55), mat, 2)


# --- Gerais -------------------------------------------------------------------------

def golpe_firme():
	i = _base("geral")
	i.linha(6, 26, 22, 10, "metal", 3).linha(4, 28, 8, 24, "couro", 3).linha(5, 20, 12, 27, "ouro", 2)
	_estrela(i, 23, 9, 6, "luz")
	return i, "geral"


def rolamento():
	i = _base("geral")
	pts = [(16 + np.cos(a) * 9, 16 + np.sin(a) * 9) for a in np.linspace(0.6, 5.4, 14)]
	for a, b in zip(pts, pts[1:]):
		i.linha(*a, *b, "vento", 3)
	i.poli([(22, 8), (28, 12), (21, 15)], "vento")
	for y in (12, 17, 22):
		i.linha(3, y, 8, y, "vento", 1)
	return i, "geral"


def folego():
	i = _base("geral")
	for k, (y, r) in enumerate(((11, 8), (17, 10), (23, 7))):
		pts = [(6 + t * r * 1.8, y + np.sin(t * 4) * 2) for t in np.linspace(0, 1, 8)]
		for a, b in zip(pts, pts[1:]):
			i.linha(*a, *b, "cura" if k == 1 else "vento", 2)
	i.disco(24, 17, 3.2, "cura")
	return i, "geral"


# --- Guerreiro ----------------------------------------------------------------------

def investida():
	i = _base("guerreiro")
	i.disco(20, 16, 7, "metal", 9).disco(20, 16, 2.5, "ouro")
	for y in (9, 14, 19, 24):
		i.linha(3, y, 11, y, "vento", 2)
	return i, "guerreiro"


def giro():
	i = _base("guerreiro")
	for a0 in (0.0, 2.1, 4.2):
		pts = [(16 + np.cos(a) * 11, 16 + np.sin(a) * 11) for a in np.linspace(a0, a0 + 1.5, 6)]
		for a, b in zip(pts, pts[1:]):
			i.linha(*a, *b, "metal", 2)
	i.linha(10, 22, 22, 10, "metal", 2.5).disco(16, 16, 2.2, "ouro")
	return i, "guerreiro"


def grito_de_guerra():
	i = _base("guerreiro")
	i.poli([(6, 13), (13, 10), (13, 22), (6, 19)], "couro").poli([(13, 10), (17, 7), (17, 25), (13, 22)], "ouro")
	for r in (5, 9, 13):
		pts = [(17 + np.cos(a) * r, 16 + np.sin(a) * r) for a in np.linspace(-0.8, 0.8, 6)]
		for a, b in zip(pts, pts[1:]):
			i.linha(*a, *b, "sangue", 2)
	return i, "guerreiro"


def golpe_esmagador():
	i = _base("guerreiro")
	i.linha(8, 22, 18, 8, "madeira", 2.4).poli([(14, 4), (24, 9), (21, 15), (11, 10)], "metal")
	for (x0, y0, x1, y1) in ((16, 26, 10, 29), (16, 26, 22, 29), (16, 26, 16, 30), (16, 26, 26, 24)):
		i.linha(x0, y0, x1, y1, "luz", 1.4)
	return i, "guerreiro"


# --- Arqueiro -----------------------------------------------------------------------

def _flecha(i, x0, y0, x1, y1, cor="madeira"):
	i.linha(x0, y0, x1, y1, cor, 1.6)
	d = np.array([x1 - x0, y1 - y0], float)
	d /= np.linalg.norm(d)
	n = np.array([-d[1], d[0]])
	p = np.array([x1, y1])
	i.poli([tuple(p + d * 3), tuple(p - d * 1 + n * 2), tuple(p - d * 1 - n * 2)], "metal")
	q = np.array([x0, y0])
	i.linha(*(q), *(q - d * 2 + n * 2), "branco", 1.4).linha(*(q), *(q - d * 2 - n * 2), "branco", 1.4)


def tiro_perfurante():
	i = _base("arqueiro")
	i.disco(20, 16, 6.5, "capa_vermelha").disco(20, 16, 4.2, "branco").disco(20, 16, 2, "capa_vermelha")
	_flecha(i, 4, 16, 28, 16)
	return i, "arqueiro"


def chuva_de_flechas():
	i = _base("arqueiro")
	for x in (8, 15, 22, 12, 19):
		y = 5 if x in (8, 15, 22) else 13
		_flecha(i, x - 2, y, x + 2, y + 11)
	return i, "arqueiro"


def armadilha():
	i = _base("arqueiro")
	i.disco(16, 20, 10, "metal", 4)
	for x in range(8, 25, 3):
		i.poli([(x, 18), (x + 1.5, 11), (x + 3, 18)], "aco")
	i.disco(16, 20, 3, "couro", 2)
	return i, "arqueiro"


def recuo():
	i = _base("arqueiro")
	i.poli([(4, 16), (13, 8), (13, 13), (22, 13), (22, 19), (13, 19), (13, 24)], "vento")
	_flecha(i, 16, 26, 28, 6)
	return i, "arqueiro"


# --- Mago ---------------------------------------------------------------------------

def bola_de_fogo():
	i = _base("mago")
	i.poli([(6, 26), (12, 14), (14, 20), (18, 8), (20, 16), (26, 6), (27, 18), (22, 27)], "fogo").disco(18, 20, 6, "fogo")
	i.disco(18, 20, 3.4, "luz")
	return i, "mago"


def raio_gelido():
	i = _base("mago")
	i.poli([(16, 3), (20, 12), (17, 12), (21, 22), (15, 14), (18, 14)], "gelo")
	for (x, y) in ((8, 22), (24, 24), (10, 10)):
		i.linha(x - 3, y, x + 3, y, "gelo", 1.2).linha(x, y - 3, x, y + 3, "gelo", 1.2)
	i.linha(14, 22, 18, 29, "gelo", 2)
	return i, "mago"


def teleporte():
	i = _base("mago")
	for k, r in enumerate((11, 8, 5)):
		pts = [(16 + np.cos(a) * r, 16 + np.sin(a) * r * 0.6) for a in np.linspace(k, k + 5.2, 12)]
		for a, b in zip(pts, pts[1:]):
			i.linha(*a, *b, "sombra" if k != 1 else "gelo", 1.6)
	i.ponto(16, 16, "brilho")
	return i, "mago"


def escudo_arcano():
	i = _base("mago")
	i.poli([(16, 4), (26, 9), (24, 21), (16, 28), (8, 21), (6, 9)], "gelo").poli([(16, 9), (21, 12), (20, 19), (16, 23), (12, 19), (11, 12)], "orbe")
	i.ponto(16, 15, "brilho")
	return i, "mago"


# --- Curador ------------------------------------------------------------------------

def cura():
	i = _base("curador")
	i.poli([(13, 5), (19, 5), (19, 13), (27, 13), (27, 19), (19, 19), (19, 27), (13, 27), (13, 19), (5, 19), (5, 13), (13, 13)], "cura")
	for (x, y) in ((7, 7), (25, 25), (26, 6)):
		i.ponto(x, y, "brilho")
	return i, "curador"


def luz_sagrada():
	i = _base("curador")
	for a in np.linspace(0, 2 * np.pi, 12, endpoint=False):
		i.linha(16, 16, 16 + np.cos(a) * 13, 16 + np.sin(a) * 13, "luz", 1.4)
	i.disco(16, 16, 5.5, "luz")
	return i, "curador"


def bencao():
	i = _base("curador")
	i.disco(16, 9, 8, "luz", 2.5).disco(16, 9, 5.5, f"fundo_curador", 1.0)
	i.poli([(9, 28), (11, 16), (16, 13), (21, 16), (23, 28)], "branco").disco(16, 13, 3, "pele")
	return i, "curador"


def purificar():
	i = _base("curador")
	i.poli([(16, 4), (24, 18), (20, 26), (12, 26), (8, 18)], "gelo").disco(16, 20, 6.5, "gelo")
	i.disco(14, 18, 1.6, "brilho")
	for (x, y) in ((6, 8), (26, 10), (25, 26)):
		i.ponto(x, y, "brilho")
	return i, "curador"


# --- Invocador ----------------------------------------------------------------------

def espirito_lobo():
	i = _base("invocador")
	i.poli([(8, 6), (12, 12), (20, 12), (24, 6), (25, 16), (21, 24), (16, 27), (11, 24), (7, 16)], "sombra")
	i.ponto(13, 16, "brilho").ponto(19, 16, "brilho").poli([(14, 22), (18, 22), (16, 25)], "pelo_escuro")
	return i, "invocador"


def correntes_sombrias():
	i = _base("invocador")
	for k in range(5):
		x, y = 5 + k * 5, 24 - k * 4
		i.disco(x, y, 2.8, "metal", 2.0).disco(x, y, 1.2, f"fundo_invocador", 0.6)
	for (x, y) in ((8, 8), (24, 26)):
		i.disco(x, y, 2.5, "sombra")
	return i, "invocador"


def drenar_vida():
	i = _base("invocador")
	i.poli([(16, 5), (23, 17), (21, 24), (11, 24), (9, 17)], "sangue").disco(16, 19, 6, "sangue")
	pts = [(16 + np.cos(a) * 12, 16 + np.sin(a) * 12) for a in np.linspace(3.6, 6.0, 8)]
	for a, b in zip(pts, pts[1:]):
		i.linha(*a, *b, "sombra", 2)
	return i, "invocador"


def pacto():
	i = _base("invocador")
	pts = [(16 + np.cos(a) * 11, 16 + np.sin(a) * 11) for a in np.linspace(-np.pi / 2, 1.5 * np.pi, 6)]
	for k in range(5):
		i.linha(*pts[k], *pts[(k + 2) % 5], "sombra", 1.4)
	i.disco(16, 16, 3, "sangue").ponto(16, 16, "brilho")
	return i, "invocador"


# --- Vagante com Graça --------------------------------------------------------------

def centelha():
	"""Projétil rápido de Graça: faísca ciano-clara com rastro diagonal."""
	i = _base("graca")
	i.linha(5, 25, 19, 13, "graca_ciano", 2.2)
	i.linha(8, 26, 21, 15, "gelo", 1.4)
	_estrela(i, 21, 11, 7.5, "graca_ciano")
	i.disco(21, 11, 2.8, "brilho")
	for (x, y) in ((8, 12), (26, 22), (12, 24)):
		i.ponto(x, y, "brilho")
	return i, "graca"


def alento():
	"""Cura leve de Graça: aura ascendente ciano-dourada envolvendo o núcleo."""
	i = _base("graca")
	for r, mat in ((10.5, "graca_ciano"), (7.0, "cura")):
		pts = [(16 + np.cos(a) * r, 17 + np.sin(a) * r * 0.85) for a in np.linspace(0.3, 5.9, 14)]
		for a, b in zip(pts, pts[1:]):
			i.linha(*a, *b, mat, 1.8)
	i.poli([(14, 9), (18, 9), (18, 14), (23, 14), (23, 18), (18, 18), (18, 23), (14, 23), (14, 18), (9, 18), (9, 14), (14, 14)], "cura")
	i.disco(16, 16, 2.0, "brilho")
	for (x, y) in ((16, 5), (9, 8), (23, 8)):
		i.ponto(x, y, "brilho")
	return i, "graca"


# --- Especial -----------------------------------------------------------------------

def furia_do_urso():
	i = _base("especial")
	for dx in (-6, 0, 6):
		i.linha(10 + dx, 5, 20 + dx, 27, "sangue", 2.6)
	i.disco(25, 7, 2.4, "urso")
	return i, "especial"


SKILLS = {
	"golpe_firme": golpe_firme, "rolamento": rolamento, "folego": folego,
	"centelha": centelha, "alento": alento,
	"investida": investida, "giro": giro, "grito_de_guerra": grito_de_guerra, "golpe_esmagador": golpe_esmagador,
	"tiro_perfurante": tiro_perfurante, "chuva_de_flechas": chuva_de_flechas, "armadilha": armadilha, "recuo": recuo,
	"bola_de_fogo": bola_de_fogo, "raio_gelido": raio_gelido, "teleporte": teleporte, "escudo_arcano": escudo_arcano,
	"cura": cura, "luz_sagrada": luz_sagrada, "bencao": bencao, "purificar": purificar,
	"espirito_lobo": espirito_lobo, "correntes_sombrias": correntes_sombrias, "drenar_vida": drenar_vida, "pacto": pacto,
	"furia_do_urso": furia_do_urso,
}


def livro_furia_do_urso():
	"""Item 16×16: livro de capa de pele com três garras."""
	i = I.Icone().poli([(3, 3), (12, 2), (13, 13), (4, 14)], "urso")
	i.linha(4, 14, 13, 13, "branco", 1).linha(13, 2, 13.5, 13, "branco", 1).linha(3, 3, 4, 14, "couro", 1.4)
	for dx in (-2, 0, 2):
		i.linha(7 + dx, 5, 9 + dx, 11, "sangue", 1)
	return i


def meta(id_, n):
	return {"frameSize": {"w": n, "h": n}, "frames": [{"frame": 0, "x": 0, "y": 0, "w": n, "h": n, "duration": 140}],
		"image": f"{id_}.png", "scale": 1, "size": {"w": n, "h": n}, "tags": []}


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	for id_, fab in SKILLS.items():
		i, classe = fab()
		Image.fromarray(_rgba_com_fundo(i, classe), "RGBA").save(OUT / f"{id_}.png")
		(OUT / f"{id_}.json").write_text(json.dumps(meta(id_, N), indent="\t", ensure_ascii=False) + "\n")
		print(f"skills/{id_}.png")
	livro = ROOT / "assets" / "art" / "itens" / "livro_furia_do_urso"
	# Não sobrescrever a arte definitiva 40×40 (Síntese 5) se já existir
	if not livro.with_suffix(".png").exists():
		Image.fromarray(livro_furia_do_urso().rgba(), "RGBA").save(livro.with_suffix(".png"))
		livro.with_suffix(".json").write_text(json.dumps(meta("livro_furia_do_urso", 16), indent="\t", ensure_ascii=False) + "\n")
		print("itens/livro_furia_do_urso.png")


if __name__ == "__main__":
	main()
