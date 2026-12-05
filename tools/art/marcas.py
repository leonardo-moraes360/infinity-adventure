#!/usr/bin/env python3
"""Sprites provisórios das marcas de guerra (cenario-e-mapa §3.3), 64 px por unidade.

Placeholders simples em pixel art para que marcas que bloqueiam não fiquem invisíveis
enquanto a arte final (pixel-artist, docs/arte/) não chega. Gera
assets/art/props/marca_<tipo>.png + .json (pivô nos pés).

    uv run --with pillow python tools/art/marcas.py
"""

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/art/props"
MADEIRA = (110, 82, 52, 255)
MADEIRA_ESC = (72, 52, 34, 255)
MADEIRA_CLARA = (150, 116, 76, 255)
FERRO = (88, 88, 92, 255)
LONA = (156, 140, 104, 255)
TRAPO = (150, 52, 44, 255)
ESPINHO = (70, 58, 44, 255)


def _volumetric_normal(img: Image.Image, concave: bool = False) -> Image.Image:
    """Normal map volumétrico OpenGL (+X direita, +Y para cima, +Z câmera)."""
    w, h = img.size
    spx = img.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    bb = img.getbbox()
    if not bb:
        return out
    y0, y1 = bb[1], bb[3]
    bh = max(2.0, float(y1 - y0))
    sign = -1.0 if concave else 1.0
    for y in range(y0, y1):
        xs = [x for x in range(w) if spx[x, y][3] > 0]
        if not xs:
            continue
        xmin, xmax = xs[0], xs[-1]
        span = max(2.0, float(xmax - xmin))
        cx = (xmin + xmax) * 0.5
        # OpenGL +Y up: topo da silhueta aponta para cima (ny > 0), base levemente para frente/baixo
        v_norm = ((y0 + bh * 0.5) - y) / (bh * 0.5)
        ny = max(-0.55, min(0.55, sign * v_norm * 0.38 + 0.12))
        for x in xs:
            nx = max(-0.72, min(0.72, sign * ((x - cx) / (span * 0.5)) * 0.62))
            nz = math.sqrt(max(0.20, 1.0 - nx * nx - ny * ny))
            opx[x, y] = (
                int(round((nx * 0.5 + 0.5) * 255)),
                int(round((ny * 0.5 + 0.5) * 255)),
                int(round((nz * 0.5 + 0.5) * 255)),
                255,
            )
    return out


