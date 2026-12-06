#!/usr/bin/env python3
"""Pipeline Síntese 5 — Seção 5 do Cenário (Fundos Parallax & Horizontes Atmosféricos).

Converte as 4 artes panorâmicas geradas pelo `image-generator` (sobre chroma `#FF00FF`)
em camadas parallax limpas em `assets/art/fundo/`:

  - `fundo_serra.png`  (320×120) — Serra alpina em 3 planos atmosféricos (parallax 0.15)
  - `fundo_mata.png`   (320×104) — Orla temperada de pinheiros e carvalhos em 2 planos (parallax 0.35)
  - `fundo_nuvens.png` (320×84)  — Banco de nuvens estratocúmulos com deriva lenta (parallax 0.06)
  - `fundo_front.png`  (320×112) — Horizonte do Front Leste / Campo de Cinzas (AMB-02/AMB-04, parallax 0.28)
"""
from __future__ import annotations

from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

from cenario_sec3_img2tile import dp_vertical_seam, load_palette, rgb_dist

ROOT = Path(__file__).resolve().parents[2]
FUNDO_DIR = ROOT / "assets" / "art" / "fundo"
PREVIEW_DIR = ROOT / "docs" / "arte" / "cenario" / "sec5"
ARTIFACTS_DIR = Path("/home/leonardo/.gemini/antigravity/brain/4334fecb-6a42-4e1c-a9d7-257059462542")

RAW_FILES = {
    "fundo_serra": ARTIFACTS_DIR / "fundo_serra_seamless_1796564202065.jpg",
    "fundo_mata": ARTIFACTS_DIR / "fundo_mata_v2_1796564196065.jpg",
    "fundo_nuvens": ARTIFACTS_DIR / "fundo_nuvens_v3_1796564215050.jpg",
    "fundo_front": ARTIFACTS_DIR / "fundo_front_war_horizon_1796564178489.jpg",
}


def is_magenta_bg(r: int, g: int, b: int, strict: bool = False) -> bool:
    """Detecta fundo chroma `#FF00FF` mesmo com artefatos de compressão JPEG."""
    pinkness = min(r, b) - g
    if strict:
        return (pinkness > 26 and r > 95 and b > 95) or (r > 175 and b > 175 and g < 140)
    return (pinkness > 45 and r > 120 and b > 120) or (r > 190 and b > 190 and g < 130)


