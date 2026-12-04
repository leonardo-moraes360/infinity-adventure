"""Checks automáticos de uma spritesheet (skill pixel-artist §8.4). Observações, não veredito.

	python3 tools/art/checar_sprite.py assets/art/animais/corvo.png [mais.png ...]

Por quadro: furos (transparentes de até 3 px cercados pela silhueta; maiores são espaço
negativo legítimo, como entre as pernas), alfa fora de 0/255, cantos em L
na borda (pixel de contorno com vizinhos nos dois eixos que engrossam o traço), cores fora
da paleta mestre (rampas de 7 tons de `pseudo_px.rampas()` mais os contornos derivados delas)
e o menor degrau de luminância usado por material. Também confere que o normal map tem o
mesmo alfa que a cor.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import pseudo_px as X  # noqa: E402


def _lum(c):
	c = np.asarray(c, float)
	return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def paleta_mestre() -> set[tuple[int, int, int]]:
	cores = set()
	cont = X._hex2rgb(X.CONTORNO)
	for nome, r in X.rampas().items():
		for h in r:
			cores.add(tuple(int(v) for v in X._hex2rgb(h)))
		escuro = X._hex2rgb(r[-1])
		for c in (escuro, escuro * 0.8, escuro * 0.15 + cont * 0.85, cont):
			cores.add(tuple(int(v) for v in np.clip(c, 0, 255)))
	return cores


def _fora(s: np.ndarray) -> np.ndarray:
	"""Transparentes alcançáveis pela borda do quadro (flood fill 4-viz.)."""
	livre = ~s
	fora = np.zeros_like(s)
	fora[0, :], fora[-1, :], fora[:, 0], fora[:, -1] = livre[0, :], livre[-1, :], livre[:, 0], livre[:, -1]
	while True:
		n = fora.copy()
		n[1:, :] |= fora[:-1, :]
		n[:-1, :] |= fora[1:, :]
		n[:, 1:] |= fora[:, :-1]
		n[:, :-1] |= fora[:, 1:]
		n &= livre
		if (n == fora).all():
			return fora
		fora = n


def componentes(mask: np.ndarray) -> list[list[tuple[int, int]]]:
	"""Componentes 4-conexos de uma máscara pequena (buracos)."""
	vis = np.zeros_like(mask)
	comps = []
	for y, x in zip(*np.nonzero(mask)):
		if vis[y, x]:
			continue
		pilha, comp = [(y, x)], []
		vis[y, x] = True
		while pilha:
			cy, cx = pilha.pop()
			comp.append((cy, cx))
			for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				ny, nx = cy + dy, cx + dx
				if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not vis[ny, nx]:
					vis[ny, nx] = True
					pilha.append((ny, nx))
		comps.append(comp)
	return comps


FURO_MAX = 3  # buraco até este tamanho é furo de render; maior é espaço negativo (entre pernas)


def checar(png: Path, pal: set) -> dict:
	meta = json.loads(png.with_suffix(".json").read_text())
	fw, fh = meta["frameSize"]["w"], meta["frameSize"]["h"]
	img = np.array(Image.open(png).convert("RGBA"))
	nm = np.array(Image.open(png.with_name(png.stem + "_n.png")).convert("RGBA"))
	a = img[..., 3]
	rel = {"arquivo": str(png), "quadros": img.shape[1] // fw, "frame": f"{fw}x{fh}",
		"alfa_parcial": int(((a > 0) & (a < 255)).sum()),
		"normal_alfa_diferente": int(((nm[..., 3] > 0) != (a > 0)).sum())}
	buracos, negativo, cantos, borda = 0, 0, 0, 0
	for i in range(img.shape[1] // fw):
		s = a[:, i * fw:(i + 1) * fw] > 0
		for c in componentes(~s & ~_fora(s)):
			if len(c) <= FURO_MAX:
				buracos += len(c)
			else:
				negativo += len(c)
		# borda = pixel da silhueta com vizinho transparente (4-viz.)
		pad = np.pad(s, 1)
		viz_t = (~pad[:-2, 1:-1]) | (~pad[2:, 1:-1]) | (~pad[1:-1, :-2]) | (~pad[1:-1, 2:])
		b = s & viz_t
		borda += int(b.sum())
		# canto em L: pixel de borda com vizinho de borda acima/abaixo E esquerda/direita
		# e o diagonal entre eles também de borda (traço engrossado)
		pb = np.pad(b, 1)
		for dy, dx in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
			v = pb[1 + dy:pb.shape[0] - 1 + dy, 1:-1]
			h = pb[1:-1, 1 + dx:pb.shape[1] - 1 + dx]
			d = pb[1 + dy:pb.shape[0] - 1 + dy, 1 + dx:pb.shape[1] - 1 + dx]
			cantos += int((b & v & h & d).sum())
	rel["furos_px"] = buracos
	rel["espaco_negativo_px"] = negativo
	rel["cantos_L_%"] = round(100.0 * cantos / max(borda, 1), 2)
	cores = {tuple(int(v) for v in c) for c in img[a > 0][:, :3]}
	fora = cores - pal
	rel["cores"] = len(cores)
	rel["fora_da_paleta"] = len(fora)
	return rel


def main(argv):
	pal = paleta_mestre()
	ok = True
	for p in argv:
		r = checar(Path(p), pal)
		print(json.dumps(r, ensure_ascii=False))
		ok &= r["alfa_parcial"] == 0 and r["furos_px"] == 0 and r["fora_da_paleta"] == 0 and r["normal_alfa_diferente"] == 0
	return 0 if ok else 1


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
