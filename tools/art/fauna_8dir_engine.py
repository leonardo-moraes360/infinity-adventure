"""Engine universal Concept-Pixel Cutout 8 Direções (Rosa dos Ventos · Dir8 · 72 ppu)
para toda a Fauna & Bestiário Síntese 5 de Magicless: After Effect.

Recursos:
  1. Ingestão de folhas de turnaround 4 vistas (`S, L, NL, N`) geradas a partir do conceito
     aprovado `SL` (`docs/arte/fauna/sintese5/<especie>.png`):
       - Remoção de chroma-key `#FF00FF` + limpeza de bolhas magenta aprisionadas;
       - Recorte automático de 4 figuras (linha 4×1 ou grade 2×2) via componentes conexos;
       - Downscale por mediana do miolo da célula + quantização estrita em `paleta_itens.gpl`;
       - Derivação de `SO, O, NO` sem espelhamento ingênuo (re-iluminação alto-esquerda por rampa).
  2. Concept-Pixel Cutout Rig automático por arquétipo (`quadrupede`, `ave`, `saltador`, `ofidio`)
     e por direção (`s, sl, l, nl, n, no, o, so`) com `0 px diff` exato na pose neutra!
       - RotSprite Scale3x (5 subpixels, 0 cores fora da paleta);
       - Normal map volumétrico OpenGL (`_n.png`, +Y up, Z > 0.55, alfa 1:1);
       - Exportador canônico Godot (`<especie>.png`, `<especie>_n.png`, `<especie>.json`).

Uso:
    python3 tools/art/fauna_8dir_engine.py validar-base          # gera e audita SL+SO (0 px diff) das 12 espécies base
    python3 tools/art/fauna_8dir_engine.py fatiar <sp> <raw>   # fatia turnaround 4 vistas S,L,NL,N e monta as 8 direções
    python3 tools/art/fauna_8dir_engine.py montar <sp>         # monta spritesheet completa (8 dir se vistas prontas, ou SL/SO)
"""
from __future__ import annotations

import colorsys
import json
import math
import subprocess
import sys
import tempfile
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
S5_DIR = ROOT / "docs/arte/fauna/sintese5"
PAL_PATH = ROOT / "docs/arte/itens_v2/paleta_itens.gpl"
OUT_BASE = ROOT / "docs/arte/fauna/animacoes_8dir"

PPU = 72
TRANS = (0, 0, 0, 0)
OUTLINE = (0x17, 0x10, 0x0f, 255)
DIR8_ORDER = ["s", "sl", "l", "nl", "n", "no", "o", "so"]

