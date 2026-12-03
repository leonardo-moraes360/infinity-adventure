"""Pseudo pixel art detalhada (brief de 2026-12-03): leitura de pixel art em alta resolução.

Personagem-base de teste: o Vagante (homem, cabelo curto, porrete) no corpo esguio já
aprovado, renderizado no dobro da densidade da arte de 96 px. O mundo não muda de tamanho:
o JSON declara pixelsPerUnit = 128 e o cliente (`sprite_sheet.gd`) lê esse valor.

Diferenças para a arte de 96 px (ver docs/arte/GUIA_DE_ESTILO.md):
- frame 128×224, pivô (64, 208), homem com ~172 px de altura (cabeça ~23 px);
- rampas de 11 tons por material, interpoladas das rampas de 4 tons de `paleta.py`
  (mesmos matizes e hue-shift; a paleta deixa de ser fechada, as rampas não);
- luz de forma pintada fraca (35 %) para o sprite se ler sem a luz do jogo; o volume forte
  continua vindo do normal map;
- contorno seletivo: do lado da luz, o tom mais escuro do próprio material; do lado da
  sombra e embaixo, o contorno escuro da paleta;
- micro-textura por material (trama de tecido, fios de cabelo, veio de madeira, granulado
  de couro) com dithering ordenado entre tons vizinhos da rampa;
- alfa continua binário (0 ou 255).

Uso (Python com numpy e Pillow):
	python3 tools/art/pseudo_px.py teste [saida_dir]   # vista s parada + 8 direções + andar_s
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
TONS = 11
LUZ_FORMA = 0.35
LIMIARES = tuple(np.linspace(0.93, 0.30, TONS - 1))
CONTORNO = "#1a1420"

# micro-textura por material: (tipo, força em degraus de rampa)
TEXTURAS = {
	"tunica": "trama", "capa": "trama", "camisa": "trama", "calca": "trama",
	"cabelo": "fios", "madeira": "veio", "couro": "grao", "avental": "grao",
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
	cores = [luz] + cores
	pos = np.linspace(0, len(cores) - 1, n)
	out = []
	for p in pos:
		i = min(int(p), len(cores) - 2)
		t = p - i
		# interpolação em gama 2,2 (mais próxima do olho que em sRGB direto)
		a, b = (cores[i] / 255) ** 2.2, (cores[i + 1] / 255) ** 2.2
		out.append(_rgb2hex(((a + (b - a) * t) ** (1 / 2.2)) * 255))
	return out


def rampas() -> dict[str, list[str]]:
	return {k: rampa_longa(v) for k, v in paleta.RAMPAS.items()}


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


FUNCS = {"trama": _trama, "fios": _fios, "veio": _veio, "grao": _grao}
BAYER = np.array([[0, 2], [3, 1]]) / 4.0


# ---------------------------------------------------------------------------
# Montagem e composição
# ---------------------------------------------------------------------------

def montar(pose, sexo="m"):
	b = R.Boneco(fusao=1.2)
	c = P.roupa_vagante(b, sexo, pose)
	P.cabeca_cabelo_curto(c)
	P.arma_porrete(c)
	b.camada_atual = "corpo"
	return b


def compor(r: R.Render, b: R.Boneco, rp: dict) -> np.ndarray:
	"""(H, W, 4) uint8: rampa longa, textura, bordas internas e contorno seletivo."""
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
			tom[sel] += (BAYER[ys[sel] % 2, xs[sel] % 2] - 0.375) * 0.9
	# borda interna: atrás de uma peça mais próxima escurece 3 degraus (linha de 1 px)
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		viz = np.roll(np.roll(r.prof, dy, 0), dx, 1)
		vm = np.roll(np.roll(r.mat, dy, 0), dx, 1)
		with np.errstate(invalid="ignore"):
			dif = np.nan_to_num(viz - r.prof, nan=0.0, neginf=0.0, posinf=0.0)
		atras = (r.mat >= 0) & (vm >= 0) & (dif > P.BORDA * FATOR)
		tom = np.where(atras, tom + 3, tom)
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
			cor = escuro * 0.85 if lado_luz else escuro * 0.35 + cont * 0.65
			out[y, x, :3] = np.clip(cor, 0, 255)
			out[y, x, 3] = 255
	return out


def normal_map(r: R.Render, rgba: np.ndarray) -> np.ndarray:
	nm = R.normal_map(r, np.where(rgba[..., 3] > 0, "x", ""))
	return nm


def quadro(args):
	ang, pose = args
	b = montar(pose)
	r = R.render(b, ang, W, H, BASE_Y, escala=FATOR, elevacao=P.ELEV, limiares=LIMIARES,
		ao_forca=0.8, luz_pintada=LUZ_FORMA, alcance=40.0 * FATOR, passo=0.25 * FATOR)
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
	parado = P.ANDAR[0]
	jobs = [(ang, parado) for _, ang in R.DIRECOES] + [(0.0, p) for p in P.ANDAR]
	with Pool() as pool:
		res = pool.map(quadro, jobs)
	direcoes = res[:8]
	tags = [{"name": f"parado_{d}", "from": i, "to": i, "direction": "forward"} for i, (d, _) in enumerate(R.DIRECOES)]
	sheet(direcoes, tags, "vagante_m_direcoes", pasta)
	sheet(res[8:], [{"name": "andar_s", "from": 0, "to": 3, "direction": "forward"}], "vagante_m_andar_s", pasta)


if __name__ == "__main__":
	if len(sys.argv) < 2 or sys.argv[1] != "teste":
		print(__doc__)
		sys.exit(1)
	destino = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[2] / "docs/arte/pseudo_px"
	teste(destino)
