#!/usr/bin/env python3
"""Pipeline Síntese 5 (72 ppu) — Seção 3 do Cenário (Image-Generator → Tiles 2.5D Toroidais).

Converte as 9 texturas pintadas pelo `image-generator` (5 terrenos base + 4 intermediários)
em 19 tiles 72×72 px (1×1 m @ 72 ppu) matematicamente sem emenda usando **Image Quilting por
Corte de Mínimo Erro (Programação Dinâmica)** — zero blur, zero crossfade lamacento:

  1) Downscale core-median para grade nativa 72 ppu (168×168 ou 192×192)
  2) Quantização estrita na paleta mestre `docs/arte/itens_v2/paleta_itens.gpl` (0 fora)
  3) Costura toroidal sem emenda (DP min-error seam cut em X e Y) para cada tile 72×72
  4) Continuidade entre variações (`base`, `_2`, `_3`): `_2` e `_3` enxertam seus interiores
     únicos dentro da moldura perimetral compartilhada de `base` via DP min-error seam cut!
  5) Limpeza toroidal de órfãos 1-px (elimina chuvisco preservando clusters de pixel art)
  6) Normal map volumétrico OpenGL (`_n.png`, +X dir, +Y cima, +Z câmera) derivado do relevo
     multi-escala de luminância + alinhamento direcional alto-esquerda
  7) Gera pranchas `docs/arte/cenario/sec3/prancha_sec3_chao.png` e `prancha_sec3_transicoes.png`
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TILES_DIR = ROOT / "assets" / "art" / "tiles"
PREVIEW_DIR = ROOT / "docs" / "arte" / "cenario" / "sec3"
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"
RAW_DIR = Path("/home/leonardo/.gemini/antigravity/brain/4334fecb-6a42-4e1c-a9d7-257059462542/scratch/sec3_raw")

N = 72       # 72×72 px = 1×1 m @ 72 ppu
OV = 16      # largura da faixa de sobreposição do corte DP (px)
RING = 10    # moldura compartilhada entre base/_2/_3 para continuidade invisível


def load_palette() -> list[tuple[int, int, int]]:
    cols: list[tuple[int, int, int]] = []
    for line in PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        p = line.strip().split()
        if len(p) >= 3 and p[0].isdigit():
            cols.append((int(p[0]), int(p[1]), int(p[2])))
    return cols


def snap_factory(pal: list[tuple[int, int, int]], forbid_neon: bool = True):
    # Remove neon magenta/cyan/bright-pink acidentais para manter harmonia medieval Síntese 5
    if forbid_neon:
        safe = [
            c for c in pal
            if not (c[0] > 165 and c[2] > 165 and c[1] < 115)
            and not (c[1] > 210 and c[0] < 90 and c[2] < 90)
        ]
    else:
        safe = pal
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


def rgb_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    return 2.0 * (a[0] - b[0]) ** 2 + 4.0 * (a[1] - b[1]) ** 2 + 3.0 * (a[2] - b[2]) ** 2


def downsample_core_median(im: Image.Image, target_w: int, target_h: int, snap) -> list[list[tuple[int, int, int]]]:
    """Reduz a imagem crua do image-generator para a grade nativa 72 ppu preservando nitidez pixel-art."""
    rgb = im.convert("RGB")
    sw, sh = rgb.size
    # Descarta 2% de borda externa para evitar eventual vinheta/borda do gerador
    mx, my = int(sw * 0.02), int(sh * 0.02)
    rgb = rgb.crop((mx, my, sw - mx, sh - my))
    sw, sh = rgb.size
    spx = rgb.load()
    cw = sw / float(target_w)
    ch = sh / float(target_h)
    grid: list[list[tuple[int, int, int]]] = [[(0, 0, 0)] * target_w for _ in range(target_h)]
    for y in range(target_h):
        y0 = max(0, int(y * ch + ch * 0.20))
        y1 = min(sh, max(y0 + 1, int((y + 1) * ch - ch * 0.20)))
        for x in range(target_w):
            x0 = max(0, int(x * cw + cw * 0.20))
            x1 = min(sw, max(x0 + 1, int((x + 1) * cw - cw * 0.20)))
            rs, gs, bs = [], [], []
            for sy in range(y0, y1):
                for sx in range(x0, x1):
                    r, g, b = spx[sx, sy]
                    rs.append(r)
                    gs.append(g)
                    bs.append(b)
            rs.sort()
            gs.sort()
            bs.sort()
            m = len(rs) // 2
            grid[y][x] = snap((rs[m], gs[m], bs[m]))
    return grid


def dp_vertical_seam(err: list[list[float]]) -> list[int]:
    """Caminho de custo mínimo de topo (y=0) à base (y=H-1) dentro de uma faixa H×W."""
    h = len(err)
    w = len(err[0])
    dp = [[0.0] * w for _ in range(h)]
    back = [[0] * w for _ in range(h)]
    for x in range(w):
        dp[0][x] = err[0][x]
    for y in range(1, h):
        for x in range(w):
            best_x = x
            best_v = dp[y - 1][x]
            if x > 0 and dp[y - 1][x - 1] < best_v:
                best_v = dp[y - 1][x - 1]
                best_x = x - 1
            if x + 1 < w and dp[y - 1][x + 1] < best_v:
                best_v = dp[y - 1][x + 1]
                best_x = x + 1
            dp[y][x] = err[y][x] + best_v
            back[y][x] = best_x
    seam = [0] * h
    cx = min(range(w), key=lambda x: dp[h - 1][x])
    for y in range(h - 1, -1, -1):
        seam[y] = cx
        cx = back[y][cx]
    return seam


def dp_horizontal_seam(err: list[list[float]]) -> list[int]:
    """Caminho de custo mínimo da esquerda (x=0) à direita (x=W-1) dentro de uma faixa H×W."""
    h = len(err)
    w = len(err[0])
    # Transpõe, resolve vertical, retorna y(x)
    t_err = [[err[y][x] for y in range(h)] for x in range(w)]
    return dp_vertical_seam(t_err)


def make_toroidal_tile(patch: list[list[tuple[int, int, int]]], n: int = N, ov: int = OV) -> list[list[tuple[int, int, int]]]:
    """Transforma um recorte (n+ov)×(n+ov) em tile n×n 100% toroidal via corte DP de mínimo erro."""
    ph, pw = len(patch), len(patch[0])
    assert ph >= n + ov and pw >= n + ov

    # 1) Costura horizontal (wrap X): sobrepõe colunas [0..ov-1] (borda esq) com [n..n+ov-1] (borda dir)
    # Resultado: (n+ov) × n contínuo em X
    err_x = [[rgb_dist(patch[y][x], patch[y][n + x]) for x in range(ov)] for y in range(n + ov)]
    seam_x = dp_vertical_seam(err_x)
    strip_x: list[list[tuple[int, int, int]]] = [[(0, 0, 0)] * n for _ in range(n + ov)]
    for y in range(n + ov):
        sx = seam_x[y]
        for x in range(n):
            if x < sx:
                strip_x[y][x] = patch[y][n + x]
            else:
                strip_x[y][x] = patch[y][x]

    # 2) Costura vertical (wrap Y): sobrepõe linhas [0..ov-1] com [n..n+ov-1]
    err_y = [[rgb_dist(strip_x[y][x], strip_x[n + y][x]) for x in range(n)] for y in range(ov)]
    seam_y = dp_horizontal_seam(err_y)
    tile: list[list[tuple[int, int, int]]] = [[(0, 0, 0)] * n for _ in range(n)]
    for y in range(n):
        for x in range(n):
            sy = seam_y[x]
            if y < sy:
                tile[y][x] = strip_x[n + y][x]
            else:
                tile[y][x] = strip_x[y][x]
    return tile


def graft_variant_into_perimeter(
    base_tile: list[list[tuple[int, int, int]]],
    cand_tile: list[list[tuple[int, int, int]]],
    ring: int = RING,
    band: int = 8,
) -> list[list[tuple[int, int, int]]]:
    """Enxerta o miolo único de `cand_tile` dentro do perímetro externo de `base_tile` usando
    4 cortes DP de mínimo erro (N/S/O/L), garantindo continuidade 100% invisível entre base/_2/_3!"""
    n = len(base_tile)
    out = [row[:] for row in base_tile]

    # Define 4 faixas de transição onde a costura DP escolhe o melhor caminho entre base e cand
    # Esquerda: x in [ring - band//2 .. ring + band//2]
    x_l0, x_l1 = ring - band // 2, ring + band // 2
    x_r0, x_r1 = n - ring - band // 2, n - ring + band // 2
    y_t0, y_t1 = ring - band // 2, ring + band // 2
    y_b0, y_b1 = n - ring - band // 2, n - ring + band // 2

    seam_l = dp_vertical_seam([[rgb_dist(base_tile[y][x], cand_tile[y][x]) for x in range(x_l0, x_l1)] for y in range(n)])
    seam_r = dp_vertical_seam([[rgb_dist(base_tile[y][x], cand_tile[y][x]) for x in range(x_r0, x_r1)] for y in range(n)])
    seam_t = dp_horizontal_seam([[rgb_dist(base_tile[y][x], cand_tile[y][x]) for x in range(n)] for y in range(y_t0, y_t1)])
    seam_b = dp_horizontal_seam([[rgb_dist(base_tile[y][x], cand_tile[y][x]) for x in range(n)] for y in range(y_b0, y_b1)])

    for y in range(n):
        xl = x_l0 + seam_l[y]
        xr = x_r0 + seam_r[y]
        for x in range(n):
            yt = y_t0 + seam_t[x]
            yb = y_b0 + seam_b[x]
            if xl <= x < xr and yt <= y < yb:
                out[y][x] = cand_tile[y][x]
    return out


def cleanup_orphans_toroidal(rgb: list[list[tuple[int, int, int]]]) -> None:
    """Elimina pixels 1-px totalmente isolados (0 vizinhos 4-conexos iguais) para evitar chuvisco."""
    n = len(rgb)
    copy = [row[:] for row in rgb]
    for y in range(n):
        ym, yp = (y - 1) % n, (y + 1) % n
        for x in range(n):
            xm, xp = (x - 1) % n, (x + 1) % n
            c = copy[y][x]
            nbrs = [copy[ym][x], copy[yp][x], copy[y][xm], copy[y][xp]]
            if c not in nbrs:
                rgb[y][x] = max(set(nbrs), key=nbrs.count)


def build_normal_map(rgb: list[list[tuple[int, int, int]]], strength: float = 3.6) -> Image.Image:
    """Deriva normal map OpenGL (+X dir, +Y cima, +Z câmera) a partir do relevo pintado (toroidal)."""
    n = len(rgb)
    # 1) Luminância perceptual em [0, 1]
    lum = [[(0.2126 * rgb[y][x][0] + 0.7152 * rgb[y][x][1] + 0.0722 * rgb[y][x][2]) / 255.0 for x in range(n)] for y in range(n)]
    # 2) Suavização leve toroidal (kernel 3×3 gaussiano) combinada com detalhe 1:1 para relevo sedoso 2.5D
    smooth = [[0.0] * n for _ in range(n)]
    for y in range(n):
        ym, yp = (y - 1) % n, (y + 1) % n
        for x in range(n):
            xm, xp = (x - 1) % n, (x + 1) % n
            blur = (
                lum[ym][xm] + 2.0 * lum[ym][x] + lum[ym][xp]
                + 2.0 * lum[y][xm] + 4.0 * lum[y][x] + 2.0 * lum[y][xp]
                + lum[yp][xm] + 2.0 * lum[yp][x] + lum[yp][xp]
            ) / 16.0
            smooth[y][x] = lum[y][x] * 0.45 + blur * 0.55

    nm = Image.new("RGBA", (n, n))
    npx = nm.load()
    for y in range(n):
        ym, yp = (y - 1) % n, (y + 1) % n
        for x in range(n):
            xm, xp = (x - 1) % n, (x + 1) % n
            dx = (
                (smooth[ym][xp] + 2.0 * smooth[y][xp] + smooth[yp][xp])
                - (smooth[ym][xm] + 2.0 * smooth[y][xm] + smooth[yp][xm])
            ) * 0.25 * strength
            dy = (
                (smooth[yp][xm] + 2.0 * smooth[yp][x] + smooth[yp][xp])
                - (smooth[ym][xm] + 2.0 * smooth[ym][x] + smooth[ym][xp])
            ) * 0.25 * strength
            nx, ny, nz = -dx, dy, 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                int(max(0, min(255, round((nx / ln * 0.5 + 0.5) * 255)))),
                int(max(0, min(255, round((ny / ln * 0.5 + 0.5) * 255)))),
                int(max(0, min(255, round((nz / ln * 0.5 + 0.5) * 255)))),
                255,
            )
    return nm


def save_tile_grid(name: str, grid: list[list[tuple[int, int, int]]], strength: float, pal_set: set[tuple[int, int, int]]) -> Path:
    cleanup_orphans_toroidal(grid)
    n = len(grid)
    im = Image.new("RGBA", (n, n))
    px = im.load()
    for y in range(n):
        for x in range(n):
            r, g, b = grid[y][x]
            assert (r, g, b) in pal_set
            px[x, y] = (r, g, b, 255)
    nm = build_normal_map(grid, strength=strength)
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    out = TILES_DIR / f"{name}.png"
    im.save(out)
    nm.save(TILES_DIR / f"{name}_n.png")
    return out


def crop_grid(grid: list[list[tuple[int, int, int]]], x0: int, y0: int, size: int) -> list[list[tuple[int, int, int]]]:
    return [grid[y0 + dy][x0 : x0 + size] for dy in range(size)]


# Escala nativa de downscale (px da imagem crua inteira) para calibrar o tamanho físico real dos detalhes @ 72 ppu:
# ex.: 168×168 = ~2.3×2.3 metros dentro do quadrado do gerador -> permite recortar 3 variações distintas (88×88)!
BASE_SPECS: dict[str, tuple[int, float, int]] = {
    # nome -> (src_sz, normal_strength, overlap_px)
    "grama":    (168, 3.6, 16),
    "floresta": (168, 3.8, 16),
    "trilha":   (196, 3.4, 16),
    "pedra":    (144, 4.4, 10),
    "agua":     (168, 3.0, 16),
}

TRANS_SPECS: dict[str, tuple[int, float, int]] = {
    "trans_margem_agua":  (128, 3.8, 14),
    "trans_borda_pedra":  (144, 4.2, 12),
    "trans_borda_trilha": (144, 3.5, 14),
    "trans_borda_grama":  (144, 3.6, 14),
}


def main() -> None:
    pal = load_palette()
    pal_set = set(pal)
    snap = snap_factory(pal)

    for name, (src_sz, strength, ov) in BASE_SPECS.items():
        raw = RAW_DIR / f"{name}_raw.png"
        if not raw.exists():
            raw = RAW_DIR / f"{name}_raw.jpg"
        if not raw.exists():
            print(f"SKIP {name} (faltando em {RAW_DIR})")
            continue
        im = Image.open(raw)
        big = downsample_core_median(im, src_sz, src_sz, snap)
        crop_sz = N + ov
        max_off = max(0, src_sz - crop_sz)
        p1 = crop_grid(big, 0, 0, crop_sz)
        p2 = crop_grid(big, max_off, max_off // 3, crop_sz)
        p3 = crop_grid(big, max_off // 3, max_off, crop_sz)

        t1 = make_toroidal_tile(p1, N, ov)
        t2_raw = make_toroidal_tile(p2, N, ov)
        t3_raw = make_toroidal_tile(p3, N, ov)
        t2 = graft_variant_into_perimeter(t1, t2_raw)
        t3 = graft_variant_into_perimeter(t1, t3_raw)

        for suf, tile in (("", t1), ("_2", t2), ("_3", t3)):
            p = save_tile_grid(f"{name}{suf}", tile, strength, pal_set)
            print(f"OK {p.relative_to(ROOT)}  {N}x{N}  72 ppu (image-generator + DP seam)")

    for name, (src_sz, strength, ov) in TRANS_SPECS.items():
        raw = RAW_DIR / f"{name}_raw.png"
        if not raw.exists():
            raw = RAW_DIR / f"{name}_raw.jpg"
        if not raw.exists():
            print(f"SKIP {name} (faltando em {RAW_DIR})")
            continue
        im = Image.open(raw)
        big = downsample_core_median(im, src_sz, src_sz, snap)
        crop_sz = N + ov
        off = max(0, (src_sz - crop_sz) // 2)
        t = make_toroidal_tile(crop_grid(big, off, off, crop_sz), N, ov)
        p = save_tile_grid(name, t, strength, pal_set)
        print(f"OK {p.relative_to(ROOT)}  {N}x{N}  72 ppu (transição image-generator + DP seam)")

    _run_previews()


def build_validation_sheet() -> Path:
    """Prancha 4×4 misturando base/_2/_3 para cada tipo + Mestre de Classes e Estaca (72 ppu)."""
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    types = ["grama", "floresta", "trilha", "pedra", "agua"]
    cell = N
    grid_n = 4
    patch = cell * grid_n
    pad = 18
    W = len(types) * (patch + pad) + pad
    H = patch + 2 * pad + 64
    board = Image.new("RGBA", (W, H), (26, 22, 19, 255))
    draw = ImageDraw.Draw(board)
    pattern = [[1, 2, 1, 3], [3, 1, 2, 1], [2, 3, 1, 2], [1, 2, 3, 1]]
    ref_path = ROOT / "assets" / "art" / "personagens" / "mestre_de_classes.png"
    ref_im = Image.open(ref_path).convert("RGBA") if ref_path.exists() else None
    stake_path = ROOT / "assets" / "art" / "props" / "marca_estaca.png"
    stake_im = Image.open(stake_path).convert("RGBA") if stake_path.exists() else None

    for idx, tname in enumerate(types):
        ox = pad + idx * (patch + pad)
        oy = pad + 26
        imgs = {
            1: Image.open(TILES_DIR / f"{tname}.png").convert("RGBA"),
            2: Image.open(TILES_DIR / f"{tname}_2.png").convert("RGBA"),
            3: Image.open(TILES_DIR / f"{tname}_3.png").convert("RGBA"),
        }
        for gy in range(grid_n):
            for gx in range(grid_n):
                board.paste(imgs[pattern[gy][gx]], (ox + gx * cell, oy + gy * cell))
        draw.rectangle([ox - 1, oy - 1, ox + patch, oy + patch], outline=(78, 70, 58, 255), width=1)
        if ref_im and tname in ("grama", "pedra"):
            board.alpha_composite(ref_im, (ox + patch // 2 - ref_im.width // 2, oy + patch // 2 - 108))
        if stake_im and tname in ("floresta", "trilha"):
            board.alpha_composite(stake_im, (ox + patch // 2 - stake_im.width // 2, oy + patch // 2 - 58))

    out = PREVIEW_DIR / "prancha_sec3_chao.png"
    board.save(out)
    return out


def build_transition_diorama() -> Path:
    """Diorama 2.5D com camadas físicas reais (Pedra > Grama > Trilha > Floresta > Água):
    máscara binária guiada pelo material + face Sul 3/4 + catch-light + sombra projetada."""
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    # 0=agua, 1=floresta, 2=trilha, 3=grama, 4=pedra
    grid = [
        [4, 4, 2, 3, 3, 1, 1, 3, 3, 0, 0, 0],
        [4, 4, 2, 2, 3, 1, 1, 3, 0, 0, 0, 0],
        [4, 2, 2, 3, 3, 3, 1, 3, 3, 0, 0, 0],
        [2, 2, 3, 3, 3, 3, 3, 3, 0, 0, 0, 0],
        [3, 2, 2, 3, 1, 1, 3, 0, 0, 0, 3, 3],
        [3, 3, 2, 3, 1, 1, 3, 3, 0, 0, 3, 1],
    ]
    gh, gw = len(grid), len(grid[0])
    W, H = gw * N, gh * N
    tex_names = {0: "agua", 1: "floresta", 2: "trilha", 3: "grama", 4: "pedra"}
    trans_names = {
        1: "trans_margem_agua",
        2: "trans_borda_trilha",
        3: "trans_borda_grama",
        4: "trans_borda_pedra",
    }
    tiles_px: dict[tuple[int, int], object] = {}
    for k, tn in tex_names.items():
        for v in (1, 2, 3):
            suf = "" if v == 1 else f"_{v}"
            tiles_px[(k, v)] = Image.open(TILES_DIR / f"{tn}{suf}.png").convert("RGB").load()
    trans_px: dict[str, object] = {
        nm: Image.open(TILES_DIR / f"{nm}.png").convert("RGB").load()
        for nm in ("trans_margem_agua", "trans_borda_pedra", "trans_borda_trilha", "trans_borda_grama")
    }

    def g_at(gx: int, gy: int) -> int:
        return grid[max(0, min(gh - 1, gy))][max(0, min(gw - 1, gx))]

    def var_at(gx: int, gy: int) -> int:
        return ((gx * 7 + gy * 13) % 3) + 1

    def contour_noise(wx: float, wy: float) -> float:
        w1 = math.sin(wx * 5.2 + wy * 2.1) * 0.5 + 0.5
        w2 = math.cos(wy * 5.8 - wx * 2.7) * 0.5 + 0.5
        w3 = math.sin((wx + wy) * 9.5) * 0.5 + 0.5
        return w1 * 0.45 + w2 * 0.35 + w3 * 0.20

    def lum(c: tuple[int, int, int]) -> float:
        return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0

    def mul_rgb(c: tuple[int, int, int], f: float) -> tuple[int, int, int]:
        return (
            max(0, min(255, int(round(c[0] * f)))),
            max(0, min(255, int(round(c[1] * f)))),
            max(0, min(255, int(round(c[2] * f)))),
        )

    def cast_shadow_rgb(c: tuple[int, int, int], strength: float = 0.68) -> tuple[int, int, int]:
        avg = (c[0] + c[1] + c[2]) / 3.0
        r = (c[0] * 0.85 + avg * 0.15) * strength
        g = (c[1] * 0.85 + avg * 0.15) * (strength * 0.98)
        b = (c[2] * 0.85 + avg * 0.15) * (strength * 1.05)
        return (max(0, min(255, int(round(r)))), max(0, min(255, int(round(g)))), max(0, min(255, int(round(b)))))

    def mix_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
        t = max(0.0, min(1.0, t))
        return (
            int(round(a[0] * (1.0 - t) + b[0] * t)),
            int(round(a[1] * (1.0 - t) + b[1] * t)),
            int(round(a[2] * (1.0 - t) + b[2] * t)),
        )

    out = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    opx = out.load()

    # Passo 0: Água com faixa rasa + espuma junto à margem
    for py in range(H):
        wy = py / float(N)
        gy = py // N
        for px in range(W):
            wx = px / float(N)
            gx = px // N
            c = tiles_px[(0, var_at(gx, gy))][px % N, py % N]
            min_land = 9.0
            for oy in (-1, 0, 1):
                for ox in (-1, 0, 1):
                    if g_at(gx + ox, gy + oy) > 0:
                        cx = max(gx + ox, min(gx + ox + 1.0, wx))
                        cy = max(gy + oy, min(gy + oy + 1.0, wy))
                        d = math.hypot(wx - cx, wy - cy)
                        if d < min_land:
                            min_land = d
            cn = contour_noise(wx, wy)
            d_eff = min_land + (cn - 0.5) * 0.14
            if d_eff < 0.36:
                shallow = max(0.0, 1.0 - d_eff / 0.36)
                c = mix_rgb(c, (111, 138, 166), shallow * 0.44)
                if 0.16 < d_eff < 0.23 and cn > 0.38:
                    c = (168, 180, 188)
            opx[px, py] = (*c, 255)

    extend = 0.26
    for prio in (1, 2, 3, 4):
        layer_mask = [[0] * W for _ in range(H)]
        layer_col: list[list[tuple[int, int, int] | None]] = [[None] * W for _ in range(H)]
        layer_is_water_edge = [[False] * W for _ in range(H)]

        for py in range(H):
            wy = py / float(N)
            gy = py // N
            for px in range(W):
                wx = px / float(N)
                gx = px // N
                own = g_at(gx, gy)
                if own > prio:
                    continue
                if own == prio:
                    cn = contour_noise(wx, wy)
                    min_low = 9.0
                    low_kind = -1
                    for oy in (-1, 0, 1):
                        for ox in (-1, 0, 1):
                            if ox == 0 and oy == 0:
                                continue
                            ng = g_at(gx + ox, gy + oy)
                            if ng < prio:
                                cx = max(gx + ox, min(gx + ox + 1.0, wx))
                                cy = max(gy + oy, min(gy + oy + 1.0, wy))
                                d = math.hypot(wx - cx, wy - cy)
                                if d < min_low:
                                    min_low = d
                                    low_kind = ng
                    base_c = tiles_px[(prio, var_at(gx, gy))][px % N, py % N]
                    band_in = 0.16 + (cn - 0.5) * 0.14
                    if low_kind >= 0 and min_low < band_in:
                        if low_kind == 0:
                            t_key = "trans_margem_agua"
                            layer_is_water_edge[py][px] = True
                        elif prio == 3 and low_kind == 2:
                            t_key = ""
                        else:
                            t_key = trans_names[prio]
                        col = trans_px[t_key][px % N, py % N] if t_key else base_c
                        layer_mask[py][px] = 1
                        layer_col[py][px] = col
                    else:
                        layer_mask[py][px] = 1
                        layer_col[py][px] = base_c
                else:
                    min_hi = 9.0
                    is_south_overhang = False
                    is_north_overhang = False
                    for oy in (-1, 0, 1):
                        for ox in (-1, 0, 1):
                            if g_at(gx + ox, gy + oy) == prio:
                                if ox != 0 and oy != 0:
                                    if g_at(gx + ox, gy) != prio and g_at(gx, gy + oy) != prio:
                                        continue
                                cx = max(gx + ox, min(gx + ox + 1.0, wx))
                                cy = max(gy + oy, min(gy + oy + 1.0, wy))
                                d = math.hypot(wx - cx, wy - cy)
                                if d < min_hi:
                                    min_hi = d
                                    is_south_overhang = (oy == -1)
                                    is_north_overhang = (oy == 1)
                    dir_boost = (1.24 if own == 0 else 1.12) if is_south_overhang else (0.78 if is_north_overhang else 0.94)
                    if min_hi <= extend * dir_boost:
                        cn = contour_noise(wx, wy)
                        if own == 0:
                            cand = trans_px["trans_margem_agua"][px % N, py % N]
                            layer_is_water_edge[py][px] = True
                        elif prio == 4:
                            cand = tiles_px[(4, var_at(gx, gy))][px % N, py % N]
                        elif prio == 3 and own == 2:
                            cand = tiles_px[(3, var_at(gx, gy))][px % N, py % N]
                        else:
                            cand = trans_px[trans_names[prio]][px % N, py % N]
                        mat_h = lum(cand)
                        eff_ext = extend * dir_boost
                        if prio == 4 and own != 0:
                            limit = eff_ext * (0.28 + 0.36 * cn + 0.52 * max(0.0, min(1.0, (mat_h - 0.25) / 0.38)))
                        elif prio == 3:
                            tuft_w = math.sin(wx * 26.0 + wy * 7.0) * 0.5 + 0.5
                            limit = eff_ext * (0.34 + 0.40 * cn + 0.28 * tuft_w * (0.4 + mat_h))
                        else:
                            limit = eff_ext * (0.40 + 0.44 * cn + 0.20 * mat_h)
                        if min_hi <= limit:
                            layer_mask[py][px] = 1
                            if is_south_overhang and own == 0 and min_hi > limit * 0.46:
                                cand = mul_rgb(cand, 0.78)
                            layer_col[py][px] = cand

        shadow_off = 5 if prio == 4 else 4
        for py in range(H):
            for px in range(W):
                if layer_mask[py][px] == 0:
                    hit_s = False
                    for step in range(1, shadow_off + 1):
                        sx, sy = px - step, py - step
                        if sx >= 0 and sy >= 0 and layer_mask[sy][sx] == 1:
                            hit_s = True
                            break
                    if not hit_s:
                        for step in range(1, 3):
                            sy = py - step
                            if sy >= 0 and layer_mask[sy][px] == 1:
                                hit_s = True
                                break
                    if hit_s:
                        cur = opx[px, py][:3]
                        opx[px, py] = (*cast_shadow_rgb(cur, 0.64 if g_at(px // N, py // N) == 0 else 0.72), 255)

        for py in range(H):
            for px in range(W):
                if layer_mask[py][px] == 1 and layer_col[py][px] is not None:
                    c = layer_col[py][px]
                    empty_se = (px + 1 < W and layer_mask[py][px + 1] == 0) or (py + 1 < H and layer_mask[py + 1][px] == 0)
                    empty_se2 = (px + 2 < W and layer_mask[py][px + 2] == 0) or (py + 2 < H and layer_mask[py + 2][px] == 0)
                    empty_nw = (px > 0 and layer_mask[py][px - 1] == 0) or (py > 0 and layer_mask[py - 1][px] == 0)
                    if empty_nw:
                        c = mul_rgb(c, 1.18)
                    elif empty_se:
                        c = mul_rgb(c, 0.72 if layer_is_water_edge[py][px] else 0.80)
                    elif empty_se2:
                        c = mul_rgb(c, 1.12)
                    opx[px, py] = (*c, 255)

    ref = ROOT / "assets/art/personagens/mestre_de_classes.png"
    if ref.exists():
        out.alpha_composite(Image.open(ref).convert("RGBA"), (145, 76))
    est = ROOT / "assets/art/props/marca_estaca.png"
    if est.exists():
        out.alpha_composite(Image.open(est).convert("RGBA"), (430, 165))
    car = ROOT / "assets/art/props/marca_carroca.png"
    if car.exists():
        out.alpha_composite(Image.open(car).convert("RGBA"), (250, 235))

    p_out = PREVIEW_DIR / "prancha_sec3_transicoes.png"
    out.save(p_out)
    return p_out


def _run_previews() -> None:
    prev1 = build_validation_sheet()
    prev2 = build_transition_diorama()
    print("Pranchas:", prev1.relative_to(ROOT), "|", prev2.relative_to(ROOT))


if __name__ == "__main__":
    main()