# Especificação unificada das 12 espécies base (+ ganchos para variantes da matilha/Estilhaço)
SPECIES_CFG: dict[str, dict] = {
    "lobo": {
        "nome": "Lobo", "arch": "quadrupede",
        "src_pivot": (52, 76), "frame": (120, 96), "pivot": (60, 84),
        "target_h": 65, "actions": ["parado", "andar", "atacar", "tranco", "tomba", "caido", "galope", "comer"],
        "head_x_frac": 0.68, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "urso": {
        "nome": "Urso", "arch": "quadrupede",
        "src_pivot": (58, 96), "frame": (136, 116), "pivot": (68, 104),
        "target_h": 86, "actions": ["parado", "andar", "atacar", "dormir"],
        "head_x_frac": 0.68, "tail_x_frac": 0.14, "leg_y_frac": 0.62,
        "godot_dir": "assets/art/animais",
    },
    "javali": {
        "nome": "Javali", "arch": "quadrupede",
        "src_pivot": (44, 67), "frame": (108, 88), "pivot": (54, 76),
        "target_h": 58, "actions": ["parado", "andar", "atacar", "dormir", "caido"],
        "head_x_frac": 0.66, "tail_x_frac": 0.16, "leg_y_frac": 0.60,
        "godot_dir": "assets/art/animais",
    },
    "veado": {
        "nome": "Veado", "arch": "quadrupede",
        "src_pivot": (46, 112), "frame": (112, 132), "pivot": (56, 120),
        "target_h": 104, "actions": ["parado", "andar", "dormir", "caido"],
        "head_x_frac": 0.64, "tail_x_frac": 0.18, "leg_y_frac": 0.62,
        "godot_dir": "assets/art/animais",
    },
    "raposa": {
        "nome": "Raposa", "arch": "quadrupede",
        "src_pivot": (44, 61), "frame": (104, 80), "pivot": (52, 69),
        "target_h": 50, "actions": ["parado", "andar", "atacar", "comer"],
        "head_x_frac": 0.68, "tail_x_frac": 0.30, "leg_y_frac": 0.58,
        "godot_dir": "assets/art/animais",
    },
    "cobra": {
        "nome": "Cobra", "arch": "ofidio",
        "src_pivot": (34, 51), "frame": (88, 72), "pivot": (44, 60),
        "target_h": 41, "actions": ["parado", "andar", "atacar"],
        "head_y_frac": 0.42, "godot_dir": "assets/art/animais",
    },
    "corvo": {
        "nome": "Corvo", "arch": "ave",
        "src_pivot": (28, 50), "frame": (72, 72), "pivot": (36, 60),
        "target_h": 36, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.64, "leg_y_frac": 0.72, "godot_dir": "assets/art/animais",
    },
    "coruja": {
        "nome": "Coruja", "arch": "ave",
        "src_pivot": (28, 50), "frame": (72, 72), "pivot": (36, 60),
        "target_h": 45, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.50, "leg_y_frac": 0.76, "godot_dir": "assets/art/animais",
    },
    "passaro": {
        "nome": "Pássaro", "arch": "ave",
        "src_pivot": (24, 42), "frame": (64, 64), "pivot": (32, 52),
        "target_h": 28, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.60, "leg_y_frac": 0.72, "godot_dir": "assets/art/animais",
    },
    "galinha": {
        "nome": "Galinha", "arch": "ave",
        "src_pivot": (24, 42), "frame": (64, 64), "pivot": (32, 52),
        "target_h": 30, "actions": ["parado", "andar"],
        "head_x_frac": 0.60, "leg_y_frac": 0.72, "godot_dir": "assets/art/animais",
    },
    "coelho": {
        "nome": "Coelho", "arch": "saltador",
        "src_pivot": (24, 42), "frame": (64, 64), "pivot": (32, 52),
        "target_h": 34, "actions": ["parado", "andar", "dormir"],
        "head_x_frac": 0.56, "leg_y_frac": 0.66, "godot_dir": "assets/art/animais",
    },
    "esquilo": {
        "nome": "Esquilo", "arch": "saltador",
        "src_pivot": (24, 42), "frame": (64, 64), "pivot": (32, 52),
        "target_h": 34, "actions": ["parado", "andar", "dormir"],
        "head_x_frac": 0.58, "leg_y_frac": 0.68, "godot_dir": "assets/art/animais",
    },
    # --- 4 Variantes da Matilha & Chefe (Região Inicial 1–15) ---
    "cinzento": {
        "nome": "O Cinzento", "arch": "quadrupede",
        "src_pivot": (74, 106), "frame": (168, 128), "pivot": (84, 114),
        "target_h": 94, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.68, "tail_x_frac": 0.24, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "lobo_alfa": {
        "nome": "Lobo Alfa", "arch": "quadrupede",
        "src_pivot": (52, 82), "frame": (124, 104), "pivot": (62, 92),
        "target_h": 73, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.66, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "lobo_jovem": {
        "nome": "Lobo Jovem", "arch": "quadrupede",
        "src_pivot": (38, 59), "frame": (92, 80), "pivot": (46, 68),
        "target_h": 49, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.66, "tail_x_frac": 0.24, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "lobo_chamuscado": {
        "nome": "Lobo Chamuscado", "arch": "quadrupede",
        "src_pivot": (52, 76), "frame": (120, 96), "pivot": (60, 84),
        "target_h": 64, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.68, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    # --- 9 Estágios Evolutivos do Estilhaço (Quebrado → Estilhaçado → Cindido) ---
    "lobo_quebrado": {
        "nome": "Lobo Quebrado", "arch": "quadrupede",
        "src_pivot": (52, 76), "frame": (120, 96), "pivot": (60, 84),
        "target_h": 64, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.68, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "lobo_estilhacado": {
        "nome": "Lobo Estilhaçado", "arch": "quadrupede",
        "src_pivot": (54, 82), "frame": (124, 104), "pivot": (62, 92),
        "target_h": 70, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.68, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "lobo_cindido": {
        "nome": "Lobo Cindido", "arch": "quadrupede",
        "src_pivot": (54, 82), "frame": (124, 104), "pivot": (62, 92),
        "target_h": 69, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.68, "tail_x_frac": 0.25, "leg_y_frac": 0.57,
        "godot_dir": "assets/art/monstros",
    },
    "javali_quebrado": {
        "nome": "Javali Quebrado", "arch": "quadrupede",
        "src_pivot": (44, 67), "frame": (108, 88), "pivot": (54, 76),
        "target_h": 58, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.66, "tail_x_frac": 0.16, "leg_y_frac": 0.60,
        "godot_dir": "assets/art/monstros",
    },
    "javali_estilhacado": {
        "nome": "Javali Estilhaçado", "arch": "quadrupede",
        "src_pivot": (44, 75), "frame": (112, 96), "pivot": (56, 84),
        "target_h": 64, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.66, "tail_x_frac": 0.16, "leg_y_frac": 0.60,
        "godot_dir": "assets/art/monstros",
    },
    "javali_cindido": {
        "nome": "Javali Cindido", "arch": "quadrupede",
        "src_pivot": (44, 75), "frame": (112, 96), "pivot": (56, 84),
        "target_h": 62, "actions": ["parado", "andar", "atacar"],
        "head_x_frac": 0.66, "tail_x_frac": 0.16, "leg_y_frac": 0.60,
        "godot_dir": "assets/art/monstros",
    },
    "corvo_quebrado": {
        "nome": "Corvo Quebrado", "arch": "ave",
        "src_pivot": (28, 50), "frame": (72, 72), "pivot": (36, 60),
        "target_h": 36, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.64, "leg_y_frac": 0.72, "godot_dir": "assets/art/monstros",
    },
    "corvo_estilhacado": {
        "nome": "Corvo Estilhaçado", "arch": "ave",
        "src_pivot": (28, 50), "frame": (76, 76), "pivot": (38, 64),
        "target_h": 42, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.64, "leg_y_frac": 0.72, "godot_dir": "assets/art/monstros",
    },
    "corvo_cindido": {
        "nome": "Corvo Cindido", "arch": "ave",
        "src_pivot": (28, 50), "frame": (76, 76), "pivot": (38, 64),
        "target_h": 38, "actions": ["parado", "andar", "voar"],
        "head_x_frac": 0.64, "leg_y_frac": 0.72, "godot_dir": "assets/art/monstros",
    },
}

ACTION_DURS = {
    "parado": [260, 220, 280, 220],
    "andar":  [130, 105, 120, 130, 105, 120],
    "andar4": [140, 110, 130, 115],
    "atacar": [180, 150, 90, 110, 140],
    "voar":   [105, 95, 115, 95],
    "tranco": [180],
    "tomba":  [220],
    "caido":  [400],
    "galope": [90, 85, 90, 85],
    "comer":  [280, 240],
    "dormir": [650, 650],
}


# ---------------------------------------------------------------------------
# Paleta mestre & quantização estrita
# ---------------------------------------------------------------------------
_PAL_LIST: list[tuple[int, int, int]] | None = None
_PAL_SET: set[tuple[int, int, int]] | None = None
_SNAP_CACHE: dict[tuple[int, int, int], tuple[int, int, int]] = {}


def load_palette() -> tuple[list[tuple[int, int, int]], set[tuple[int, int, int]]]:
    global _PAL_LIST, _PAL_SET
    if _PAL_LIST is None:
        cols = []
        for line in PAL_PATH.read_text(encoding="utf-8").splitlines():
            s = line.strip()
            if not s or s.startswith("#") or s.startswith("GIMP") or s.startswith("Name:") or s.startswith("Columns:"):
                continue
            parts = s.split()
            if len(parts) >= 3 and parts[0].isdigit():
                cols.append((int(parts[0]), int(parts[1]), int(parts[2])))
        _PAL_LIST = list(dict.fromkeys(cols))
        _PAL_SET = set(_PAL_LIST)
    return _PAL_LIST, _PAL_SET


def snap_rgb(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
    pal, pset = load_palette()
    if rgb in pset:
        return rgb
    if rgb not in _SNAP_CACHE:
        r, g, b = rgb
        best = pal[0]
        bd = 10**9
        for pr, pg, pb in pal:
            dr, dg, db = r - pr, g - pg, b - pb
            d = 2 * dr * dr + 4 * dg * dg + 3 * db * db
            if d < bd:
                bd = d
                best = (pr, pg, pb)
        _SNAP_CACHE[rgb] = best
    return _SNAP_CACHE[rgb]


def lum(px: tuple[int, int, int, int]) -> float:
    return 0.299 * px[0] + 0.587 * px[1] + 0.114 * px[2]


# ---------------------------------------------------------------------------
# Ingestão de Turnaround 4 vistas (`S, L, NL, N`) geradas pelo image-generator
# ---------------------------------------------------------------------------
def remove_magenta_bg(im: Image.Image, skip_red_hue: bool = False) -> Image.Image:
    """Remove fundo #FF00FF via flood-fill das bordas + bolhas magenta/roxo aprisionadas."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg_mag(c) -> bool:
        r, g, b, a = c
        if a < 128:
            return True
        if r > 150 and b > 140 and g < min(r, b) * 0.72:
            return True
        hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        deg = hh * 360.0
        return (265.0 <= deg <= 338.0) and ss >= 0.35 and vv >= 0.30

    vis = bytearray(w * h)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_mag(px[x, y]) and not vis[y * w + x]:
                vis[y * w + x] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_mag(px[x, y]) and not vis[y * w + x]:
                vis[y * w + x] = 1
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        px[cx, cy] = TRANS
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h and not vis[ny * w + nx] and is_bg_mag(px[nx, ny]):
                vis[ny * w + nx] = 1
                q.append((nx, ny))

    # Limpa também bolhas magenta puras aprisionadas entre patas/chifres
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0
            if (270.0 <= deg <= 332.0) and ss >= 0.42 and vv >= 0.35:
                px[x, y] = TRANS
            elif not skip_red_hue and (320.0 <= deg <= 350.0) and ss >= 0.45 and vv < 0.35:
                # Franja escura magenta externa -> contorno #17100f
                px[x, y] = OUTLINE
    return rgba


def split_4_views(raw_path: Path, order: list[str] = None, skip_red_hue: bool = False) -> dict[str, Image.Image]:
    """Separa 4 figuras (4×1 horizontal ou grade 2×2) em ordem `S, L, NL, N`."""
    if order is None:
        order = ["s", "l", "nl", "n"]
    im = remove_magenta_bg(Image.open(raw_path), skip_red_hue=skip_red_hue)
    w, h = im.size
    sw, sh = max(1, w // 4), max(1, h // 4)
    small = im.resize((sw, sh), Image.Resampling.BOX)
    spx = small.load()
    vis = bytearray(sw * sh)
    comps = []
    for sy in range(sh):
        for sx in range(sw):
            if spx[sx, sy][3] > 30 and not vis[sy * sw + sx]:
                st = [(sx, sy)]
                vis[sy * sw + sx] = 1
                pts = []
                sum_x = sum_y = 0
                while st:
                    cx, cy = st.pop()
                    pts.append((cx, cy))
                    sum_x += cx
                    sum_y += cy
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < sw and 0 <= ny < sh and not vis[ny * sw + nx] and spx[nx, ny][3] > 30:
                                vis[ny * sw + nx] = 1
                                st.append((nx, ny))
                if len(pts) > 40:
                    comps.append((len(pts), sum_x / len(pts), sum_y / len(pts), pts))

    top4 = sorted(comps, key=lambda c: c[0], reverse=True)[:4]
    # Detecta se é grade 2×2 ou linha 4×1 pelo espalhamento vertical
    ys_c = [c[2] for c in top4]
    if max(ys_c) - min(ys_c) > sh * 0.25:
        mid_y = (min(ys_c) + max(ys_c)) * 0.5
        row_top = sorted([c for c in top4 if c[2] < mid_y], key=lambda c: c[1])
        row_bot = sorted([c for c in top4 if c[2] >= mid_y], key=lambda c: c[1])
        ordered = row_top + row_bot
    else:
        ordered = sorted(top4, key=lambda c: c[1])

    px = im.load()
    out = {}
    for d, (_area, _cx, _cy, pts) in zip(order, ordered):
        mask_s = Image.new("L", (sw, sh), 0)
        mpx = mask_s.load()
        for x, y in pts:
            mpx[x, y] = 255
        mf = mask_s.resize((w, h), Image.Resampling.NEAREST).load()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0 = max(0, min(xs) * 4 - 4)
        y0 = max(0, min(ys) * 4 - 4)
        x1 = min(w, (max(xs) + 1) * 4 + 4)
        y1 = min(h, (max(ys) + 1) * 4 + 4)
        sub = Image.new("RGBA", (x1 - x0, y1 - y0), TRANS)
        subpx = sub.load()
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mf[x, y] > 0 and px[x, y][3] > 0:
                    subpx[x - x0, y - y0] = px[x, y]
        bb = sub.getbbox()
        out[d] = sub.crop(bb) if bb else sub
    return out


def normalize_view_to_frame(fig: Image.Image, fw: int, fh: int, target_h: int, foot_y: int) -> Image.Image:
    """Downscale por mediana do miolo + quantização estrita em paleta_itens.gpl + limpeza."""
    src_w, src_h = fig.size
    scale = target_h / float(max(1, src_h))
    nw = max(1, int(round(src_w * scale)))
    nh = max(1, int(round(src_h * scale)))
    max_w = fw - 14
    if nw > max_w:
        scale = max_w / float(max(1, src_w))
        nw = max(1, int(round(src_w * scale)))
        nh = max(1, int(round(src_h * scale)))

    spx = fig.load()
    out = Image.new("RGBA", (fw, fh), TRANS)
    opx = out.load()
    ox = (fw - nw) // 2
    oy = foot_y - nh
    cw = src_w / float(nw)
    ch = src_h / float(nh)

    for y in range(nh):
        sy0 = int(round((y + 0.22) * ch))
        sy1 = max(sy0 + 1, int(round((y + 0.78) * ch)))
        sy1 = min(src_h, sy1)
        for x in range(nw):
            sx0 = int(round((x + 0.22) * cw))
            sx1 = max(sx0 + 1, int(round((x + 0.78) * cw)))
            sx1 = min(src_w, sx1)
            samples = []
            tot = 0
            for sy in range(sy0, sy1):
                for sx in range(sx0, sx1):
                    tot += 1
                    c = spx[sx, sy]
                    if c[3] >= 128:
                        samples.append(c[:3])
            if len(samples) * 2 >= max(1, tot):
                samples.sort(key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
                med = samples[len(samples) // 2]
                dx, dy = ox + x, oy + y
                if 1 <= dx < fw - 1 and 1 <= dy < fh - 1:
                    opx[dx, dy] = (*snap_rgb(med), 255)

    clean_sprite_inplace(out, None)
    return out


# ---------------------------------------------------------------------------
# Utilitários compartilhados: RotSprite Scale3x, Relight Top-Left, Normal Map
# ---------------------------------------------------------------------------
def _scale3x_crop(im: Image.Image) -> tuple[tuple[int, int, int, int], Image.Image]:
    fw, fh = im.size
    bb = im.getbbox()
    if not bb:
        return (0, 0, 1, 1), Image.new("RGBA", (3, 3), TRANS)
    x0, y0 = max(0, bb[0] - 1), max(0, bb[1] - 1)
    x1, y1 = min(fw, bb[2] + 1), min(fh, bb[3] + 1)
    cw, ch = x1 - x0, y1 - y0
    spx = im.load()
    up = Image.new("RGBA", (cw * 3, ch * 3), TRANS)
    upx = up.load()
    for y in range(ch):
        sy = y0 + y
        for x in range(cw):
            sx = x0 + x
            E = spx[sx, sy]
            B = spx[sx, sy - 1] if sy > 0 else TRANS
            H_n = spx[sx, sy + 1] if sy + 1 < fh else TRANS
            D = spx[sx - 1, sy] if sx > 0 else TRANS
            F = spx[sx + 1, sy] if sx + 1 < fw else TRANS
            e0 = D if (B == D and B != F and D != H_n) else E
            e2 = F if (B == F and B != D and F != H_n) else E
            e6 = D if (H_n == D and H_n != F and D != B) else E
            e8 = F if (H_n == F and H_n != D and F != B) else E
            ox, oy = x * 3, y * 3
            upx[ox, oy] = e0; upx[ox + 1, oy] = E; upx[ox + 2, oy] = e2
            upx[ox, oy + 1] = E; upx[ox + 1, oy + 1] = E; upx[ox + 2, oy + 1] = E
            upx[ox, oy + 2] = e6; upx[ox + 1, oy + 2] = E; upx[ox + 2, oy + 2] = e8
    return (x0, y0, x1, y1), up


def rotsprite(im: Image.Image, pivot: tuple[float, float], angle_deg: float = 0.0, dx: float = 0.0, dy: float = 0.0, sx_scale: float = 1.0, sy_scale: float = 1.0) -> Image.Image:
    fw, fh = im.size
    if abs(angle_deg) < 1e-4 and abs(dx) < 1e-4 and abs(dy) < 1e-4 and abs(sx_scale - 1.0) < 1e-4 and abs(sy_scale - 1.0) < 1e-4:
        return im.copy()
    if abs(angle_deg) < 1e-4 and abs(sx_scale - 1.0) < 1e-4 and abs(sy_scale - 1.0) < 1e-4 and abs(dx - round(dx)) < 1e-4 and abs(dy - round(dy)) < 1e-4:
        out = Image.new("RGBA", (fw, fh), TRANS)
        out.alpha_composite(im, (int(round(dx)), int(round(dy))))
        return out

    (sx0, sy0, sx1, sy1), up = _scale3x_crop(im)
    uw, uh = up.size
    upx = up.load()
    px_c, py_c = pivot
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    inv_sx = 1.0 / max(0.2, sx_scale)
    inv_sy = 1.0 / max(0.2, sy_scale)

    corners = [(sx0, sy0), (sx1, sy0), (sx0, sy1), (sx1, sy1)]
    txs, tys = [], []
    for cx, cy in corners:
        rx, ry = (cx - px_c) * sx_scale, (cy - py_c) * sy_scale
        txs.append(px_c + dx + rx * ca - ry * sa)
        tys.append(py_c + dy + rx * sa + ry * ca)
    x0 = max(1, int(math.floor(min(txs))) - 1)
    x1 = min(fw - 2, int(math.ceil(max(txs))) + 1)
    y0 = max(1, int(math.floor(min(tys))) - 1)
    y1 = min(fh - 2, int(math.ceil(max(tys))) + 1)

    out = Image.new("RGBA", (fw, fh), TRANS)
    opx = out.load()
    sub_offs = ((0.0, 0.0, 2), (-0.30, -0.30, 1), (0.30, -0.30, 1), (-0.30, 0.30, 1), (0.30, 0.30, 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            votes = {}
            ow = 0
            for ox, oy, wt in sub_offs:
                rx = (x + ox - (px_c + dx))
                ry = (y + oy - (py_c + dy))
                ux = (rx * ca + ry * sa) * inv_sx + px_c
                uy = (-rx * sa + ry * ca) * inv_sy + py_c
                u3x = int(math.floor((ux - sx0) * 3.0))
                u3y = int(math.floor((uy - sy0) * 3.0))
                if 0 <= u3x < uw and 0 <= u3y < uh:
                    rgba = upx[u3x, u3y]
                    if rgba[3] > 0:
                        ow += wt
                        votes[rgba] = votes.get(rgba, 0) + wt
            if ow >= 3:
                opx[x, y] = max(votes.items(), key=lambda kv: kv[1])[0]
    return out


def subpart_normal(im: Image.Image, is_limb: bool = False) -> Image.Image:
    fw, fh = im.size
    nrm = Image.new("RGBA", (fw, fh), TRANS)
    bb = im.getbbox()
    if not bb:
        return nrm
    x0, y0, x1, y1 = bb
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    rx = max(2.0, (x1 - x0) * 0.52)
    ry = max(2.0, (y1 - y0) * 0.52)
    spx, npx = im.load(), nrm.load()
    kx = 0.84 if is_limb else 0.78
    ky = 0.32 if is_limb else 0.72
    for y in range(y0, y1):
        for x in range(x0, x1):
            if spx[x, y][3] == 0:
                continue
            nx = max(-0.90, min(0.90, ((x + 0.5 - cx) / rx) * kx))
            ny = max(-0.90, min(0.90, (-(y + 0.5 - cy) / ry) * ky))
            nz = math.sqrt(max(0.20, 1.0 - min(0.80, nx * nx + ny * ny)))
            nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                int(round(((nx / nl) * 0.5 + 0.5) * 255)),
                int(round(((ny / nl) * 0.5 + 0.5) * 255)),
                int(max(138, round(((nz / nl) * 0.5 + 0.5) * 255))),
                255,
            )
    return nrm


def relight_mirror_top_left(im: Image.Image) -> Image.Image:
    """Espelha horizontalmente mantendo luz única no alto-esquerda via deslocamento na paleta do próprio sprite."""
    fl = im.transpose(Image.FLIP_LEFT_RIGHT)
    bb = fl.getbbox()
    if not bb:
        return fl
    # Ordena cores usadas no próprio sprite por luminância agrupadas por matiz aproximado
    px = fl.load()
    cols = sorted({px[x, y][:3] for y in range(bb[1], bb[3]) for x in range(bb[0], bb[2])
                   if px[x, y][3] > 0 and px[x, y] != OUTLINE}, key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
    if len(cols) < 4:
        return fl
    cx = (bb[0] + bb[2]) * 0.5
    cy = (bb[1] + bb[3]) * 0.5
    rw = max(1.0, (bb[2] - bb[0]) * 0.5)
    rh = max(1.0, (bb[3] - bb[1]) * 0.5)

    def shift_tone(rgb: tuple[int, int, int], step: int) -> tuple[int, int, int]:
        h0, s0, v0 = colorsys.rgb_to_hsv(rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0)
        # Preserva olhos / acentos saturados (âmbar, vermelho da crista, ciano)
        if s0 > 0.55 and v0 > 0.45:
            return rgb
        l0 = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]
        # Escolhe cor do próprio sprite com matiz compatível e 1 degrau acima/abaixo
        cands = []
        for c in cols:
            lc = 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
            if (step > 0 and 8.0 <= lc - l0 <= 26.0) or (step < 0 and 8.0 <= l0 - lc <= 26.0):
                hc, sc, vc = colorsys.rgb_to_hsv(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0)
                if sc > 0.52 and vc > 0.42 and s0 < 0.35:
                    continue
                if abs(sc - s0) > 0.24:
                    continue
                dh = min(abs(hc - h0), 1.0 - abs(hc - h0))
                if dh < 0.12 or (s0 < 0.18 and sc < 0.18):
                    cands.append((abs(abs(lc - l0) - 16.0) + dh * 80.0 + abs(sc - s0) * 60.0, c))
        return min(cands, key=lambda t: t[0])[1] if cands else rgb

    out = fl.copy()
    opx = out.load()
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            c = px[x, y]
            if c[3] == 0 or c == OUTLINE:
                continue
            bias = -0.50 * ((x - cx) / rw) - 0.30 * ((y - cy) / rh)
            st = 1 if bias > 0.48 else (-1 if bias < -0.48 else 0)
            if st != 0:
                opx[x, y] = (*shift_tone(c[:3], st), 255)
    return out


def clean_sprite_inplace(img: Image.Image, nrm: Image.Image | None) -> None:
    fw, fh = img.size
    px = img.load()
    nx = nrm.load() if nrm is not None else None

    # 1. Remove tiny disconnected islands (< 6 px)
    vis = [[False] * fw for _ in range(fh)]
    comps = []
    for y in range(fh):
        for x in range(fw):
            if px[x, y][3] > 0 and not vis[y][x]:
                q = deque([(x, y)])
                vis[y][x] = True
                pts = []
                while q:
                    cx, cy = q.popleft()
                    pts.append((cx, cy))
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            nxp, nyp = cx + dx, cy + dy
                            if 0 <= nxp < fw and 0 <= nyp < fh and not vis[nyp][nxp] and px[nxp, nyp][3] > 0:
                                vis[nyp][nxp] = True
                                q.append((nxp, nyp))
                comps.append(pts)
    if comps:
        big = max(len(c) for c in comps)
        for c in comps:
            if len(c) < 6 and len(c) < big:
                for x, y in c:
                    px[x, y] = TRANS
                    if nx is not None:
                        nx[x, y] = TRANS

    # 2. Fill tiny pinholes (<= 5 px)
    ext = [[False] * fw for _ in range(fh)]
    q = deque()
    for x in range(fw):
        for y in (0, fh - 1):
            if px[x, y][3] == 0 and not ext[y][x]:
                ext[y][x] = True
                q.append((x, y))
    for y in range(fh):
        for x in (0, fw - 1):
            if px[x, y][3] == 0 and not ext[y][x]:
                ext[y][x] = True
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nxp, nyp = cx + dx, cy + dy
            if 0 <= nxp < fw and 0 <= nyp < fh and not ext[nyp][nxp] and px[nxp, nyp][3] == 0:
                ext[nyp][nxp] = True
                q.append((nxp, nyp))
    seen = [[False] * fw for _ in range(fh)]
    for y in range(fh):
        for x in range(fw):
            if px[x, y][3] == 0 and not ext[y][x] and not seen[y][x]:
                hq = deque([(x, y)])
                seen[y][x] = True
                hpts = []
                while hq:
                    cx, cy = hq.popleft()
                    hpts.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nxp, nyp = cx + dx, cy + dy
                        if 0 <= nxp < fw and 0 <= nyp < fh and not ext[nyp][nxp] and not seen[nyp][nxp] and px[nxp, nyp][3] == 0:
                            seen[nyp][nxp] = True
                            hq.append((nxp, nyp))
                if len(hpts) <= 5:
                    for hx, hy in hpts:
                        nbs = [(px[hx + dx, hy + dy], nx[hx + dx, hy + dy] if nx else None)
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                               if 0 <= hx + dx < fw and 0 <= hy + dy < fh and px[hx + dx, hy + dy][3] > 0]
                        if nbs:
                            bp, bn = min(nbs, key=lambda p: lum(p[0]))
                            px[hx, hy] = bp
                            if nx is not None and bn is not None:
                                nx[hx, hy] = bn


# ---------------------------------------------------------------------------
# Concept-Pixel Cutout Rig genérico por arquétipo (0 px diff na pose neutra!)
# ---------------------------------------------------------------------------
def _extend_overlap(dst: Image.Image, occ: Image.Image, dx: int, dy: int, steps: int = 4) -> None:
    fw, fh = dst.size
    dpx, opx = dst.load(), occ.load()
    for _ in range(steps):
        adds = []
        for y in range(1, fh - 1):
            for x in range(1, fw - 1):
                if dpx[x, y][3] == 0 and opx[x, y][3] > 0:
                    sx, sy = x - dx, y - dy
                    if 0 <= sx < fw and 0 <= sy < fh and dpx[sx, sy][3] > 0 and dpx[sx, sy] != OUTLINE:
                        adds.append((x, y, dpx[sx, sy]))
        for x, y, c in adds:
            dpx[x, y] = c


def segment_generic(im: Image.Image, cfg: dict, direction: str) -> tuple[dict[str, Image.Image], dict[str, Image.Image], dict[str, tuple[float, float]]]:
    """Segmenta qualquer vista (`s, sl, l, nl, n, no, o, so`) em subpartes disjuntas (0 px diff em repouso!)."""
    fw, fh = im.size
    bb = im.getbbox()
    if not bb:
        empty = Image.new("RGBA", (fw, fh), TRANS)
        return {"torso": empty}, {"torso": empty}, {"torso": (fw * 0.5, fh * 0.5)}
    x0, y0, x1, y1 = bb
    bw, bh = max(1, x1 - x0), max(1, y1 - y0)
    arch = cfg["arch"]
    facing_left = direction in ("so", "o", "no")
    front_back = direction in ("s", "n")
    px = im.load()

    def mk():
        return Image.new("RGBA", (fw, fh), TRANS)

    if arch == "quadrupede":
        leg_y = int(round(y0 + bh * cfg.get("leg_y_frac", 0.58)))
        if front_back:
            # S / N: cabeça em cima, torso no meio, perna esquerda e direita embaixo
            head_y = int(round(y0 + bh * 0.44)) if direction == "s" else int(round(y0 + bh * 0.24))
            mid_x = (x0 + x1) // 2
            keys = ("leg_l", "leg_r", "torso", "head")
            ex = {k: mk() for k in keys}
            ep = {k: ex[k].load() for k in keys}
            for y in range(y0, y1):
                for x in range(x0, x1):
                    c = px[x, y]
                    if c[3] == 0:
                        continue
                    if y >= leg_y:
                        ep["leg_l" if x < mid_x else "leg_r"][x, y] = c
                    elif y < head_y:
                        ep["head"][x, y] = c
                    else:
                        ep["torso"][x, y] = c
            an = {k: v.copy() for k, v in ex.items()}
            _extend_overlap(an["torso"], ex["head"], 0, -1, 4)
            _extend_overlap(an["torso"], ex["leg_l"], 0, 1, 4)
            _extend_overlap(an["torso"], ex["leg_r"], 0, 1, 4)
            _extend_overlap(an["leg_l"], ex["torso"], 0, -1, 3)
            _extend_overlap(an["leg_r"], ex["torso"], 0, -1, 3)
            piv = {
                "torso": (mid_x, (y0 + leg_y) * 0.5),
                "head":  (mid_x, head_y),
                "leg_l": (x0 + bw * 0.30, leg_y),
                "leg_r": (x0 + bw * 0.70, leg_y),
            }
            return ex, an, piv
        else:
            # Lateral / 3/4 (sl, l, nl, so, o, no): cabeça, cauda, torso, pata traseira, pata dianteira
            hf = cfg.get("head_x_frac", 0.66)
            tf = cfg.get("tail_x_frac", 0.20)
            hx = int(round(x0 + bw * (1.0 - hf if facing_left else hf)))
            tx = int(round(x0 + bw * (1.0 - tf if facing_left else tf)))
            mid_x = int(round(x0 + bw * 0.50))
            keys = ("tail", "leg_rear", "leg_front", "torso", "head")
            ex = {k: mk() for k in keys}
            ep = {k: ex[k].load() for k in keys}
            for y in range(y0, y1):
                for x in range(x0, x1):
                    c = px[x, y]
                    if c[3] == 0:
                        continue
                    is_head = (x <= hx if facing_left else x >= hx) and y < leg_y + 2
                    is_tail = (x >= tx if facing_left else x <= tx) and y < leg_y + 4
                    if y >= leg_y:
                        is_front_leg = (x < mid_x) if facing_left else (x >= mid_x)
                        ep["leg_front" if is_front_leg else "leg_rear"][x, y] = c
                    elif is_head:
                        ep["head"][x, y] = c
                    elif is_tail:
                        ep["tail"][x, y] = c
                    else:
                        ep["torso"][x, y] = c
            an = {k: v.copy() for k, v in ex.items()}
            hdir = -1 if facing_left else 1
            _extend_overlap(an["torso"], ex["head"], hdir, 0, 4)
            _extend_overlap(an["torso"], ex["tail"], -hdir, 0, 4)
            _extend_overlap(an["torso"], ex["leg_front"], 0, 1, 4)
            _extend_overlap(an["torso"], ex["leg_rear"], 0, 1, 4)
            _extend_overlap(an["leg_front"], ex["torso"], 0, -1, 3)
            _extend_overlap(an["leg_rear"], ex["torso"], 0, -1, 3)
            _extend_overlap(an["head"], ex["torso"], -hdir, 0, 3)
            _extend_overlap(an["tail"], ex["torso"], hdir, 0, 3)
            piv = {
                "torso":     (mid_x, y0 + bh * 0.45),
                "head":      (hx, y0 + bh * 0.36),
                "tail":      (tx, y0 + bh * 0.40),
                "leg_front": (x0 + bw * (0.28 if facing_left else 0.72), leg_y),
                "leg_rear":  (x0 + bw * (0.72 if facing_left else 0.28), leg_y),
            }
            return ex, an, piv

    elif arch in ("ave", "saltador"):
        leg_y = int(round(y0 + bh * cfg.get("leg_y_frac", 0.70)))
        hf = cfg.get("head_x_frac", 0.58)
        hx = int(round(x0 + bw * (1.0 - hf if facing_left else hf)))
        head_y = int(round(y0 + bh * 0.46))
        keys = ("legs", "torso", "head")
        ex = {k: mk() for k in keys}
        ep = {k: ex[k].load() for k in keys}
        for y in range(y0, y1):
            for x in range(x0, x1):
                c = px[x, y]
                if c[3] == 0:
                    continue
                if y >= leg_y:
                    ep["legs"][x, y] = c
                elif y < head_y and (front_back or (x <= hx if facing_left else x >= hx)):
                    ep["head"][x, y] = c
                else:
                    ep["torso"][x, y] = c
        an = {k: v.copy() for k, v in ex.items()}
        _extend_overlap(an["torso"], ex["head"], 0, -1, 3)
        _extend_overlap(an["torso"], ex["legs"], 0, 1, 3)
        _extend_overlap(an["legs"], ex["torso"], 0, -1, 2)
        piv = {
            "torso": ((x0 + x1) * 0.5, (y0 + leg_y) * 0.5),
            "head":  ((x0 + x1) * 0.5 if front_back else hx, head_y),
            "legs":  ((x0 + x1) * 0.5, leg_y),
        }
        return ex, an, piv

    else:  # ofidio (cobra)
        hy = int(round(y0 + bh * cfg.get("head_y_frac", 0.42)))
        keys = ("coil", "head")
        ex = {k: mk() for k in keys}
        ep = {k: ex[k].load() for k in keys}
        for y in range(y0, y1):
            for x in range(x0, x1):
                c = px[x, y]
                if c[3] == 0:
                    continue
                ep["head" if y < hy else "coil"][x, y] = c
        an = {k: v.copy() for k, v in ex.items()}
        _extend_overlap(an["coil"], ex["head"], 0, -1, 3)
        _extend_overlap(an["head"], ex["coil"], 0, 1, 3)
        piv = {
            "coil": ((x0 + x1) * 0.5, y1 - bh * 0.22),
            "head": ((x0 + x1) * 0.5, hy),
        }
        return ex, an, piv


def animate_direction(im: Image.Image, cfg: dict, direction: str, action: str) -> tuple[list[Image.Image], list[Image.Image], list[int]]:
    """Gera (frames RGBA, normal maps OpenGL RGBA, durations ms) para uma espécie, direção e ação."""
    # Para o Lobo em SL/SO, delega ao rig de alta precisão de 7 subpartes (lobo_cutout.py)!
    if cfg["nome"] == "Lobo" and direction in ("sl", "so"):
        import lobo_cutout as LC
        ref_sl, exact_sl, anim_sl = LC.extract_sl_parts()
        if direction == "sl":
            ex, an, piv, sgn = exact_sl, anim_sl, LC.SL_PIVOTS, +1
        else:
            ex = LC._relight_so_parts(exact_sl)
            an = LC._relight_so_parts(anim_sl)
            piv = {k: (LC.FW - 1 - x, y) for k, (x, y) in LC.SL_PIVOTS.items()}
            sgn = -1
        poses_map = {
            "parado": LC.PARADO_POSES, "andar": LC.ANDAR_POSES, "atacar": LC.ATACAR_POSES,
            "tranco": LC.TRANCO_POSES, "tomba": LC.TOMBA_POSES, "caido": LC.CAIDO_POSES,
            "galope": LC.GALOPE_POSES, "comer": LC.COMER_POSES,
        }
        durs_map = {
            "parado": LC.PARADO_DURS, "andar": LC.ANDAR_DURS, "atacar": LC.ATACAR_DURS,
            "tranco": LC.TRANCO_DURS, "tomba": LC.TOMBA_DURS, "caido": LC.CAIDO_DURS,
            "galope": LC.GALOPE_DURS, "comer": LC.COMER_DURS,
        }
        fs, ns = [], []
        for po in poses_map[action]:
            f, n = LC.compose_pose(ex, an, piv, sgn, po)
            fs.append(f); ns.append(n)
        return fs, ns, durs_map[action]

    fw, fh = cfg["frame"]
    arch = cfg["arch"]
    ex, an, piv = segment_generic(im, cfg, direction)
    sgn = -1.0 if direction in ("so", "o", "no") else 1.0
    front_back = direction in ("s", "n")

    def render_pose(part_xf: dict[str, tuple[float, float, float, float, float]], neutral: bool = False) -> tuple[Image.Image, Image.Image]:
        src = ex if neutral else an
        comp = Image.new("RGBA", (fw, fh), TRANS)
        comp_n = Image.new("RGBA", (fw, fh), TRANS)
        cpx, cnpx = comp.load(), comp_n.load()
        for k, base_p in src.items():
            ang, dx, dy, sx, sy = part_xf.get(k, (0.0, 0.0, 0.0, 1.0, 1.0))
            p_im = rotsprite(base_p, piv[k], ang, dx, dy, sx, sy)
            p_n = subpart_normal(p_im, is_limb=("leg" in k))
            bb = p_im.getbbox()
            if not bb:
                continue
            lpx, npx = p_im.load(), p_n.load()
            for y in range(bb[1], bb[3]):
                for x in range(bb[0], bb[2]):
                    rgba = lpx[x, y]
                    if rgba[3] > 0:
                        cpx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
                        cnpx[x, y] = npx[x, y]
        if not neutral:
            clean_sprite_inplace(comp, comp_n)
        return comp, comp_n

    # Sequências calibradas por arquétipo (q0 = pose neutra exata 0 px diff em parado e andar!)
    if arch == "quadrupede":
        if action == "parado":
            durs = ACTION_DURS["parado"]
            if front_back:
                seq = [
                    ({}, True),
                    ({"torso": (0, 0, -1, 1, 1), "head": (0, 0, -1, 1, 1)}, False),
                    ({"torso": (0, 0, -1, 1, 1), "head": (2, 0, -1, 1, 1)}, False),
                    ({"torso": (0, 0, 0.5, 1, 1), "head": (-1, 0, 0.5, 1, 1)}, False),
                ]
            else:
                seq = [
                    ({}, True),
                    ({"torso": (0, 0, -1, 1, 1), "head": (-2.5 * sgn, 0, -1, 1, 1), "tail": (5 * sgn, 0, -1, 1, 1)}, False),
                    ({"torso": (0, 0, -1, 1, 1), "head": (-1.5 * sgn, 0, -0.5, 1, 1), "tail": (2 * sgn, 0, -1, 1, 1)}, False),
                    ({"torso": (0, 0, 0.5, 1, 1), "head": (2.0 * sgn, 0, 0.5, 1, 1), "tail": (-4 * sgn, 0, 0.5, 1, 1)}, False),
                ]
        elif action == "andar":
            durs = ACTION_DURS["andar"]
            if front_back:
                seq = [
                    ({}, True),
                    ({"torso": (-2, 0, -1.5, 1, 1), "head": (-1, 0, -1.5, 1, 1), "leg_l": (0, 0, -2.5, 1, 1), "leg_r": (0, 0, 0.5, 1, 1)}, False),
                    ({"torso": (1, 0, 1.0, 1, 1),   "head": (0, 0, 1.0, 1, 1),   "leg_l": (0, 0, -0.5, 1, 1), "leg_r": (0, 0, 0, 1, 1)}, False),
                    ({"torso": (0, 0, -1.0, 1, 1),  "head": (0, 0, -1.0, 1, 1)}, False),
                    ({"torso": (2, 0, -1.5, 1, 1),  "head": (1, 0, -1.5, 1, 1),  "leg_r": (0, 0, -2.5, 1, 1), "leg_l": (0, 0, 0.5, 1, 1)}, False),
                    ({"torso": (-1, 0, 1.0, 1, 1),  "head": (0, 0, 1.0, 1, 1),   "leg_r": (0, 0, -0.5, 1, 1), "leg_l": (0, 0, 0, 1, 1)}, False),
                ]
            else:
                seq = [
                    ({}, True),
                    ({"torso": (-1.5 * sgn, 0, -1.5, 1, 1), "head": (2 * sgn, 1 * sgn, -1.5, 1, 1), "tail": (6 * sgn, 0, -1.5, 1, 1),
                      "leg_front": (-15 * sgn, 0, -2, 1, 1), "leg_rear": (14 * sgn, 0, -1, 1, 1)}, False),
                    ({"torso": (1.0 * sgn, 0, 1.0, 1, 1), "head": (-1 * sgn, 0, 1.0, 1, 1), "tail": (3 * sgn, 0, 1.0, 1, 1),
                      "leg_front": (-6 * sgn, 0, 0.5, 1, 1), "leg_rear": (6 * sgn, 0, 0.5, 1, 1)}, False),
                    ({"torso": (0, 0, -1.0, 1, 1), "head": (1 * sgn, 0, -1.0, 1, 1), "tail": (-1 * sgn, 0, -1.0, 1, 1),
                      "leg_front": (4 * sgn, 0, -1.0, 1, 1), "leg_rear": (-4 * sgn, 0, -1.0, 1, 1)}, False),
                    ({"torso": (-1.5 * sgn, 0, -1.5, 1, 1), "head": (2 * sgn, 1 * sgn, -1.5, 1, 1), "tail": (-6 * sgn, 0, -1.5, 1, 1),
                      "leg_front": (14 * sgn, 0, -1, 1, 1), "leg_rear": (-15 * sgn, 0, -2, 1, 1)}, False),
                    ({"torso": (1.0 * sgn, 0, 1.0, 1, 1), "head": (-1 * sgn, 0, 1.0, 1, 1), "tail": (-3 * sgn, 0, 1.0, 1, 1),
                      "leg_front": (6 * sgn, 0, 0.5, 1, 1), "leg_rear": (-6 * sgn, 0, 0.5, 1, 1)}, False),
                ]
        elif action == "atacar":
            durs = ACTION_DURS["atacar"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            seq = [
                ({"torso": (4 * dx_a, -2.5 * dx_a, 3.0, 1, 1), "head": (6 * dx_a, -3 * dx_a, 4.0, 1, 1), "tail": (-6 * dx_a, -2.5 * dx_a, 3.0, 1, 1),
                  "leg_front": (-8 * dx_a, -2 * dx_a, 1.0, 1, 1), "leg_rear": (10 * dx_a, -2 * dx_a, 1.0, 1, 1),
                  "leg_l": (0, 0, 1.0, 1, 1), "leg_r": (0, 0, 1.0, 1, 1)}, False),
                ({"torso": (5 * dx_a, -4.0 * dx_a, 4.0, 1, 1), "head": (8 * dx_a, -4.5 * dx_a, 5.0, 1, 1), "tail": (-9 * dx_a, -4 * dx_a, 4.0, 1, 1),
                  "leg_front": (-11 * dx_a, -3 * dx_a, 1.5, 1, 1), "leg_rear": (12 * dx_a, -3 * dx_a, 1.5, 1, 1),
                  "leg_l": (0, 0, 1.5, 1, 1), "leg_r": (0, 0, 1.5, 1, 1)}, False),
                ({"torso": (-5 * dx_a, 5.5 * dx_a, -2.5, 1, 1), "head": (-7 * dx_a, 6.5 * dx_a, -3.0, 1, 1), "tail": (10 * dx_a, 5.5 * dx_a, -2.5, 1, 1),
                  "leg_front": (-18 * dx_a, 5.5 * dx_a, -4.0, 1, 1), "leg_rear": (15 * dx_a, 4.5 * dx_a, -1.0, 1, 1),
                  "leg_l": (0, 0, -2.5, 1, 1), "leg_r": (0, 0, -2.5, 1, 1)}, False),
                ({"torso": (2 * dx_a, 6.0 * dx_a, 1.0, 1, 1), "head": (4 * dx_a, 6.5 * dx_a, 1.5, 1, 1), "tail": (4 * dx_a, 6 * dx_a, 1.0, 1, 1),
                  "leg_front": (-7 * dx_a, 5.5 * dx_a, 1.0, 1, 1), "leg_rear": (10 * dx_a, 5.0 * dx_a, 1.0, 1, 1)}, False),
                ({"torso": (1 * dx_a, 2.0 * dx_a, 0.5, 1, 1), "head": (1.5 * dx_a, 2.0 * dx_a, 0.5, 1, 1), "tail": (2 * dx_a, 2 * dx_a, 0.5, 1, 1)}, False),
            ]
        elif action == "tranco":
            durs = ACTION_DURS["tranco"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            seq = [
                ({"torso": (-7 * dx_a, -3.5 * dx_a, 1.5, 1.0, 0.96),
                  "head": (-14 * dx_a, -4.5 * dx_a, -1.0, 1.0, 1.0),
                  "tail": (-12 * dx_a, -3.5 * dx_a, 1.5, 1.0, 1.0),
                  "leg_front": (-14 * dx_a, -2.0 * dx_a, -1.0, 1.0, 1.0),
                  "leg_rear": (12 * dx_a, -3.0 * dx_a, 0.5, 1.0, 1.0),
                  "leg_l": (-6, -1.5, -1.0, 1.0, 1.0), "leg_r": (6, 1.5, -1.0, 1.0, 1.0)}, False),
            ]
        elif action == "tomba":
            durs = ACTION_DURS["tomba"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            drop = max(6.0, cfg["target_h"] * 0.14)
            seq = [
                ({"torso": (16 * dx_a, -1.5 * dx_a, drop, 1.04, 0.88),
                  "head": (22 * dx_a, 0.0, drop + 3.0, 1.0, 0.94),
                  "tail": (-18 * dx_a, -2.0 * dx_a, drop + 1.0, 1.0, 0.92),
                  "leg_front": (28 * dx_a, 1.0 * dx_a, drop * 0.35, 1.0, 0.80),
                  "leg_rear": (-24 * dx_a, -1.5 * dx_a, drop * 0.35, 1.0, 0.80),
                  "leg_l": (-18, -2.5, drop * 0.35, 1.0, 0.80),
                  "leg_r": (18, 2.5, drop * 0.35, 1.0, 0.80)}, False),
            ]
        elif action == "caido":
            durs = ACTION_DURS["caido"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            drop = min(float(fh - cfg["pivot"][1]) + cfg["target_h"] * 0.18, cfg["target_h"] * 0.24)
            seq = [
                ({"torso": (7 * dx_a, 0.0, drop, 1.08, 0.74),
                  "head": (24 * dx_a, 2.0 * dx_a, drop + 3.5, 1.02, 0.84),
                  "tail": (-20 * dx_a, -2.0 * dx_a, drop + 2.0, 1.05, 0.78),
                  "leg_front": (44 * dx_a, 3.0 * dx_a, drop * 0.18, 1.0, 0.56),
                  "leg_rear": (-40 * dx_a, -3.0 * dx_a, drop * 0.18, 1.0, 0.56),
                  "leg_l": (-34, -3.0, drop * 0.20, 1.0, 0.56),
                  "leg_r": (34, 3.0, drop * 0.20, 1.0, 0.56)}, False),
            ]
        elif action == "dormir":
            durs = ACTION_DURS["dormir"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            drop = min(float(fh - cfg["pivot"][1]) + cfg["target_h"] * 0.15, cfg["target_h"] * 0.21)
            seq = [
                ({"torso": (3 * dx_a, 0.0, drop, 1.06, 0.76),
                  "head": (20 * dx_a, 1.5 * dx_a, drop + 3.0, 1.0, 0.86),
                  "tail": (-14 * dx_a, 1.0 * dx_a, drop + 1.5, 1.02, 0.80),
                  "leg_front": (36 * dx_a, -1.5 * dx_a, drop * 0.15, 0.95, 0.54),
                  "leg_rear": (-32 * dx_a, 1.5 * dx_a, drop * 0.15, 0.95, 0.54),
                  "leg_l": (-22, -1.5, drop * 0.18, 0.95, 0.54),
                  "leg_r": (22, 1.5, drop * 0.18, 0.95, 0.54)}, False),
                ({"torso": (3 * dx_a, 0.0, drop - 1.0, 1.07, 0.79),
                  "head": (18 * dx_a, 1.5 * dx_a, drop + 2.5, 1.0, 0.87),
                  "tail": (-12 * dx_a, 1.0 * dx_a, drop + 1.0, 1.02, 0.81),
                  "leg_front": (36 * dx_a, -1.5 * dx_a, drop * 0.15, 0.95, 0.54),
                  "leg_rear": (-32 * dx_a, 1.5 * dx_a, drop * 0.15, 0.95, 0.54),
                  "leg_l": (-22, -1.5, drop * 0.18, 0.95, 0.54),
                  "leg_r": (22, 1.5, drop * 0.18, 0.95, 0.54)}, False),
            ]
        elif action == "comer":
            durs = ACTION_DURS["comer"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            dip = max(6.0, cfg["target_h"] * 0.18)
            seq = [
                ({"torso": (5 * dx_a, 0.0, 2.0, 1.0, 0.98),
                  "head": (30 * dx_a, 2.5 * dx_a, dip, 1.0, 1.0),
                  "tail": (-5 * dx_a, 0.0, 1.5, 1.0, 1.0),
                  "leg_front": (-5 * dx_a, 0.0, 0.5, 1.0, 1.0),
                  "leg_rear": (4 * dx_a, 0.0, 0.5, 1.0, 1.0)}, False),
                ({"torso": (6.5 * dx_a, 0.0, 2.5, 1.0, 0.97),
                  "head": (36 * dx_a, 3.0 * dx_a, dip + 2.0, 1.0, 1.0),
                  "tail": (-2 * dx_a, 0.0, 2.0, 1.0, 1.0),
                  "leg_front": (-5 * dx_a, 0.0, 0.5, 1.0, 1.0),
                  "leg_rear": (4 * dx_a, 0.0, 0.5, 1.0, 1.0)}, False),
            ]
        else:  # galope (4q)
            durs = ACTION_DURS["galope"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            seq = [
                ({"torso": (-5 * dx_a, 2.0 * dx_a, -3.0, 1.04, 0.96), "head": (-4 * dx_a, 3.0 * dx_a, -3.0, 1, 1),
                  "tail": (12 * dx_a, 1.0 * dx_a, -3.0, 1, 1),
                  "leg_front": (-24 * dx_a, 2.0 * dx_a, -2.5, 1, 1), "leg_rear": (24 * dx_a, 1.0 * dx_a, -1.5, 1, 1),
                  "leg_l": (0, 0, -3.0, 1, 1), "leg_r": (0, 0, -2.0, 1, 1)}, False),
                ({"torso": (2 * dx_a, 0.0, 2.0, 0.96, 1.02), "head": (3 * dx_a, 0.0, 2.0, 1, 1),
                  "tail": (4 * dx_a, 0.0, 2.0, 1, 1),
                  "leg_front": (12 * dx_a, 0.0, 0.0, 1, 1), "leg_rear": (-12 * dx_a, 0.0, 0.0, 1, 1),
                  "leg_l": (0, 0, 1.0, 1, 1), "leg_r": (0, 0, 1.0, 1, 1)}, False),
                ({"torso": (4 * dx_a, 2.5 * dx_a, -1.5, 1.03, 0.98), "head": (2 * dx_a, 3.0 * dx_a, -1.5, 1, 1),
                  "tail": (10 * dx_a, 1.5 * dx_a, -1.5, 1, 1),
                  "leg_front": (-16 * dx_a, 2.0 * dx_a, -1.5, 1, 1), "leg_rear": (20 * dx_a, 1.5 * dx_a, -1.0, 1, 1),
                  "leg_l": (0, 0, -1.5, 1, 1), "leg_r": (0, 0, -2.5, 1, 1)}, False),
                ({"torso": (-2 * dx_a, 1.0 * dx_a, -3.5, 1.02, 0.98), "head": (-2 * dx_a, 1.5 * dx_a, -3.5, 1, 1),
                  "tail": (14 * dx_a, 0.5 * dx_a, -3.5, 1, 1),
                  "leg_front": (-8 * dx_a, 1.0 * dx_a, -3.0, 1, 1), "leg_rear": (8 * dx_a, 0.5 * dx_a, -3.0, 1, 1),
                  "leg_l": (0, 0, -3.5, 1, 1), "leg_r": (0, 0, -3.5, 1, 1)}, False),
            ]
    elif arch == "ave":
        if action == "parado":
            durs = ACTION_DURS["parado"]
            seq = [
                ({}, True),
                ({"torso": (0, 0, -0.5, 1, 1), "head": (-4 * sgn, 0, -1.0, 1, 1)}, False),
                ({"torso": (0, 0, -0.5, 1, 1), "head": (3 * sgn, 0.5 * sgn, -0.5, 1, 1)}, False),
                ({"torso": (0, 0, 0.5, 1, 1),  "head": (2 * sgn, 0, 0.5, 1, 1)}, False),
            ]
        elif action == "andar":
            durs = ACTION_DURS["andar4"]
            seq = [
                ({}, True),
                ({"torso": (-4 * sgn, 1 * sgn, -2.5, 1, 1), "head": (-3 * sgn, 1.5 * sgn, -2.5, 1, 1), "legs": (12 * sgn, 0.5 * sgn, -1.5, 1, 1)}, False),
                ({"torso": (3 * sgn, 0.5 * sgn, 1.0, 1, 1), "head": (4 * sgn, 0.5 * sgn, 1.5, 1, 1), "legs": (-6 * sgn, 0, 0.5, 1, 1)}, False),
                ({"torso": (-2 * sgn, 0, -1.0, 1, 1), "head": (0, 0, -1.0, 1, 1), "legs": (6 * sgn, 0, -0.5, 1, 1)}, False),
            ]
        else:  # voar (bater de asas + flutuação acima do chão)
            durs = ACTION_DURS["voar"]
            seq = [
                ({"torso": (-8 * sgn, 0, -6.0, 1.06, 0.94), "head": (-4 * sgn, 1 * sgn, -6.0, 1, 1), "legs": (22 * sgn, -1 * sgn, -5.0, 1, 1)}, False),
                ({"torso": (6 * sgn, 0, -9.0, 0.96, 1.08),  "head": (2 * sgn, 1 * sgn, -9.0, 1, 1),  "legs": (28 * sgn, -1 * sgn, -8.0, 1, 1)}, False),
                ({"torso": (-6 * sgn, 0, -7.5, 1.08, 0.92), "head": (-2 * sgn, 1 * sgn, -7.5, 1, 1), "legs": (25 * sgn, -1 * sgn, -6.5, 1, 1)}, False),
                ({"torso": (3 * sgn, 0, -5.0, 0.98, 1.04),  "head": (0, 1 * sgn, -5.0, 1, 1),        "legs": (20 * sgn, -1 * sgn, -4.5, 1, 1)}, False),
            ]
    elif arch == "saltador":
        if action == "parado":
            durs = ACTION_DURS["parado"]
            seq = [
                ({}, True),
                ({"torso": (0, 0, -0.5, 1, 1.03), "head": (-4 * sgn, 0, -1.0, 1, 1)}, False),
                ({"torso": (0, 0, -0.5, 1, 1.02), "head": (-2 * sgn, 0, -1.0, 1, 1)}, False),
                ({"torso": (0, 0, 0.5, 1.03, 0.97), "head": (2 * sgn, 0, 0.5, 1, 1)}, False),
            ]
        elif action == "dormir":
            durs = ACTION_DURS["dormir"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            seq = [
                ({"torso": (6 * dx_a, 0, 5.5, 1.08, 0.78), "head": (18 * dx_a, 1.5 * dx_a, 6.5, 1.0, 0.88),
                  "legs": (0, 0, 1.0, 1.05, 0.58)}, False),
                ({"torso": (6 * dx_a, 0, 4.8, 1.09, 0.81), "head": (16 * dx_a, 1.5 * dx_a, 6.0, 1.0, 0.89),
                  "legs": (0, 0, 1.0, 1.05, 0.58)}, False),
            ]
        else:  # andar (saltito com squash & stretch <= 12%)
            durs = ACTION_DURS["andar4"]
            seq = [
                ({}, True),
                ({"torso": (5 * sgn, -1 * sgn, 1.5, 1.08, 0.92), "head": (4 * sgn, -1 * sgn, 1.5, 1, 1), "legs": (0, -0.5 * sgn, 0.5, 1.06, 0.94)}, False),
                ({"torso": (-8 * sgn, 2 * sgn, -4.5, 0.95, 1.08), "head": (-6 * sgn, 2.5 * sgn, -4.5, 1, 1), "legs": (18 * sgn, 1.5 * sgn, -3.5, 1, 1)}, False),
                ({"torso": (3 * sgn, 1 * sgn, 1.0, 1.06, 0.94), "head": (3 * sgn, 1 * sgn, 1.0, 1, 1), "legs": (-8 * sgn, 0.5 * sgn, 0.5, 1, 1)}, False),
            ]
    else:  # ofidio (cobra)
        if action == "parado":
            durs = ACTION_DURS["parado"]
            seq = [
                ({}, True),
                ({"coil": (0, 0, 0, 1.02, 0.98), "head": (-4 * sgn, 0.5 * sgn, -1.0, 1, 1)}, False),
                ({"coil": (0, 0, 0, 0.98, 1.02), "head": (3 * sgn, -0.5 * sgn, -0.5, 1, 1)}, False),
                ({"coil": (0, 0, 0, 1.01, 0.99), "head": (-2 * sgn, 0, 0.5, 1, 1)}, False),
            ]
        elif action == "andar":
            durs = ACTION_DURS["andar4"]
            seq = [
                ({}, True),
                ({"coil": (0, -1.5 * sgn, 0.5, 1.06, 0.94), "head": (-5 * sgn, 1.0 * sgn, -1.0, 1, 1)}, False),
                ({"coil": (0, 1.5 * sgn, -0.5, 0.94, 1.06), "head": (4 * sgn, 1.5 * sgn, -0.5, 1, 1)}, False),
                ({"coil": (0, 0.5 * sgn, 0.5, 1.04, 0.96),  "head": (-2 * sgn, 0.5 * sgn, 0.5, 1, 1)}, False),
            ]
        else:  # atacar (recua enrolada -> bote rápido -> recupera)
            durs = ACTION_DURS["atacar"]
            dx_a = 0.0 if front_back else 1.0 * sgn
            seq = [
                ({"coil": (0, -2.0 * dx_a, 1.5, 0.94, 1.06), "head": (-10 * dx_a, -3.5 * dx_a, 2.0, 1, 1)}, False),
                ({"coil": (0, -3.0 * dx_a, 2.0, 0.92, 1.08), "head": (-14 * dx_a, -5.0 * dx_a, 2.5, 1, 1)}, False),
                ({"coil": (0, 3.5 * dx_a, -1.5, 1.10, 0.92), "head": (12 * dx_a, 8.0 * dx_a, -2.5, 1.06, 0.96)}, False),
                ({"coil": (0, 4.0 * dx_a, 0.5, 1.06, 0.95),  "head": (8 * dx_a, 7.0 * dx_a, 0.5, 1, 1)}, False),
                ({"coil": (0, 1.5 * dx_a, 0.5, 1.02, 0.98),  "head": (2 * dx_a, 2.5 * dx_a, 0.5, 1, 1)}, False),
            ]

    fs, ns = [], []
    for xfs, is_n in seq:
        f, n = render_pose(xfs, neutral=is_n)
        fs.append(f); ns.append(n)
    return fs, ns, durs


def load_sl_centered(sp: str) -> Image.Image:
    cfg = SPECIES_CFG[sp]
    fw, fh = cfg["frame"]
    px, py = cfg["pivot"]
    spx, spy = cfg["src_pivot"]
    raw = Image.open(S5_DIR / f"{sp}.png").convert("RGBA")
    out = Image.new("RGBA", (fw, fh), TRANS)
    out.alpha_composite(raw, (px - spx, py - spy))
    return out


def pack_strip(frames: list[Image.Image], fw: int, fh: int, max_w: int = 4096) -> tuple[Image.Image, int]:
    """Empacota em grade 2D (largura <= 4096 px) compatível com limite OpenGL/Godot (<= 16384 px)."""
    n = len(frames)
    cols = n if n * fw <= max_w else max(1, max_w // fw)
    rows = (n + cols - 1) // cols
    st = Image.new("RGBA", (fw * cols, fh * rows), TRANS)
    for i, f in enumerate(frames):
        st.alpha_composite(f, ((i % cols) * fw, (i // cols) * fh))
    return st, cols


def build_species_sheet(sp: str, dirs_available: dict[str, Image.Image]) -> dict:
    """Monta sheet completa, normal map `_n.png`, JSON canônico e audita no pixely v0.4.0."""
    cfg = SPECIES_CFG[sp]
    fw, fh = cfg["frame"]
    px, py = cfg["pivot"]
    sp_dir = OUT_BASE / sp
    sp_dir.mkdir(parents=True, exist_ok=True)

    all_f, all_n, f_meta, t_meta = [], [], [], []
    zero_diff_ok = True

    for action in cfg["actions"]:
        for d in DIR8_ORDER:
            if d not in dirs_available:
                continue
            fs, ns, durs = animate_direction(dirs_available[d], cfg, d, action)
            if d == "sl" and action in ("parado", "andar"):
                ref = dirs_available["sl"]
                diff = sum(1 for y in range(fh) for x in range(fw) if fs[0].getpixel((x, y)) != ref.getpixel((x, y)))
                if diff != 0:
                    zero_diff_ok = False
            start = len(all_f)
            for qi, (f, n) in enumerate(zip(fs, ns)):
                idx = len(all_f)
                all_f.append(f)
                all_n.append(n)
                f_meta.append({"frame": idx, "x": idx * fw, "y": 0, "w": fw, "h": fh, "duration": durs[qi]})
            t_meta.append({"name": f"{action}_{d}", "from": start, "to": len(all_f) - 1, "direction": "forward"})

    suffix = "8dir" if len(dirs_available) == 8 else "sl_so"
    png_p = sp_dir / f"{sp}_{suffix}.png"
    nrm_p = sp_dir / f"{sp}_{suffix}_n.png"
    jsn_p = sp_dir / f"{sp}_{suffix}.json"
    sheet_im, cols = pack_strip(all_f, fw, fh)
    norm_im, _ = pack_strip(all_n, fw, fh)
    sheet_im.save(png_p)
    norm_im.save(nrm_p)
    for fm in f_meta:
        idx = fm["frame"]
        fm["x"] = (idx % cols) * fw
        fm["y"] = (idx // cols) * fh
    meta = {
        "frameSize": {"w": fw, "h": fh},
        "frames": f_meta,
        "image": png_p.name,
        "scale": 1,
        "size": {"w": sheet_im.width, "h": sheet_im.height},
        "tags": t_meta,
        "pivot": {"x": px, "y": py},
        "pixelsPerUnit": PPU,
    }
    jsn_p.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Auditoria automática pixely v0.4.0 (-sheet -paleta -normal-map)
    r = subprocess.run(
        ["pixely", "checar", str(png_p), "-sheet", f"{fw}x{fh}", "-paleta", str(PAL_PATH), "-normal-map", str(nrm_p), "-realismo", "realista"],
        capture_output=True, text=True,
    )
    ch = json.loads(r.stdout)
    # Revisa q0 e o frame de pico de ação de SL
    conf_tot = 0
    with tempfile.TemporaryDirectory() as td:
        sample_idxs = sorted({0, min(1, len(all_f) - 1), len(all_f) // 2, len(all_f) - 2})
        for si in sample_idxs:
            qp = Path(td) / f"q{si}.png"
            all_f[si].save(qp)
            rr = subprocess.run(["pixely", "revisar", str(qp), "-paleta", str(PAL_PATH), "-realismo", "realista"], capture_output=True, text=True)
            rv = json.loads(rr.stdout)
            conf_tot += sum(1 for x in rv.get("defeitos", []) if x.get("estado") == "confirmada")

    return {
        "sp": sp, "dirs": len(dirs_available), "frames": len(all_f), "tags": len(t_meta),
        "zero_diff": zero_diff_ok,
        "fora_pal": ch["paleta"]["fora_cores"],
        "alfa_parcial": ch["alfa_parcial"],
        "normal_ok": ch["normal_map"]["valido"],
        "borda_ok": ch["passa"]["sem_borda_cortada"],
        "conf": conf_tot,
    }


def validate_all_base_sl_so() -> None:
    print("=== VALIDANDO ENGINE UNIVERSAL CONCEPT-PIXEL CUTOUT (12 ESPÉCIES BASE · SL + SO) ===")
    for sp in SPECIES_CFG:
        sl = load_sl_centered(sp)
        so = relight_mirror_top_left(sl)
        res = build_species_sheet(sp, {"sl": sl, "so": so})
        print(f"  {sp:8s}: {res['frames']:2d}q ({res['tags']:2d} tags) | 0px_diff={res['zero_diff']} | "
              f"pal_fora={res['fora_pal']} | normal_ok={res['normal_ok']} | borda_ok={res['borda_ok']} | pixely_conf={res['conf']}")


def ingest_turnaround(sp: str, raw_jpg: str) -> None:
    cfg = SPECIES_CFG[sp]
    fw, fh = cfg["frame"]
    px, py = cfg["pivot"]
    raw_views = split_4_views(Path(raw_jpg), ["s", "l", "nl", "n"], skip_red_hue=(sp == "galinha"))
    vdir = OUT_BASE / sp / "vistas"
    vdir.mkdir(parents=True, exist_ok=True)

    dirs = {"sl": load_sl_centered(sp)}
    for d in ("s", "l", "nl", "n"):
        dirs[d] = normalize_view_to_frame(raw_views[d], fw, fh, cfg["target_h"], py)
    dirs["so"] = relight_mirror_top_left(dirs["sl"])
    dirs["o"]  = relight_mirror_top_left(dirs["l"])
    dirs["no"] = relight_mirror_top_left(dirs["nl"])
    for d, im in dirs.items():
        im.save(vdir / f"{sp}_{d}.png")
    res = build_species_sheet(sp, dirs)
    print(f"Turnaround 8-dir completo para {sp}: {res}")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "validar-base"
    if cmd == "validar-base":
        validate_all_base_sl_so()
    elif cmd == "fatiar" and len(sys.argv) >= 4:
        ingest_turnaround(sys.argv[2], sys.argv[3])
    else:
        print("Uso: fauna_8dir_engine.py [validar-base | fatiar <especie> <raw.jpg>]")
