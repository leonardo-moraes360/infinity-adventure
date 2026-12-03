"""Folha de revisão: python3 tools/art/folha_previa.py <sheet.png> <saida_sem_ext> [zoom].

Gera <saida>.png (direções em colunas, frames em linhas) e <saida>.gif (as 8 direções andando).
"""
import json
import sys
from pathlib import Path

from PIL import Image

sheet = Path(sys.argv[1])
saida = Path(sys.argv[2])
z = int(sys.argv[3]) if len(sys.argv) > 3 else 4
meta = json.loads(sheet.with_suffix(".json").read_text())
img = Image.open(sheet).convert("RGBA")
fw, fh = meta["frameSize"]["w"], meta["frameSize"]["h"]
tags = meta["tags"]
n = max(t["to"] - t["from"] + 1 for t in tags)
FUNDO = (118, 158, 88, 255)
pad = 4
folha = Image.new("RGBA", (len(tags) * (fw + pad) + pad, n * (fh + pad) + pad), FUNDO)
for c, t in enumerate(tags):
	for k in range(t["to"] - t["from"] + 1):
		i = t["from"] + k
		q = img.crop((i * fw, 0, (i + 1) * fw, fh))
		folha.alpha_composite(q, (pad + c * (fw + pad), pad + k * (fh + pad)))
folha.resize((folha.width * z, folha.height * z), Image.NEAREST).save(saida.with_suffix(".png"))
quadros = []
for k in range(n):
	q = Image.new("RGBA", (len(tags) * (fw + pad) + pad, fh + 2 * pad), FUNDO)
	for c, t in enumerate(tags):
		i = t["from"] + k % (t["to"] - t["from"] + 1)
		q.alpha_composite(img.crop((i * fw, 0, (i + 1) * fw, fh)), (pad + c * (fw + pad), pad))
	quadros.append(q.resize((q.width * z, q.height * z), Image.NEAREST).convert("RGB"))
quadros[0].save(saida.with_suffix(".gif"), save_all=True, append_images=quadros[1:], duration=meta["frames"][0]["duration"], loop=0)
print(saida.with_suffix(".png"), saida.with_suffix(".gif"))
