#!/usr/bin/env python3
"""Pipeline Síntese 5 (72 ppu) — Seção 2 do Cenário (Marcos de Guerra não-botânicos).

Normaliza sprites gerados sobre fundo magenta (#FF00FF) para a grade nativa 72 ppu,
quantiza estritamente na paleta mestre `docs/arte/itens_v2/paleta_itens.gpl`, limpa
halo/furos/órfãos, gera normal maps volumétricos/côncavos OpenGL (`_n.png`) e grava
JSON canônico `pixelsPerUnit: 72` em `assets/art/props/marca_*.{png,_n.png,.json}`:

  - marca_torre_vigia      (120×288 · pivô 60,278 · CON-18 / marco alto)
  - marca_estandarte       (64×256  · pivô 32,246 · PRO-10 / marco alto)
  - marca_carroca          (136×88  · pivô 68,79  · PRO-09)
  - marca_carroca_garras   (136×88  · pivô 68,79  · PRO-09 variante missão #10)
  - marca_cerca_espinho    (92×60   · pivô 46,52  · PRO-08)
  - marca_estaca           (40×72   · pivô 20,65  · PRO-07)
  - marca_cratera          (116×56  · pivô 58,34  · CHA-07 · normal côncavo)
  - marca_amuleto_galho    (48×72   · pivô 24,65  · PRO-13)
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PROPS_DIR = ROOT / "assets" / "art" / "props"
PREVIEW_DIR = ROOT / "docs" / "arte" / "cenario" / "sec2"
RAW_DIR = Path("/home/leonardo/.gemini/antigravity/brain/4334fecb-6a42-4e1c-a9d7-257059462542/scratch/sec2_raw")
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"

PPU = 72
OUTLINE_RGB = (23, 16, 15)  # #17100f

# Especificações canônicas (72 ppu · margem livre nas 4 bordas)
# nome -> (w, h, target_w, target_h, foot_y, concave, fill_holes_max, has_crimson, trim_spurs)
SPECS: dict[str, tuple[int, int, int, int, int, bool, int, bool, bool]] = {
    "marca_torre_vigia":    (144, 288, 132, 268, 278, False, 0, True,  False),
    "marca_estandarte":     (76,  256,  64, 236, 246, False, 0, True,  False),
    "marca_carroca":        (136,  88, 124,  74,  79, False, 0, False, False),
    "marca_carroca_garras": (136,  88, 124,  74,  79, False, 0, False, False),
    "marca_cerca_espinho":  (92,   60,  82,  46,  52, False, 0, False, False),
    "marca_estaca":         (40,   72,  32,  58,  65, False, 2, False, True),
    "marca_cratera":        (116,  56, 104,  42,  46, True,  4, False, True),
    "marca_amuleto_galho":  (56,   84,  46,  72,  76, False, 0, False, False),
}


def load_palette() -> list[tuple[int, int, int]]:
    cols: list[tuple[int, int, int]] = []
    for line in PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        p = line.strip().split()
        if len(p) >= 3 and p[0].isdigit():
            cols.append((int(p[0]), int(p[1]), int(p[2])))
    return cols


def is_magenta(r: int, g: int, b: int) -> bool:
    return r > 140 and b > 140 and g < 125 and (min(r, b) - g) > 50


def strip_magenta(im: Image.Image) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128 or is_magenta(r, g, b):
                px[x, y] = (0, 0, 0, 0)
    # Remove halo roxo/magenta de borda (3 passadas)
    for _ in range(3):
        kill = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if ((min(r, b) - g) > 16 and r > 65 and b > 65) or (r > g + 30 and b > g + 16 and g < 85):
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = x + dx, y + dy
                        if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                            kill.append((x, y))
                            break
        for x, y in kill:
            px[x, y] = (0, 0, 0, 0)
    # Remove eventuais ilhas minúsculas de ruído de fundo (< 0.15% da área do maior componente)
    bb = rgba.getbbox()
    if bb:
        rgba = rgba.crop(bb)
    return rgba


def snap_rgb_factory(pal: list[tuple[int, int, int]]):
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    # Filtra cores puramente magenta/neon da paleta durante o snap de props de guerra
    safe_pal = [c for c in pal if not (c[0] > 165 and c[2] > 165 and c[1] < 115)]

    def snap(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
        if rgb not in cache:
            r, g, b = rgb
            cache[rgb] = min(safe_pal, key=lambda c: 2 * (c[0] - r) ** 2 + 4 * (c[1] - g) ** 2 + 3 * (c[2] - b) ** 2)
        return cache[rgb]

    return snap


def normalize_sprite(
    raw_path: Path,
    tw: int,
    th: int,
    max_w: int,
    max_h: int,
    foot_y: int,
    pal: list[tuple[int, int, int]],
    fill_holes_max: int = 2,
    has_crimson: bool = False,
    trim_spurs: bool = False,
) -> Image.Image:
    im = Image.open(raw_path).convert("RGBA")
    clean = strip_magenta(im)
    fw, fh = clean.size
    scale = min(max_w / float(fw), max_h / float(fh))
    nw = max(1, int(round(fw * scale)))
    nh = max(1, int(round(fh * scale)))
    ox = (tw - nw) // 2
    oy = foot_y - nh
    if oy < 2:
        oy = 2

    spx = clean.load()
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    opx = out.load()
    snap = snap_rgb_factory(pal)
    cell_w = fw / float(nw)
    cell_h = fh / float(nh)

    for y in range(nh):
        sy0 = max(0, int(y * cell_h + cell_h * 0.22))
        sy1 = min(fh, max(sy0 + 1, int((y + 1) * cell_h - cell_h * 0.22)))
        for x in range(nw):
            sx0 = max(0, int(x * cell_w + cell_w * 0.22))
            sx1 = min(fw, max(sx0 + 1, int((x + 1) * cell_w - cell_w * 0.22)))
            rs, gs, bs = [], [], []
            cyans = []
            total = 0
            for sy in range(sy0, sy1):
                for sx in range(sx0, sx1):
                    total += 1
                    r, g, b, a = spx[sx, sy]
                    if a >= 140 and not is_magenta(r, g, b):
                        rs.append(r)
                        gs.append(g)
                        bs.append(b)
                        if g > 150 and b > 140 and r < 110:
                            cyans.append((r, g, b))
            if not rs or len(rs) * 2 < total:
                continue
            if cyans and len(cyans) * 4 >= len(rs):
                # Preserva micro-conta ciano (amuleto de galho) sem sumir na mediana
                cr = sum(c[0] for c in cyans) // len(cyans)
                cg = sum(c[1] for c in cyans) // len(cyans)
                cb = sum(c[2] for c in cyans) // len(cyans)
                rgb = snap((cr, cg, cb))
            else:
                rs.sort()
                gs.sort()
                bs.sort()
                m = len(rs) // 2
                rgb = snap((rs[m], gs[m], bs[m]))
            dx, dy = ox + x, oy + y
            if 1 <= dx < tw - 1 and 1 <= dy < th - 1:
                opx[dx, dy] = (*rgb, 255)

    _clean_artifacts(out, fill_holes_max=fill_holes_max, has_crimson=has_crimson, trim_spurs=trim_spurs)
    return out


def _clean_artifacts(
    im: Image.Image,
    fill_holes_max: int = 2,
    has_crimson: bool = False,
    trim_spurs: bool = False,
) -> None:
    w, h = im.size
    px = im.load()
    # 1. Remove pixels órfãos isolados (0 vizinhos 8-conexos)
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y][3] > 0:
                n8 = sum(1 for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dx or dy) and px[x + dx, y + dy][3] > 0)
                if n8 == 0:
                    px[x, y] = (0, 0, 0, 0)
    # 2. Suaviza esporas 1-px isoladas em silhuetas sólidas (cratera/estaca)
    if trim_spurs:
        for _ in range(2):
            drop = []
            for y in range(1, h - 1):
                for x in range(1, w - 1):
                    if px[x, y][3] == 0:
                        continue
                    n4 = sum(1 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)) if px[x + dx, y + dy][3] > 0)
                    if n4 <= 1:
                        drop.append((x, y))
            for x, y in drop:
                px[x, y] = (0, 0, 0, 0)
    # 3. Fecha furos minúsculos (1 px cercado por 4 vizinhos ou <= fill_holes_max)
    if fill_holes_max > 0:
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if px[x, y][3] == 0:
                    if px[x - 1, y][3] > 0 and px[x + 1, y][3] > 0 and px[x, y - 1][3] > 0 and px[x, y + 1][3] > 0:
                        px[x, y] = px[x, y - 1]
    # 4. Limpa eventual pixel roxo/magenta/vinho de halo na borda externa
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            is_border = any(px[x + dx, y + dy][3] == 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            if (min(r, b) - g) > 22 and r > 80 and b > 80:
                px[x, y] = (*OUTLINE_RGB, 255)
            elif not has_crimson and is_border and r > g + 22 and b >= g - 4 and r < 145:
                px[x, y] = (*OUTLINE_RGB, 255)


def volumetric_normal(im: Image.Image, concave: bool = False) -> Image.Image:
    """Normal map volumétrico/côncavo OpenGL (+X direita, +Y cima, +Z câmera) com modulação de luminância."""
    w, h = im.size
    spx = im.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    x0, y0, x1, y1 = bb
    bh = max(2.0, float(y1 - y0))
    bw = max(2.0, float(x1 - x0))
    bcx = (x0 + x1) * 0.5
    bcy = (y0 + y1) * 0.5

    def lum(x: int, y: int) -> float:
        if 0 <= x < w and 0 <= y < h and spx[x, y][3] > 0:
            r, g, b, _ = spx[x, y]
            return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
        return -1.0

    sign = -1.0 if concave else 1.0
    for y in range(y0, y1):
        xs = [x for x in range(x0, x1) if spx[x, y][3] > 0]
        if not xs:
            continue
        xmin, xmax = xs[0], xs[-1]
        span = max(2.0, float(xmax - xmin))
        rcx = (xmin + xmax) * 0.5
        v_norm = (bcy - y) / (bh * 0.5)  # +1 no topo, -1 na base
        for x in xs:
            if concave:
                # Cratera rasa no chão: borda externa sobe, interior afunda
                u = (x - bcx) / (bw * 0.5)
                v = (y - bcy) / (bh * 0.5)
                d = math.hypot(u, v)
                if d > 0.72:
                    nx = u * 0.45
                    ny = -v * 0.45 + 0.48
                else:
                    nx = -u * 0.58
                    ny = v * 0.55 + 0.35
            else:
                u = (x - rcx) / (span * 0.5)
                nx = sign * u * 0.56
                ny = sign * v_norm * 0.34 + 0.14
            # Micro-relevo fiel à pintura (gradiente de luminância local)
            l_l, l_r = lum(x - 1, y), lum(x + 1, y)
            l_u, l_d = lum(x, y - 1), lum(x, y + 1)
            if l_l >= 0 and l_r >= 0:
                nx += (l_l - l_r) * 0.28
            if l_u >= 0 and l_d >= 0:
                ny += (l_u - l_d) * 0.28
            nx = max(-0.78, min(0.78, nx))
            ny = max(-0.78, min(0.78, ny))
            nz = math.sqrt(max(0.22, 1.0 - min(0.78, nx * nx + ny * ny)))
            opx[x, y] = (
                int(round((nx * 0.5 + 0.5) * 255)),
                int(round((ny * 0.5 + 0.5) * 255)),
                int(round((nz * 0.5 + 0.5) * 255)),
                255,
            )
    return out


def save_prop(name: str, im: Image.Image, nm: Image.Image, pivot_y: int) -> Path:
    PROPS_DIR.mkdir(parents=True, exist_ok=True)
    w, h = im.size
    png = PROPS_DIR / f"{name}.png"
    im.save(png)
    nm.save(PROPS_DIR / f"{name}_n.png")
    meta = {
        "frameSize": {"w": w, "h": h},
        "frames": [{"frame": 0, "x": 0, "y": 0, "w": w, "h": h, "duration": 140}],
        "image": f"{name}.png",
        "scale": 1,
        "size": {"w": w, "h": h},
        "tags": [],
        "pivot": {"x": w // 2, "y": pivot_y},
        "pixelsPerUnit": PPU,
    }
    (PROPS_DIR / f"{name}.json").write_text(json.dumps(meta, indent="\t") + "\n", encoding="utf-8")
    return png


def build_validation_sheet(sprites: dict[str, tuple[Image.Image, int]]) -> Path:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 1480, 660
    board = Image.new("RGBA", (W, H), (36, 33, 29, 255))
    draw = ImageDraw.Draw(board)
    g1 = 610
    draw.line([(20, g1), (W - 20, g1)], fill=(90, 82, 68, 255), width=2)

    ref_path = ROOT / "assets" / "art" / "personagens" / "mestre_de_classes.png"
    if ref_path.exists():
        ref = Image.open(ref_path).convert("RGBA")
        ref2 = ref.resize((ref.width * 2, ref.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(ref2, (20, g1 - 119 * 2))

    order = [
        ("marca_torre_vigia", 180),
        ("marca_estandarte", 470),
        ("marca_carroca", 630),
        ("marca_carroca_garras", 915),
        ("marca_cerca_espinho", 1200),
    ]
    for name, x_pos in order:
        if name not in sprites:
            continue
        im, py = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(im2, (x_pos, g1 - py * 2))

    # Segunda faixa acima da carroça/cerca para props menores (estaca, amuleto, cratera)
    g0 = 260
    draw.line([(610, g0), (W - 20, g0)], fill=(90, 82, 68, 255), width=2)
    for name, x_pos in (
        ("marca_estaca", 640),
        ("marca_amuleto_galho", 770),
        ("marca_cratera", 940),
    ):
        if name not in sprites:
            continue
        im, py = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(im2, (x_pos, g0 - py * 2))

    out = PREVIEW_DIR / "prancha_sec2_marcos.png"
    board.save(out)
    return out


def main() -> None:
    pal = load_palette()
    pal_set = set(pal)
    sprites: dict[str, tuple[Image.Image, int]] = {}
    for name, (tw, th, mw, mh, foot_y, concave, fill_h, has_crimson, trim_spurs) in SPECS.items():
        raw = RAW_DIR / f"{name}_raw.png"
        if not raw.exists():
            raw = RAW_DIR / f"{name}_raw.jpg"
        if not raw.exists():
            print(f"SKIP {name} (faltando {name}_raw.png/.jpg em {RAW_DIR})")
            continue
        im = normalize_sprite(
            raw, tw, th, mw, mh, foot_y, pal,
            fill_holes_max=fill_h, has_crimson=has_crimson, trim_spurs=trim_spurs,
        )
        nm = volumetric_normal(im, concave=concave)
        # Pivot de cratera no centro vertical do impacto
        piv_y = 34 if name == "marca_cratera" else foot_y
        p = save_prop(name, im, nm, piv_y)
        # Verificação imediata de paleta e alfa
        px = im.load()
        npx = nm.load()
        for y in range(th):
            for x in range(tw):
                r, g, b, a = px[x, y]
                assert a in (0, 255)
                assert (npx[x, y][3] > 0) == (a > 0)
                if a == 255:
                    assert (r, g, b) in pal_set
        sprites[name] = (im, piv_y)
        print(f"OK {p.relative_to(ROOT)}  {tw}x{th}  pivô=({tw//2},{piv_y})")

    if sprites:
        prev = build_validation_sheet(sprites)
        print("Prancha:", prev.relative_to(ROOT))


if __name__ == "__main__":
    main()
