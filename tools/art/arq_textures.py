#!/usr/bin/env python3
"""Gerador das 10 texturas 3D triplanar Síntese 5 (144×144 = 2×2 tiles @ 72 ppu).

Todas as texturas repetem sem emenda nas 4 bordas, usam 100% cores de
`docs/arte/itens_v2/paleta_itens.gpl`, alfa binário (255) e geram normal map
OpenGL `_n.png` (Y+ para cima) derivado do campo de altura real.

Saída de produção/revisão: `docs/arte/arquitetura/via_a/texturas/`.
"""
from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"
OUT_DIR = ROOT / "docs" / "arte" / "arquitetura" / "via_a" / "texturas"

SIZE = 144  # 2×2 unidades de mundo a 72 ppu


def _hex(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# Rampas verificadas 100% em docs/arte/itens_v2/paleta_itens.gpl (do mais claro ao mais escuro)
RAMPS: dict[str, list[tuple[int, int, int]]] = {
    "pedra_lavrada": [_hex(c) for c in ["#d0ccc0", "#b8b4a8", "#a09c90", "#8a867b", "#747066", "#615b4f", "#4e4b46", "#373a37"]],
    "pedra_seca":    [_hex(c) for c in ["#aaa498", "#968f7c", "#857e6c", "#6c675e", "#58534f", "#4b4643", "#3c302f", "#2a2725"]],
    "reboco":        [_hex(c) for c in ["#efe4c8", "#ded0b0", "#cdbd98", "#baa984", "#a89670", "#918060", "#7a6a50", "#5e513e"]],
    "madeira":       [_hex(c) for c in ["#b07a44", "#8a5a30", "#744a28", "#5e3a20", "#4f2e1c", "#40261a", "#36201a", "#221910"]],
    "telha":         [_hex(c) for c in ["#c45a41", "#b04a36", "#973d2f", "#7e3028", "#692824", "#542020", "#42201c", "#2a1e13"]],
    "ardosia":       [_hex(c) for c in ["#5e6a7e", "#4f536a", "#444e60", "#394253", "#2f3746", "#272d3a", "#1f242f", "#1c1c24"]],
    "ferro":         [_hex(c) for c in ["#9a9c98", "#838682", "#6d706c", "#5b5e5a", "#4a4c49", "#373a37", "#2e302e", "#221f1e"]],
    "pinho_ind":     [_hex(c) for c in ["#424e2f", "#363f2a", "#345a2a", "#2c4c25", "#243e20", "#1f242f", "#1a1a1e"]],
    "lona":          [_hex(c) for c in ["#bfb69e", "#ada38a", "#a8977b", "#857e6c", "#736c5d", "#615b4f", "#514c43", "#423e37"]],
    "latao":         [_hex(c) for c in ["#f0d890", "#d8bc7c", "#c0a364", "#a98a4c", "#8f753d", "#76602f", "#614e27", "#4c3d20"]],
    "vidro":         [_hex(c) for c in ["#c8d1d6", "#9ac8e8", "#72a1c8", "#4a7aa8", "#3c628e", "#2e4a74", "#263c5f", "#1e2e4a"]],
    "musgo":         [_hex(c) for c in ["#7d904f", "#6c8044", "#5d6f3c", "#4e5e34", "#363f2a"]],
    "tinta_verm":    [_hex(c) for c in ["#bc785c", "#a85a44", "#874232", "#74382c", "#622f26", "#522721", "#42201c", "#2a1e16"]],
}


def verify_ramps() -> None:
    pal: set[tuple[int, int, int]] = set()
    for line in PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        p = line.strip().split()
        if len(p) >= 3 and p[0].isdigit():
            pal.add((int(p[0]), int(p[1]), int(p[2])))
    bad = [(k, c) for k, cols in RAMPS.items() for c in cols if c not in pal]
    if bad:
        raise ValueError(f"Cores fora de paleta_itens.gpl: {bad}")


def _pnoise(n: int, octaves: list[tuple[int, float]], seed: int) -> list[list[float]]:
    """Ruído periódico suave (bilinear sobre grade periódica), sem numpy."""
    rng = random.Random(seed)
    out = [[0.0] * n for _ in range(n)]
    total_w = sum(w for _, w in octaves)
    for freq, weight in octaves:
        grid = [[rng.random() for _ in range(freq)] for _ in range(freq)]
        for y in range(n):
            fy = (y * freq) / n
            y0 = int(fy) % freq
            y1 = (y0 + 1) % freq
            ty = fy - int(fy)
            sy = ty * ty * (3.0 - 2.0 * ty)
            row = out[y]
            g0, g1 = grid[y0], grid[y1]
            for x in range(n):
                fx = (x * freq) / n
                x0 = int(fx) % freq
                x1 = (x0 + 1) % freq
                tx = fx - int(fx)
                sx = tx * tx * (3.0 - 2.0 * tx)
                v0 = g0[x0] * (1.0 - sx) + g0[x1] * sx
                v1 = g1[x0] * (1.0 - sx) + g1[x1] * sx
                row[x] += (v0 * (1.0 - sy) + v1 * sy) * weight
    inv = 1.0 / max(total_w, 1e-8)
    return [[v * inv for v in row] for row in out]


def _pick(ramp: str, val: float) -> tuple[int, int, int]:
    """val in [0, 1] (1 = mais claro, 0 = mais escuro)."""
    cols = RAMPS[ramp]
    v = max(0.0, min(1.0, val))
    idx = int(round((1.0 - v) * (len(cols) - 1)))
    return cols[max(0, min(len(cols) - 1, idx))]


def _save_tex(name: str, rgb: list[list[tuple[int, int, int]]], alt: list[list[float]], strength: float = 3.2) -> None:
    n = len(rgb)
    im = Image.new("RGBA", (n, n))
    px = im.load()
    nrm = Image.new("RGBA", (n, n))
    npx = nrm.load()
    for y in range(n):
        ym = (y - 1) % n
        yp = (y + 1) % n
        for x in range(n):
            r, g, b = rgb[y][x]
            px[x, y] = (r, g, b, 255)
            xm = (x - 1) % n
            xp = (x + 1) % n
            dx = (alt[y][xp] - alt[y][xm]) * strength
            dy = (alt[yp][x] - alt[ym][x]) * strength
            nx, ny, nz = -dx, dy, 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                int(max(0, min(255, round((nx / ln * 0.5 + 0.5) * 255)))),
                int(max(0, min(255, round((ny / ln * 0.5 + 0.5) * 255)))),
                int(max(0, min(255, round((nz / ln * 0.5 + 0.5) * 255)))),
                255,
            )
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    im.save(OUT_DIR / f"{name}.png")
    nrm.save(OUT_DIR / f"{name}_n.png")


