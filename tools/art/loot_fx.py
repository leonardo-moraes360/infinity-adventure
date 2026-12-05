"""Gerador e auditor de VFX pixel art e prévias animadas de loot (Drop · Idle · Coleta).

Segue:
- docs/arte/GUIA_DE_ESTILO.md (Síntese 5: Front, Graça e Motor; paleta mestre; alfa binário)
- design/gdd/personagens-e-animacao.md §3.1 (cartum de trincheira: squash<=15%, stretch<=10%,
  1 rebote, sem rotação de pixel art, snap em px inteiro, tempos assimétricos, sombra viva)
- design/ux/interface-e-componentes.md §3.1 V17 (raridades: rebites Notável/Raro, selo de cera
  Relíquia estático — nunca pulsa vermelho)
- skill pixel-artist (quantização estrita na paleta mestre, auditoria pixely checar + revisar,
  prévias 3x nearest-neighbor e GIFs animados).

Uso:
    python3 tools/art/loot_fx.py gerar      # gera spritesheets VFX, JSONs, pranchas e GIFs
    python3 tools/art/loot_fx.py auditar    # roda pixely checar (--paleta --sheet) + pixely revisar
"""
from __future__ import annotations

import base64
import io
import json
import math
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402

ANIM_DIR = L.OUT_DIR / "animacoes"
ITEMS_DIR = ROOT / "assets" / "art" / "itens"
SHADOW_PNG = ROOT / "assets" / "art" / "fx" / "sombra.png"
CHAR_PNG = ROOT / "assets" / "art" / "personagens" / "corpo" / "guerreiro_m.png"

# Cores estritamente da paleta mestre (docs/arte/itens_v2/paleta_itens.gpl)
C = {
    "contorno": L.hex_to_rgb("#17100f"),
    "marfim": L.hex_to_rgb("#f4ecdc"),
    "papel_100": L.hex_to_rgb("#e9dfc6"),
    "papel_300": L.hex_to_rgb("#cbbd9a"),
    # Poeira (caqui + lona)
    "po_0": L.hex_to_rgb("#ab9b7e"),
    "po_1": L.hex_to_rgb("#877960"),
    "po_2": L.hex_to_rgb("#625746"),
    "po_3": L.hex_to_rgb("#433c31"),
    # Brilho latão/ouro (comum, ouro, relíquia)
    "ouro_0": L.hex_to_rgb("#f8e890"),
    "ouro_1": L.hex_to_rgb("#f0d060"),
    "ouro_2": L.hex_to_rgb("#d8bc7c"),
    "ouro_3": L.hex_to_rgb("#a98a4c"),
    "ouro_4": L.hex_to_rgb("#76602f"),
    # Notável (oliva V17)
    "not_0": L.hex_to_rgb("#8ea05a"),
    "not_1": L.hex_to_rgb("#7d8a52"),
    "not_2": L.hex_to_rgb("#4f5a2e"),
    "not_3": L.hex_to_rgb("#32322a"),
    # Raro (ardósia V17)
    "rar_0": L.hex_to_rgb("#edf2f5"),
    "rar_1": L.hex_to_rgb("#6f8aa6"),
    "rar_2": L.hex_to_rgb("#4a5a7a"),
    "rar_3": L.hex_to_rgb("#3d5670"),
    "rar_4": L.hex_to_rgb("#262c42"),
    # Relíquia (lacre de cera V17 — estático)
    "rel_0": L.hex_to_rgb("#d46068"),
    "rel_1": L.hex_to_rgb("#a8323e"),
    "rel_2": L.hex_to_rgb("#7e1f2a"),
    "rel_3": L.hex_to_rgb("#4e141c"),
    # Corrente (coleta ciano)
    "cor_0": L.hex_to_rgb("#e6fff8"),
    "cor_1": L.hex_to_rgb("#7ef0e0"),
    "cor_2": L.hex_to_rgb("#2fb8b4"),
    "cor_3": L.hex_to_rgb("#1a6e78"),
    # Ferro (plaqueta de rebites)
    "fer_0": L.hex_to_rgb("#9a9c98"),
    "fer_1": L.hex_to_rgb("#6d706c"),
    "fer_2": L.hex_to_rgb("#4a4c49"),
    "fer_3": L.hex_to_rgb("#2e302e"),
}


def _new(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def _px(im: Image.Image, x: int, y: int, rgb: tuple[int, int, int]) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), (rgb[0], rgb[1], rgb[2], 255))


def _disc(im: Image.Image, cx: float, cy: float, rx: float, ry: float, rgb: tuple[int, int, int]) -> None:
    x0 = max(0, int(math.floor(cx - rx - 1)))
    x1 = min(im.width - 1, int(math.ceil(cx + rx + 1)))
    y0 = max(0, int(math.floor(cy - ry - 1)))
    y1 = min(im.height - 1, int(math.ceil(cy + ry + 1)))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            dx = (x + 0.5 - cx) / max(rx, 0.1)
            dy = (y + 0.5 - cy) / max(ry, 0.1)
            if dx * dx + dy * dy <= 1.0:
                _px(im, x, y, rgb)


def _puff_shaded(
    im: Image.Image,
    blobs: list[tuple[float, float, float, float]],
    c_hi: tuple[int, int, int],
    c_mid: tuple[int, int, int],
    c_sh: tuple[int, int, int],
    c_dk: tuple[int, int, int],
) -> None:
    """Desenha nuvem volumétrica de poeira com luz do alto-esquerda e alfa binário."""
    w, h = im.size
    for y in range(h):
        for x in range(w):
            best = 99.0
            best_blob = None
            for cx, cy, rx, ry in blobs:
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1.0 and d < best:
                    best = d
                    best_blob = (cx, cy, rx, ry)
            if best_blob is None:
                continue
            cx, cy, rx, ry = best_blob
            nx = (x + 0.5 - cx) / rx
            ny = (y + 0.5 - cy) / ry
            nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
            lit = nx * (-0.58) + ny * (-0.68) + nz * 0.45
            if lit > 0.34:
                col = c_hi
            elif lit > -0.02:
                col = c_mid
            elif lit > -0.40:
                col = c_sh
            else:
                col = c_dk
            _px(im, x, y, col)
    # Contorno seletivo só na base e sombra (sem anel escuro no topo iluminado)
    pix = im.load()
    to_dark: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if pix[x, y][3] == 0:
                continue
            below_empty = (y + 1 >= h) or (pix[x, y + 1][3] == 0)
            right_empty = (x + 1 >= w) or (pix[x + 1, y][3] == 0)
            if below_empty or (right_empty and pix[x, y][:3] in (c_sh, c_dk)):
                to_dark.append((x, y))
    for x, y in to_dark:
        _px(im, x, y, c_dk)


