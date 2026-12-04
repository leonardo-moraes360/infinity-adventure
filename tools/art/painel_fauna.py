"""Painel de revisão da fauna: cor / silhueta preta / cinza, escala com o Vagante e antes × depois.

	python3 tools/art/painel_fauna.py <saida.png> [dir_antigo]

Cada bicho no quadro 0 de andar_sl (e voar_sl nas aves), todos na mesma escala de mundo
(pixelsPerUnit de cada JSON), ao lado do Vagante parado. Com `dir_antigo` (sheets anteriores),
acrescenta uma linha com a versão antiga na mesma escala.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
FUNDO = (118, 158, 88, 255)


def quadro(png: Path, tag: str, ppu_alvo=128):
	meta = json.loads(png.with_suffix(".json").read_text())
	t = next(t for t in meta["tags"] if t["name"] == tag)
	fw, fh = meta["frameSize"]["w"], meta["frameSize"]["h"]
	img = Image.open(png).convert("RGBA").crop((t["from"] * fw, 0, (t["from"] + 1) * fw, fh))
	k = ppu_alvo / meta.get("pixelsPerUnit", 64)
	if k != 1:
		img = img.resize((round(fw * k), round(fh * k)), Image.NEAREST)
	return img.crop(img.getbbox())


def variantes(img):
	a = np.array(img)
	sil = a.copy()
	sil[..., :3] = 0
	cinza = a.copy()
	l = (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]).astype(np.uint8)
	cinza[..., 0] = cinza[..., 1] = cinza[..., 2] = l
	return [img, Image.fromarray(sil), Image.fromarray(cinza)]


def linha(imgs, gap=12):
	h = max(i.height for i in imgs)
	w = sum(i.width for i in imgs) + gap * (len(imgs) + 1)
	c = Image.new("RGBA", (w, h + 2 * gap), FUNDO)
	x = gap
	for i in imgs:
		c.alpha_composite(i, (x, gap + h - i.height))
		x += i.width + gap
	return c


def main(argv):
	saida = Path(argv[0])
	antigo = Path(argv[1]) if len(argv) > 1 else None
	pasta = RAIZ / "assets/art/animais"
	vag = quadro(RAIZ / "assets/art/personagens/corpo/vagante_m.png", "parado_sl")
	pecas = [("corvo", "andar_sl"), ("corvo", "voar_sl"), ("coruja", "andar_sl"), ("coruja", "voar_sl"), ("raposa", "andar_sl")]
	novos = [quadro(pasta / f"{n}.png", t) for n, t in pecas]
	linhas = [linha([vag] + novos)]
	for k in (1, 2):
		linhas.append(linha([variantes(vag)[k]] + [variantes(i)[k] for i in novos]))
	if antigo:
		linhas.append(linha([vag] + [quadro(antigo / f"{n}.png", t) for n, t in pecas]))
	w = max(l.width for l in linhas)
	painel = Image.new("RGBA", (w, sum(l.height for l in linhas)), FUNDO)
	y = 0
	for l in linhas:
		painel.alpha_composite(l, (0, y))
		y += l.height
	painel.resize((painel.width * 2, painel.height * 2), Image.NEAREST).save(saida)
	print(saida, painel.size)


if __name__ == "__main__":
	main(sys.argv[1:])