def make_parallax_snap(pal: list[tuple[int, int, int]]):
    """Quantizador na paleta mestre bloqueando apenas tons magenta/rosa-choque de chroma."""
    safe = [
        c for c in pal
        if not (min(c[0], c[2]) - c[1] > 35 and c[0] > 110 and c[2] > 110)
    ]
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}

    def snap(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
        if rgb not in cache:
            r, g, b = rgb
            cache[rgb] = min(
                safe,
                key=lambda c: 2 * (c[0] - r) ** 2 + 4 * (c[1] - g) ** 2 + 3 * (c[2] - b) ** 2,
            )
        return cache[rgb]

    return snap


def build_raw_mask(im: Image.Image) -> tuple[list[list[bool]], tuple[int, int, int, int]]:
    """Extrai máscara opaca via flood-fill de fundo magenta a partir do topo/bordas + limpeza de halo."""
    rgb = im.convert("RGB")
    w, h = rgb.size
    px = rgb.load()

    bg = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, 1, h - 1):
            r, g, b = px[x, y]
            if is_magenta_bg(r, g, b, strict=False) and not bg[y][x]:
                bg[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b = px[x, y]
            if is_magenta_bg(r, g, b, strict=False) and not bg[y][x]:
                bg[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx]:
                r, g, b = px[nx, ny]
                if is_magenta_bg(r, g, b, strict=True):
                    bg[ny][nx] = True
                    q.append((nx, ny))

    for y in range(h):
        for x in range(w):
            if not bg[y][x]:
                r, g, b = px[x, y]
                if is_magenta_bg(r, g, b, strict=False):
                    bg[y][x] = True

    bg2 = [row[:] for row in bg]
    for y in range(h):
        for x in range(w):
            if not bg[y][x]:
                r, g, b = px[x, y]
                if min(r, b) - g > 14:
                    adj_bg = False
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                        if 0 <= nx < w and 0 <= ny < h and bg[ny][nx]:
                            adj_bg = True
                            break
                    if adj_bg:
                        bg2[y][x] = True
    opaque = [[not bg2[y][x] for x in range(w)] for y in range(h)]

    y_min, y_max = h, 0
    x_min, x_max = w, 0
    for y in range(h):
        for x in range(w):
            if opaque[y][x]:
                if y < y_min:
                    y_min = y
                if y > y_max:
                    y_max = y
                if x < x_min:
                    x_min = x
                if x > x_max:
                    x_max = x
    return opaque, (x_min, y_min, x_max, y_max)


def downsample_chroma_layer(
    im: Image.Image,
    opaque: list[list[bool]],
    crop_box: tuple[int, int, int, int],
    target_w: int,
    target_h: int,
    snap,
    alpha_thresh: float = 0.50,
    solid_bottom: bool = True,
) -> list[list[tuple[int, int, int, int]]]:
    rgb = im.convert("RGB")
    px = rgb.load()
    x0_c, y0_c, x1_c, y1_c = crop_box
    cw = (x1_c - x0_c) / float(target_w)
    ch = (y1_c - y0_c) / float(target_h)

    grid: list[list[tuple[int, int, int, int]]] = [[(0, 0, 0, 0)] * target_w for _ in range(target_h)]
    for y in range(target_h):
        sy0 = max(y0_c, int(y0_c + y * ch))
        sy1 = min(y1_c, max(sy0 + 1, int(y0_c + (y + 1) * ch)))
        for x in range(target_w):
            sx0 = max(x0_c, int(x0_c + x * cw))
            sx1 = min(x1_c, max(sx0 + 1, int(x0_c + (x + 1) * cw)))
            rs, gs, bs = [], [], []
            total = 0
            for sy in range(sy0, sy1):
                for sx in range(sx0, sx1):
                    total += 1
                    if opaque[sy][sx]:
                        r, g, b = px[sx, sy]
                        if min(r, b) - g <= 18:
                            rs.append(r)
                            gs.append(g)
                            bs.append(b)
            if total > 0 and (len(rs) / float(total)) >= alpha_thresh and rs:
                rs.sort()
                gs.sort()
                bs.sort()
                m = len(rs) // 2
                sr, sg, sb = snap((rs[m], gs[m], bs[m]))
                grid[y][x] = (sr, sg, sb, 255)
            else:
                grid[y][x] = (0, 0, 0, 0)

    if solid_bottom:
        for x in range(target_w):
            if grid[target_h - 1][x][3] == 0:
                for yy in range(target_h - 2, -1, -1):
                    if grid[yy][x][3] == 255:
                        grid[target_h - 1][x] = grid[yy][x]
                        break
    return grid


def seam_wrap_horizontal(
    patch: list[list[tuple[int, int, int, int]]],
    target_w: int,
    ov: int,
) -> list[list[tuple[int, int, int, int]]]:
    h = len(patch)
    assert len(patch[0]) == target_w + ov

    def px_err(a: tuple[int, int, int, int], b: tuple[int, int, int, int]) -> float:
        if a[3] == 0 and b[3] == 0:
            return 0.0
        if a[3] != b[3]:
            return 450000.0
        return rgb_dist((a[0], a[1], a[2]), (b[0], b[1], b[2]))

    err = [[px_err(patch[y][x], patch[y][target_w + x]) for x in range(ov)] for y in range(h)]
    seam = dp_vertical_seam(err)
    out: list[list[tuple[int, int, int, int]]] = [[(0, 0, 0, 0)] * target_w for _ in range(h)]
    for y in range(h):
        sx = seam[y]
        for x in range(target_w):
            if x < sx:
                out[y][x] = patch[y][target_w + x]
            else:
                out[y][x] = patch[y][x]
    return out


def cleanup_parallax(grid: list[list[tuple[int, int, int, int]]], wrap_x: bool = True, ground_connected: bool = False) -> None:
    h, w = len(grid), len(grid[0])

    copy = [row[:] for row in grid]
    for y in range(h):
        for x in range(w):
            nbrs = []
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny = y + dy
                if ny < 0 or ny >= h:
                    continue
                nx = (x + dx) % w if wrap_x else x + dx
                if 0 <= nx < w:
                    nbrs.append(copy[ny][nx])
            op_nbrs = [c for c in nbrs if c[3] == 255]
            if copy[y][x][3] == 255 and len(op_nbrs) <= 1:
                grid[y][x] = (0, 0, 0, 0)
            elif copy[y][x][3] == 0 and len(op_nbrs) == len(nbrs) and len(op_nbrs) >= 3:
                grid[y][x] = max(set(op_nbrs), key=op_nbrs.count)

    if ground_connected:
        # Mantém apenas componentes 8-conexos ligados à base (y = h - 1): zero fragmentos flutuantes no céu!
        seen = [[False] * w for _ in range(h)]
        q: deque[tuple[int, int]] = deque()
        for x in range(w):
            if grid[h - 1][x][3] == 255:
                seen[h - 1][x] = True
                q.append((x, h - 1))
        while q:
            cx, cy = q.popleft()
            for dy in (-1, 0, 1):
                ny = cy + dy
                if ny < 0 or ny >= h:
                    continue
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx = (cx + dx) % w if wrap_x else cx + dx
                    if 0 <= nx < w and not seen[ny][nx] and grid[ny][nx][3] == 255:
                        seen[ny][nx] = True
                        q.append((nx, ny))
        for y in range(h):
            for x in range(w):
                if grid[y][x][3] == 255 and not seen[y][x]:
                    grid[y][x] = (0, 0, 0, 0)

    copy2 = [row[:] for row in grid]
    for y in range(h):
        for x in range(w):
            c = copy2[y][x]
            if c[3] == 0:
                continue
            op_nbrs = []
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny = y + dy
                if ny < 0 or ny >= h:
                    continue
                nx = (x + dx) % w if wrap_x else x + dx
                if 0 <= nx < w and copy2[ny][nx][3] == 255:
                    op_nbrs.append(copy2[ny][nx])
            if op_nbrs and c not in op_nbrs:
                grid[y][x] = max(set(op_nbrs), key=op_nbrs.count)


def save_rgba_grid(path: Path, grid: list[list[tuple[int, int, int, int]]], pal_set: set[tuple[int, int, int]]) -> Image.Image:
    h, w = len(grid), len(grid[0])
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = grid[y][x]
            if a == 255:
                assert (r, g, b) in pal_set, f"Cor fora da paleta: {(r, g, b)}"
                px[x, y] = (r, g, b, 255)
            else:
                px[x, y] = (0, 0, 0, 0)
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)
    return im


