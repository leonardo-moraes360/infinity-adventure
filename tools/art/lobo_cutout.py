"""Concept-Pixel Cutout Rig do Lobo Síntese 5 (120×96 · pivô 60,84 · 72 ppu).

Arquitetura fiel 1:1 ao conceito aprovado (mesmo padrão dos Vagantes e 14 NPCs):
  - Recorta os PIXELS REAIS de `docs/arte/fauna/sintese5/lobo.png` em 7 subpartes anatômicas:
    `hr_leg`, `fr_leg`, `tail`, `torso`, `hl_leg`, `fl_leg`, `head` (+ `jaw` opcional no bote),
    com inpainting de pelagem sob junções sobrepostas para ZERO fendas em movimento e
    EXATAMENTE `0 px diff` na pose de repouso (`parado` q0 e `andar` q0)!
  - Rotação via RotSprite Scale3x (5 subpixels, voto majoritário, preservação 100% da paleta
    `docs/arte/itens_v2/paleta_itens.gpl` sem mistura de cores).
  - Normal maps volumétricos OpenGL (`_n.png`) por subparte (`+Y up`, `Z > 0.55`, alfa 1:1).
  - Derivação de `SO` (3/4 frente-esquerda) a partir das mesmas subpartes reais espelhadas
    com re-iluminação suave por rampa para manter luz única no alto-esquerda.
  - Preparado para plugar as vistas `S`, `L`, `NL`, `N` pintadas assim que geradas!
"""
from __future__ import annotations

import json
import math
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
S5_LOBO = ROOT / "docs/arte/fauna/sintese5/lobo.png"
PAL_PATH = ROOT / "docs/arte/itens_v2/paleta_itens.gpl"
OUT_ROOT = ROOT / "docs/arte/fauna/lobo_8dir"

FW, FH = 120, 96
PIVOT = (60, 84)
PPU = 72
# Offset ao centralizar lobo.png (104×84, pivô 52,76) dentro de 120×96 (pivô 60,84)
OX, OY = PIVOT[0] - 52, PIVOT[1] - 76  # (+8, +8)

TRANS = (0, 0, 0, 0)
OUTLINE = (0x17, 0x10, 0x0f, 255)

PARADO_DURS = [260, 220, 280, 220]
ANDAR_DURS  = [130, 105, 120, 130, 105, 120]
ATACAR_DURS = [180, 150, 90, 110, 140]


def load_gpl(path: Path) -> set[tuple[int, int, int]]:
    cols = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith("#") or s.startswith("GIMP") or s.startswith("Name:") or s.startswith("Columns:"):
            continue
        parts = s.split()
        if len(parts) >= 3 and parts[0].isdigit():
            cols.add((int(parts[0]), int(parts[1]), int(parts[2])))
    return cols


PAL_LIST = sorted(load_gpl(PAL_PATH))
PAL_SET = set(PAL_LIST)


def snap(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
    if rgb in PAL_SET:
        return rgb
    r, g, b = rgb
    best = PAL_LIST[0]
    bd = 10**9
    for pr, pg, pb in PAL_LIST:
        dr, dg, db = r - pr, g - pg, b - pb
        d = 2 * dr * dr + 4 * dg * dg + 3 * db * db
        if d < bd:
            bd = d
            best = (pr, pg, pb)
    return best


def H(hexstr: str) -> tuple[int, int, int, int]:
    s = hexstr.lstrip("#")
    return (*snap((int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))), 255)