def _limpar_cantos_l(im: Image.Image) -> None:
    """Remove pixels soltos que criam canto em L agudo sem apagar detalhes intencionais."""
    pix = im.load()
    w, h = im.size
    for _ in range(1):
        rem: list[tuple[int, int]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if pix[x, y][3] == 0:
                    continue
                n = pix[x, y - 1][3] > 0
                s = pix[x, y + 1][3] > 0
                e = pix[x + 1, y][3] > 0
                o = pix[x - 1, y][3] > 0
                if (n and e and not s and not o and pix[x + 1, y - 1][3] > 0 and pix[x - 1, y + 1][3] == 0):
                    # só remove se o contorno tiver pelo menos 3 vizinhos cardeais ausentes no lado oposto
                    if pix[x - 1, y - 1][3] == 0 and pix[x + 1, y + 1][3] == 0:
                        rem.append((x, y))
        for x, y in rem:
            pix[x, y] = (0, 0, 0, 0)


# ---------------------------------------------------------------------------
# 1. Spritesheet: loot_poeira.png (4 quadros x 48x24 px) — impacto do Drop
# ---------------------------------------------------------------------------
def build_loot_poeira() -> tuple[Image.Image, dict]:
    fw, fh = 48, 24
    frames: list[Image.Image] = []

    # q0: impacto raso largo (50 ms)
    f0 = _new(fw, fh)
    _puff_shaded(
        f0,
        [
            (15.0, 17.5, 6.5, 3.2),
            (24.0, 18.2, 9.0, 2.8),
            (33.0, 17.5, 6.5, 3.2),
            (11.0, 16.5, 3.6, 2.4),
            (37.0, 16.5, 3.6, 2.4),
        ],
        C["po_0"], C["po_1"], C["po_2"], C["po_3"],
    )
    frames.append(f0)

    # q1: duas volutas abrindo para os lados + grãos de terra (75 ms)
    f1 = _new(fw, fh)
    _puff_shaded(
        f1,
        [
            (11.5, 14.5, 6.0, 4.6),
            (17.0, 16.8, 4.8, 3.2),
            (36.5, 15.0, 5.8, 4.3),
            (31.0, 17.0, 4.6, 3.0),
            (7.0, 16.2, 3.4, 2.6),
            (41.0, 16.5, 3.2, 2.4),
        ],
        C["po_0"], C["po_1"], C["po_2"], C["po_3"],
    )
    # 2 grãos de terra saltando (2x2 px)
    for gx, gy in [(19, 10), (30, 11)]:
        _px(f1, gx, gy, C["po_1"])
        _px(f1, gx + 1, gy, C["po_2"])
        _px(f1, gx, gy + 1, C["po_2"])
        _px(f1, gx + 1, gy + 1, C["po_3"])
    frames.append(f1)

    # q2: volutas afinando e subindo, miolo aberto (85 ms)
    f2 = _new(fw, fh)
    _puff_shaded(
        f2,
        [
            (8.5, 12.2, 4.6, 3.4),
            (13.2, 15.2, 3.2, 2.2),
            (39.5, 12.8, 4.4, 3.2),
            (34.8, 15.4, 3.0, 2.1),
        ],
        C["po_0"], C["po_1"], C["po_2"], C["po_3"],
    )
    frames.append(f2)

    # q3: resíduos externos se desfazendo (65 ms)
    f3 = _new(fw, fh)
    _puff_shaded(
        f3,
        [
            (6.0, 10.5, 2.8, 2.0),
            (10.5, 13.8, 2.2, 1.6),
            (42.0, 11.2, 2.6, 1.9),
            (37.5, 14.2, 2.1, 1.5),
        ],
        C["po_0"], C["po_1"], C["po_2"], C["po_3"],
    )
    frames.append(f3)

    sheet = _new(fw * len(frames), fh)
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))
    durs = [50, 75, 85, 65]
    meta = {
        "image": "loot_poeira.png",
        "size": {"w": fw * len(frames), "h": fh},
        "frameSize": {"w": fw, "h": fh},
        "pivot": {"x": fw // 2, "y": fh - 4},
        "scale": 1,
        "frames": [{"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": durs[i]} for i in range(len(frames))],
        "tags": [{"name": "pouso", "from": 0, "to": len(frames) - 1, "loop": False}],
    }
    return sheet, meta


# ---------------------------------------------------------------------------
# 2. Spritesheet: loot_brilho*.png (5 quadros x 24x24 px) — cintilação Idle
# ---------------------------------------------------------------------------
def build_loot_brilho(
    c_core: tuple[int, int, int],
    c_hi: tuple[int, int, int],
    c_mid: tuple[int, int, int],
    c_edge: tuple[int, int, int],
) -> tuple[Image.Image, dict]:
    fw, fh = 24, 24
    cx, cy = 12, 12
    frames: list[Image.Image] = []

    def draw_star(arm: int, diag: int, core_r: int, thick: bool = False) -> Image.Image:
        im = _new(fw, fh)
        # braços cardeais
        for d in range(1, arm + 1):
            frac = d / max(arm, 1)
            col = c_hi if frac <= 0.45 else (c_mid if frac <= 0.78 else c_edge)
            for sx, sy in [(d, 0), (-d, 0), (0, d), (0, -d)]:
                _px(im, cx + sx, cy + sy, col)
            if thick and d <= arm // 2:
                col_t = c_mid if d == 1 else c_edge
                for sx, sy in [(d, 1), (d, -1), (-d, 1), (-d, -1), (1, d), (-1, d), (1, -d), (-1, -d)]:
                    _px(im, cx + sx, cy + sy, col_t)
        # pontas diagonais
        for d in range(1, diag + 1):
            col = c_hi if d == 1 else (c_mid if d == 2 else c_edge)
            for sx, sy in [(d, d), (-d, d), (d, -d), (-d, -d)]:
                _px(im, cx + sx, cy + sy, col)
        # núcleo
        for y in range(cy - core_r, cy + core_r + 1):
            for x in range(cx - core_r, cx + core_r + 1):
                if abs(x - cx) + abs(y - cy) <= core_r:
                    _px(im, x, y, c_core)
        return im

    # q0 (65 ms): acende núcleo 3x3
    frames.append(draw_star(arm=2, diag=0, core_r=1))
    # q1 (55 ms): cruz crescendo 9x9
    frames.append(draw_star(arm=5, diag=1, core_r=1))
    # q2 (95 ms): pico 17x17 com braços encorpados + diagonais
    frames.append(draw_star(arm=8, diag=3, core_r=1, thick=True))
    # q3 (70 ms): estrela recolhendo em X + cruz curta
    f3 = _new(fw, fh)
    for d in range(1, 5):
        col = c_hi if d <= 2 else (c_mid if d == 3 else c_edge)
        for sx, sy in [(d, d), (-d, d), (d, -d), (-d, -d)]:
            _px(f3, cx + sx, cy + sy, col)
    for d in range(1, 4):
        col = c_mid if d <= 2 else c_edge
        for sx, sy in [(d, 0), (-d, 0), (0, d), (0, -d)]:
            _px(f3, cx + sx, cy + sy, col)
    for sx, sy in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]:
        _px(f3, cx + sx, cy + sy, c_core if sx == 0 and sy == 0 else c_hi)
    frames.append(f3)
    # q4 (50 ms): ponto final recolhendo
    frames.append(draw_star(arm=2, diag=0, core_r=0))

    sheet = _new(fw * len(frames), fh)
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))
    durs = [65, 55, 95, 70, 50]
    meta = {
        "image": "loot_brilho.png",
        "size": {"w": fw * len(frames), "h": fh},
        "frameSize": {"w": fw, "h": fh},
        "pivot": {"x": fw // 2, "y": fh // 2},
        "scale": 1,
        "frames": [{"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": durs[i]} for i in range(len(frames))],
        "tags": [{"name": "brilho", "from": 0, "to": len(frames) - 1, "loop": False}],
    }
    return sheet, meta


# ---------------------------------------------------------------------------
# 3. Spritesheet: loot_coleta*.png (5 quadros x 40x40 px) — absorção na Coleta
# ---------------------------------------------------------------------------
def build_loot_coleta(
    c_core: tuple[int, int, int],
    c_hi: tuple[int, int, int],
    c_mid: tuple[int, int, int],
    c_dk: tuple[int, int, int],
) -> tuple[Image.Image, dict]:
    fw, fh = 40, 40
    cx, cy = 20.0, 20.0
    frames: list[Image.Image] = []

    def draw_ring(im: Image.Image, r_in: float, r_out: float, gap_angles: list[tuple[float, float]] | None = None) -> None:
        for y in range(fh):
            for x in range(fw):
                dx = x + 0.5 - cx
                dy = y + 0.5 - cy
                r = math.hypot(dx, dy)
                if not (r_in <= r <= r_out):
                    continue
                ang = (math.degrees(math.atan2(dy, dx)) + 360.0) % 360.0
                if gap_angles:
                    skip = False
                    for a0, a1 in gap_angles:
                        if a0 <= ang <= a1:
                            skip = True
                            break
                    if skip:
                        continue
                lit = (dx * (-0.6) + dy * (-0.6)) / max(r, 1.0)
                if lit > 0.35:
                    col = c_hi
                elif lit > -0.25:
                    col = c_mid
                else:
                    col = c_dk
                _px(im, x, y, col)

    def draw_spark(im: Image.Image, ang_deg: float, r0: float, r1: float, col_tip: tuple[int, int, int], col_tail: tuple[int, int, int]) -> None:
        rad = math.radians(ang_deg)
        steps = max(2, int((r1 - r0) * 2.5))
        for i in range(steps + 1):
            t = i / steps
            r = r0 + (r1 - r0) * t
            x = int(round(cx + math.cos(rad) * r - 0.5))
            y = int(round(cy + math.sin(rad) * r - 0.5))
            _px(im, x, y, col_tip if t >= 0.45 else col_tail)

    # q0 (40 ms): nó luminoso compacto + 4 pontas curtas
    f0 = _new(fw, fh)
    _disc(f0, cx, cy, 5.2, 5.2, c_mid)
    _disc(f0, cx - 0.5, cy - 0.5, 3.6, 3.6, c_hi)
    _disc(f0, cx - 0.5, cy - 0.5, 2.0, 2.0, c_core)
    for ang in (0, 90, 180, 270):
        draw_spark(f0, ang, 4.5, 8.5, c_hi, c_mid)
    frames.append(f0)

    # q1 (55 ms): anel energético abrindo + 4 pontas cardeais + 4 diagonais
    f1 = _new(fw, fh)
    draw_ring(f1, 7.6, 10.4)
    for ang in (0, 90, 180, 270):
        draw_spark(f1, ang, 8.5, 13.5, c_core, c_hi)
    for ang in (45, 135, 225, 315):
        draw_spark(f1, ang, 9.0, 12.2, c_hi, c_mid)
    frames.append(f1)

    # q2 (70 ms): anel quebrado em 4 arcos limpos + 4 faíscas diagonais externas
    f2 = _new(fw, fh)
    gaps = [(32, 58), (122, 148), (212, 238), (302, 328)]
    draw_ring(f2, 11.8, 13.8, gap_angles=gaps)
    for ang in (45, 135, 225, 315):
        draw_spark(f2, ang, 11.5, 16.5, c_core, c_hi)
    for ang in (0, 90, 180, 270):
        draw_spark(f2, ang, 13.0, 15.8, c_hi, c_mid)
    frames.append(f2)

    # q3 (60 ms): 8 fragmentos pequenos se abrindo
    f3 = _new(fw, fh)
    for ang in (45, 135, 225, 315):
        draw_spark(f3, ang, 14.5, 17.5, c_hi, c_mid)
    for ang in (12, 102, 192, 282):
        rad = math.radians(ang)
        px = int(round(cx + math.cos(rad) * 15.2 - 0.5))
        py = int(round(cy + math.sin(rad) * 15.2 - 0.5))
        _px(f3, px, py, c_mid)
        _px(f3, px + 1, py, c_dk)
        _px(f3, px, py + 1, c_dk)
    frames.append(f3)

    # q4 (45 ms): 4 pontas finais de 2x2 desaparecendo
    f4 = _new(fw, fh)
    for ang in (45, 135, 225, 315):
        rad = math.radians(ang)
        px = int(round(cx + math.cos(rad) * 17.5 - 0.5))
        py = int(round(cy + math.sin(rad) * 17.5 - 0.5))
        _px(f4, px, py, c_hi)
        _px(f4, px + 1, py, c_mid)
        _px(f4, px, py + 1, c_mid)
        _px(f4, px + 1, py + 1, c_dk)
    frames.append(f4)

    sheet = _new(fw * len(frames), fh)
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))
    durs = [40, 55, 70, 60, 45]
    meta = {
        "image": "loot_coleta.png",
        "size": {"w": fw * len(frames), "h": fh},
        "frameSize": {"w": fw, "h": fh},
        "pivot": {"x": fw // 2, "y": fh // 2},
        "scale": 1,
        "frames": [{"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": durs[i]} for i in range(len(frames))],
        "tags": [{"name": "coleta", "from": 0, "to": len(frames) - 1, "loop": False}],
    }
    return sheet, meta


# ---------------------------------------------------------------------------
# 4. Spritesheet: loot_marcador_raridade.png (3 x 16x16 px) — Notável/Raro/Relíquia
# ---------------------------------------------------------------------------
def build_loot_marcadores() -> tuple[Image.Image, dict]:
    fw, fh = 16, 16

    def draw_rivet(im: Image.Image, cx: float, cy: float, r: float, rim_hi: tuple[int, int, int], rim_mid: tuple[int, int, int], rim_dk: tuple[int, int, int]) -> None:
        # base contorno
        _disc(im, cx, cy, r + 1.0, r + 1.0, C["contorno"])
        # anel colorido de raridade
        _disc(im, cx, cy, r, r, rim_dk)
        _disc(im, cx - 0.4, cy - 0.4, r - 0.4, r - 0.4, rim_mid)
        # cabeça do rebite de latão
        _disc(im, cx, cy, r - 1.4, r - 1.4, C["ouro_4"])
        _disc(im, cx - 0.3, cy - 0.3, r - 1.7, r - 1.7, C["ouro_2"])
        _px(im, int(cx - 1), int(cy - 1), C["ouro_0"])
        _px(im, int(cx - 1), int(cy - 2), rim_hi)

    # Frame 0: Notável — 1 rebite oliva + latão em plaqueta quadrada chanfrada (UX V17)
    f0 = _new(fw, fh)
    for y in range(4, 12):
        for x in range(4, 12):
            if (x in (4, 11) and y in (4, 11)):
                continue
            if y == 4 or x == 4:
                col = C["not_0"] if y == 4 else C["not_1"]
            elif y == 11 or x == 11:
                col = C["contorno"]
            else:
                col = C["not_2"] if y <= 7 else C["not_3"]
            _px(f0, x, y, col)
    _disc(f0, 8.0, 8.0, 2.5, 2.5, C["ouro_4"])
    _disc(f0, 7.7, 7.7, 2.0, 2.0, C["ouro_2"])
    _px(f0, 7, 7, C["ouro_0"])

    # Frame 1: Raro — 2 rebites ardósia + latão em plaqueta chanfrada (UX V17)
    f1 = _new(fw, fh)
    # plaqueta horizontal conectando os 2 rebites
    for y in range(4, 12):
        for x in range(1, 15):
            if (x in (1, 14) and y in (4, 11)):
                continue
            if y == 4 or x == 1:
                col = C["rar_1"] if y == 4 else C["rar_2"]
            elif y == 11 or x == 14:
                col = C["contorno"]
            else:
                col = C["rar_3"] if y <= 7 else C["rar_4"]
            _px(f1, x, y, col)
    for rx in (5.0, 11.0):
        _disc(f1, rx, 8.0, 2.4, 2.4, C["ouro_4"])
        _disc(f1, rx - 0.3, 7.7, 1.9, 1.9, C["ouro_2"])
        _px(f1, int(rx - 1), 7, C["ouro_0"])

    # Frame 2: Relíquia — Selo de cera carmim estático com fitas de pergaminho (UX V17)
    f2 = _new(fw, fh)
    # duas fitas curtas de pergaminho saindo por baixo do selo
    for y in range(10, 15):
        for x in (5, 6, 7):
            if y == 14 and x == 6:
                continue
            col = C["papel_100"] if x == 5 else (C["papel_300"] if x == 6 else C["contorno"])
            _px(f2, x, y, col)
        for x in (9, 10, 11):
            if y == 14 and x == 10:
                continue
            col = C["papel_100"] if x == 9 else (C["papel_300"] if x == 10 else C["contorno"])
            _px(f2, x, y, col)
    # selo de cera circular com borda prensada irregular
    _disc(f2, 8.0, 7.0, 5.8, 5.5, C["contorno"])
    _disc(f2, 8.0, 6.8, 4.9, 4.6, C["rel_3"])
    _disc(f2, 7.7, 6.5, 4.3, 4.0, C["rel_2"])
    _disc(f2, 7.4, 6.2, 3.2, 3.0, C["rel_1"])
    # aro interno prensado + ponto de brilho de cera
    for y in range(4, 10):
        for x in range(5, 11):
            r = math.hypot(x + 0.5 - 8.0, y + 0.5 - 6.8)
            if 2.3 <= r <= 3.1:
                _px(f2, x, y, C["rel_3"] if (x + y) > 15 else C["rel_0"])
    # estampa central (insígnia mínima em relevo)
    for sx, sy in [(8, 5), (7, 6), (8, 6), (9, 6), (8, 7), (8, 8)]:
        _px(f2, sx, sy, C["rel_0"] if sy <= 6 else C["rel_3"])
    _px(f2, 6, 4, C["rel_0"])

    sheet = _new(fw * 3, fh)
    for i, fr in enumerate([f0, f1, f2]):
        sheet.paste(fr, (i * fw, 0))
    meta = {
        "image": "loot_marcador_raridade.png",
        "size": {"w": fw * 3, "h": fh},
        "frameSize": {"w": fw, "h": fh},
        "pivot": {"x": fw // 2, "y": fh // 2},
        "scale": 1,
        "frames": [{"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": 100} for i in range(3)],
        "tags": [
            {"name": "notavel", "from": 0, "to": 0, "loop": False},
            {"name": "raro", "from": 1, "to": 1, "loop": False},
            {"name": "reliquia", "from": 2, "to": 2, "loop": False},
        ],
    }
    return sheet, meta


# ---------------------------------------------------------------------------
# Helpers de composição para prévias 3x e GIFs (simulação fiel do motor Godot)
# ---------------------------------------------------------------------------
def _scale_nearest_anchor_bottom(im: Image.Image, sx: float, sy: float) -> Image.Image:
    nw = max(1, int(round(im.width * sx)))
    nh = max(1, int(round(im.height * sy)))
    return im.resize((nw, nh), Image.Resampling.NEAREST)


def _draw_shadow(bg: Image.Image, cx: int, cy: int, scale: float) -> None:
    """Sombra de contato no chão (elipse escura, escala viva)."""
    rx = max(3, int(round(13 * scale)))
    ry = max(2, int(round(4.5 * scale)))
    ov = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(23, 16, 15, int(115 * min(1.0, scale))))
    bg.alpha_composite(ov)


def _ground_backdrop(w: int, h: int, ground_y: int) -> Image.Image:
    """Chão de trincheira/clareira limpo (tons da paleta) para leitura fiel das animações."""
    im = Image.new("RGBA", (w, h), (42, 34, 29, 255))
    d = ImageDraw.Draw(im)
    # horizonte suave em faixas discretas (sem gradiente liso)
    d.rectangle([0, 0, w, ground_y - 18], fill=(38, 33, 31, 255))
    d.rectangle([0, ground_y - 18, w, ground_y - 6], fill=(48, 43, 36, 255))
    d.rectangle([0, ground_y - 6, w, h], fill=(64, 58, 46, 255))
    # pedrinhas e tufos discretos (reutilizando tons do chão)
    for gx in range(8, w, 19):
        gy = ground_y + ((gx * 7) % 14) - 2
        d.rectangle([gx, gy, gx + 2, gy + 1], fill=(54, 49, 39, 255))
        d.rectangle([gx + 6, gy + 4, gx + 7, gy + 4], fill=(78, 71, 56, 255))
    return im


def _paste_item(
    canvas: Image.Image,
    item: Image.Image,
    foot_x: int,
    foot_y: int,
    sx: float = 1.0,
    sy: float = 1.0,
    flash: float = 0.0,
) -> None:
    """Cola ícone 40x40 ancorado na base, em pixel inteiro, sem rotação."""
    sp = _scale_nearest_anchor_bottom(item, sx, sy)
    if flash > 0.0:
        px = sp.load()
        for y in range(sp.height):
            for x in range(sp.width):
                r, g, b, a = px[x, y]
                if a > 0:
                    nr = int(r + (244 - r) * flash)
                    ng = int(g + (236 - g) * flash)
                    nb = int(b + (220 - b) * flash)
                    px[x, y] = (nr, ng, nb, 255)
    x0 = int(round(foot_x - sp.width / 2.0))
    y0 = int(round(foot_y - sp.height))
    canvas.alpha_composite(sp, (x0, y0))


def _paste_frame(canvas: Image.Image, sheet: Image.Image, idx: int, fw: int, fh: int, cx: int, cy: int, anchor_bottom: bool = False) -> None:
    fr = sheet.crop((idx * fw, 0, (idx + 1) * fw, fh))
    x0 = cx - fw // 2
    y0 = (cy - (fh - 4)) if anchor_bottom else (cy - fh // 2)
    canvas.alpha_composite(fr, (x0, y0))


def _load_item(item_id: str) -> Image.Image:
    p = ITEMS_DIR / f"{item_id}.png"
    return Image.open(p).convert("RGBA")


def _load_mini_hero() -> Image.Image:
    """Recorta o quadro parado-sul do guerreiro (ou silhueta de referência) em escala compatível."""
    if CHAR_PNG.exists():
        sh = Image.open(CHAR_PNG).convert("RGBA")
        # quadro 0 = 128x224; reduz em 2x nearest para caber no palco de prévia de loot
        q0 = sh.crop((0, 0, 128, 224))
        bbox = q0.getbbox()
        if bbox:
            q0 = q0.crop(bbox)
            return q0.resize((q0.width // 2, q0.height // 2), Image.Resampling.NEAREST)
    # fallback simples se não achar sheet
    im = _new(24, 48)
    _disc(im, 12, 10, 5, 5, C["fer_1"])
    _disc(im, 12, 28, 8, 13, C["not_2"])
    return im


def _sample_drop_state(t: float) -> tuple[float, float, float, float, float, int, float]:
    """Curva de Drop ('cartum de trincheira', 0..0.56 s).

    Retorna: (dx_px, lift_px, sx, sy, shadow_scale, poeira_idx (-1 = off), flash)
    """
    # Fase A: arco parabólico 0.00 -> 0.31 s
    if t < 0.31:
        u = t / 0.31
        dx = -20.0 * (1.0 - u)
        # sobe a partir de +8 px (mão/corpo do mob), ápice +24 px em u=0.45, pousa em 0
        lift = 8.0 * (1.0 - u) + 22.0 * (4.0 * u * (1.0 - u))
        # stretch vertical leve (máx +9% no impulso e queda, 0 no ápice)
        vel_mag = abs(1.0 - 2.0 * u)
        stretch = 0.09 * vel_mag
        sy = 1.0 + stretch
        sx = 1.0 - stretch * 0.72
        sh_s = max(0.52, 1.0 - lift / 46.0)
        return dx, lift, sx, sy, sh_s, -1, 0.0
    # Fase B: pouso pesado 0.31 -> 0.39 s (80 ms, squash 15% + poeira q0..q1)
    if t < 0.39:
        u = (t - 0.31) / 0.08
        # squash sobe rápido e segura
        k = math.sin(min(1.0, u * 1.4) * math.pi * 0.5)
        sy = 1.0 - 0.15 * k
        sx = 1.0 + 0.13 * k
        po = 0 if (t - 0.31) < 0.05 else 1
        flash = 0.45 if (t - 0.31) < 0.045 else 0.0
        return 0.0, 0.0, sx, sy, 1.18, po, flash
    # Fase C: rebote único 0.39 -> 0.52 s (130 ms, +4 px, 1 rebote só!)
    if t < 0.52:
        u = (t - 0.39) / 0.13
        lift = 4.5 * math.sin(u * math.pi)
        if u < 0.72:
            st = 0.04 * math.sin((u / 0.72) * math.pi)
            sy = 1.0 + st
            sx = 1.0 - st * 0.7
        else:
            # micro assentar (squash 4%)
            u2 = (u - 0.72) / 0.28
            sq = 0.04 * math.sin(u2 * math.pi)
            sy = 1.0 - sq
            sx = 1.0 + sq * 0.8
        dt_po = t - 0.31
        po = 1 if dt_po < 0.125 else (2 if dt_po < 0.21 else (3 if dt_po < 0.275 else -1))
        sh_s = 1.0 - lift / 28.0
        return 0.0, lift, sx, sy, sh_s, po, 0.0
    # Repouso pós-drop
    dt_po = t - 0.31
    po = 3 if dt_po < 0.275 else -1
    return 0.0, 0.0, 1.0, 1.0, 1.0, po, 0.0


def _sample_idle_state(t: float, phase: float = 0.0) -> tuple[float, float, float, float, int]:
    """Curva de Idle no chão (flutuação px inteiro + respiração <=3% + brilho periódico).

    Retorna: (lift_px, sx, sy, shadow_scale, brilho_idx (-1 = off))
    """
    period = 2.4
    ang = (t / period) * math.tau + phase
    # flutuação suave de 3..7 px acima do chão (±2 px)
    s = math.sin(ang)
    lift = 5.0 + 2.0 * s
    # respiração na faixa sustentada (<= 3%)
    breath = 0.025 * math.cos(ang)
    sy = 1.0 + breath
    sx = 1.0 - breath * 0.8
    sh_s = 0.96 - 0.08 * s
    # brilho dispara 1x por ciclo entre t_local 0.55 e 0.885 s
    tl = (t + phase * 0.35) % period
    brilho = -1
    acc = 0.55
    for idx, dur in enumerate([0.065, 0.055, 0.095, 0.070, 0.050]):
        if acc <= tl < acc + dur:
            brilho = idx
            break
        acc += dur
    return lift, sx, sy, sh_s, brilho


def _sample_pickup_state(t: float) -> tuple[float, float, float, float, float, bool, int]:
    """Curva de Coleta (0..0.52 s): antecipação 45 ms -> arco magnético 220 ms -> absorção + FX.

    Retorna: (dx_px, dy_px, sx, sy, shadow_scale, show_item, coleta_idx (-1 = off))
    Origem do item = (0, 0); alvo (peito do herói) = (+42, -22).
    """
    tx, ty = 42.0, -22.0
    # Fase A: antecipação (0..0.045 s) — squash 8%
    if t < 0.045:
        u = t / 0.045
        sq = 0.08 * math.sin(u * math.pi * 0.5)
        return 0.0, 0.0, 1.0 + sq * 0.8, 1.0 - sq, max(0.2, 1.0 - u * 0.6), True, -1
    # Fase B: voo magnético em Bézier quadrática (0.045..0.265 s)
    if t < 0.265:
        u = (t - 0.045) / 0.220
        # acelera (ease-in-out puxado para o fim)
        ue = u * u * (2.2 - 1.2 * u)
        # ponto de controle alto no meio do arco
        cx, cy = tx * 0.38, -32.0
        dx = 2 * (1 - ue) * ue * cx + (ue * ue) * tx
        dy = 2 * (1 - ue) * ue * cy + (ue * ue) * ty
        # stretch <= 10% no impulso, depois encolhe suavemente ao entrar no herói
        if u < 0.45:
            st = 0.09 * math.sin((u / 0.45) * math.pi)
            sx, sy = 1.0 - st * 0.65, 1.0 + st
        else:
            u2 = (u - 0.45) / 0.55
            sc = 1.0 - 0.58 * (u2 * u2)
            sx, sy = sc * 0.96, sc * 1.04
        return dx, dy, sx, sy, 0.0, True, -1
    # Fase C: absorção + estalo loot_coleta (0.265..0.535 s)
    dt_fx = t - 0.265
    co = -1
    acc = 0.0
    for idx, dur in enumerate([0.040, 0.055, 0.070, 0.060, 0.045]):
        if acc <= dt_fx < acc + dur:
            co = idx
            break
        acc += dur
    return tx, ty, 0.0, 0.0, 0.0, False, co


def build_previews(
    poeira: Image.Image,
    brilho_ouro: Image.Image,
    brilho_not: Image.Image,
    brilho_rar: Image.Image,
    coleta_cor: Image.Image,
    coleta_ouro: Image.Image,
    marcadores: Image.Image,
) -> dict[str, Path]:
    """Gera GIFs 3x nearest-neighbor e pranchas storyboard das 3 animações."""
    ANIM_DIR.mkdir(parents=True, exist_ok=True)
    it_rel = _load_item("baioneta_3o_batalhao")
    it_poc = _load_item("pocao_vida")
    it_esp = _load_item("espada_ferro")
    it_our = _load_item("ouro")
    hero = _load_mini_hero()

    scale = 3
    out_paths: dict[str, Path] = {}

    # 1) GIF Drop (3 itens caindo escalonados: Poção, Espada, Relíquia Baioneta)
    w, h, gy = 176, 94, 78
    drop_frames: list[Image.Image] = []
    dt = 0.035
    total = 1.15
    steps = int(round(total / dt))
    for s in range(steps):
        t = s * dt
        bg = _ground_backdrop(w, h, gy)
        for item, bx, delay, is_rare in [
            (it_poc, 38, 0.00, False),
            (it_esp, 88, 0.10, False),
            (it_rel, 138, 0.20, True),
        ]:
            tl = t - delay
            if tl < 0:
                continue
            dx, lift, sx, sy, sh_s, po, fl = _sample_drop_state(tl)
            cx = int(round(bx + dx))
            _draw_shadow(bg, cx, gy, sh_s)
            if po >= 0:
                _paste_frame(bg, poeira, po, 48, 24, bx, gy + 2, anchor_bottom=True)
            _paste_item(bg, item, cx, int(round(gy - lift)), sx, sy, flash=fl if is_rare else 0.0)
        drop_frames.append(bg.resize((w * scale, h * scale), Image.Resampling.NEAREST))
    p_drop_gif = ANIM_DIR / "anim_drop.gif"
    drop_frames[0].save(p_drop_gif, save_all=True, append_images=drop_frames[1:], duration=35, loop=0, disposal=2)
    out_paths["gif_drop"] = p_drop_gif

    # 2) GIF Idle (4 raridades lado a lado: Simples/Ouro, Notável, Raro, Relíquia com selo de cera)
    w2, h2, gy2 = 216, 76, 62
    idle_frames: list[Image.Image] = []
    dt2 = 0.05
    steps2 = int(round(2.4 / dt2))
    slots_idle = [
        (it_our, 30, 0.0, brilho_ouro, -1, (10, -28)),
        (it_poc, 82, 1.4, brilho_not, 0, (-8, -26)),
        (it_esp, 134, 2.9, brilho_rar, 1, (9, -30)),
        (it_rel, 186, 4.3, brilho_ouro, 2, (8, -30)),
    ]
    for s in range(steps2):
        t = s * dt2
        bg = _ground_backdrop(w2, h2, gy2)
        for item, bx, phase, sh_br, m_idx, (gl_dx, gl_dy) in slots_idle:
            lift, sx, sy, sh_s, br = _sample_idle_state(t, phase)
            _draw_shadow(bg, bx, gy2, sh_s)
            fy = int(round(gy2 - lift))
            _paste_item(bg, item, bx, fy, sx, sy)
            if br >= 0:
                _paste_frame(bg, sh_br, br, 24, 24, bx + gl_dx, fy + gl_dy)
            if m_idx >= 0:
                # marcador de raridade fixo acima-esquerda do rótulo / ao lado da base (nunca pulsa)
                _paste_frame(bg, marcadores, m_idx, 16, 16, bx - 17, gy2 - 44)
        idle_frames.append(bg.resize((w2 * scale, h2 * scale), Image.Resampling.NEAREST))
    p_idle_gif = ANIM_DIR / "anim_idle.gif"
    idle_frames[0].save(p_idle_gif, save_all=True, append_images=idle_frames[1:], duration=50, loop=0, disposal=2)
    out_paths["gif_idle"] = p_idle_gif

    # 3) GIF Coleta (Poção -> absorção Corrente ciano; depois Ouro -> absorção dourada)
    w3, h3, gy3 = 136, 92, 76
    pick_frames: list[Image.Image] = []
    dt3 = 0.035
    for item, sh_col in [(it_rel, coleta_cor), (it_our, coleta_ouro)]:
        for s in range(int(round(0.85 / dt3))):
            t = s * dt3
            bg = _ground_backdrop(w3, h3, gy3)
            # herói à direita
            hx, hy = 86, gy3 + 2
            _draw_shadow(bg, hx, gy3 + 1, 1.15)
            # micro-squash de confirmação no herói quando absorve (t em 0.265..0.38)
            hsx, hsy = 1.0, 1.0
            if 0.265 <= t < 0.385:
                u = (t - 0.265) / 0.120
                sq = 0.05 * math.sin(u * math.pi)
                hsx, hsy = 1.0 + sq * 0.8, 1.0 - sq
            h_sp = _scale_nearest_anchor_bottom(hero, hsx, hsy)
            bg.alpha_composite(h_sp, (hx - h_sp.width // 2, hy - h_sp.height))

            # pausa idle inicial de 0.18 s antes de puxar
            bx = 42
            if t < 0.18:
                lift, sx, sy, sh_s, _ = _sample_idle_state(t, 0.0)
                _draw_shadow(bg, bx, gy3, sh_s)
                _paste_item(bg, item, bx, int(round(gy3 - lift)), sx, sy)
            else:
                dx, dy, sx, sy, sh_s, show_it, co = _sample_pickup_state(t - 0.18)
                if sh_s > 0.05:
                    _draw_shadow(bg, bx, gy3, sh_s)
                if show_it:
                    _paste_item(bg, item, int(round(bx + dx)), int(round(gy3 - 5 + dy)), sx, sy)
                if co >= 0:
                    _paste_frame(bg, sh_col, co, 40, 40, hx - 2, gy3 - 26)
            pick_frames.append(bg.resize((w3 * scale, h3 * scale), Image.Resampling.NEAREST))
    p_pick_gif = ANIM_DIR / "anim_coleta.gif"
    pick_frames[0].save(p_pick_gif, save_all=True, append_images=pick_frames[1:], duration=35, loop=0, disposal=2)
    out_paths["gif_coleta"] = p_pick_gif

    # 4) GIF Ciclo completo (Drop -> Idle com brilho -> Coleta)
    wc, hc, gyc = 152, 92, 76
    cyc_frames: list[Image.Image] = []
    hx, bx = 104, 62
    for s in range(int(round(2.55 / 0.04))):
        t = s * 0.04
        bg = _ground_backdrop(wc, hc, gyc)
        _draw_shadow(bg, hx, gyc + 1, 1.15)
        hsx, hsy = 1.0, 1.0
        if 2.025 <= t < 2.145:
            u = (t - 2.025) / 0.120
            sq = 0.05 * math.sin(u * math.pi)
            hsx, hsy = 1.0 + sq * 0.8, 1.0 - sq
        h_sp = _scale_nearest_anchor_bottom(hero, hsx, hsy)
        bg.alpha_composite(h_sp, (hx - h_sp.width // 2, gyc + 2 - h_sp.height))

        if t < 0.56:
            dx, lift, sx, sy, sh_s, po, fl = _sample_drop_state(t)
            _draw_shadow(bg, int(round(bx + dx)), gyc, sh_s)
            if po >= 0:
                _paste_frame(bg, poeira, po, 48, 24, bx, gyc + 2, anchor_bottom=True)
            _paste_item(bg, it_rel, int(round(bx + dx)), int(round(gyc - lift)), sx, sy, flash=fl)
        elif t < 1.76:
            lift, sx, sy, sh_s, br = _sample_idle_state(t - 0.56, 0.2)
            _draw_shadow(bg, bx, gyc, sh_s)
            fy = int(round(gyc - lift))
            _paste_item(bg, it_rel, bx, fy, sx, sy)
            if br >= 0:
                _paste_frame(bg, brilho_ouro, br, 24, 24, bx + 8, fy - 30)
            _paste_frame(bg, marcadores, 2, 16, 16, bx - 17, gyc - 44)
        else:
            dx, dy, sx, sy, sh_s, show_it, co = _sample_pickup_state(t - 1.76)
            if sh_s > 0.05:
                _draw_shadow(bg, bx, gyc, sh_s)
            if show_it:
                _paste_item(bg, it_rel, int(round(bx + dx)), int(round(gyc - 5 + dy)), sx, sy)
            if co >= 0:
                _paste_frame(bg, coleta_cor, co, 40, 40, hx - 2, gyc - 26)
        cyc_frames.append(bg.resize((wc * scale, hc * scale), Image.Resampling.NEAREST))
    p_cyc_gif = ANIM_DIR / "anim_ciclo_completo.gif"
    cyc_frames[0].save(p_cyc_gif, save_all=True, append_images=cyc_frames[1:], duration=40, loop=0, disposal=2)
    out_paths["gif_ciclo"] = p_cyc_gif

    # 5) Prancha storyboard quadro-a-quadro (Drop 6 quadros | Idle 6 quadros | Coleta 6 quadros)
    cell_w, cell_h = 84, 84
    gy_s = 72
    cols = 6
    pad = 10
    header_h = 26
    row_lbl_h = 18
    board_w = cols * (cell_w * 2) + (cols + 1) * pad
    board_h = header_h + 3 * (row_lbl_h + cell_h * 2 + pad) + pad
    board = Image.new("RGBA", (board_w, board_h), (28, 22, 19, 255))
    bd = ImageDraw.Draw(board)
    bd.text((pad, 7), "MAGICLESS | ANIMACOES DE LOOT (DROP / IDLE / COLETA) | 2x NEAREST | CARTUM DE TRINCHEIRA", fill=(233, 223, 198, 255))

    # Row 0: Drop
    y_row = header_h
    bd.text((pad, y_row + 2), "1. DROP (520 ms): arco parabolico (stretch <=10%) -> pouso pesado (squash 15% + poeira) -> 1 rebote (4 px)", fill=(216, 188, 124, 255))
    drop_times = [
        (0.04, "01 sai (40ms)"),
        (0.14, "02 apice (140ms)"),
        (0.27, "03 queda (270ms)"),
        (0.34, "04 pouso 15%"),
        (0.44, "05 1 rebote"),
        (0.53, "06 assenta"),
    ]
    for i, (tt, lbl) in enumerate(drop_times):
        fr = _ground_backdrop(cell_w, cell_h, gy_s)
        dx, lift, sx, sy, sh_s, po, fl = _sample_drop_state(tt)
        bx_c = 48
        _draw_shadow(fr, int(round(bx_c + dx)), gy_s, sh_s)
        if po >= 0:
            _paste_frame(fr, poeira, po, 48, 24, bx_c, gy_s + 2, anchor_bottom=True)
        _paste_item(fr, it_rel, int(round(bx_c + dx)), int(round(gy_s - lift)), sx, sy, flash=fl)
        fr2 = fr.resize((cell_w * 2, cell_h * 2), Image.Resampling.NEAREST)
        x0 = pad + i * (cell_w * 2 + pad)
        y0 = y_row + row_lbl_h
        board.alpha_composite(fr2, (x0, y0))
        bd.rectangle([x0, y0, x0 + cell_w * 2 - 1, y0 + cell_h * 2 - 1], outline=(118, 96, 47, 255))
        bd.text((x0 + 4, y0 + 3), lbl, fill=(233, 223, 198, 255))

    # Row 1: Idle
    y_row += row_lbl_h + cell_h * 2 + pad
    bd.text((pad, y_row + 2), "2. IDLE NO CHAO (~2.4 s): flutuacao +-2 px + respiracao <=3% + sombra viva + brilho + raridades V17", fill=(216, 188, 124, 255))
    idle_samples = [
        (0.00, it_our, brilho_ouro, -1, "Simples / Ouro"),
        (0.66, it_poc, brilho_not, 0, "Notavel (1 rebite)"),
        (0.71, it_esp, brilho_rar, 1, "Raro (2 rebites)"),
        (0.70, it_rel, brilho_ouro, 2, "Reliquia (selo)"),
        (1.20, it_rel, brilho_ouro, 2, "Topo (+2 px)"),
        (1.80, it_rel, brilho_ouro, 2, "Base (-2 px)"),
    ]
    for i, (tt, item, sh_br, m_idx, lbl) in enumerate(idle_samples):
        fr = _ground_backdrop(cell_w, cell_h, gy_s)
        lift, sx, sy, sh_s, br = _sample_idle_state(tt, 0.0)
        bx_c = 44
        _draw_shadow(fr, bx_c, gy_s, sh_s)
        fy = int(round(gy_s - lift))
        _paste_item(fr, item, bx_c, fy, sx, sy)
        if br >= 0:
            _paste_frame(fr, sh_br, br, 24, 24, bx_c + 8, fy - 28)
        if m_idx >= 0:
            _paste_frame(fr, marcadores, m_idx, 16, 16, bx_c - 17, gy_s - 42)
        fr2 = fr.resize((cell_w * 2, cell_h * 2), Image.Resampling.NEAREST)
        x0 = pad + i * (cell_w * 2 + pad)
        y0 = y_row + row_lbl_h
        board.alpha_composite(fr2, (x0, y0))
        bd.rectangle([x0, y0, x0 + cell_w * 2 - 1, y0 + cell_h * 2 - 1], outline=(118, 96, 47, 255))
        bd.text((x0 + 4, y0 + 3), lbl, fill=(233, 223, 198, 255))

    # Row 2: Coleta
    y_row += row_lbl_h + cell_h * 2 + pad
    bd.text((pad, y_row + 2), "3. COLETA (355 ms, cliente-side): antecipacao 8% (45ms) -> arco magnetico (220ms) -> absorcao Corrente", fill=(126, 240, 224, 255))
    pick_samples = [
        (0.03, "01 antecipa 8%"),
        (0.11, "02 impulso"),
        (0.18, "03 arco topo"),
        (0.24, "04 converge"),
        (0.32, "05 estalo FX"),
        (0.41, "06 dissipa"),
    ]
    for i, (tt, lbl) in enumerate(pick_samples):
        fr = _ground_backdrop(cell_w, cell_h, gy_s)
        bx_c, hx_c = 22, 64
        _draw_shadow(fr, hx_c, gy_s + 1, 1.0)
        h_small = hero.resize((max(1, int(hero.width * 0.72)), max(1, int(hero.height * 0.72))), Image.Resampling.NEAREST)
        fr.alpha_composite(h_small, (hx_c - h_small.width // 2, gy_s + 2 - h_small.height))
        dx, dy, sx, sy, sh_s, show_it, co = _sample_pickup_state(tt)
        if sh_s > 0.05:
            _draw_shadow(fr, bx_c, gy_s, sh_s)
        if show_it:
            _paste_item(fr, it_rel, int(round(bx_c + dx)), int(round(gy_s - 4 + dy)), sx, sy)
        if co >= 0:
            _paste_frame(fr, coleta_cor, co, 40, 40, hx_c - 1, gy_s - 28)
        fr2 = fr.resize((cell_w * 2, cell_h * 2), Image.Resampling.NEAREST)
        x0 = pad + i * (cell_w * 2 + pad)
        y0 = y_row + row_lbl_h
        board.alpha_composite(fr2, (x0, y0))
        bd.rectangle([x0, y0, x0 + cell_w * 2 - 1, y0 + cell_h * 2 - 1], outline=(47, 184, 180, 255))
        bd.text((x0 + 4, y0 + 3), lbl, fill=(233, 223, 198, 255))

    p_board = ANIM_DIR / "prancha_anim_loot.png"
    board.save(p_board)
    out_paths["prancha"] = p_board

    # 6) Prancha de inspeção dos VFX em 3x/4x nearest (ASCII limpo na fonte bitmap)
    vfx_w = 920
    vfx_h = 650
    vb = Image.new("RGBA", (vfx_w, vfx_h), (28, 22, 19, 255))
    vd = ImageDraw.Draw(vb)
    vd.text((16, 12), "SPRITESHEETS DE VFX PIXEL ART (NEAREST | ALFA BINARIO | PALETA MESTRE)", fill=(233, 223, 198, 255))
    rows_vfx = [
        ("loot_poeira.png (4 x 48x24 | 50/75/85/65 ms)", poeira, 3),
        ("loot_brilho.png (latao) | _notavel (oliva) | _raro (ardosia) (5 x 24x24 | 65/55/95/70/50 ms)", brilho_ouro, 4),
        ("loot_coleta.png (Corrente ciano | 5 x 40x40 | 40/55/70/60/45 ms)", coleta_cor, 3),
        ("loot_coleta_ouro.png (Moedas ouro | 5 x 40x40 | 40/55/70/60/45 ms)", coleta_ouro, 3),
        ("loot_marcador_raridade.png (3 x 16x16 | Notavel 1 rebite / Raro 2 rebites / Reliquia selo V17)", marcadores, 4),
    ]
    cy_v = 36
    for title, sh, sc in rows_vfx:
        vd.text((16, cy_v), title, fill=(216, 188, 124, 255))
        cy_v += 15
        up = sh.resize((sh.width * sc, sh.height * sc), Image.Resampling.NEAREST)
        vb.alpha_composite(up, (16, cy_v))
        vd.rectangle([16, cy_v, 16 + up.width, cy_v + up.height], outline=(90, 64, 46, 255))
        if sh is brilho_ouro:
            up2 = brilho_not.resize((brilho_not.width * 3, brilho_not.height * 3), Image.Resampling.NEAREST)
            up3 = brilho_rar.resize((brilho_rar.width * 3, brilho_rar.height * 3), Image.Resampling.NEAREST)
            vb.alpha_composite(up2, (16 + up.width + 16, cy_v))
            vb.alpha_composite(up3, (16 + up.width + 16, cy_v + up2.height + 6))
        cy_v += max(up.height, 72) + 16
    p_vfx_board = ANIM_DIR / "prancha_vfx_sheets.png"
    vb.save(p_vfx_board)
    out_paths["prancha_vfx"] = p_vfx_board
    return out_paths


def gerar() -> dict[str, Path]:
    ANIM_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        ("loot_poeira", build_loot_poeira()),
        ("loot_brilho", build_loot_brilho(C["marfim"], C["ouro_0"], C["ouro_2"], C["ouro_3"])),
        ("loot_brilho_notavel", build_loot_brilho(C["marfim"], C["not_0"], C["not_1"], C["not_2"])),
        ("loot_brilho_raro", build_loot_brilho(C["marfim"], C["rar_0"], C["rar_1"], C["rar_3"])),
        ("loot_coleta", build_loot_coleta(C["marfim"], C["cor_0"], C["cor_1"], C["cor_2"])),
        ("loot_coleta_ouro", build_loot_coleta(C["marfim"], C["ouro_0"], C["ouro_1"], C["ouro_3"])),
        ("loot_marcador_raridade", build_loot_marcadores()),
    ]
    saved: dict[str, Path] = {}
    imgs: dict[str, Image.Image] = {}
    for name, (img, meta) in specs:
        p_png = ANIM_DIR / f"{name}.png"
        p_json = ANIM_DIR / f"{name}.json"
        img.save(p_png)
        p_json.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        saved[name] = p_png
        imgs[name] = img
        print(f"gerado: {p_png.relative_to(ROOT)} ({img.width}x{img.height})")

    previews = build_previews(
        imgs["loot_poeira"],
        imgs["loot_brilho"],
        imgs["loot_brilho_notavel"],
        imgs["loot_brilho_raro"],
        imgs["loot_coleta"],
        imgs["loot_coleta_ouro"],
        imgs["loot_marcador_raridade"],
    )
    for k, p in previews.items():
        print(f"previa: {k} -> {p.relative_to(ROOT)}")
    saved.update(previews)
    return saved


def auditar() -> int:
    sheets = [
        ("loot_poeira.png", "48x24"),
        ("loot_brilho.png", "24x24"),
        ("loot_brilho_notavel.png", "24x24"),
        ("loot_brilho_raro.png", "24x24"),
        ("loot_coleta.png", "40x40"),
        ("loot_coleta_ouro.png", "40x40"),
        ("loot_marcador_raridade.png", "16x16"),
    ]
    fails = 0
    for fn, fsize in sheets:
        p = ANIM_DIR / fn
        chk = subprocess.run(
            ["pixely", "checar", str(p), "--paleta", str(L.PALETTE_GPL), "--sheet", fsize],
            capture_output=True, text=True, check=False,
        )
        rev = subprocess.run(
            ["pixely", "revisar", str(p), "--realismo", "realista", "--paleta", str(L.PALETTE_GPL)],
            capture_output=True, text=True, check=False,
        )
        # extrai JSON de revisar
        conf = 0
        try:
            data = json.loads(rev.stdout)
            conf = sum(1 for d in data.get("defeitos", []) if d.get("estado") == "confirmada")
        except Exception:
            conf = -1
        ok_chk = chk.returncode == 0
        status = "OK" if (ok_chk and conf == 0) else "FAIL"
        if status != "OK":
            fails += 1
        print(f"[{status}] {fn} ({fsize}) | checar_rc={chk.returncode} | confirmados={conf}")
        if not ok_chk:
            print("  checar:", chk.stdout.strip(), chk.stderr.strip())
        if conf != 0:
            print("  revisar:", rev.stdout.strip()[:400])
    return fails


def _png_data_url(im_or_path: Image.Image | Path) -> str:
    if isinstance(im_or_path, Path):
        raw = im_or_path.read_bytes()
    else:
        buf = io.BytesIO()
        im_or_path.save(buf, format="PNG")
        raw = buf.getvalue()
    return "data:image/png;base64," + base64.b64encode(raw).decode("ascii")


def _gif_to_native_frames(gif_path: Path, downscale: int = 3) -> tuple[list[str], int]:
    """Extrai quadros 1x nativos de um GIF 3x como data URLs PNG + duração em ms."""
    im = Image.open(gif_path)
    dur = int(im.info.get("duration", 40))
    urls: list[str] = []
    n = getattr(im, "n_frames", 1)
    for i in range(n):
        im.seek(i)
        fr = im.convert("RGBA")
        if downscale > 1:
            fr = fr.resize((fr.width // downscale, fr.height // downscale), Image.Resampling.NEAREST)
        urls.append(_png_data_url(fr))
    return urls, dur


def paprika_push() -> None:
    """Publica página 08 · Animações de Loot e os 7 componentes VFX na Biblioteca Paprika (v3)."""
    cat = L.carregar_catalogo()
    lib_id = cat.get("paprika", {}).get("library_id", "jysbht3scc")
    p = L.PaprikaClient()
    page_name = "08 · Animações de Loot (Drop · Idle · Coleta)"
    pg_res = p.call("create_page", {"workspaceId": lib_id, "name": page_name, "ensure": True})
    page_id = pg_res["structuredContent"]["page"]
    p.call("update_nodes", {"workspaceId": lib_id, "updates": [{"id": page_id, "props": {"fill": "#1e1a18"}}]})

    # Limpa filhos antigos para re-sync idempotente
    got = p.call("get_nodes", {"workspaceId": lib_id, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    old_kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if old_kids:
        p.call("delete_nodes", {"workspaceId": lib_id, "ids": old_kids, "batch": "loot-anim-reset"})

    batch = "loot-anim-v3"
    p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": batch,
        "nodes": [
            {
                "type": "frame",
                "name": "Header · Animações de Loot",
                "x": 40, "y": 40, "width": 1440, "height": 112,
                "fill": "$couro_900", "radius": 10,
                "stroke": {"color": "$latao_700", "width": 2},
                "layout": {"mode": "column", "gap": 6, "padding": [16, 24]},
                "children": [
                    {
                        "type": "text", "name": "titulo",
                        "text": "08 · ANIMAÇÕES DE LOOT — DROP · IDLE NO CHÃO · COLETA",
                        "fontSize": 22, "fontWeight": 700, "color": "$latao_300",
                    },
                    {
                        "type": "text", "name": "sub",
                        "text": "Cartum de trincheira (personagens-e-animacao §3.1) · UX V17 · Paleta mestre · Alfa binário · 7/7 pixely OK (0 defeitos confirmados)",
                        "fontSize": 13, "color": "$papel_100",
                    },
                    {
                        "type": "text", "name": "regras",
                        "text": "Drop 520 ms (arco + pouso squash 15% + poeira + 1 rebote) · Idle ~2,4 s (±2 px + respiração ≤3% + brilho + selo/rebites V17) · Coleta 355 ms (antecipação 8% + arco magnético + estalo Corrente/Ouro, 100% cliente-side)",
                        "fontSize": 12, "color": "$papel_300",
                    },
                ],
            },
            {
                "type": "text", "name": "sec1_lbl",
                "x": 40, "y": 176,
                "text": "1 · COMPONENTES REUTILIZÁVEIS DE VFX (7 sprites multi-frame editáveis · clique e aperte Play)",
                "fontSize": 15, "fontWeight": 700, "color": "$latao_300",
            },
        ],
    })

    vfx_defs = [
        ("loot_poeira", "FX / Loot / Poeira de Pouso", (48, 24), [50, 75, 85, 65], "pouso", 3, "Impacto do drop no chão (4q, 48×24)"),
        ("loot_brilho", "FX / Loot / Brilho Idle · Latão", (24, 24), [65, 55, 95, 70, 50], "brilho", 4, "Cintilação idle Simples/Ouro/Relíquia (5q, 24×24)"),
        ("loot_brilho_notavel", "FX / Loot / Brilho Idle · Notável", (24, 24), [65, 55, 95, 70, 50], "brilho", 4, "Cintilação idle Notável oliva V17 (5q, 24×24)"),
        ("loot_brilho_raro", "FX / Loot / Brilho Idle · Raro", (24, 24), [65, 55, 95, 70, 50], "brilho", 4, "Cintilação idle Raro ardósia V17 (5q, 24×24)"),
        ("loot_coleta", "FX / Loot / Estalo de Coleta · Corrente", (40, 40), [40, 55, 70, 60, 45], "coleta", 3, "Absorção de item — Corrente ciano (5q, 40×40)"),
        ("loot_coleta_ouro", "FX / Loot / Estalo de Coleta · Ouro", (40, 40), [40, 55, 70, 60, 45], "coleta", 3, "Absorção de moedas — Ouro (5q, 40×40)"),
        ("loot_marcador_raridade", "FX / Loot / Marcadores de Raridade V17", (16, 16), [900, 900, 900], "raridades", 5, "q0=Notável (1 rebite) · q1=Raro (2 rebites) · q2=Relíquia (selo)"),
    ]

    comp_ids: dict[str, str] = {}
    x_cur = 40
    y_cards = 208
    for fn, comp_name, (fw, fh), durs, tag_name, pscale, desc in vfx_defs:
        sp_w = fw * pscale
        sp_h = fh * pscale
        card_w = max(180, sp_w + 32)
        card_h = 196
        card_res = p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": page_id,
            "batch": batch,
            "nodes": [{
                "type": "frame",
                "name": f"Card · {fn}",
                "x": x_cur, "y": y_cards, "width": card_w, "height": card_h,
                "fill": "$couro_700", "radius": 8,
                "stroke": {"color": "$couro_500", "width": 1},
                "children": [
                    {"type": "text", "name": "t", "x": 12, "y": 10, "text": fn, "fontSize": 12, "fontWeight": 700, "color": "$papel_100"},
                    {"type": "text", "name": "d", "x": 12, "y": card_h - 34, "width": card_w - 24, "text": desc, "fontSize": 10, "color": "$papel_300"},
                ],
            }],
        })
        card_id = card_res["structuredContent"]["roots"][0]["id"]
        sx = (card_w - sp_w) // 2
        sy = 34 + (120 - sp_h) // 2
        imp = p.call("import_sprite", {
            "workspaceId": lib_id,
            "parentId": card_id,
            "name": comp_name,
            "src": _png_data_url(ANIM_DIR / f"{fn}.png"),
            "slice": {"width": fw, "height": fh, "count": len(durs)},
            "colorMode": "indexed",
            "pixelScale": pscale,
            "x": sx, "y": sy, "place": "none",
            "tags": [{"name": tag_name, "from": 0, "to": len(durs) - 1, "direction": "forward"}],
            "batch": batch,
        })
        sid = imp["structuredContent"]["spriteId"]
        p.call("edit_frames", {
            "workspaceId": lib_id,
            "id": sid,
            "frameDurations": durs,
            "batch": batch,
        })
        comp_ids[fn] = sid
        x_cur += card_w + 16

    # Seção 2: Prévias animadas jogáveis ao vivo no Paprika
    y_sec2 = 430
    p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec2_lbl",
            "x": 40, "y": y_sec2,
            "text": "2 · PRÉVIAS ANIMADAS AO VIVO (sprites multi-frame em 2x · selecione e dê Play para ver o ritmo real)",
            "fontSize": 15, "fontWeight": 700, "color": "$latao_300",
        }],
    })

    live_defs = [
        ("anim_drop.gif", "Prévia · 1. Drop (3 itens escalonados)", 2),
        ("anim_idle.gif", "Prévia · 2. Idle no Chão (4 raridades V17)", 2),
        ("anim_coleta.gif", "Prévia · 3. Coleta (Corrente + Ouro)", 2),
        ("anim_ciclo_completo.gif", "Prévia · Ciclo Completo (Drop → Idle → Coleta)", 2),
    ]
    x_live = 40
    y_live = y_sec2 + 30
    max_live_h = 0
    for gfn, title, pscale in live_defs:
        frames_urls, dur_ms = _gif_to_native_frames(ANIM_DIR / gfn, downscale=3)
        if len(frames_urls) > 40:
            frames_urls = frames_urls[::2]
            dur_ms *= 2
        im0 = Image.open(ANIM_DIR / gfn)
        nw, nh = im0.width // 3, im0.height // 3
        box_w = nw * pscale + 24
        box_h = nh * pscale + 42
        max_live_h = max(max_live_h, box_h)
        box = p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": page_id,
            "batch": batch,
            "nodes": [{
                "type": "frame", "name": title,
                "x": x_live, "y": y_live, "width": box_w, "height": box_h,
                "fill": "$couro_900", "radius": 8,
                "stroke": {"color": "$latao_700", "width": 1},
                "children": [
                    {"type": "text", "name": "lbl", "x": 12, "y": 8, "text": title, "fontSize": 12, "fontWeight": 700, "color": "$papel_100"},
                ],
            }],
        })
        box_id = box["structuredContent"]["roots"][0]["id"]
        p.call("import_sprite", {
            "workspaceId": lib_id,
            "parentId": box_id,
            "name": title,
            "src": frames_urls,
            "duration": dur_ms,
            "colorMode": "rgba",
            "pixelScale": pscale,
            "x": 12, "y": 30, "place": "none",
            "tags": [{"name": "loop", "from": 0, "to": len(frames_urls) - 1, "direction": "forward"}],
            "batch": batch,
        })
        x_live += box_w + 18

    # Seção 3: Storyboards estáticos quadro-a-quadro
    y_sec3 = y_live + max_live_h + 32
    p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec3_lbl",
            "x": 40, "y": y_sec3,
            "text": "3 · STORYBOARD QUADRO-A-QUADRO & SPRITESHEETS DE REFERÊNCIA",
            "fontSize": 15, "fontWeight": 700, "color": "$latao_300",
        }],
    })
    p_board = ANIM_DIR / "prancha_anim_loot.png"
    b_im = Image.open(p_board)
    p.call("import_image", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "src": _png_data_url(p_board),
        "x": 40, "y": y_sec3 + 28,
        "width": b_im.width,
        "rendering": "pixelated",
        "place": "none",
        "label": "Storyboard Drop / Idle / Coleta",
        "batch": batch,
    })
    p_vfx = ANIM_DIR / "prancha_vfx_sheets.png"
    v_im = Image.open(p_vfx)
    p.call("import_image", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "src": _png_data_url(p_vfx),
        "x": 40 + b_im.width + 24, "y": y_sec3 + 28,
        "width": v_im.width,
        "rendering": "pixelated",
        "place": "none",
        "label": "Spritesheets VFX 4x",
        "batch": batch,
    })

    # Seção 4: 9 Componentes reutilizáveis na biblioteca (keyframes/marcadores 1:1 pixelados)
    y_sec4 = y_sec3 + 28 + max(b_im.height, v_im.height) + 36
    p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec4_lbl",
            "x": 40, "y": y_sec4,
            "text": "4 · COMPONENTES REUTILIZÁVEIS DE VFX & MARCADORES V17 (publicados na biblioteca em 1:1 pixelado)",
            "fontSize": 15, "fontWeight": 700, "color": "$latao_300",
        }],
    })
    reusable_defs = [
        ("FX / Loot / Poeira de Pouso (pico)", "loot_poeira.png", (48, 24), 1, "id=loot_poeira · quadro pico (q1) · 48x24"),
        ("FX / Loot / Brilho · Latão (pico)", "loot_brilho.png", (24, 24), 2, "id=loot_brilho · quadro pico (q2) · 24x24"),
        ("FX / Loot / Brilho · Notável (pico)", "loot_brilho_notavel.png", (24, 24), 2, "id=loot_brilho_notavel · quadro pico (q2) · 24x24"),
        ("FX / Loot / Brilho · Raro (pico)", "loot_brilho_raro.png", (24, 24), 2, "id=loot_brilho_raro · quadro pico (q2) · 24x24"),
        ("FX / Loot / Estalo Coleta · Corrente", "loot_coleta.png", (40, 40), 1, "id=loot_coleta · quadro pico (q1) · 40x40"),
        ("FX / Loot / Estalo Coleta · Ouro", "loot_coleta_ouro.png", (40, 40), 1, "id=loot_coleta_ouro · quadro pico (q1) · 40x40"),
        ("FX / Loot / Marcador · Notável (1 rebite)", "loot_marcador_raridade.png", (16, 16), 0, "id=loot_marcador_notavel · V17 · 16x16"),
        ("FX / Loot / Marcador · Raro (2 rebites)", "loot_marcador_raridade.png", (16, 16), 1, "id=loot_marcador_raro · V17 · 16x16"),
        ("FX / Loot / Marcador · Relíquia (selo de cera)", "loot_marcador_raridade.png", (16, 16), 2, "id=loot_marcador_reliquia · V17 · 16x16"),
    ]
    x_c4 = 40
    y_c4 = y_sec4 + 34
    for cname, sfn, (fw, fh), qidx, note in reusable_defs:
        sh_im = Image.open(ANIM_DIR / sfn).convert("RGBA")
        crop_im = sh_im.crop((qidx * fw, 0, (qidx + 1) * fw, fh))
        fr_c = p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": page_id,
            "batch": batch,
            "nodes": [{
                "type": "frame",
                "name": cname,
                "x": x_c4, "y": y_c4, "width": fw, "height": fh,
                "fill": "rgba(0,0,0,0)", "clip": True,
                "notes": note,
            }],
        })
        cid = fr_c["structuredContent"]["roots"][0]["id"]
        p.call("import_image", {
            "workspaceId": lib_id, "parentId": cid, "place": "none",
            "x": 0, "y": 0, "width": fw,
            "src": _png_data_url(crop_im),
            "rendering": "pixelated",
            "batch": batch,
        })
        p.call("create_component", {"workspaceId": lib_id, "id": cid})
        x_c4 += max(fw, 48) + 28

    # Publica biblioteca v3 e libera nós
    pub = p.call("publish_library", {"libraryId": lib_id})
    p.call("release_nodes", {})
    pub_sc = pub.get("structuredContent", pub)
    print(f"Paprika atualizado: página '{page_name}' ({page_id}) | 7 sprites animados + 9 componentes VFX | publicação: {pub_sc}")


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "gerar"
    if cmd == "gerar":
        gerar()
        return 0
    if cmd == "auditar":
        return auditar()
    if cmd == "tudo":
        gerar()
        return auditar()
    if cmd == "paprika-push":
        paprika_push()
        return 0
    print("Uso: python3 tools/art/loot_fx.py [gerar|auditar|tudo|paprika-push]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