def tint_image(im: Image.Image, tint: tuple[float, float, float]) -> Image.Image:
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (
                    max(0, min(255, int(round(r * tint[0])))),
                    max(0, min(255, int(round(g * tint[1])))),
                    max(0, min(255, int(round(b * tint[2])))),
                    a,
                )
    return out


def composite_horizon_strip(
    w: int,
    h: int,
    sky_top: tuple[int, int, int],
    sky_mid: tuple[int, int, int],
    sky_bot: tuple[int, int, int],
    nuvens: Image.Image,
    serra: Image.Image,
    fg_layer: Image.Image,
    tint_nuvens: tuple[float, float, float],
    tint_serra: tuple[float, float, float],
    tint_fg: tuple[float, float, float],
    fog_col: tuple[int, int, int],
    scroll_x: int = 0,
) -> Image.Image:
    strip = Image.new("RGBA", (w, h))
    spx = strip.load()
    for y in range(h):
        t = y / float(max(1, h - 1))
        if t < 0.62:
            k = t / 0.62
            c = tuple(int(round(sky_top[i] * (1.0 - k) + sky_mid[i] * k)) for i in range(3))
        else:
            k = (t - 0.62) / 0.38
            c = tuple(int(round(sky_mid[i] * (1.0 - k) + sky_bot[i] * k)) for i in range(3))
        for x in range(w):
            spx[x, y] = (c[0], c[1], c[2], 255)

    def tile_x(layer: Image.Image, y_pos: int, off_x: int) -> None:
        lw = layer.width
        start = -(off_x % lw)
        x = start
        while x < w:
            strip.alpha_composite(layer, (x, y_pos))
            x += lw

    tile_x(tint_image(nuvens, tint_nuvens), 4, int(scroll_x * 0.25))
    tile_x(tint_image(serra, tint_serra), h - serra.height - 14, int(scroll_x * 0.55))
    mist = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mpx = mist.load()
    for y in range(h):
        t = y / float(max(1, h - 1))
        a = max(0.0, 1.0 - abs(t - 0.68) / 0.26) * 0.34
        ia = int(round(a * 255))
        if ia > 0:
            for x in range(w):
                mpx[x, y] = (fog_col[0], fog_col[1], fog_col[2], ia)
    strip.alpha_composite(mist, (0, 0))
    tile_x(tint_image(fg_layer, tint_fg), h - fg_layer.height, scroll_x)
    return strip