def pt_in_poly(x: float, y: float, poly: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


# ---------------------------------------------------------------------------
# 1) Segmentação exata dos pixels reais de `lobo.png` em `120×96` (0 px diff!)
# ---------------------------------------------------------------------------
SUBPARTS = ("hr_leg", "fr_leg", "tail", "torso", "hl_leg", "fl_leg", "head")

# Pivôs anatômicos exatos em 120×96 (x = x_104 + 8, y = y_84 + 8)
SL_PIVOTS: dict[str, tuple[float, float]] = {
    "torso":  (60.0, 44.0),
    "tail":   (33.5, 34.5),
    "hl_leg": (37.5, 50.0),
    "hr_leg": (49.5, 51.0),
    "fl_leg": (67.5, 51.0),
    "fr_leg": (80.5, 56.0),
    "head":   (79.5, 38.5),
    "jaw":    (89.5, 43.0),
}


def _classify_sl(x: int, y: int) -> str:
    """Classifica cada pixel opaco de lobo.png (já em coords 120×96) em 1 das 7 subpartes."""
    # Polígonos calibrados no grid_lobo.png (+8, +8)
    # 1. Cauda espessa à esquerda (x_104 <= 25, curvando até y_104=22)
    tail_poly = [(10, 24), (35, 24), (33, 39), (33, 52), (28, 59), (10, 59)]
    if pt_in_poly(x, y, tail_poly):
        return "tail"

    # 2. Cabeça + orelhas + bochecha + focinho (corte curvo pelo pescoço/juba)
    head_poly = [(76, 14), (108, 14), (108, 49), (92, 49), (86, 45), (78, 43), (74, 34), (74, 24)]
    if pt_in_poly(x, y, head_poly):
        return "head"

    # 3. Pata dianteira próxima (fl_leg): desce limpa do ombro (63..77, y>=49) até a pata y=84
    fl_poly = [(61, 49), (75, 49), (78, 64), (80, 88), (62, 88), (61, 64)]
    if pt_in_poly(x, y, fl_poly):
        return "fl_leg"

    # 4. Pata dianteira distante (fr_leg): atrás do peito (x>=76, y>=54)
    fr_poly = [(75, 54), (92, 54), (92, 84), (77, 84), (76, 66)]
    if pt_in_poly(x, y, fr_poly):
        return "fr_leg"

    # 5. Pata traseira próxima (hl_leg): coxa + jarrete + pata à esquerda (x=26..46, y>=48)
    hl_poly = [(25, 49), (45, 46), (45, 55), (42, 63), (42, 78), (25, 78)]
    if pt_in_poly(x, y, hl_poly):
        return "hl_leg"

    # 6. Pata traseira distante (hr_leg): atrás da barriga (x=43..59, y>=49)
    hr_poly = [(44, 51), (59, 51), (59, 72), (44, 72)]
    if pt_in_poly(x, y, hr_poly):
        return "hr_leg"

    return "torso"


def _extend_overlap(dst: Image.Image, occluder: Image.Image, dx_dir: int, dy_dir: int, steps: int = 5) -> None:
    """Estende pixels da borda de `dst` por baixo de `occluder` (invisível em repouso; 0 fendas ao girar!)."""
    dpx = dst.load()
    opx = occluder.load()
    for _ in range(steps):
        adds = []
        for y in range(1, FH - 1):
            for x in range(1, FW - 1):
                if dpx[x, y][3] == 0 and opx[x, y][3] > 0:
                    sx, sy = x - dx_dir, y - dy_dir
                    if 0 <= sx < FW and 0 <= sy < FH and dpx[sx, sy][3] > 0:
                        col = dpx[sx, sy]
                        # Evita propagar linha preta pura de contorno para dentro da pelagem
                        if col != OUTLINE:
                            adds.append((x, y, col))
        for x, y, col in adds:
            dpx[x, y] = col


def _cap_joint_round(part: Image.Image, piv: tuple[float, float], radius: float, ref_src: Image.Image) -> None:
    """Arredonda levemente a raiz da articulação (usando cores reais do sprite!) sob o torso."""
    ppx = part.load()
    rpx = ref_src.load()
    cx, cy = piv
    for y in range(max(1, int(cy - radius - 1)), min(FH - 1, int(cy + radius + 1))):
        for x in range(max(1, int(cx - radius - 1)), min(FW - 1, int(cx + radius + 1))):
            if ppx[x, y][3] == 0 and rpx[x, y][3] > 0:
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= radius * radius:
                    col = rpx[x, y]
                    if col != OUTLINE:
                        ppx[x, y] = col


def _relight_so_parts(parts: dict[str, Image.Image]) -> dict[str, Image.Image]:
    """Espelha subpartes de SL para SO e aplica deslocamento suave na rampa (luz única alto-esquerda)."""
    RAMP_COAT = [H("#262832"), H("#323238"), H("#404046"), H("#464c5a"), H("#4e4e55"), H("#58606d"), H("#6a7480"), H("#7a766e"), H("#807a70")]
    RAMP_CREAM = [H("#6d706c"), H("#807a70"), H("#a8a08c"), H("#a8a396"), H("#bdb8aa"), H("#c8c0ae")]

    def find_ramp(px):
        if px in RAMP_COAT:
            return RAMP_COAT, RAMP_COAT.index(px)
        if px in RAMP_CREAM:
            return RAMP_CREAM, RAMP_CREAM.index(px)
        return None, -1

    # Calcula centro global do lobo espelhado
    all_bb = None
    flipped = {}
    for k, im in parts.items():
        fim = im.transpose(Image.FLIP_LEFT_RIGHT)
        flipped[k] = fim
        bb = fim.getbbox()
        if bb:
            all_bb = bb if all_bb is None else (
                min(all_bb[0], bb[0]), min(all_bb[1], bb[1]),
                max(all_bb[2], bb[2]), max(all_bb[3], bb[3]),
            )
    cx = (all_bb[0] + all_bb[2]) * 0.5
    cy = (all_bb[1] + all_bb[3]) * 0.5
    rw = max(1.0, (all_bb[2] - all_bb[0]) * 0.5)
    rh = max(1.0, (all_bb[3] - all_bb[1]) * 0.5)

    out = {}
    for k, im in flipped.items():
        res = im.copy()
        px = res.load()
        for y in range(FH):
            for x in range(FW):
                c = px[x, y]
                if c[3] == 0 or c == OUTLINE:
                    continue
                # Preserva olho âmbar intacto!
                if c[0] > 140 and c[1] > 90 and c[2] < 80:
                    continue
                rmp, idx = find_ramp(c)
                if rmp is None:
                    continue
                nx = (x - cx) / rw
                ny = (y - cy) / rh
                bias = -0.50 * nx - 0.30 * ny
                shift = 1 if bias > 0.42 else (-1 if bias < -0.42 else 0)
                if shift != 0:
                    nidx = max(0, min(len(rmp) - 1, idx + shift))
                    if rmp is RAMP_COAT and idx <= 2 and nidx > 3:
                        nidx = 3
                    px[x, y] = rmp[nidx]
        out[k] = res
    return out


def extract_sl_parts() -> tuple[Image.Image, dict[str, Image.Image], dict[str, Image.Image]]:
    """Extrai as 7 subpartes reais de lobo.png (exatas para 0 px diff + versões com sobreposição de costura)."""
    raw = Image.open(S5_LOBO).convert("RGBA")
    ref = Image.new("RGBA", (FW, FH), TRANS)
    ref.alpha_composite(raw, (OX, OY))

    # 1) Partição exata (disjunta -> soma == ref com 0 px diff!)
    exact = {k: Image.new("RGBA", (FW, FH), TRANS) for k in SUBPARTS}
    epx = {k: im.load() for k, im in exact.items()}
    rpx = ref.load()
    for y in range(FH):
        for x in range(FW):
            c = rpx[x, y]
            if c[3] > 0:
                sp = _classify_sl(x, y)
                epx[sp][x, y] = c

    # 2) Partes de animação com preenchimento interno atrás das juntas (invisível na pose neutra!)
    anim = {k: im.copy() for k, im in exact.items()}
    # Torso estendido por baixo da cabeça, cauda e patas próximas (para nunca abrir fenda!)
    _extend_overlap(anim["torso"], exact["head"], 1, 0, steps=6)
    _extend_overlap(anim["torso"], exact["head"], 0, -1, steps=4)
    _extend_overlap(anim["torso"], exact["tail"], -1, 0, steps=5)
    _extend_overlap(anim["torso"], exact["fl_leg"], 0, 1, steps=5)
    _extend_overlap(anim["torso"], exact["hl_leg"], 0, 1, steps=5)
    # Raízes arredondadas das patas & cauda por baixo do torso
    _cap_joint_round(anim["fl_leg"], SL_PIVOTS["fl_leg"], 4.8, ref)
    _cap_joint_round(anim["fr_leg"], SL_PIVOTS["fr_leg"], 4.2, ref)
    _cap_joint_round(anim["hl_leg"], SL_PIVOTS["hl_leg"], 5.2, ref)
    _cap_joint_round(anim["hr_leg"], SL_PIVOTS["hr_leg"], 4.2, ref)
    _cap_joint_round(anim["tail"],   SL_PIVOTS["tail"],   4.2, ref)
    _cap_joint_round(anim["head"],   SL_PIVOTS["head"],   5.2, ref)

    # Remove eventuais pixels #17100f de contorno interno no topo da raiz de fl_leg/hl_leg (evita risco escuro no ombro ao balançar!)
    for leg_k, y_cut in (("fl_leg", 54), ("hl_leg", 53)):
        lpx = anim[leg_k].load()
        tpx = anim["torso"].load()
        for y in range(44, y_cut):
            for x in range(24, 80):
                if lpx[x, y] == OUTLINE and tpx[x, y][3] > 0 and tpx[x, y] != OUTLINE:
                    lpx[x, y] = tpx[x, y]

    return ref, exact, anim


# ---------------------------------------------------------------------------
# 2) RotSprite Scale3x (exato do vagante_rig.py: zero blur, 100% paleta!)
# ---------------------------------------------------------------------------
def _scale3x_crop(im: Image.Image) -> tuple[tuple[int, int, int, int], Image.Image]:
    bb = im.getbbox()
    if not bb:
        return (0, 0, 1, 1), Image.new("RGBA", (3, 3), TRANS)
    x0, y0 = max(0, bb[0] - 1), max(0, bb[1] - 1)
    x1, y1 = min(FW, bb[2] + 1), min(FH, bb[3] + 1)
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
            H_n = spx[sx, sy + 1] if sy + 1 < FH else TRANS
            D = spx[sx - 1, sy] if sx > 0 else TRANS
            F = spx[sx + 1, sy] if sx + 1 < FW else TRANS
            e0 = D if (B == D and B != F and D != H_n) else E
            e2 = F if (B == F and B != D and F != H_n) else E
            e6 = D if (H_n == D and H_n != F and D != B) else E
            e8 = F if (H_n == F and H_n != D and F != B) else E
            ox, oy = x * 3, y * 3
            upx[ox, oy] = e0; upx[ox + 1, oy] = E; upx[ox + 2, oy] = e2
            upx[ox, oy + 1] = E; upx[ox + 1, oy + 1] = E; upx[ox + 2, oy + 1] = E
            upx[ox, oy + 2] = e6; upx[ox + 1, oy + 2] = E; upx[ox + 2, oy + 2] = e8
    return (x0, y0, x1, y1), up


def rotsprite(
    im: Image.Image,
    pivot: tuple[float, float],
    angle_deg: float = 0.0,
    dx: float = 0.0,
    dy: float = 0.0,
) -> Image.Image:
    if abs(angle_deg) < 1e-4 and abs(dx) < 1e-4 and abs(dy) < 1e-4:
        return im.copy()
    # Translação pura inteira = cópia pixel a pixel exata!
    if abs(angle_deg) < 1e-4 and abs(dx - round(dx)) < 1e-4 and abs(dy - round(dy)) < 1e-4:
        idx, idy = int(round(dx)), int(round(dy))
        out = Image.new("RGBA", (FW, FH), TRANS)
        out.alpha_composite(im, (idx, idy))
        return out

    (sx0, sy0, sx1, sy1), up = _scale3x_crop(im)
    uw, uh = up.size
    upx = up.load()
    px_c, py_c = pivot
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    corners = [(sx0, sy0), (sx1, sy0), (sx0, sy1), (sx1, sy1)]
    txs, tys = [], []
    for cx, cy in corners:
        rx, ry = cx - px_c, cy - py_c
        txs.append(px_c + dx + rx * ca - ry * sa)
        tys.append(py_c + dy + rx * sa + ry * ca)
    x0 = max(1, int(math.floor(min(txs))) - 1)
    x1 = min(FW - 2, int(math.ceil(max(txs))) + 1)
    y0 = max(1, int(math.floor(min(tys))) - 1)
    y1 = min(FH - 2, int(math.ceil(max(tys))) + 1)

    out = Image.new("RGBA", (FW, FH), TRANS)
    opx = out.load()
    sub_offs = ((0.0, 0.0, 2), (-0.30, -0.30, 1), (0.30, -0.30, 1), (-0.30, 0.30, 1), (0.30, 0.30, 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            votes: dict[tuple[int, int, int, int], int] = {}
            ow = 0
            for ox, oy, wt in sub_offs:
                rx = x + ox - (px_c + dx)
                ry = y + oy - (py_c + dy)
                ux = rx * ca + ry * sa + px_c
                uy = -rx * sa + ry * ca + py_c
                u3x = int(math.floor((ux - sx0) * 3.0))
                u3y = int(math.floor((uy - sy0) * 3.0))
                if 0 <= u3x < uw and 0 <= u3y < uh:
                    rgba = upx[u3x, u3y]
                    if rgba[3] > 0:
                        ow += wt
                        votes[rgba] = votes.get(rgba, 0) + wt
            if ow >= 3:
                opx[x, y] = max(votes.items(), key=lambda kv: kv[1])[0]

    # Limpa órfãos isolados e furos de 1 px na subparte rotacionada
    kill, fill = [], []
    for y in range(max(1, y0), min(FH - 1, y1 + 1)):
        for x in range(max(1, x0), min(FW - 1, x1 + 1)):
            if opx[x, y][3] > 0:
                n4 = (opx[x - 1, y][3] > 0) + (opx[x + 1, y][3] > 0) + (opx[x, y - 1][3] > 0) + (opx[x, y + 1][3] > 0)
                if n4 == 0:
                    kill.append((x, y))
            else:
                if opx[x - 1, y][3] > 0 and opx[x + 1, y][3] > 0 and opx[x, y - 1][3] > 0 and opx[x, y + 1][3] > 0:
                    fill.append((x, y, opx[x, y - 1]))
    for x, y in kill:
        opx[x, y] = TRANS
    for x, y, c in fill:
        opx[x, y] = c
    return out


# ---------------------------------------------------------------------------
# 3) Normal Map Volumétrico OpenGL por subparte (+Y up, Z > 0.55, alfa 1:1!)
# ---------------------------------------------------------------------------
def subpart_normal(im: Image.Image, kind: str) -> Image.Image:
    """Gera normal map OpenGL arredondado por subparte (compatível com sprite_lit.gdshader e pixely)."""
    nrm = Image.new("RGBA", (FW, FH), TRANS)
    bb = im.getbbox()
    if not bb:
        return nrm
    x0, y0, x1, y1 = bb
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    rx = max(2.0, (x1 - x0) * 0.52)
    ry = max(2.0, (y1 - y0) * 0.52)
    spx = im.load()
    npx = nrm.load()

    # Pernas são cilindros verticais (curvatura forte em X, suave em Y); torso/cabeça são ovoides!
    is_leg = "leg" in kind
    kx = 0.85 if is_leg else 0.78
    ky = 0.28 if is_leg else 0.72

    for y in range(y0, y1):
        for x in range(x0, x1):
            if spx[x, y][3] == 0:
                continue
            nx = max(-0.92, min(0.92, ((x + 0.5 - cx) / rx) * kx))
            ny = max(-0.92, min(0.92, (-(y + 0.5 - cy) / ry) * ky))  # +Y para cima (OpenGL!)
            nz = math.sqrt(max(0.18, 1.0 - min(0.82, nx * nx + ny * ny)))
            nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                int(round(((nx / nl) * 0.5 + 0.5) * 255)),
                int(round(((ny / nl) * 0.5 + 0.5) * 255)),
                int(max(138, round(((nz / nl) * 0.5 + 0.5) * 255))),
                255,
            )
    return nrm


def _paint_open_jaw(
    comp: Image.Image, comp_n: Image.Image,
    head_piv: tuple[float, float], head_ang_deg: float,
    head_dx: float, head_dy: float, facing_sign: int, jaw_lvl: int,
) -> None:
    """Abre a boca do lobo no bote (`atacar` q1/q2/q3) acompanhando exatamente a rotação do focinho!"""
    if jaw_lvl <= 0:
        return
    rad = math.radians(head_ang_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    px_c, py_c = head_piv

    def map_pt(x_sl: float, y_sl: float) -> tuple[int, int]:
        x_f = x_sl if facing_sign > 0 else (FW - 1 - x_sl)
        rx, ry = x_f - px_c, y_sl - py_c
        tx = px_c + head_dx + rx * ca - ry * sa
        ty = py_c + head_dy + rx * sa + ry * ca
        return int(round(tx)), int(round(ty))

    mouth_dk = H("#302622")
    mouth_in = H("#4e3632")
    fang_hi  = H("#e4dcc8")
    cream_lo = H("#a8a396")
    cream_hi = H("#c8c0ae")
    cpx = comp.load()
    npx = comp_n.load()

    def put_m(x, y, col):
        if 1 <= x < FW - 1 and 1 <= y < FH - 1:
            cpx[x, y] = col
            npx[x, y] = (128, 128, 240, 255)

    drop = 4 if jaw_lvl >= 2 else 2
    for dy_i in range(0, drop + 1):
        for dx_i in range(0, 7):
            x, y = map_pt(93 + dx_i, 42.5 + dy_i)
            put_m(x, y, mouth_dk if dy_i < drop else OUTLINE)
    if jaw_lvl >= 2:
        for dx_i in range(1, 5):
            x, y = map_pt(93 + dx_i, 44.5)
            put_m(x, y, mouth_in)
    for dx_i in range(0, 7):
        x, y = map_pt(92 + dx_i, 43.5 + drop - (1 if dx_i >= 5 else 0))
        put_m(x, y, cream_hi if dx_i < 4 else cream_lo)
        put_m(x, y + 1, OUTLINE)
    for fx, fy in ([(98, 43.5), (98, 44.5)] + ([(95, 43.5), (97, 45.5)] if jaw_lvl >= 2 else [])):
        x, y = map_pt(fx, fy)
        put_m(x, y, fang_hi)


def _clean_frame_pair(comp: Image.Image, comp_n: Image.Image) -> None:
    """Fecha furos internos de 1–4 px e remove ilhas soltas (< 8 px), mantendo alfa 1:1 com `_n.png`."""
    px, nx = comp.load(), comp_n.load()
    # 1. Remove tiny noise islands (< 8 px)
    vis = [[False] * FW for _ in range(FH)]
    comps = []
    for y in range(FH):
        for x in range(FW):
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
                            if 0 <= nxp < FW and 0 <= nyp < FH and not vis[nyp][nxp] and px[nxp, nyp][3] > 0:
                                vis[nyp][nxp] = True
                                q.append((nxp, nyp))
                comps.append(pts)
    if comps:
        big = max(len(c) for c in comps)
        for c in comps:
            if len(c) < 8 and len(c) < big:
                for x, y in c:
                    px[x, y] = TRANS
                    nx[x, y] = TRANS

    # 2. Fill tiny pinholes (<= 6 px)
    ext = [[False] * FW for _ in range(FH)]
    q = deque()
    for x in range(FW):
        for y in (0, FH - 1):
            if px[x, y][3] == 0 and not ext[y][x]:
                ext[y][x] = True
                q.append((x, y))
    for y in range(FH):
        for x in (0, FW - 1):
            if px[x, y][3] == 0 and not ext[y][x]:
                ext[y][x] = True
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nxp, nyp = cx + dx, cy + dy
            if 0 <= nxp < FW and 0 <= nyp < FH and not ext[nyp][nxp] and px[nxp, nyp][3] == 0:
                ext[nyp][nxp] = True
                q.append((nxp, nyp))
    seen = [[False] * FW for _ in range(FH)]
    for y in range(FH):
        for x in range(FW):
            if px[x, y][3] == 0 and not ext[y][x] and not seen[y][x]:
                hq = deque([(x, y)])
                seen[y][x] = True
                hpts = []
                while hq:
                    cx, cy = hq.popleft()
                    hpts.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nxp, nyp = cx + dx, cy + dy
                        if 0 <= nxp < FW and 0 <= nyp < FH and not ext[nyp][nxp] and not seen[nyp][nxp] and px[nxp, nyp][3] == 0:
                            seen[nyp][nxp] = True
                            hq.append((nxp, nyp))
                if len(hpts) <= 6:
                    for hx, hy in hpts:
                        nbs = [(px[hx + dx, hy + dy], nx[hx + dx, hy + dy])
                               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                               if 0 <= hx + dx < FW and 0 <= hy + dy < FH and px[hx + dx, hy + dy][3] > 0]
                        if nbs:
                            bp, bn = min(nbs, key=lambda p: p[0][0] + p[0][1] + p[0][2])
                            px[hx, hy] = bp
                            nx[hx, hy] = bn


# ---------------------------------------------------------------------------
# 4) Compositor de Pose (SL / SO) — 0 px diff garantido na pose neutra!
# ---------------------------------------------------------------------------
def compose_pose(
    exact_parts: dict[str, Image.Image],
    anim_parts: dict[str, Image.Image],
    pivots: dict[str, tuple[float, float]],
    facing_sign: int,  # +1 para SL (olha direita), -1 para SO (olha esquerda)
    pose: dict,
) -> tuple[Image.Image, Image.Image]:
    is_neutral = all(abs(pose.get(k, 0.0)) < 1e-4 for k in (
        "body_dx", "body_dy", "body_ang", "head_ang", "head_dx", "head_dy",
        "tail_ang", "fl_ang", "fr_ang", "hl_ang", "hr_ang", "jaw_lvl"
    ))
    src = exact_parts if is_neutral else anim_parts

    s = float(facing_sign)
    bdx = pose.get("body_dx", 0.0) * s
    bdy = pose.get("body_dy", 0.0)
    bang = pose.get("body_ang", 0.0) * s

    # Transformações por subparte
    xforms = {
        "hr_leg": (pose.get("hr_ang", 0.0) * s, bdx + pose.get("hr_dx", 0.0) * s, bdy + pose.get("hr_dy", 0.0)),
        "fr_leg": (pose.get("fr_ang", 0.0) * s, bdx + pose.get("fr_dx", 0.0) * s, bdy + pose.get("fr_dy", 0.0)),
        "tail":   (pose.get("tail_ang", 0.0) * s + bang * 0.5, bdx, bdy),
        "torso":  (bang, bdx, bdy),
        "hl_leg": (pose.get("hl_ang", 0.0) * s, bdx + pose.get("hl_dx", 0.0) * s, bdy + pose.get("hl_dy", 0.0)),
        "fl_leg": (pose.get("fl_ang", 0.0) * s, bdx + pose.get("fl_dx", 0.0) * s, bdy + pose.get("fl_dy", 0.0)),
        "head":   (pose.get("head_ang", 0.0) * s + bang * 0.4, bdx + pose.get("head_dx", 0.0) * s, bdy + pose.get("head_dy", 0.0)),
    }

    comp = Image.new("RGBA", (FW, FH), TRANS)
    comp_n = Image.new("RGBA", (FW, FH), TRANS)
    cpx, cnpx = comp.load(), comp_n.load()

    for k in SUBPARTS:
        ang, dx, dy = xforms[k]
        p_im = rotsprite(src[k], pivots[k], ang, dx, dy)
        p_n = subpart_normal(p_im, k)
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

    jaw_lvl = int(pose.get("jaw_lvl", 0))
    if jaw_lvl > 0:
        hang, hdx, hdy = xforms["head"]
        _paint_open_jaw(comp, comp_n, pivots["head"], hang, hdx, hdy, facing_sign, jaw_lvl)

    if not is_neutral:
        _clean_frame_pair(comp, comp_n)
    return comp, comp_n


# Poses orgânicas calibradas para o lobo.png real (trote diagonal natural + bote com presas!)
PARADO_POSES = [
    {},  # q0 = 0 px diff exato do lobo.png!
    {"body_dy": -1.0, "head_ang": -2.5, "head_dy": -1.0, "tail_ang": 5.0},
    {"body_dy": -1.0, "head_ang": -1.5, "head_dy": -0.5, "tail_ang": 2.0},
    {"body_dy": 0.5,  "head_ang": 2.0,  "head_dy": 0.5,  "tail_ang": -4.5},
]

ANDAR_POSES = [
    # q0 = 0 px diff exato do lobo.png (para wolf.gd pause!)
    {},
    # q1: extensão A (FL + HR avançam, FR + HL empurram para trás)
    {"body_dy": -1.5, "body_ang": -1.5, "head_ang": 2.0, "head_dx": 1.0, "tail_ang": 7.0,
     "fl_ang": -18.0, "fl_dy": -1.5, "hr_ang": -16.0, "hr_dy": -1.0,
     "fr_ang": 16.0,  "hl_ang": 15.0},
    # q2: contato baixo A
    {"body_dy": 1.0,  "body_ang": 1.0,  "head_ang": -1.0, "tail_ang": 3.0,
     "fl_ang": -8.0,  "hr_ang": -7.0,
     "fr_ang": 7.0,   "hl_ang": 6.0},
    # q3: passagem (corpo alto, patas cruzando)
    {"body_dy": -1.0, "head_ang": 1.0, "tail_ang": -1.0,
     "fl_ang": 4.0,   "fr_ang": -5.0, "hl_ang": -4.0, "hr_ang": 5.0},
    # q4: extensão B (FR + HL avançam, FL + HR empurram para trás)
    {"body_dy": -1.5, "body_ang": -1.5, "head_ang": 2.0, "head_dx": 1.0, "tail_ang": -7.0,
     "fr_ang": -18.0, "fr_dy": -1.5, "hl_ang": -16.0, "hl_dy": -1.0,
     "fl_ang": 16.0,  "hr_ang": 15.0},
    # q5: contato baixo B
    {"body_dy": 1.0,  "body_ang": 1.0,  "head_ang": -1.0, "tail_ang": -3.0,
     "fr_ang": -8.0,  "hl_ang": -7.0,
     "fl_ang": 7.0,   "hr_ang": 6.0},
]

ATACAR_POSES = [
    # q0: preparo / agacha 1 (windup legível — corpo recua e abaixa)
    {"body_dx": -3.0, "body_dy": 3.5, "body_ang": 4.5, "head_ang": 7.0, "head_dx": -1.0, "head_dy": 1.5,
     "tail_ang": -7.0, "fl_ang": -10.0, "fl_dy": -2.5, "fr_ang": -9.0, "fr_dy": -2.0,
     "hl_ang": 12.0, "hl_dy": -2.5, "hr_ang": 10.0, "hr_dy": -2.0},
    # q1: preparo / tensão máxima (mais baixo, pronto para saltar)
    {"body_dx": -4.5, "body_dy": 4.5, "body_ang": 6.0, "head_ang": 9.0, "head_dx": -1.5, "head_dy": 2.0,
     "tail_ang": -10.0, "fl_ang": -13.0, "fl_dy": -3.5, "fr_ang": -11.0, "fr_dy": -3.0,
     "hl_ang": 15.0, "hl_dy": -3.0, "hr_ang": 13.0, "hr_dy": -2.5, "jaw_lvl": 1},
    # q2: bote explosivo (salta à frente com patas dianteiras erguidas e boca escancarada + presas!)
    {"body_dx": 6.5, "body_dy": -3.0, "body_ang": -5.5, "head_ang": -8.0, "head_dx": 1.5, "head_dy": -1.0,
     "tail_ang": 13.0, "fl_ang": -24.0, "fl_dy": -3.5, "fr_ang": -19.0, "fr_dy": -2.5,
     "hl_ang": 20.0, "hr_ang": 16.0, "jaw_lvl": 2},
    # q3: mordida / estalo (pico de alcance)
    {"body_dx": 7.5, "body_dy": 1.0, "body_ang": 2.0, "head_ang": 4.5, "head_dx": 1.5, "head_dy": 1.0,
     "tail_ang": 6.0, "fl_ang": -9.0, "fr_ang": -7.0, "hl_ang": 12.0, "hr_ang": 10.0, "jaw_lvl": 1},
    # q4: recuperação
    {"body_dx": 2.5, "body_dy": 1.0, "body_ang": 1.0, "head_ang": 2.0, "tail_ang": 2.0,
     "fl_ang": -4.0, "fr_ang": -3.0, "hl_ang": 4.0, "hr_ang": 3.0},
]

# FAU-07 (P0 · V27): tranco (1q), tomba (1q), caído (1q)
TRANCO_DURS = [180]
TRANCO_POSES = [
    {"body_dx": -4.0, "body_dy": 1.5, "body_ang": -8.0, "head_ang": -15.0, "head_dx": -2.0, "head_dy": -1.5,
     "tail_ang": -14.0, "fl_ang": -16.0, "fl_dy": -2.0, "fr_ang": -12.0, "fr_dy": -1.5,
     "hl_ang": 12.0, "hr_ang": 10.0, "jaw_lvl": 1},
]

TOMBA_DURS = [220]
TOMBA_POSES = [
    {"body_dx": -2.0, "body_dy": 9.0, "body_ang": 18.0, "head_ang": 22.0, "head_dy": 4.5,
     "tail_ang": -22.0, "fl_ang": 34.0, "fl_dy": -5.0, "fr_ang": 28.0, "fr_dy": -4.0,
     "hl_ang": -30.0, "hl_dy": -4.0, "hr_ang": -24.0, "hr_dy": -3.0},
]

CAIDO_DURS = [400]
CAIDO_POSES = [
    {"body_dy": 15.0, "body_ang": 7.0, "head_ang": 26.0, "head_dx": 2.0, "head_dy": 6.0,
     "tail_ang": -24.0,
     "fl_ang": 54.0, "fl_dx": 4.0, "fl_dy": -11.0,
     "fr_ang": 46.0, "fr_dx": 3.0, "fr_dy": -10.0,
     "hl_ang": -50.0, "hl_dx": -4.0, "hl_dy": -11.0,
     "hr_ang": -42.0, "hr_dx": -3.0, "hr_dy": -10.0},
]

# FAU-08 (P3): galope (4q) + comer carcaça (2q)
GALOPE_DURS = [90, 85, 90, 85]
GALOPE_POSES = [
    # q0: extensão de salto
    {"body_dx": 2.5, "body_dy": -3.0, "body_ang": -5.0, "head_ang": -4.0, "head_dx": 1.5, "tail_ang": 14.0,
     "fl_ang": -26.0, "fl_dy": -2.5, "fr_ang": -20.0, "fr_dy": -2.0,
     "hl_ang": 24.0, "hl_dy": -1.5, "hr_ang": 28.0, "hr_dy": -2.0},
    # q1: recolhe no chão
    {"body_dx": 0.0, "body_dy": 2.0, "body_ang": 2.0, "head_ang": 3.0, "tail_ang": 4.0,
     "fl_ang": 14.0, "fl_dy": -1.0, "fr_ang": 10.0, "fr_dy": -1.0,
     "hl_ang": -14.0, "hl_dy": -1.0, "hr_ang": -10.0, "hr_dy": -1.0},
    # q2: impulso traseiro
    {"body_dx": 3.0, "body_dy": -1.5, "body_ang": 4.5, "head_ang": 2.0, "head_dx": 1.0, "tail_ang": 10.0,
     "fl_ang": -18.0, "fl_dy": -1.5, "fr_ang": -12.0,
     "hl_ang": 20.0, "hr_ang": 24.0},
    # q3: suspensão (flutua)
    {"body_dx": 1.0, "body_dy": -4.0, "body_ang": -2.0, "head_ang": -2.0, "tail_ang": 16.0,
     "fl_ang": -10.0, "fl_dy": -3.0, "fr_ang": 8.0, "fr_dy": -2.5,
     "hl_ang": -8.0, "hl_dy": -2.5, "hr_ang": 10.0, "hr_dy": -3.0},
]

COMER_DURS = [280, 240]
COMER_POSES = [
    {"body_dy": 2.0, "body_ang": 6.0, "head_ang": 32.0, "head_dx": 3.0, "head_dy": 11.0,
     "tail_ang": -6.0, "fl_ang": -6.0, "fr_ang": -5.0, "hl_ang": 4.0, "hr_ang": 3.0},
    {"body_dy": 2.5, "body_ang": 7.5, "head_ang": 38.0, "head_dx": 3.5, "head_dy": 13.5,
     "tail_ang": -3.0, "fl_ang": -6.0, "fr_ang": -5.0, "hl_ang": 4.0, "hr_ang": 3.0, "jaw_lvl": 1},
]


def draw_bones_sl(facing_sign: int = 1) -> Image.Image:
    im = Image.new("RGBA", (FW, FH), TRANS)
    dr = ImageDraw.Draw(im)
    pts_sl = {
        "tail_tip": (21, 53), "tail": (33, 35), "rump": (39, 43), "chest": (68, 44),
        "neck": (80, 38), "head": (89, 35), "muzzle": (101, 42),
        "hl_hip": (38, 50), "hl_hk": (32, 62), "hl_paw": (36, 74),
        "hr_hip": (49, 51), "hr_hk": (46, 60), "hr_paw": (52, 68),
        "fl_sh": (68, 51), "fl_wr": (69, 72), "fl_paw": (72, 83),
        "fr_sh": (80, 56), "fr_wr": (80, 71), "fr_paw": (83, 77),
    }
    pts = {k: (x if facing_sign > 0 else FW - 1 - x, y) for k, (x, y) in pts_sl.items()}
    edges = [
        ("tail_tip", "tail", (168, 152, 220, 230)), ("tail", "rump", (168, 152, 220, 230)),
        ("rump", "chest", (244, 236, 220, 230)), ("chest", "neck", (126, 240, 224, 230)),
        ("neck", "head", (244, 236, 220, 230)), ("head", "muzzle", (240, 190, 80, 230)),
        ("rump", "hl_hip", (126, 240, 224, 230)), ("hl_hip", "hl_hk", (126, 240, 224, 230)), ("hl_hk", "hl_paw", (126, 240, 224, 230)),
        ("rump", "hr_hip", (168, 224, 140, 230)), ("hr_hip", "hr_hk", (168, 224, 140, 230)), ("hr_hk", "hr_paw", (168, 224, 140, 230)),
        ("chest", "fl_sh", (216, 188, 124, 230)), ("fl_sh", "fl_wr", (216, 188, 124, 230)), ("fl_wr", "fl_paw", (216, 188, 124, 230)),
        ("chest", "fr_sh", (190, 150, 95, 230)), ("fr_sh", "fr_wr", (190, 150, 95, 230)), ("fr_wr", "fr_paw", (190, 150, 95, 230)),
    ]
    for a, b, col in edges:
        dr.line([pts[a], pts[b]], fill=col, width=1)
    for k, (x, y) in pts.items():
        c = (126, 240, 224, 255) if k in ("chest", "rump", "neck") else (244, 236, 220, 255)
        dr.rectangle([x - 1, y - 1, x + 1, y + 1], fill=c)
    return im


def pack_strip(frames: list[Image.Image]) -> Image.Image:
    st = Image.new("RGBA", (FW * len(frames), FH), TRANS)
    for i, f in enumerate(frames):
        st.alpha_composite(f, (i * FW, 0))
    return st


def make_gif(frames: list[Image.Image], durs: list[int], out_gif: Path, scale: int = 3) -> None:
    imgs = []
    for f in frames:
        up = f.resize((FW * scale, FH * scale), Image.NEAREST)
        bg = Image.new("RGBA", up.size, (30, 26, 23, 255))
        bg.alpha_composite(up)
        imgs.append(bg.convert("P", palette=Image.ADAPTIVE))
    imgs[0].save(out_gif, save_all=True, append_images=imgs[1:], duration=durs, loop=0, disposal=2)


def load_font(size: int, bold: bool = False):
    cands = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ]
    for c in cands:
        if Path(c).exists():
            return ImageFont.truetype(c, size)
    return ImageFont.load_default()


def build_cutout_pilot() -> None:
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    sdir = OUT_ROOT / "cutout_sheets"
    sdir.mkdir(parents=True, exist_ok=True)

    ref_sl, exact_sl, anim_sl = extract_sl_parts()
    exact_so = _relight_so_parts(exact_sl)
    anim_so  = _relight_so_parts(anim_sl)
    pivots_so = {k: (FW - 1 - px, py) for k, (px, py) in SL_PIVOTS.items()}

    # 1) Verificação estrita de 0 px diff na pose neutra de SL!
    rest_sl, rest_sl_n = compose_pose(exact_sl, anim_sl, SL_PIVOTS, +1, {})
    diff_px = sum(
        1 for y in range(FH) for x in range(FW)
        if rest_sl.getpixel((x, y)) != ref_sl.getpixel((x, y))
    )
    print(f"SL neutral pose diff vs docs/arte/fauna/sintese5/lobo.png: {diff_px} px (target = 0)")
    assert diff_px == 0, f"Esperado 0 px diff, obtido {diff_px}!"

    # 2) Gera todas as animações de SL e SO (parado 4q, andar 6q, atacar 5q) + _n.png + GIFs 3x
    configs = [
        ("sl", exact_sl, anim_sl, SL_PIVOTS, +1),
        ("so", exact_so, anim_so, pivots_so, -1),
    ]
    anims = [
        ("parado", PARADO_POSES, PARADO_DURS),
        ("andar",  ANDAR_POSES,  ANDAR_DURS),
        ("atacar", ATACAR_POSES, ATACAR_DURS),
    ]

    strips: dict[tuple[str, str], list[tuple[Image.Image, Image.Image]]] = {}
    clips = 0
    for d, ex, an, piv, sgn in configs:
        for aname, poses, durs in anims:
            seq = []
            for qi, po in enumerate(poses):
                im, nrm = compose_pose(ex, an, piv, sgn, po)
                bb = im.getbbox()
                if bb and (bb[0] == 0 or bb[1] == 0 or bb[2] >= FW or bb[3] >= FH):
                    clips += 1
                    print(f"WARN CLIP {aname}_{d} q{qi}: {bb}")
                seq.append((im, nrm))
            strips[(aname, d)] = seq
            pack_strip([x[0] for x in seq]).save(sdir / f"lobo_{aname}_{d}.png")
            pack_strip([x[1] for x in seq]).save(sdir / f"lobo_{aname}_{d}_n.png")
            if d == "sl":
                make_gif([x[0] for x in seq], durs, OUT_ROOT / f"lobo_{aname}_sl_cutout_3x.gif", 3)
            print(f"Saved cutout lobo_{aname}_{d}.png ({len(seq)}q) + _n.png")

    print(f"Total edge clips: {clips}")

    # 3) Prancha de validação Concept-Pixel Cutout Rig (SL Ref × SL Rig 0px diff × Bones × Normal × SO + Walk 6q + Attack 5q)
    F1 = load_font(18, True)
    F2 = load_font(12, True)
    F3 = load_font(10, False)

    W_tot, H_tot = 1520, 940
    sheet = Image.new("RGBA", (W_tot, H_tot), (24, 20, 18, 255))
    dr = ImageDraw.Draw(sheet)

    dr.rounded_rectangle([18, 16, W_tot - 18, 72], radius=10, fill=(38, 29, 24, 255), outline=(47, 184, 180, 255), width=2)
    dr.text((34, 26), "CONCEPT-PIXEL CUTOUT RIG · LOBO SÍNTESE 5 (0 PX DIFF DO CONCEITO APROVADO · 120×96 · 72 PPU)", font=F1, fill=(126, 240, 224, 255))
    dr.text((34, 50), "7 subpartes recortadas diretamente de lobo.png · RotSprite Scale3x · Normal Map OpenGL (_n) · SO re-iluminado (luz alto-esquerda) · pronto para receber turnaround S/L/NL/N", font=F3, fill=(224, 214, 196, 255))

    sl_bones = rest_sl.copy()
    sl_bones.alpha_composite(draw_bones_sl(+1))
    so_rest, so_rest_n = strips[("parado", "so")][0]

    cards = [
        ("SL · Conceito Aprovado (Ref)", ref_sl, (224, 194, 130, 255)),
        ("SL · Cutout Rig (0 px diff!)", rest_sl, (126, 240, 224, 255)),
        ("SL · Overlay Bones (§3/§8)",   sl_bones, (126, 240, 224, 255)),
        ("SL · Normal Map OpenGL (_n)",  rest_sl_n, (180, 180, 245, 255)),
        ("SO · 3/4 Esq (Luz Alto-Esq)",  so_rest, (126, 240, 224, 255)),
    ]
    cw = 286
    for i, (lbl, im, lcol) in enumerate(cards):
        x0 = 18 + i * (cw + 13)
        dr.rounded_rectangle([x0, 86, x0 + cw, 316], radius=8, fill=(34, 29, 25, 255), outline=(47, 184, 180, 255) if i == 1 else (72, 62, 54, 255), width=2)
        dr.text((x0 + 12, 94), lbl, font=F2, fill=lcol)
        sheet.alpha_composite(im.resize((FW * 2, FH * 2), Image.NEAREST), (x0 + 23, 118))

    # Faixa 2: andar_sl (6q)
    dr.rounded_rectangle([18, 332, W_tot - 18, 610], radius=8, fill=(32, 27, 24, 255), outline=(47, 184, 180, 255), width=2)
    dr.text((34, 342), "CAMINHADA FIEL AO CONCEITO — `andar_sl` (6 QUADROS · q0 = 0 PX DIFF DO LOBO.PNG · TROTE DIAGONAL ROTSPRITE SCALE3X)", font=F2, fill=(126, 240, 224, 255))
    walk_lbls = ["q0 · Ref (0 diff)", "q1 · Extensão A", "q2 · Contato A", "q3 · Passagem", "q4 · Extensão B", "q5 · Contato B"]
    for i, (im, _) in enumerate(strips[("andar", "sl")]):
        x0 = 32 + i * 244
        sheet.alpha_composite(im.resize((FW * 2, FH * 2), Image.NEAREST), (x0, 372))
        dr.text((x0 + 68, 574), f"{walk_lbls[i]} ({ANDAR_DURS[i]}ms)", font=F3, fill=(224, 214, 196, 255))

    # Faixa 3: atacar_sl (5q)
    dr.rounded_rectangle([18, 626, W_tot - 18, 916], radius=8, fill=(32, 27, 24, 255), outline=(168, 50, 62, 255), width=2)
    dr.text((34, 636), "ATAQUE FIEL AO CONCEITO — `atacar_sl` (5 QUADROS · PREPARO/AGACHA 0,45 s → BOTE COM PRESAS → MORDIDA → RECUPERAÇÃO)", font=F2, fill=(255, 157, 143, 255))
    atk_lbls = ["q0 · Agacha 1 (180ms)", "q1 · Tensão (150ms)", "q2 · Bote + Presas (90ms)", "q3 · Mordida (110ms)", "q4 · Recup. (140ms)"]
    for i, (im, _) in enumerate(strips[("atacar", "sl")]):
        x0 = 38 + i * 290
        sheet.alpha_composite(im.resize((FW * 2, FH * 2), Image.NEAREST), (x0, 668))
        dr.text((x0 + 52, 876), atk_lbls[i], font=F2, fill=(255, 190, 178, 255) if i == 2 else (224, 214, 196, 255))

    sheet.save(OUT_ROOT / "prancha_cutout_lobo_sl_so.png")
    print(f"Saved {OUT_ROOT / 'prancha_cutout_lobo_sl_so.png'}")


if __name__ == "__main__":
    build_cutout_pilot()
