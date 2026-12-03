#!/usr/bin/env python3
"""Gera assets/mapa/pedravale/marcas.png a partir das outras camadas (cenario-e-mapa §3.2, §3.3).

Primeira passada automática (o pintor do mapa ajusta depois): marcas de guerra pela cicatriz
(estacas ≥ 0,15, carroças ≥ 0,35, crateras ≥ 0,55) e um elemento alto a cada ~40 tiles fora
da vila (pinheiro gigante na mata e no pinheiral, torre de vigia nas colinas e nos campos,
estandarte na orla), para que nenhum tile andável fique a mais de 30 tiles de um marco.
Trincheiras e a Pedra do Uivo ficam para o desenho de fase (precisam de altura e rampas).

    uv run --with numpy --with pillow python tools/mapa/gerar_marcas.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "assets/mapa/pedravale"
SEED = 20261203
# Fórmula 4.2 (cenario-e-mapa); os valores ficam em data/cenario/biomas.json.
X0, X1, GAMA = 300, 580, 1.5
CIC_MIN = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.1, 4: 0.55, 5: 0.0, 6: 0.05}
ZONAS = {"000000": 0, "e0c060": 1, "90d070": 2, "407030": 3, "204030": 4, "d0b070": 5, "a09080": 6}
CORES = {
    "estaca": "a08a60", "carroca": "8a6a40", "cratera": "4a4038",
    "estandarte": "c04040", "pinheiro_gigante": "143a20", "torre_vigia": "7a6a5a",
}
TRILHA = (0xC8, 0xA0, 0x64)
AGUA = (0x4A, 0x86, 0xC8)
GRADE = 40


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def main():
    chao = np.array(Image.open(DIR / "chao.png").convert("RGBA"))
    objs = np.array(Image.open(DIR / "objetos.png").convert("RGBA"))
    zon = np.array(Image.open(DIR / "zonas.png").convert("RGBA"))
    h, w = chao.shape[:2]
    zone = np.zeros((h, w), dtype=np.int32)
    for hx, zid in ZONAS.items():
        zone[(zon[..., :3] == rgb(hx)).all(-1)] = zid
    trail = (chao[..., :3] == TRILHA).all(-1)
    water = (chao[..., :3] == AGUA).all(-1)
    free = (objs[..., 3] == 0) & ~water & ~trail & (zone != 1)
    # longe da trilha (2 tiles) para não fechar caminho
    near_trail = np.zeros_like(trail)
    for dz in range(-2, 3):
        for dx in range(-2, 3):
            near_trail |= np.roll(np.roll(trail, dz, 0), dx, 1)
    xx = np.arange(w)[None, :].repeat(h, 0)
    base = np.clip((xx - X0) / (X1 - X0), 0, 1) ** GAMA
    scar = np.maximum(base, np.vectorize(CIC_MIN.get)(zone))
    rng = np.random.default_rng(SEED)
    roll = rng.random((h, w))
    out = np.zeros((h, w, 4), dtype=np.uint8)

    def put(mask, kind):
        out[mask, :3] = rgb(CORES[kind])
        out[mask, 3] = 255

    put(free & (scar >= 0.15) & (roll < 0.006), "estaca")
    put(free & ~near_trail & (scar >= 0.35) & (roll > 0.998), "carroca")
    put(free & (scar >= 0.55) & (roll > 0.006) & (roll < 0.010), "cratera")
    for gz in range(GRADE // 2, h, GRADE):
        for gx in range(GRADE // 2, w, GRADE):
            best = None
            for r in range(0, 10):
                zs, xs = np.where(free[max(0, gz - r):gz + r + 1, max(0, gx - r):gx + r + 1] & ~near_trail[max(0, gz - r):gz + r + 1, max(0, gx - r):gx + r + 1])
                if len(zs):
                    best = (max(0, gz - r) + zs[0], max(0, gx - r) + xs[0])
                    break
            if best is None:
                continue
            z, x = best
            kind = {3: "pinheiro_gigante", 4: "pinheiro_gigante", 5: "torre_vigia", 6: "torre_vigia"}.get(int(zone[z, x]), "estandarte")
            out[z, x, :3] = rgb(CORES[kind])
            out[z, x, 3] = 255
    Image.fromarray(out, "RGBA").save(DIR / "marcas.png", optimize=True)
    print("ok: marcas.png", {k: int((out[..., :3] == rgb(v)).all(-1).sum()) for k, v in CORES.items()})


if __name__ == "__main__":
    main()