def build_preview_sheet(layers: dict[str, Image.Image]) -> Path:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    pw, ph = 1120, 620
    sheet = Image.new("RGBA", (pw, ph), (20, 22, 26, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text((20, 14), "SECAO 5 · FUNDOS PARALLAX & ATMOSFERA SINTESE 5 (4 CAMADAS · WRAP HORIZONTAL DP · CICLO DIA/NOITE)", fill=(235, 224, 198, 255))

    nuvens = layers["fundo_nuvens"]
    serra = layers["fundo_serra"]
    mata = layers["fundo_mata"]
    front = layers["fundo_front"]

    panels = [
        ("MANHA / DIA · PEDRAVALE & FLORESTA (nuvens + serra + mata)", (148, 190, 218), (214, 226, 222), (42, 68, 44),
         mata, (1.0, 1.0, 1.0), (1.0, 1.0, 1.0), (1.0, 1.0, 1.0), (216, 228, 232), 60),
        ("POR DO SOL · OURO-AMBAR (Atmosphere _apply_time_of_day)", (104, 102, 148), (228, 152, 104), (62, 42, 46),
         mata, (1.06, 0.84, 0.72), (0.98, 0.78, 0.72), (0.86, 0.68, 0.64), (228, 168, 126), 140),
        ("NOITE · LUAR INDIGO (silhuetas frias · sem montanha diurna!)", (22, 32, 62), (44, 62, 104), (16, 26, 40),
         mata, (0.48, 0.56, 0.80), (0.42, 0.52, 0.78), (0.34, 0.44, 0.66), (52, 74, 118), 210),
        ("FRONT LESTE · CAMPO DE CINZAS (AMB-02/04: fundo_front + serra)", (76, 86, 104), (144, 140, 134), (36, 32, 30),
         front, (0.76, 0.74, 0.74), (0.78, 0.78, 0.82), (1.0, 0.98, 0.96), (146, 142, 138), 110),
    ]

    coords = [(20, 44), (580, 44), (20, 336), (580, 336)]
    for (title, st, sm, sb, fg, tn, ts, tf, fc, sx), (px0, py0) in zip(panels, coords):
        draw.text((px0, py0), title, fill=(47, 184, 180, 255) if "FRONT" in title else (196, 206, 218, 255))
        comp = composite_horizon_strip(260, 128, st, sm, sb, nuvens, serra, fg, tn, ts, tf, fc, scroll_x=sx)
        big = comp.resize((520, 256), Image.Resampling.NEAREST)
        sheet.paste(big, (px0, py0 + 18))
        draw.rectangle([px0 - 1, py0 + 17, px0 + 520, py0 + 18 + 256], outline=(78, 86, 98, 255))

    out = PREVIEW_DIR / "prancha_sec5_horizontes.png"
    sheet.save(out)
    return out


def main() -> None:
    pal = load_palette()
    pal_set = set(pal)
    snap = make_parallax_snap(pal)
    FUNDO_DIR.mkdir(parents=True, exist_ok=True)

    layers: dict[str, Image.Image] = {}

    raw_serra = Image.open(RAW_FILES["fundo_serra"])
    op_s, (_, y_min_s, _, _) = build_raw_mask(raw_serra)
    sw, sh = raw_serra.size
    crop_s = (int(sw * 0.01), max(0, y_min_s - int(sh * 0.04)), int(sw * 0.99), sh)
    patch_s = downsample_chroma_layer(raw_serra, op_s, crop_s, 320 + 24, 120, snap, alpha_thresh=0.48, solid_bottom=True)
    grid_s = seam_wrap_horizontal(patch_s, 320, 24)
    cleanup_parallax(grid_s, wrap_x=True, ground_connected=True)
    layers["fundo_serra"] = save_rgba_grid(FUNDO_DIR / "fundo_serra.png", grid_s, pal_set)

    raw_mata = Image.open(RAW_FILES["fundo_mata"])
    op_m, (_, y_min_m, _, _) = build_raw_mask(raw_mata)
    mw, mh = raw_mata.size
    crop_m = (int(mw * 0.01), max(0, y_min_m - int(mh * 0.03)), int(mw * 0.99), mh)
    patch_m = downsample_chroma_layer(raw_mata, op_m, crop_m, 320 + 24, 104, snap, alpha_thresh=0.45, solid_bottom=True)
    grid_m = seam_wrap_horizontal(patch_m, 320, 24)
    cleanup_parallax(grid_m, wrap_x=True, ground_connected=True)
    layers["fundo_mata"] = save_rgba_grid(FUNDO_DIR / "fundo_mata.png", grid_m, pal_set)

    raw_nuv = Image.open(RAW_FILES["fundo_nuvens"])
    op_n, (_, y_min_n, _, y_max_n) = build_raw_mask(raw_nuv)
    nw, nh = raw_nuv.size
    pad_y = int((y_max_n - y_min_n) * 0.12)
    crop_n = (0, max(0, y_min_n - pad_y), nw, min(nh, y_max_n + pad_y))
    grid_n = downsample_chroma_layer(raw_nuv, op_n, crop_n, 320, 84, snap, alpha_thresh=0.52, solid_bottom=False)
    cleanup_parallax(grid_n, wrap_x=True, ground_connected=False)
    layers["fundo_nuvens"] = save_rgba_grid(FUNDO_DIR / "fundo_nuvens.png", grid_n, pal_set)

    raw_fr = Image.open(RAW_FILES["fundo_front"])
    op_f, (_, y_min_f, _, _) = build_raw_mask(raw_fr)
    fw, fh = raw_fr.size
    crop_f = (int(fw * 0.01), max(0, y_min_f - int(fh * 0.03)), int(fw * 0.99), int(fh * 0.88))
    patch_f = downsample_chroma_layer(raw_fr, op_f, crop_f, 320 + 20, 112, snap, alpha_thresh=0.28, solid_bottom=True)
    grid_f = seam_wrap_horizontal(patch_f, 320, 20)
    # Remove qualquer tom arroxeado residual na ponta das plumas de fumaça -> cinza de fuligem da paleta
    for y in range(len(grid_f)):
        for x in range(len(grid_f[0])):
            r, g, b, a = grid_f[y][x]
            if a == 255 and (min(r, b) - g) > 10:
                lum = int(round(0.3 * r + 0.59 * g + 0.11 * b))
                sr, sg, sb = snap((lum, lum, min(255, lum + 4)))
                grid_f[y][x] = (sr, sg, sb, 255)
    cleanup_parallax(grid_f, wrap_x=True, ground_connected=True)
    layers["fundo_front"] = save_rgba_grid(FUNDO_DIR / "fundo_front.png", grid_f, pal_set)

    for k, im in layers.items():
        print(f"OK {k}.png: {im.size}")

    prancha = build_preview_sheet(layers)
    print(f"OK prancha: {prancha}")


if __name__ == "__main__":
    main()
