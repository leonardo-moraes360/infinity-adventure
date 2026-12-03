"""Prévia local ampliada: python3 tools/art/previa.py <classe> <saida.png> [zoom]."""
from __future__ import annotations

import sys

import numpy as np
from PIL import Image

import paleta
import personagens
import rig3d as R


def sheet_classe(classe: str):
	linhas = []
	for tag, quadros in personagens.frames(classe):
		linha = [R.para_rgba(R.compor(r, b, paleta.RAMPAS, paleta.CONTORNO)) for r, b in quadros]
		linhas.append(np.concatenate(linha, axis=1))
	return np.concatenate(linhas, axis=0)


def ampliar(img: np.ndarray, z: int, fundo=(120, 160, 90, 255)) -> Image.Image:
	base = Image.new("RGBA", (img.shape[1], img.shape[0]), fundo)
	base.alpha_composite(Image.fromarray(img, "RGBA"))
	return base.resize((img.shape[1] * z, img.shape[0] * z), Image.NEAREST)


if __name__ == "__main__":
	classe, saida = sys.argv[1], sys.argv[2]
	z = int(sys.argv[3]) if len(sys.argv) > 3 else 4
	img = sheet_classe(classe)
	ampliar(img, z).save(saida)
	print(saida, img.shape)