def save(name, img, pivot_y, normal_img=None, concave=False):
    w, h = img.size
    img.save(OUT / f"marca_{name}.png")
    nrm = normal_img if normal_img is not None else _volumetric_normal(img, concave=concave)
    nrm.save(OUT / f"marca_{name}_n.png")
    meta = {"frameSize": {"w": w, "h": h}, "frames": [{"frame": 0, "x": 0, "y": 0, "w": w, "h": h, "duration": 140}],
            "image": f"marca_{name}.png", "scale": 1, "size": {"w": w, "h": h}, "tags": [],
            "pivot": {"x": w // 2, "y": pivot_y}, "pixelsPerUnit": 64}
    (OUT / f"marca_{name}.json").write_text(json.dumps(meta, indent="\t") + "\n")


def estaca():
    img = Image.new("RGBA", (24, 56))
    d = ImageDraw.Draw(img)
    d.polygon([(9, 54), (15, 54), (14, 8), (12, 2), (10, 8)], fill=MADEIRA)
    d.line([(10, 10), (10, 54)], fill=MADEIRA_ESC)
    d.line([(14, 12), (14, 54)], fill=MADEIRA_CLARA)
    save("estaca", img, 53)


def carroca():
    img = Image.new("RGBA", (112, 72))
    d = ImageDraw.Draw(img)
    d.polygon([(10, 30), (96, 22), (100, 46), (14, 52)], fill=MADEIRA, outline=MADEIRA_ESC)
    for x in range(20, 96, 12):
        d.line([(x, 28), (x + 2, 50)], fill=MADEIRA_ESC)
    d.ellipse([(16, 40), (42, 66)], outline=MADEIRA_ESC, width=4)  # roda inteira
    d.line([(29, 42), (29, 64)], fill=MADEIRA_ESC, width=2)
    d.arc([(70, 44), (96, 70)], 200, 340, fill=MADEIRA_ESC, width=4)  # roda quebrada
    d.polygon([(30, 22), (60, 8), (88, 20)], fill=LONA)  # lona rasgada
    save("carroca", img, 66)


def cerca_espinho():
    img = Image.new("RGBA", (72, 44))
    d = ImageDraw.Draw(img)
    for x in (10, 36, 62):
        d.line([(x - 8, 40), (x + 8, 8)], fill=MADEIRA_ESC, width=3)
        d.line([(x + 8, 40), (x - 8, 8)], fill=MADEIRA_ESC, width=3)
    rng = random.Random(7)
    for _ in range(40):
        x, y = rng.randrange(2, 70), rng.randrange(12, 34)
        d.point((x, y), fill=FERRO)
    d.line([(0, 20), (72, 18)], fill=ESPINHO)
    d.line([(0, 28), (72, 30)], fill=ESPINHO)
    save("cerca_espinho", img, 41)


def estandarte():
    img = Image.new("RGBA", (40, 224))
    d = ImageDraw.Draw(img)
    d.rectangle([(18, 6), (21, 222)], fill=MADEIRA_ESC)
    d.polygon([(22, 12), (38, 18), (34, 44), (22, 50)], fill=TRAPO)
    d.line([(26, 30), (36, 34)], fill=(110, 36, 32, 255))
    save("estandarte", img, 221)


def torre_vigia():
    img = Image.new("RGBA", (96, 256))
    d = ImageDraw.Draw(img)
    for x0, x1 in ((18, 30), (66, 78)):
        d.polygon([(x0, 254), (x0 + 6, 254), (x1 - 2, 70), (x1 - 8, 70)], fill=MADEIRA)
    for y in range(90, 250, 40):
        d.line([(22, y + 30), (74, y)], fill=MADEIRA_ESC, width=2)
        d.line([(22, y), (74, y + 30)], fill=MADEIRA_ESC, width=2)
    d.rectangle([(14, 52), (82, 74)], fill=MADEIRA_CLARA, outline=MADEIRA_ESC)
    d.polygon([(8, 52), (48, 20), (88, 52)], fill=LONA, outline=MADEIRA_ESC)
    save("torre_vigia", img, 253)


def pinheiro_gigante():
    src = Image.open(OUT / "arvore_pinheiro.png").convert("RGBA")
    img = src.resize((src.width * 2, src.height * 2), Image.NEAREST)
    src_n = OUT / "arvore_pinheiro_n.png"
    nrm = Image.open(src_n).convert("RGBA").resize((src.width * 2, src.height * 2), Image.NEAREST) if src_n.exists() else None
    base = json.loads((OUT / "arvore_pinheiro.json").read_text()) if (OUT / "arvore_pinheiro.json").exists() else {"pivot": {"y": src.height - 4}}
    save("pinheiro_gigante", img, int(base["pivot"]["y"]) * 2, normal_img=nrm)


def cratera():
    img = Image.new("RGBA", (96, 40))
    d = ImageDraw.Draw(img)
    d.ellipse([(4, 8), (92, 36)], fill=(58, 50, 42, 255))
    d.ellipse([(16, 14), (80, 32)], fill=(40, 34, 30, 255))
    d.arc([(4, 8), (92, 36)], 180, 360, fill=(96, 84, 66, 255), width=2)
    save("cratera", img, 30, concave=True)


if __name__ == "__main__":
    for fn in (estaca, carroca, cerca_espinho, estandarte, torre_vigia, pinheiro_gigante, cratera):
        fn()
    print("ok: marcas provisórias em", OUT.relative_to(ROOT))