def tex_pedra_lavrada(seed: int = 101) -> None:
    """Cantaria imperial alinhada (blocos 36×18 px com bisel limpo e grão sutil)."""
    n = SIZE
    rng = random.Random(seed)
    n1 = _pnoise(n, [(6, 0.5), (18, 0.35), (36, 0.15)], seed)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    bw, bh = 36, 18
    tones = {(r, c): rng.uniform(-0.08, 0.08) for r in range(n // bh) for c in range(n // bw)}
    for y in range(n):
        row = y // bh
        ly = y % bh
        shift = (row % 2) * (bw // 2)
        for x in range(n):
            sx = (x + shift) % n
            col = sx // bw
            lx = sx % bw
            mortar = ly == 0 or lx == 0
            bevel_top = ly == 1 or lx == 1
            bevel_bot = ly == bh - 1 or lx == bw - 1
            if mortar:
                v = 0.08
                h = -0.55
            else:
                v = 0.52 + tones[(row, col)] + (n1[y][x] - 0.5) * 0.18
                h = 0.35 + (n1[y][x] - 0.5) * 0.12
                if bevel_top:
                    v += 0.14
                    h -= 0.12
                elif bevel_bot:
                    v -= 0.14
                    h -= 0.18
            rgb[y][x] = _pick("pedra_lavrada", v)
            alt[y][x] = h
    _save_tex("pedra_lavrada", rgb, alt, strength=3.0)


def tex_pedra_seca(seed: int = 102) -> None:
    """Pedra seca do Povo: fiadas irregulares, blocos arredondados, rejunte fundo e musgo."""
    n = SIZE
    rng = random.Random(seed)
    pts: list[tuple[float, float, float]] = []
    y = 0.0
    while y < n:
        rh = rng.uniform(13.0, 20.0)
        x = rng.uniform(0.0, 8.0)
        while x < n:
            rw = rng.uniform(18.0, 30.0)
            pts.append(((x + rw * 0.5) % n, (y + rh * 0.5) % n, rng.uniform(-0.11, 0.11)))
            x += rw
        y += rh
    n1 = _pnoise(n, [(8, 0.55), (24, 0.45)], seed)
    moss_n = _pnoise(n, [(4, 0.6), (12, 0.4)], seed + 7)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for py in range(n):
        for px in range(n):
            d1 = 1e9
            d2 = 1e9
            bt = 0.0
            for cx, cy, ct in pts:
                dx = abs(px + 0.5 - cx)
                dx = min(dx, n - dx) * 0.72
                dy = abs(py + 0.5 - cy)
                dy = min(dy, n - dy) * 1.18
                d = math.hypot(dx, dy)
                if d < d1:
                    d2 = d1
                    d1 = d
                    bt = ct
                elif d < d2:
                    d2 = d
            edge = d2 - d1
            if edge < 1.35:
                rgb[py][px] = _pick("pedra_seca", 0.05)
                alt[py][px] = -0.55
            else:
                dome = min(1.0, (edge - 1.35) / 4.2)
                v = 0.48 + bt + dome * 0.20 + (n1[py][px] - 0.5) * 0.22
                alt[py][px] = dome * 0.55 + (n1[py][px] - 0.5) * 0.16
                if edge < 2.8 and moss_n[py][px] > 0.72:
                    rgb[py][px] = _pick("musgo", 0.35 + dome * 0.35)
                else:
                    rgb[py][px] = _pick("pedra_seca", v)
    _save_tex("pedra_seca", rgb, alt, strength=3.4)


def tex_reboco_s5(seed: int = 103) -> None:
    """Reboco caiado Síntese 5 com desgaste quente, trincas finas e 2 manchas de tijolo."""
    n = SIZE
    rng = random.Random(seed)
    n1 = _pnoise(n, [(4, 0.45), (12, 0.35), (24, 0.20)], seed)
    stains = _pnoise(n, [(3, 0.6), (6, 0.4)], seed + 3)
    patch = _pnoise(n, [(3, 0.5), (9, 0.5)], seed + 9)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    # 2 manchas intencionais de tijolo exposto (2–3 fiadas cada) com borda de reboco lascado
    brick_centers = [(34, 42, 16, 11), (104, 102, 14, 10)]
    for y in range(n):
        for x in range(n):
            in_patch = False
            near_patch = False
            for bx, by, rx, ry in brick_centers:
                dx = min(abs(x - bx), n - abs(x - bx)) / float(rx)
                dy = min(abs(y - by), n - abs(y - by)) / float(ry)
                d = math.hypot(dx, dy) + (n1[y][x] - 0.5) * 0.42
                if d < 0.85:
                    in_patch = True
                    break
                elif d < 1.02:
                    near_patch = True
            if in_patch:
                fiada = y // 7
                junta = (y % 7 == 0) or ((x + (fiada % 2) * 8) % 16 == 0)
                if junta:
                    rgb[y][x] = _pick("reboco", 0.10)
                    alt[y][x] = -0.45
                else:
                    bid = (fiada * 17 + ((x + (fiada % 2) * 8) // 16) * 31) % 7
                    rgb[y][x] = _pick("tinta_verm", 0.40 + (bid / 7.0) * 0.24)
                    alt[y][x] = -0.18
            else:
                v = 0.72 + (n1[y][x] - 0.5) * 0.28 - (0.14 if stains[y][x] > 0.66 else 0.0)
                if near_patch:
                    v -= 0.16
                rgb[y][x] = _pick("reboco", v)
                alt[y][x] = (0.08 if near_patch else 0.24) + (n1[y][x] - 0.5) * 0.14
    # Trincas orgânicas
    for _ in range(3):
        cx, cy = rng.randrange(n), rng.randrange(n)
        for _ in range(rng.randint(16, 28)):
            rgb[cy % n][cx % n] = _pick("reboco", 0.16)
            alt[cy % n][cx % n] = -0.25
            cx += rng.choice([-1, 0, 1])
            cy += 1
    _save_tex("reboco_s5", rgb, alt, strength=2.6)


def tex_madeira_s5(seed: int = 104) -> None:
    """Tábuas verticais de 18 px (8 por 144 px), veio, nós e pregos de ferro."""
    n = SIZE
    rng = random.Random(seed)
    pw = 18
    n_planks = n // pw
    offsets = [rng.uniform(0, n) for _ in range(n_planks)]
    tones = [rng.uniform(-0.09, 0.09) for _ in range(n_planks)]
    knots = [(rng.uniform(0, n), rng.uniform(0, n)) for _ in range(5)]
    n1 = _pnoise(n, [(6, 0.4), (18, 0.35), (36, 0.25)], seed)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        for x in range(n):
            p = x // pw
            lx = x % pw
            seam = lx == 0
            lip = lx == 1
            grain = math.sin(lx * 0.72 + math.sin((y + offsets[p]) / n * math.tau * 2.0) * 2.1 + p)
            v = 0.44 + tones[p] + grain * 0.10 + (n1[y][x] - 0.5) * 0.18
            h = 0.25 + grain * 0.08 + (n1[y][x] - 0.5) * 0.10
            for kx, ky in knots:
                dx = min(abs(x - kx), n - abs(x - kx)) * 1.5
                dy = min(abs(y - ky), n - abs(y - ky)) * 0.75
                d = math.hypot(dx, dy)
                if d < 2.2:
                    v = 0.14
                    h = -0.15
                elif d < 3.8:
                    v -= 0.12
            if seam:
                v = 0.04
                h = -0.58
            elif lip:
                v += 0.10
                h += 0.08
            rgb[y][x] = _pick("madeira", v)
            alt[y][x] = h
            if lx == pw // 2 and (y % 72 == 8 or y % 72 == 9) and abs(lx - pw // 2) <= 1:
                rgb[y][x] = _pick("ferro", 0.30 if y % 72 == 8 else 0.12)
                alt[y][x] = 0.48
    _save_tex("madeira_s5", rgb, alt, strength=3.0)


def tex_telha_s5(seed: int = 105) -> None:
    """Telhas cerâmicas envelhecidas Síntese 5 (fiadas 18×18 px) com líquen discreto."""
    n = SIZE
    rng = random.Random(seed)
    tw, th = 18, 18
    n1 = _pnoise(n, [(6, 0.5), (18, 0.5)], seed)
    liq = _pnoise(n, [(4, 0.6), (12, 0.4)], seed + 11)
    tones = {(r, c): rng.uniform(-0.10, 0.10) for r in range(n // th) for c in range(n // tw)}
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        row = y // th
        ly = y % th
        vy = ly / float(th)
        shift = (row % 2) * (tw // 2)
        for x in range(n):
            sx = (x + shift) % n
            col = sx // tw
            lx = sx % tw
            curve = math.cos((lx / float(tw) - 0.5) * math.pi)
            lip_y = 1.0 - (1.0 - curve) * 0.32
            if vy > lip_y or lx == 0:
                rgb[y][x] = _pick("telha", 0.06)
                alt[y][x] = -0.45
            else:
                v = 0.42 + curve * 0.22 + tones[(row, col)] + (n1[y][x] - 0.5) * 0.14 - vy * 0.10
                if ly == 0:
                    v += 0.10
                alt[y][x] = curve * 0.48 + vy * 0.26
                if liq[y][x] > 0.78 and curve > 0.45:
                    rgb[y][x] = _pick("musgo", 0.45)
                else:
                    rgb[y][x] = _pick("telha", v)
    _save_tex("telha_s5", rgb, alt, strength=3.3)


def tex_ardosia_s5(seed: int = 106) -> None:
    """Ardósia azul-cinza da Estação-Capela Fortificada (fiadas 18×18 px chanfradas)."""
    n = SIZE
    rng = random.Random(seed)
    tw, th = 18, 18
    n1 = _pnoise(n, [(6, 0.5), (18, 0.5)], seed)
    tones = {(r, c): rng.uniform(-0.10, 0.10) for r in range(n // th) for c in range(n // tw)}
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        row = y // th
        ly = y % th
        shift = (row % 2) * (tw // 2)
        for x in range(n):
            sx = (x + shift) % n
            col = sx // tw
            lx = sx % tw
            # Canto inferior chanfrado (telha de ardósia imperial)
            chamfer = (ly >= th - 3) and (lx <= 2 or lx >= tw - 3)
            if ly == th - 1 or lx == 0 or chamfer:
                rgb[y][x] = _pick("ardosia", 0.08)
                alt[y][x] = -0.45
            else:
                v = 0.46 + tones[(row, col)] + (n1[y][x] - 0.5) * 0.16 - (ly / float(th)) * 0.14
                if ly == 0:
                    v += 0.16
                elif lx == 1:
                    v += 0.08
                rgb[y][x] = _pick("ardosia", v)
                alt[y][x] = 0.25 + (1.0 - ly / float(th)) * 0.30
    _save_tex("ardosia_s5", rgb, alt, strength=3.0)


def tex_chapa_ferro(seed: int = 107) -> None:
    """Chapa de ferro fosco rebitada (placas 72×36 px sobrepostas, rebites nas bordas)."""
    n = SIZE
    rng = random.Random(seed)
    pw, ph = 72, 36
    n1 = _pnoise(n, [(6, 0.45), (18, 0.35), (36, 0.20)], seed)
    rust = _pnoise(n, [(4, 0.5), (12, 0.5)], seed + 17)
    tones = {(r, c): rng.uniform(-0.07, 0.07) for r in range(n // ph) for c in range(n // pw)}
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        row = y // ph
        ly = y % ph
        shift = (row % 2) * (pw // 2)
        for x in range(n):
            sx = (x + shift) % n
            col = sx // pw
            lx = sx % pw
            seam = ly == 0 or lx == 0
            bevel = ly == 1 or lx == 1
            if seam:
                rgb[y][x] = _pick("ferro", 0.05)
                alt[y][x] = -0.55
            else:
                v = 0.38 + tones[(row, col)] + (n1[y][x] - 0.5) * 0.20
                h = 0.25 + (n1[y][x] - 0.5) * 0.08
                if bevel:
                    v += 0.18
                    h += 0.10
                elif ly == ph - 1 or lx == pw - 1:
                    v -= 0.14
                    h -= 0.12
                if rust[y][x] > 0.78 and (ly < 6 or ly > ph - 6):
                    rgb[y][x] = _pick("tinta_verm", 0.28 + (n1[y][x] - 0.5) * 0.16)
                else:
                    rgb[y][x] = _pick("ferro", v)
                alt[y][x] = h
            # Rebites ao longo das bordas da chapa
            for rx in (5, 22, 39, 56, 67):
                for ry in (5, ph - 6):
                    d = math.hypot(lx - rx, ly - ry)
                    if d < 2.2:
                        if d < 1.1:
                            rgb[y][x] = _pick("ferro", 0.85 if (lx <= rx and ly <= ry) else 0.52)
                            alt[y][x] = 0.65
                        else:
                            rgb[y][x] = _pick("ferro", 0.14)
                            alt[y][x] = 0.10
    _save_tex("chapa_ferro", rgb, alt, strength=3.0)


def tex_metal_pinho(seed: int = 108) -> None:
    """Chapa industrial verde-pinho com rebites de latão (Oficina da Corrente · Síntese 5)."""
    n = SIZE
    rng = random.Random(seed)
    pw, ph = 72, 36
    n1 = _pnoise(n, [(6, 0.5), (18, 0.3), (36, 0.2)], seed)
    tones = {(r, c): rng.uniform(-0.07, 0.07) for r in range(n // ph) for c in range(n // pw)}
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        row = y // ph
        ly = y % ph
        shift = (row % 2) * (pw // 2)
        for x in range(n):
            sx = (x + shift) % n
            col = sx // pw
            lx = sx % pw
            if ly == 0 or lx == 0:
                rgb[y][x] = _pick("pinho_ind", 0.05)
                alt[y][x] = -0.55
            elif ly in (ph // 2, ph // 2 + 1):
                # Friso de reforço em ferro escuro / latão gasto
                rgb[y][x] = _pick("latao", 0.42 if ly == ph // 2 else 0.20)
                alt[y][x] = 0.45
            else:
                v = 0.46 + tones[(row, col)] + (n1[y][x] - 0.5) * 0.20
                h = 0.22 + (n1[y][x] - 0.5) * 0.08
                if ly == 1 or lx == 1:
                    v += 0.16
                    h += 0.10
                elif ly == ph - 1 or lx == pw - 1:
                    v -= 0.14
                    h -= 0.12
                rgb[y][x] = _pick("pinho_ind", v)
                alt[y][x] = h
            for rx in (6, 24, 48, 66):
                for ry in (5, ph - 6):
                    d = math.hypot(lx - rx, ly - ry)
                    if d < 2.2:
                        if d < 1.2:
                            rgb[y][x] = _pick("latao", 0.78 if (lx <= rx and ly <= ry) else 0.42)
                            alt[y][x] = 0.68
                        else:
                            rgb[y][x] = _pick("pinho_ind", 0.08)
                            alt[y][x] = 0.05
    _save_tex("metal_pinho", rgb, alt, strength=3.0)


def tex_lona_s5(seed: int = 109) -> None:
    """Lona pesada de campanha costurada (faixas 48 px, dobras amplas e ilhoses)."""
    n = SIZE
    n1 = _pnoise(n, [(4, 0.55), (12, 0.30), (24, 0.15)], seed)
    fold = _pnoise(n, [(2, 0.60), (4, 0.40)], seed + 5)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    for y in range(n):
        seam_y = y % 48
        drape = math.sin(seam_y / 48.0 * math.pi) * 0.14
        for x in range(n):
            rib = 0.035 if (y % 4 == 0) else (-0.025 if (y % 4 == 2) else 0.0)
            v = 0.48 + drape + (fold[y][x] - 0.5) * 0.34 + (n1[y][x] - 0.5) * 0.14 + rib
            h = drape * 0.8 + (fold[y][x] - 0.5) * 0.55 + rib
            if seam_y == 0:
                v = 0.10
                h = -0.35
            elif seam_y in (1, 2):
                v += 0.10
                h += 0.15
                if seam_y == 2 and (x % 6) < 3:
                    v -= 0.22
            rgb[y][x] = _pick("lona", v)
            alt[y][x] = h
            # Ilhoses de latão ao longo da costura
            if seam_y == 6:
                for gx in (18, 54, 90, 126):
                    if abs(x - gx) <= 1:
                        rgb[y][x] = _pick("latao", 0.55 if x == gx else 0.22)
                        alt[y][x] = 0.40
    _save_tex("lona_s5", rgb, alt, strength=2.6)


def tex_vidro_estufa(seed: int = 110) -> None:
    """Caixilho de madeira/ferro + painéis de vidro sujo/trincado + 1 remendo de lona (CON-08)."""
    n = SIZE
    n1 = _pnoise(n, [(6, 0.55), (18, 0.45)], seed)
    rgb = [[(0, 0, 0)] * n for _ in range(n)]
    alt = [[0.0] * n for _ in range(n)]
    pw, ph = 36, 36
    for y in range(n):
        row = y // ph
        ly = y % ph
        for x in range(n):
            col = x // pw
            lx = x % pw
            frame = lx < 3 or lx >= pw - 2 or ly < 3 or ly >= ph - 2
            if frame:
                v = 0.42 if (lx == 1 or ly == 1) else (0.16 if (lx == 0 or ly == 0 or lx == pw - 1 or ly == ph - 1) else 0.30)
                rgb[y][x] = _pick("madeira", v)
                alt[y][x] = 0.50 if v > 0.25 else 0.15
            elif row == 1 and col == 2:
                # 1 painel quebrado remendado com lona de campanha
                v = 0.52 + (n1[y][x] - 0.5) * 0.22 - (0.15 if (lx < 5 or ly < 5) else 0.0)
                rgb[y][x] = _pick("lona", v)
                alt[y][x] = 0.22
            else:
                # Painel de vidro fosco com reflexo diagonal alto-esquerda e poeira embaixo
                diag = (lx + ly)
                glint = 0.24 if (14 <= diag <= 18 or 24 <= diag <= 26) else 0.0
                dust = max(0.0, (ly - 22) / 14.0) * 0.18
                v = 0.38 + glint + (n1[y][x] - 0.5) * 0.14 - dust
                rgb[y][x] = _pick("vidro", v)
                alt[y][x] = -0.10
                # Trinca em 2 vidros
                if (row == 0 and col == 1 and abs((lx - 8) - (ly - 6)) <= 0 and 6 <= ly <= 24) or (
                    row == 2 and col == 0 and abs((lx - 18) + (ly - 12)) <= 0 and 8 <= ly <= 22
                ):
                    rgb[y][x] = _pick("vidro", 0.08)
                    alt[y][x] = -0.35
    _save_tex("vidro_estufa", rgb, alt, strength=2.8)


ALL_TEXTURES = [
    ("pedra_lavrada", tex_pedra_lavrada),
    ("pedra_seca", tex_pedra_seca),
    ("reboco_s5", tex_reboco_s5),
    ("madeira_s5", tex_madeira_s5),
    ("telha_s5", tex_telha_s5),
    ("ardosia_s5", tex_ardosia_s5),
    ("chapa_ferro", tex_chapa_ferro),
    ("metal_pinho", tex_metal_pinho),
    ("lona_s5", tex_lona_s5),
    ("vidro_estufa", tex_vidro_estufa),
]


def main() -> None:
    verify_ramps()
    for name, fn in ALL_TEXTURES:
        fn()
        print(f"OK texturas/{name}.png (+ _n.png)")


if __name__ == "__main__":
    main()
