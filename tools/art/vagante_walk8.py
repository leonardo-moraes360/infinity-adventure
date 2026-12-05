"""Gerador do piloto de Caminhada em 8 Direções (Rosa dos Ventos · Dir8) para o Vagante sem Graça · M.

Direções oficiais do projeto (`src/shared/dir8.gd` · `docs/arte/CONTRATO_DE_SPRITES.md`):
  - Cardinais (4 base):      s (Sul), l (Leste), n (Norte), o (Oeste)
  - Intermediárias (4 diag): sl (Sudeste), nl (Nordeste), no (Noroeste), so (Sudoeste)

Todas as 8 direções são desenhadas sem espelhamento (assimetria preservada):
  - Ombreira vermelha lascada: sempre no ombro DIREITO do personagem
  - Porrete rebitado:          sempre na mão ESQUERDA do personagem
  - Núcleo de Corrente ciano:  frente (s, sl, so), borda nos perfis (l, o), oculto atrás (nl, n, no)
  - Luz única:                 sempre do alto-esquerda

Uso:
    python3 tools/art/vagante_walk8.py gerar         # gera 8 sheets, bones, _n.png, GIFs 3x e pranchas
    python3 tools/art/vagante_walk8.py auditar       # audita 8/8 no pixely checar + revisar
    python3 tools/art/vagante_walk8.py paprika-push  # publica Seção 9 (Rosa dos Ventos) no Paprika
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
import vagante_anims as A  # noqa: E402
import vagante_rig as R  # noqa: E402

W, H = R.W, R.H  # 88 x 128
PIVOT = R.PIVOT  # (44, 119)
WALK_DURS = [145, 115, 135, 145, 115, 135]

WS_ID = "2q7vet1rhb"
PAGE_NAME = "Personagens"
REF_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes" / "referencias"
OUT_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes" / "caminhada_8dir" / "vagante_sem_graca_m"

# Ordem da rosa dos ventos (sentido horário começando pelo Sul, igual Dir8)
DIRS_META: list[dict] = [
    {"id": "s",  "nome": "S · Sul (Frente)",            "tipo": "cardinal",      "ang": 0,   "grid": (1, 2)},
    {"id": "so", "nome": "SO · Sudoeste (3/4 Fr-Esq)",  "tipo": "intermediaria", "ang": 45,  "grid": (0, 2)},
    {"id": "o",  "nome": "O · Oeste (Perfil Esq)",      "tipo": "cardinal",      "ang": 90,  "grid": (0, 1)},
    {"id": "no", "nome": "NO · Noroeste (3/4 Cos-Esq)", "tipo": "intermediaria", "ang": 135, "grid": (0, 0)},
    {"id": "n",  "nome": "N · Norte (Costas)",          "tipo": "cardinal",      "ang": 180, "grid": (1, 0)},
    {"id": "nl", "nome": "NL · Nordeste (3/4 Cos-Dir)", "tipo": "intermediaria", "ang": 225, "grid": (2, 0)},
    {"id": "l",  "nome": "L · Leste (Perfil Dir)",      "tipo": "cardinal",      "ang": 270, "grid": (2, 1)},
    {"id": "sl", "nome": "SL · Sudeste (3/4 Fr-Dir)",   "tipo": "intermediaria", "ang": 315, "grid": (2, 2)},
]

# Ordem de exibição na prancha linear (S → SL → L → NL → N → NO → O → SO)
COMPASS_ORDER = ["s", "sl", "l", "nl", "n", "no", "o", "so"]


def _load_gpl_palette() -> list[tuple[int, int, int]]:
    cols: list[tuple[int, int, int]] = []
    for line in L.PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith(("#", "GIMP", "Name:", "Columns:")):
            continue
        ps = s.split()
        if len(ps) >= 3 and ps[0].isdigit():
            cols.append((int(ps[0]), int(ps[1]), int(ps[2])))
    return cols


_PAL = _load_gpl_palette()
_DARK_CACHE: dict[tuple[int, int, int], tuple[int, int, int]] = {}


def _snap_pal(r: int, g: int, b: int) -> tuple[int, int, int]:
    return min(_PAL, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)


def _darken_part(im: Image.Image, factor: float = 0.72) -> Image.Image:
    """Escurece uma peça distante (membro de trás no perfil) mantendo 100% na paleta mestre."""
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    spx = im.load()
    opx = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b, a = spx[x, y]
            if a == 0:
                continue
            key = (r, g, b)
            if key not in _DARK_CACHE:
                dr = int(round(r * factor))
                dg = int(round(g * factor))
                db = int(round(b * factor * 1.03))
                _DARK_CACHE[key] = _snap_pal(dr, dg, db)
            opx[x, y] = (*_DARK_CACHE[key], 255)
    return out


def _shift_img(im: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (dx, dy))
    return out


def _scale_y_part(im: Image.Image, pivot: tuple[float, float], sy: float) -> Image.Image:
    """Escala vertical (escorço frontal/traseiro) mantendo pixels nítidos na paleta."""
    if abs(sy - 1.0) < 0.01:
        return im.copy()
    px_c, py_c = pivot
    spx = im.load()
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    opx = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    for y in range(H):
        src_y = int(round((y - py_c) / sy + py_c))
        if bb[1] <= src_y < bb[3]:
            for x in range(bb[0], bb[2]):
                rgba = spx[x, src_y]
                if rgba[3] > 0:
                    opx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
    return out


def _prune_debris(im: Image.Image, min_pixels: int = 12, normal_im: Image.Image | None = None) -> None:
    """Remove ilhas desconectadas pequenas (< min_pixels) de ruído ou fragmentos soltos (Pins #13-#18)."""
    bb = im.getbbox()
    if not bb:
        return
    px = im.load()
    npx = normal_im.load() if normal_im is not None else None
    vis = bytearray(W * H)
    comps: list[list[tuple[int, int]]] = []
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            if px[x, y][3] > 0 and not vis[y * W + x]:
                stack = [(x, y)]
                vis[y * W + x] = 1
                pts: list[tuple[int, int]] = []
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < W and 0 <= ny < H and not vis[ny * W + nx] and px[nx, ny][3] > 0:
                                vis[ny * W + nx] = 1
                                stack.append((nx, ny))
                comps.append(pts)
    if len(comps) <= 1:
        return
    largest = max(len(c) for c in comps)
    for c in comps:
        if len(c) < min_pixels and len(c) < largest:
            for x, y in c:
                px[x, y] = (0, 0, 0, 0)
                if npx is not None:
                    npx[x, y] = (0, 0, 0, 0)


def _clean_frame(comp: Image.Image, comp_n: Image.Image) -> None:
    """Fecha furos de 1 px, remove ruído desconectado e garante margem segura de 1 px (0 cortes na borda 88×128)."""
    cpx = comp.load()
    npx = comp_n.load()
    # Garante margem de 1 px sem tocar as bordas (x=0, x=W-1, y=0, y=H-1)
    for x in range(W):
        cpx[x, 0] = (0, 0, 0, 0)
        cpx[x, H - 1] = (0, 0, 0, 0)
        npx[x, 0] = (0, 0, 0, 0)
        npx[x, H - 1] = (0, 0, 0, 0)
    for y in range(H):
        cpx[0, y] = (0, 0, 0, 0)
        cpx[W - 1, y] = (0, 0, 0, 0)
        npx[0, y] = (0, 0, 0, 0)
        npx[W - 1, y] = (0, 0, 0, 0)
    # Fecha furos internos isolados de 1 px
    for y in range(2, H - 2):
        for x in range(2, W - 2):
            if cpx[x, y][3] == 0:
                if all(cpx[nx, ny][3] > 0 for nx, ny in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]):
                    cpx[x, y] = cpx[x, y - 1]
                    npx[x, y] = npx[x, y - 1]
    # Remove qualquer ilha desconectada pequena (< 16 px) solta ao redor das mãos/pernas/capote!
    _prune_debris(comp, min_pixels=16, normal_im=comp_n)


def _get_club_sprite() -> tuple[Image.Image, tuple[float, float]]:
    """Extrai o porrete rebitado exato do conceito aprovado + coordenada central da empunhadura."""
    parts = R.get_concept_parts("trincheira", "m")
    wpn = parts["weapon"].copy()
    # Centro real do cabo dentro do punho (medido no bbox (55,59,84,100) do porrete)
    grip = (57.5, 62.5)
    return wpn, grip


def _find_hand_center(arm_im: Image.Image, fallback: tuple[float, float]) -> tuple[float, float]:
    """Encontra o centro exato (hx, hy) dos pixels de pele da mão já transformada em `arm_im`.

    Garante acoplamento 0-px entre o punho e o cabo do porrete em todos os quadros e direções!
    """
    bb = arm_im.getbbox()
    if not bb:
        return fallback
    px = arm_im.load()
    pts: list[tuple[int, int]] = []
    # A mão fica sempre na metade inferior do braço transformado
    y_min = max(bb[1], bb[3] - 14)
    for y in range(y_min, bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b, a = px[x, y]
            if a > 0 and r > 105 and r > g + 8 and g > b + 6:
                pts.append((x, y))
    if len(pts) < 2:
        return fallback
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


_CLUB_VARIANTS: dict[tuple[bool, float], tuple[Image.Image, tuple[float, float]]] = {}


def _place_club(
    wrist: tuple[float, float],
    angle_deg: float,
    mirror_x: bool = False,
    scale: float = 1.0,
) -> tuple[Image.Image, Image.Image]:
    """Posiciona e gira o porrete rebitado na mão esquerda usando RotSprite Scale3x."""
    key = (mirror_x, round(scale, 2))
    if key not in _CLUB_VARIANTS:
        wpn, grip = _get_club_sprite()
        gx, gy = grip
        if mirror_x:
            wpn = wpn.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            gx = (W - 1) - gx
        if abs(scale - 1.0) > 0.01:
            spx = wpn.load()
            sc_im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            opx = sc_im.load()
            bb = wpn.getbbox()
            if bb:
                for y in range(H):
                    sy = int(round((y - gy) / scale + gy))
                    if bb[1] <= sy < bb[3]:
                        for x in range(W):
                            sx = int(round((x - gx) / scale + gx))
                            if bb[0] <= sx < bb[2] and spx[sx, sy][3] > 0:
                                opx[x, y] = spx[sx, sy]
            wpn = sc_im
        _CLUB_VARIANTS[key] = (wpn, (gx, gy))
    wpn, (gx, gy) = _CLUB_VARIANTS[key]
    dx = wrist[0] - gx
    dy = wrist[1] - gy
    placed = R._xform_part(wpn, (gx, gy), dx, dy, angle_deg)
    placed_n = R._subpart_normal(placed, "weapon")
    return placed, placed_n


def _rot_pt(pt: tuple[float, float], pivot: tuple[float, float], ang_deg: float) -> tuple[float, float]:
    rad = math.radians(ang_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    dx, dy = pt[0] - pivot[0], pt[1] - pivot[1]
    return (pivot[0] + dx * ca - dy * sa, pivot[1] + dx * sa + dy * ca)


def _compose_stack(stack: list[tuple[str, Image.Image, Image.Image | None]]) -> tuple[Image.Image, Image.Image]:
    comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    comp_n = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cpx = comp.load()
    cnpx = comp_n.load()
    for kind, im, pre_n in stack:
        bb = im.getbbox()
        if not bb:
            continue
        im_n = pre_n if pre_n is not None else R._subpart_normal(im, kind)
        lpx = im.load()
        npx = im_n.load()
        for y in range(bb[1], bb[3]):
            for x in range(bb[0], bb[2]):
                rgba = lpx[x, y]
                if rgba[3] > 0:
                    cpx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
                    cnpx[x, y] = npx[x, y]
    _clean_frame(comp, comp_n)
    return comp, comp_n


def _draw_bones(joints: dict[str, tuple[float, float]], edges: list[tuple[str, str, tuple[int, int, int, int]]]) -> Image.Image:
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if "pescoco" in joints:
        py = int(round(joints["pescoco"][1]))
        d.line([(6, py), (W - 7, py)], fill=(126, 240, 224, 130), width=1)
    for a, b, col in edges:
        if a in joints and b in joints:
            p0 = (int(round(joints[a][0])), int(round(joints[a][1])))
            p1 = (int(round(joints[b][0])), int(round(joints[b][1])))
            d.line([p0, p1], fill=col, width=1)
    for k, (jx, jy) in joints.items():
        ix, iy = int(round(jx)), int(round(jy))
        c = (126, 240, 224, 255) if k in ("pelve", "pescoco") else (244, 236, 220, 255)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=c)
    return im


BONE_EDGES = [
    ("pelve", "cintura", (244, 236, 220, 230)),
    ("cintura", "peito", (244, 236, 220, 230)),
    ("peito", "pescoco", (126, 240, 224, 230)),
    ("pescoco", "cabeca", (244, 236, 220, 230)),
    ("peito", "ombro_l", (216, 188, 124, 230)),
    ("ombro_l", "cotovelo_l", (216, 188, 124, 230)),
    ("cotovelo_l", "pulso_l", (216, 188, 124, 230)),
    ("peito", "ombro_r", (216, 188, 124, 230)),
    ("ombro_r", "cotovelo_r", (216, 188, 124, 230)),
    ("cotovelo_r", "pulso_r", (216, 188, 124, 230)),
    ("pelve", "quadril_l", (126, 240, 224, 230)),
    ("quadril_l", "joelho_l", (126, 240, 224, 230)),
    ("joelho_l", "tornozelo_l", (126, 240, 224, 230)),
    ("pelve", "quadril_r", (168, 224, 140, 230)),
    ("quadril_r", "joelho_r", (168, 224, 140, 230)),
    ("joelho_r", "tornozelo_r", (168, 224, 140, 230)),
    ("pulso_wpn", "arma_ponta", (224, 198, 110, 230)),
]


def _inpaint_vertical_fill(dst: Image.Image, src_ref: Image.Image, x0: int, x1: int, y0: int, y1: int) -> None:
    """Preenche buraco interno atrás de um braço/aba copiando pixels vizinhos horizontais da mesma altura."""
    dpx = dst.load()
    spx = src_ref.load()
    for y in range(y0, y1):
        # Encontra cor válida à esquerda ou direita dentro do tronco/capote
        for x in range(x0, x1):
            if dpx[x, y][3] > 0:
                continue
            # Procura vizinho mais próximo no tronco/capote
            found = None
            for step in range(1, 14):
                if x - step >= 0 and spx[x - step, y][3] > 0 and dpx[x - step, y][3] > 0:
                    found = dpx[x - step, y]
                    break
                if x + step < W and spx[x + step, y][3] > 0 and dpx[x + step, y][3] > 0:
                    found = dpx[x + step, y]
                    break
            if found is not None:
                dpx[x, y] = found


# ---------------------------------------------------------------------------
# 1) SL (Sudeste · 3/4 frente-direita): reutiliza diretamente o piloto aprovado!
# ---------------------------------------------------------------------------
def render_walk_sl() -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    lo = R.default_loadout("vagante_sem_graca_m")
    walk = [a for a in A.build_animations(False) if a["id"] == "caminhada"][0]
    frames = []
    for po in walk["poses"]:
        comp, comp_n, _layers, _layers_n, _wpn, _wpn_n, bones, _sk = R.render_pose_full(lo, po)
        frames.append((comp, comp_n, bones))
    return frames


# ---------------------------------------------------------------------------
# 2) Perfis puros: L (Leste -> +1) e O (Oeste -> -1)
# ---------------------------------------------------------------------------
def _segment_profile(im: Image.Image, facing_right: bool) -> dict[str, Image.Image]:
    """Recorta o perfil puro (L ou O) em cabeça, tronco, capote, braço perto/longe e perna perto/longe."""
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat", "arm_near", "leg_up", "leg_lo", "boot"
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    # Limites exatos medidos em grid_7dirs.png:
    # L (facing_right=True): head y<=25, arm_near x=36..48 y=27..73, torso x=35..56 y=25..64, coat y=63..97, leg y=95..119
    # O (facing_right=False): head y<=25, arm_near x=38..51 y=27..73, torso x=31..51 y=25..64, coat y=63..97, leg y=95..119
    arm_x0, arm_x1 = (36, 48) if facing_right else (38, 51)
    for y in range(H):
        for x in range(W):
            rgba = spx[x, y]
            if rgba[3] == 0:
                continue
            if y <= 25:
                ppx["head"][x, y] = rgba
            elif y <= 63:
                in_arm = (
                    (27 <= y <= 46 and arm_x0 <= x <= arm_x1)
                    or (46 < y <= 63 and (arm_x0 + 1) <= x <= arm_x1)
                )
                if in_arm:
                    ppx["arm_near"][x, y] = rgba
                else:
                    ppx["torso"][x, y] = rgba
            elif y <= 73 and (arm_x0 + 2) <= x <= (arm_x1 + (1 if facing_right else -1)):
                # Mão/punho inteira descendo sobre o topo da saia do capote (sem bordas do cinto — Pin #14!)
                ppx["arm_near"][x, y] = rgba
            elif y <= 97:
                ppx["coat"][x, y] = rgba
            elif y <= 108:
                ppx["leg_lo"][x, y] = rgba
            else:
                ppx["boot"][x, y] = rgba

    _prune_debris(parts["arm_near"], min_pixels=12)
    # Reconstrói o torso atrás do braço próximo e a saia do capote copiando tecido oliva limpo (y=74..82)
    _inpaint_vertical_fill(parts["torso"], im, arm_x0, arm_x1 + 1, 27, 64)
    cpx_coat = ppx["coat"]
    for y in range(63, 74):
        for x in range(arm_x0, arm_x1 + 2):
            if cpx_coat[x, y][3] == 0 and spx[x, y][3] > 0:
                for sy in range(74, 83):
                    if cpx_coat[x, sy][3] > 0:
                        cpx_coat[x, y] = cpx_coat[x, sy]
                        break
    _prune_debris(parts["coat"], min_pixels=12)
    _prune_debris(parts["torso"], min_pixels=12)

    # Constrói coxa/calça superior sob o capote (reutilizando tons de calça/perneira da base do capote)
    # para que ao dar passos largos no perfil a coxa apareça limpa sob a abertura do capote!
    thigh_col_l = (*R._pal_rgb("#544535"), 255)
    thigh_col_m = (*R._pal_rgb("#3e3326"), 255)
    thigh_col_d = (*R._pal_rgb("#2b231b"), 255)
    out_c = (*R._pal_rgb("#17100f"), 255)
    cx_leg = 44 if facing_right else 43
    lup = ppx["leg_up"]
    for y in range(66, 99):
        hw = 5 if y < 82 else 4
        for dx in range(-hw, hw + 1):
            x = cx_leg + dx
            if dx == -hw or dx == hw:
                lup[x, y] = out_c
            elif (dx < 0 if not facing_right else dx < 0):
                lup[x, y] = thigh_col_l if dx <= -hw + 2 else thigh_col_m
            else:
                lup[x, y] = thigh_col_m if dx <= 1 else thigh_col_d

    # Extensão leve do topo da perneira (y=94..98) para nunca soltar do joelho ao dobrar!
    llo = ppx["leg_lo"]
    for y in range(93, 99):
        for x in range(cx_leg - 3, cx_leg + 4):
            if llo[x, y][3] == 0 and llo[x, 99][3] > 0:
                llo[x, y] = llo[x, 99]

    # Braço distante (correspondente ao braço oposto atrás do torso):
    # Em L (olhando direita): o braço próximo tem ombreira vermelha -> o distante é manga oliva lisa (copiada de O espelhada ou recolorida)!
    # Em O (olhando esquerda): o braço próximo é manga oliva lisa -> o distante tem manga oliva + borda escura!
    parts["arm_far"] = _darken_part(parts["arm_near"], 0.74)
    # Limpa eventuais pixels de ombreira vermelha e borda de cinto em arm_far para ficar 100% manga oliva limpa (Pin #14!)
    afpx = parts["arm_far"].load()
    olive_d = (*R._pal_rgb("#3d4234"), 255)
    olive_dd = (*R._pal_rgb("#2b2f26"), 255)
    for y in range(26, 63):
        for x in range(W):
            r, g, b, a = afpx[x, y]
            if a == 0:
                continue
            if facing_right and y < 46 and r > g + 12 and r > b + 12:
                afpx[x, y] = olive_d if r > 90 else olive_dd
            # Estreita 1 px na borda externa do antebraço (y=50..63) para nunca carregar canto do cinto
            if 50 <= y <= 63 and ((facing_right and x >= arm_x1) or (not facing_right and x <= arm_x0)):
                afpx[x, y] = (0, 0, 0, 0)
    _prune_debris(parts["arm_far"], min_pixels=12)

    parts["leg_up_far"] = _darken_part(parts["leg_up"], 0.72)
    parts["leg_lo_far"] = _darken_part(parts["leg_lo"], 0.72)
    parts["boot_far"] = _darken_part(parts["boot"], 0.72)
    return parts


def render_walk_profile(dir_id: str) -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    facing_right = (dir_id == "l")
    sgn = 1.0 if facing_right else -1.0  # +1 olha direita (L), -1 olha esquerda (O)
    src_p = REF_DIR / ("ref_vagante_sem_graca_m_perfil.png" if facing_right else "ref_vagante_sem_graca_m_o.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = _segment_profile(base_im, facing_right)

    cx = 44.0 if facing_right else 43.0
    sh = (42.0 if facing_right else 45.0, 32.0)
    el0 = (42.0 if facing_right else 45.0, 49.0)
    wr0 = (45.0 if facing_right else 42.0, 65.0)
    hip = (cx, 66.0)
    kn0 = (cx, 89.0)
    an0 = (cx, 108.0)

    # 6 quadros de caminhada lateral real: passada aberta, joelho flexionado na passagem, braço oposto à perna!
    # Ângulo positivo gira no sentido horário (para trás se facing_right=+1, para frente se facing_right=-1)
    # Então multiplicamos por `sgn` para manter o sentido anatômico:
    #   leg_ang < 0 * sgn -> perna vai PARA FRENTE; leg_ang > 0 * sgn -> perna vai PARA TRÁS!
    #   knee > 0 * sgn -> joelho dobra PARA TRÁS (anatomicamente correto!).
    steps = [
        # (dy_body, lean, near_leg, near_knee, far_leg, far_knee, near_arm, far_arm, coat_ang)
        (0.0,  3.5, -20.0,  6.0,  21.0, 18.0,  20.0, -18.0,  7.0),   # q0: contato near à frente
        (1.0,  4.0, -11.0, 12.0,  13.0, 24.0,  11.0, -10.0,  6.0),   # q1: baixo near (absorção)
        (-1.0, 3.0,   4.0,  4.0, -13.0, 30.0,  -4.0,   5.0,  5.0),   # q2: passagem far (joelho alto!)
        (0.0,  3.5,  21.0, 18.0, -20.0,  6.0, -20.0,  18.0,  7.0),   # q3: contato far à frente
        (1.0,  4.0,  13.0, 24.0, -11.0, 12.0, -11.0,  10.0,  6.0),   # q4: baixo far (absorção)
        (-1.0, 3.0, -13.0, 30.0,   4.0,  4.0,   4.0,  -5.0,  5.0),   # q5: passagem near (joelho alto!)
    ]

    frames: list[tuple[Image.Image, Image.Image, Image.Image]] = []
    for dy_b, lean, nl, nk, fl, fk, na, fa, ca in steps:
        t_ang = lean * sgn
        root_dx = 0.0
        root_dy = dy_b

        def build_leg(up_im, lo_im, bt_im, l_ang_raw, k_ang_raw):
            la = l_ang_raw * sgn
            ka = k_ang_raw * sgn
            im_u = R._xform_part(up_im, hip, root_dx, root_dy, la)
            kn_m = _rot_pt(kn0, hip, la)
            kn_m = (kn_m[0] + root_dx, kn_m[1] + root_dy)
            lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
            im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka)
            im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka)
            an_m = _rot_pt(an0, kn0, la + ka)
            an_m = (an_m[0] + lo_dx, an_m[1] + lo_dy)
            return im_u, im_l, im_b, kn_m, an_m

        # Pernas
        nu, nl_im, nb, n_kn, n_an = build_leg(parts["leg_up"], parts["leg_lo"], parts["boot"], nl, nk)
        fu, fl_im, fb, f_kn, f_an = build_leg(parts["leg_up_far"], parts["leg_lo_far"], parts["boot_far"], fl, fk)

        # Tronco + cabeça + capote
        tor_piv = (cx, 56.0)
        torso_im = R._xform_part(parts["torso"], tor_piv, root_dx, root_dy, t_ang)
        neck_m = _rot_pt((cx, 26.0), tor_piv, t_ang)
        neck_m = (neck_m[0] + root_dx, neck_m[1] + root_dy)
        head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -t_ang * 0.45)
        coat_im = R._xform_part(parts["coat"], (cx, 63.0), root_dx, root_dy, ca * sgn)

        # Braços (perto e longe)
        sh_m = _rot_pt(sh, tor_piv, t_ang)
        sh_m = (sh_m[0] + root_dx, sh_m[1] + root_dy)
        arm_n_ang = t_ang + na * sgn
        arm_f_ang = t_ang + fa * sgn
        arm_near_im = R._xform_part(parts["arm_near"], sh, sh_m[0] - sh[0], sh_m[1] - sh[1], arm_n_ang)
        arm_far_im = R._xform_part(parts["arm_far"], sh, sh_m[0] - sh[0] + 2.0 * sgn, sh_m[1] - sh[1], arm_f_ang)

        el_n = _rot_pt(el0, sh, arm_n_ang); el_n = (el_n[0] + sh_m[0] - sh[0], el_n[1] + sh_m[1] - sh[1])
        wr_n = _rot_pt(wr0, sh, arm_n_ang); wr_n = (wr_n[0] + sh_m[0] - sh[0], wr_n[1] + sh_m[1] - sh[1])
        el_f = _rot_pt(el0, sh, arm_f_ang); el_f = (el_f[0] + sh_m[0] - sh[0] + 2.0 * sgn, el_f[1] + sh_m[1] - sh[1])
        wr_f = _rot_pt(wr0, sh, arm_f_ang); wr_f = (wr_f[0] + sh_m[0] - sh[0] + 2.0 * sgn, wr_f[1] + sh_m[1] - sh[1])

        # Porrete rebitado sempre na MÃO ESQUERDA do personagem (acoplado ao centro real da mão + amortecimento pendular):
        #   - Em L (facing_right=True):  mão esquerda é `arm_far` (atrás do tronco, projetando-se para frente/baixo!)
        #   - Em O (facing_right=False): mão esquerda é `arm_near` (EM PRIMEIRO PLANO!)
        if facing_right:
            wpn_wrist = _find_hand_center(arm_far_im, wr_f)
            wpn_im, wpn_n = _place_club(wpn_wrist, 12.0 + 0.35 * arm_f_ang, mirror_x=False, scale=0.95)
            stack = [
                ("weapon", wpn_im, wpn_n),
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None),
                ("leg_r_lo", fl_im, None),
                ("boot_r", fb, None),
                ("leg_l_up", nu, None),
                ("leg_l_lo", nl_im, None),
                ("boot_l", nb, None),
                ("coat_l", coat_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("arm_l", arm_near_im, None),
            ]
        else:
            wpn_wrist = _find_hand_center(arm_near_im, wr_n)
            wpn_im, wpn_n = _place_club(wpn_wrist, -12.0 + 0.35 * arm_n_ang, mirror_x=True, scale=0.95)
            stack = [
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None),
                ("leg_r_lo", fl_im, None),
                ("boot_r", fb, None),
                ("leg_l_up", nu, None),
                ("leg_l_lo", nl_im, None),
                ("boot_l", nb, None),
                ("coat_l", coat_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_near_im, None),
            ]

        comp, comp_n = _compose_stack(stack)
        joints = {
            "pelve": (hip[0] + root_dx, hip[1] + root_dy),
            "cintura": (cx + root_dx, 52.0 + root_dy),
            "peito": (cx + root_dx, 36.0 + root_dy),
            "pescoco": neck_m,
            "cabeca": (neck_m[0], neck_m[1] - 8.5),
            "ombro_l": sh_m, "cotovelo_l": el_n, "pulso_l": wr_n,
            "ombro_r": (sh_m[0] + 2.0 * sgn, sh_m[1]), "cotovelo_r": el_f, "pulso_r": wr_f,
            "quadril_l": (hip[0] + root_dx, hip[1] + root_dy), "joelho_l": n_kn, "tornozelo_l": n_an,
            "quadril_r": (hip[0] + root_dx, hip[1] + root_dy), "joelho_r": f_kn, "tornozelo_r": f_an,
            "pulso_wpn": wpn_wrist,
            "arma_ponta": (wpn_wrist[0] + 16.0 * sgn, wpn_wrist[1] + 22.0),
        }
        bones = _draw_bones(joints, BONE_EDGES)
        frames.append((comp, comp_n, bones))
    return frames


# ---------------------------------------------------------------------------
# 3) Frente (S) e Costas (N) — caminhada axial com escorço e elevação real dos pés
# ---------------------------------------------------------------------------
def _segment_front_or_back(im: Image.Image, is_back: bool) -> dict[str, Image.Image]:
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat_l", "coat_r", "arm_l", "arm_r",
        "leg_l_up", "leg_l_lo", "boot_l", "leg_r_up", "leg_r_lo", "boot_r",
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    # Limites medidos em grid_7dirs.png (S e N centrados em x=43.5):
    # S: arm_l x<=31 y=28..72; arm_r x>=56 y=28..72; torso x=32..55 y=25..64
    #    coat_l x<=33 y=64..98; coat_r x>=54 y=64..98; legs y=64..119 divididas em x=43
    # N: arm_l x<=31 y=29..71; arm_r x>=56 y=29..71; torso x=32..55 y=25..63
    #    coat_l x<44 y=63..98; coat_r x>=44 y=63..98; legs y=97..119 divididas em x=44
    cx = 44
    for y in range(H):
        for x in range(W):
            rgba = spx[x, y]
            if rgba[3] == 0:
                continue
            if y <= 25:
                ppx["head"][x, y] = rgba
            elif y <= 63:
                if x <= 31 and y >= 27:
                    ppx["arm_l"][x, y] = rgba
                elif x >= 56 and y >= 27:
                    ppx["arm_r"][x, y] = rgba
                else:
                    ppx["torso"][x, y] = rgba
            elif y <= 72 and (x <= 29 or x >= 58):
                # Mãos pendendo abaixo da linha da cintura
                if x <= 29:
                    ppx["arm_l"][x, y] = rgba
                else:
                    ppx["arm_r"][x, y] = rgba
            else:
                if not is_back:
                    # Frente (S): capote aberto nas laterais (x<=33 e x>=54 até y=98) + calças/perneiras no miolo
                    is_coat_l = (y <= 98 and x <= 33 and (y >= 70 or x <= 31))
                    is_coat_r = (y <= 98 and x >= 54 and (y >= 70 or x >= 56))
                    if is_coat_l:
                        ppx["coat_l"][x, y] = rgba
                    elif is_coat_r:
                        ppx["coat_r"][x, y] = rgba
                    elif y <= 88:
                        ppx["leg_l_up" if x < cx else "leg_r_up"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < cx else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < cx else "boot_r"][x, y] = rgba
                else:
                    # Costas (N): capote fechado atrás até y=98 (com fenda central em x=43..44), perneiras/botas abaixo!
                    if y <= 98:
                        ppx["coat_l" if x < cx else "coat_r"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < cx else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < cx else "boot_r"][x, y] = rgba

    # Nas costas (N), estende o topo da perneira sob a barra do capote usando APENAS as colunas da perneira (y=101)!
    # (Evita copiar pontas externas da barra do capote — corrige pixels soltos flutuando nas pernas!)
    if is_back:
        for side_lo in ("leg_l_lo", "leg_r_lo"):
            lpx = ppx[side_lo]
            leg_xs = [x for x in range(28, 60) if lpx[x, 101][3] > 0]
            if leg_xs:
                for y in range(91, 101):
                    for x in range(leg_xs[0], leg_xs[-1] + 1):
                        if lpx[x, y][3] == 0 and lpx[x, 101][3] > 0:
                            lpx[x, y] = lpx[x, 101]
    else:
        # Em S (Frente), garante sobreposição de 3 px entre leg_lo e boot para a canela nunca sumir (Pin #15)!
        for side_lo, side_bt in (("leg_l_lo", "boot_l"), ("leg_r_lo", "boot_r")):
            lpx = ppx[side_lo]
            bpx = ppx[side_bt]
            for y in range(106, 111):
                for x in range(26, 62):
                    if lpx[x, y][3] == 0 and bpx[x, y][3] > 0 and lpx[x, 105][3] > 0:
                        lpx[x, y] = lpx[x, 105]
    for k in ("coat_l", "coat_r", "arm_l", "arm_r", "leg_l_lo", "leg_r_lo"):
        _prune_debris(parts[k], min_pixels=10)
    return parts


def render_walk_front_back(dir_id: str) -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    is_back = (dir_id == "n")
    src_p = REF_DIR / ("ref_vagante_sem_graca_m_costas.png" if is_back else "ref_vagante_sem_graca_m_s.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = _segment_front_or_back(base_im, is_back)

    cx = 43.5
    sh_l = (31.0, 31.0)
    sh_r = (56.0, 31.0)
    hip_l = (37.0, 65.0)
    hip_r = (50.0, 65.0)
    kn_l0 = (36.5, 88.0)
    kn_r0 = (50.5, 88.0)
    an_l0 = (35.5, 108.0)
    an_r0 = (51.5, 108.0)
    wr_l0 = (19.0, 67.5) if is_back else (23.5, 67.5)
    wr_r0 = (67.5, 67.5) if is_back else (63.2, 67.5)

    # 6 quadros de caminhada frontal/traseira com escorço vertical + elevação clara de passo + balanço oposto de braços!
    # (root_dx, root_dy, t_ang, l_dy, l_sy, r_dy, r_sy, arm_l_dy, arm_l_ang, arm_r_dy, arm_r_ang, coat_l_ang, coat_r_ang)
    steps = [
        (-1.0,  0.0, -1.5,  1.0, 1.02, -3.0, 0.90, -1.0,  6.0,  0.5, -5.0,  5.0, -2.0),  # q0: passo E plantado, D atrás
        (-1.0,  1.0, -1.0,  0.5, 1.00, -2.0, 0.94, -0.5,  3.5,  0.5, -2.5,  3.0, -1.0),  # q1: baixo E
        (-0.5, -1.0,  0.0,  0.0, 1.00, -5.0, 0.84,  0.5, -1.0, -0.5,  1.0,  1.0,  3.0),  # q2: passagem D (pé D erguido!)
        ( 1.0,  0.0,  1.5, -3.0, 0.90,  1.0, 1.02,  0.5, -5.0, -1.0,  6.0,  2.0, -5.0),  # q3: passo D plantado, E atrás
        ( 1.0,  1.0,  1.0, -2.0, 0.94,  0.5, 1.00,  0.5, -2.5, -0.5,  3.5,  1.0, -3.0),  # q4: baixo D
        ( 0.5, -1.0,  0.0, -5.0, 0.84,  0.0, 1.00, -0.5,  1.0,  0.5, -1.0, -3.0, -1.0),  # q5: passagem E (pé E erguido!)
    ]

    frames: list[tuple[Image.Image, Image.Image, Image.Image]] = []
    for rdx, rdy, tang, ldy, lsy, rdy_l, rsy, al_dy, al_ang, ar_dy, ar_ang, cl_a, cr_a in steps:
        tor_piv = (cx, 54.0)
        torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, tang)
        neck_m = _rot_pt((cx, 26.0), tor_piv, tang)
        neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
        head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -tang * 0.5)

        coat_l_im = R._xform_part(parts["coat_l"], (33.0, 64.0), rdx, rdy, cl_a)
        coat_r_im = R._xform_part(parts["coat_r"], (54.0, 64.0), rdx, rdy, cr_a)

        # Pernas com escorço + bota travada no tornozelo escalado (elimina 100% vão/canela sumindo — Pin #15!)
        lu_l = _shift_img(_scale_y_part(parts["leg_l_up"], hip_l, lsy), int(round(rdx)), int(round(rdy)))
        l_bt_dy = int(round(rdy + (108.0 - hip_l[1]) * (lsy - 1.0))) if not is_back else int(round(min(1.0, rdy + ldy)))
        ll_l = _shift_img(_scale_y_part(parts["leg_l_lo"], hip_l, lsy), int(round(rdx)), int(round(rdy)) if not is_back else int(round(rdy + ldy * 0.85)))
        bt_l = _shift_img(parts["boot_l"], int(round(rdx)), l_bt_dy)

        lu_r = _shift_img(_scale_y_part(parts["leg_r_up"], hip_r, rsy), int(round(rdx)), int(round(rdy)))
        r_bt_dy = int(round(rdy + (108.0 - hip_r[1]) * (rsy - 1.0))) if not is_back else int(round(min(1.0, rdy + rdy_l)))
        ll_r = _shift_img(_scale_y_part(parts["leg_r_lo"], hip_r, rsy), int(round(rdx)), int(round(rdy)) if not is_back else int(round(rdy + rdy_l * 0.85)))
        bt_r = _shift_img(parts["boot_r"], int(round(rdx)), r_bt_dy)

        # Braços balançando em oposição às pernas
        sh_lm = _rot_pt(sh_l, tor_piv, tang); sh_lm = (sh_lm[0] + rdx, sh_lm[1] + rdy)
        sh_rm = _rot_pt(sh_r, tor_piv, tang); sh_rm = (sh_rm[0] + rdx, sh_rm[1] + rdy)
        arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1] + al_dy, al_ang)
        arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1] + ar_dy, ar_ang)

        wr_lm = _rot_pt(wr_l0, sh_l, al_ang); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1] + al_dy)
        wr_rm = _rot_pt(wr_r0, sh_r, ar_ang); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1] + ar_dy)

        # Porrete rebitado sempre na MÃO ESQUERDA do personagem (acoplado ao centro real da mão):
        #   - Em S (Frente): mão esquerda = viewer's RIGHT (`arm_r_im`)
        #   - Em N (Costas): mão esquerda = viewer's LEFT (`arm_l_im`)
        if not is_back:
            wpn_wrist = _find_hand_center(arm_r_im, wr_rm)
            wpn_im, wpn_n = _place_club(wpn_wrist, 16.0 + 0.35 * ar_ang, mirror_x=False, scale=0.88)
            stack = [
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
            ]
        else:
            wpn_wrist = _find_hand_center(arm_l_im, wr_lm)
            wpn_im, wpn_n = _place_club(wpn_wrist, -16.0 + 0.35 * al_ang, mirror_x=True, scale=0.88)
            stack = [
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
            ]

        comp, comp_n = _compose_stack(stack)
        joints = {
            "pelve": (cx + rdx, 62.0 + rdy),
            "cintura": (cx + rdx, 52.0 + rdy),
            "peito": (cx + rdx, 36.0 + rdy),
            "pescoco": neck_m,
            "cabeca": (neck_m[0], neck_m[1] - 8.5),
            "ombro_l": sh_lm, "cotovelo_l": ((sh_lm[0] + wr_lm[0]) * 0.5, (sh_lm[1] + wr_lm[1]) * 0.5), "pulso_l": wr_lm,
            "ombro_r": sh_rm, "cotovelo_r": ((sh_rm[0] + wr_rm[0]) * 0.5, (sh_rm[1] + wr_rm[1]) * 0.5), "pulso_r": wr_rm,
            "quadril_l": (hip_l[0] + rdx, hip_l[1] + rdy),
            "joelho_l": (kn_l0[0] + rdx, kn_l0[1] + rdy + ldy * 0.4),
            "tornozelo_l": (an_l0[0] + rdx, an_l0[1] + rdy + ldy),
            "quadril_r": (hip_r[0] + rdx, hip_r[1] + rdy),
            "joelho_r": (kn_r0[0] + rdx, kn_r0[1] + rdy + rdy_l * 0.4),
            "tornozelo_r": (an_r0[0] + rdx, an_r0[1] + rdy + rdy_l),
            "pulso_wpn": wpn_wrist,
            "arma_ponta": (wpn_wrist[0] + (-12.0 if is_back else 12.0), wpn_wrist[1] + 22.0),
        }
        bones = _draw_bones(joints, BONE_EDGES)
        frames.append((comp, comp_n, bones))
    return frames


# ---------------------------------------------------------------------------
# 4) Diagonais 3/4: SO (frente-esquerda), NO (costas-esquerda), NL (costas-direita)
# ---------------------------------------------------------------------------
def _segment_diagonal(im: Image.Image, dir_id: str) -> dict[str, Image.Image]:
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat_l", "coat_r", "arm_l", "arm_r",
        "leg_l_up", "leg_l_lo", "boot_l", "leg_r_up", "leg_r_lo", "boot_r",
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    # Limites precisos após centralização do tronco em x=43:
    # - SO (recentralizado +5 px): head x=35..50, arm_l(red pauldron, viewer left) x<=31, arm_r(olive near, viewer right) x>=53
    #   coat_l x<=34 y>=64, coat_r (flared tail!) x>=52 y>=64, legs divididas em x=42
    # - NO: head x=36..51, arm_l(olive near, viewer left) x<=32, arm_r(red pauldron, viewer right) x>=55,
    #   back coat split em x=44 até y=98, legs abaixo de y=97 divididas em x=44
    # - NL (recentralizado +1 px): head x=35..51, arm_l(olive far, viewer left) x<=32, arm_r(red pauldron near, viewer right) x>=52,
    #   back coat split em x=42 até y=98, legs abaixo de y=97 divididas em x=42
    is_back = dir_id in ("no", "nl")
    if dir_id == "so":
        # SO (recentralizado +5): mão direita da tela fica em x=54..62 (y=61..73), manga em x=55..65 (y=28..60)
        al_x, ar_x, leg_mid = 30, 55, 42
    elif dir_id == "no":
        al_x, ar_x, leg_mid = 31, 56, 44
    else:  # nl
        al_x, ar_x, leg_mid = 30, 54, 42

    for y in range(H):
        for x in range(W):
            rgba = spx[x, y]
            if rgba[3] == 0:
                continue
            if y <= 25:
                ppx["head"][x, y] = rgba
            elif y <= 60:
                if x <= al_x and y >= 27:
                    ppx["arm_l"][x, y] = rgba
                elif x >= ar_x and y >= 27:
                    ppx["arm_r"][x, y] = rgba
                else:
                    ppx["torso"][x, y] = rgba
            elif y <= 73:
                # Captura 100% da mão (sem fatiar dedos nem pegar a lapela interna!)
                in_hand_l = (x <= (29 if dir_id in ("so", "nl") else 28))
                in_hand_r = (x >= (54 if dir_id == "so" else (59 if dir_id == "nl" else 58)))
                if in_hand_l:
                    ppx["arm_l"][x, y] = rgba
                elif in_hand_r:
                    ppx["arm_r"][x, y] = rgba
                elif y <= 63:
                    ppx["torso"][x, y] = rgba
                elif not is_back:
                    if x <= 34:
                        ppx["coat_l"][x, y] = rgba
                    elif x >= 52:
                        ppx["coat_r"][x, y] = rgba
                    else:
                        ppx["leg_l_up" if x < leg_mid else "leg_r_up"][x, y] = rgba
                else:
                    ppx["coat_l" if x < leg_mid else "coat_r"][x, y] = rgba
            else:
                if not is_back:
                    is_cl = (y <= 99 and x <= 34)
                    is_cr = (y <= 99 and x >= 52)
                    if is_cl:
                        ppx["coat_l"][x, y] = rgba
                    elif is_cr:
                        ppx["coat_r"][x, y] = rgba
                    elif y <= 88:
                        ppx["leg_l_up" if x < leg_mid else "leg_r_up"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < leg_mid else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < leg_mid else "boot_r"][x, y] = rgba
                else:
                    if y <= 98:
                        ppx["coat_l" if x < leg_mid else "coat_r"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < leg_mid else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < leg_mid else "boot_r"][x, y] = rgba

    # Em SO, preenche a pequena borda de capote sob a mão direita (x=54..58, y=64..73) copiando tecido oliva abaixo
    if dir_id == "so":
        crpx = ppx["coat_r"]
        for y in range(64, 74):
            for x in range(52, 59):
                if crpx[x, y][3] == 0 and spx[x, y][3] > 0:
                    for sy in range(74, 82):
                        if crpx[x, sy][3] > 0:
                            crpx[x, y] = crpx[x, sy]
                            break

    if is_back:
        # Estende o topo da perneira sob a barra do capote usando APENAS as colunas reais da perneira em y=101
        # (nunca copia pontas externas do capote em y=99 — corrige 100% os pixels soltos em NL/NO — Pin #13/#18!)
        for side_lo in ("leg_l_lo", "leg_r_lo"):
            lpx = ppx[side_lo]
            leg_xs = [x for x in range(25, 63) if lpx[x, 101][3] > 0]
            if leg_xs:
                for y in range(90, 101):
                    for x in range(leg_xs[0], leg_xs[-1] + 1):
                        if lpx[x, y][3] == 0 and lpx[x, 101][3] > 0:
                            lpx[x, y] = lpx[x, 101]
    for k in ("coat_l", "coat_r", "arm_l", "arm_r", "leg_l_lo", "leg_r_lo"):
        _prune_debris(parts[k], min_pixels=10)
    return parts


def render_walk_diagonal(dir_id: str) -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    is_back = dir_id in ("no", "nl")
    faces_right = (dir_id == "nl")
    sgn = 1.0 if faces_right else -1.0  # direção horizontal da caminhada (+1 direita, -1 esquerda)

    src_p = REF_DIR / f"ref_vagante_sem_graca_m_{dir_id}.png"
    base_im = Image.open(src_p).convert("RGBA")
    if dir_id == "so":
        base_im = _shift_img(base_im, 5, 0)
    elif dir_id == "nl":
        base_im = _shift_img(base_im, 1, 0)
    parts = _segment_diagonal(base_im, dir_id)

    cx = 43.0
    if dir_id == "so":
        sh_l, sh_r = (30.5, 31.0), (56.5, 31.0)
        wr_l0, wr_r0 = (24.5, 67.0), (58.4, 66.8)
        hip_l, hip_r = (36.0, 65.0), (49.0, 65.0)
        kn_l0, kn_r0 = (36.0, 88.0), (51.0, 88.0)
        an_l0, an_r0 = (35.0, 108.0), (54.0, 108.0)
    elif dir_id == "no":
        sh_l, sh_r = (31.0, 31.0), (56.0, 31.0)
        wr_l0, wr_r0 = (22.2, 67.7), (60.0, 67.0)
        hip_l, hip_r = (38.0, 66.0), (50.0, 66.0)
        kn_l0, kn_r0 = (38.0, 89.0), (51.0, 89.0)
        an_l0, an_r0 = (37.0, 108.0), (53.0, 108.0)
    else:  # nl
        sh_l, sh_r = (30.5, 31.0), (54.0, 31.0)
        wr_l0, wr_r0 = (26.4, 68.0), (63.0, 68.0)
        hip_l, hip_r = (36.0, 66.0), (48.0, 66.0)
        kn_l0, kn_r0 = (36.0, 89.0), (49.0, 89.0)
        an_l0, an_r0 = (34.0, 108.0), (50.0, 108.0)

    # 6 quadros de caminhada 3/4 com passada diagonal + braço oposto + balanço de capote!
    # (rdx, rdy, lean, leg_l_ang, knee_l, leg_r_ang, knee_r, arm_l_ang, arm_r_ang, coat_l, coat_r)
    steps = [
        (0.0,  0.0, 3.0, -14.0,  7.0,  13.0, 15.0,  16.0, -14.0,  3.5, -3.5),  # q0: contato E frente
        (0.0,  1.0, 3.5,  -9.0, 12.0,   8.0, 17.0,   9.0,  -8.0,  3.0, -2.5),  # q1: baixo E
        (0.5, -1.0, 2.5,   3.0,  4.0, -10.0, 22.0,  -4.0,   5.0,  4.0,  2.5),  # q2: passagem D
        (0.5,  0.0, 3.0,  13.0, 15.0, -14.0,  7.0, -14.0,  16.0, -3.5,  3.5),  # q3: contato D frente
        (0.5,  1.0, 3.5,   8.0, 17.0,  -9.0, 12.0,  -8.0,   9.0, -2.5,  3.0),  # q4: baixo D
        (0.0, -1.0, 2.5, -10.0, 22.0,   3.0,  4.0,   5.0,  -4.0,  2.5,  4.0),  # q5: passagem E
    ]

    frames: list[tuple[Image.Image, Image.Image, Image.Image]] = []
    for rdx_r, rdy, lean, lla_r, kl_r, lra_r, kr_r, ala_r, ara_r, cl_r, cr_r in steps:
        rdx = rdx_r * sgn
        t_ang = lean * sgn
        tor_piv = (cx, 54.0)

        def move_leg(up_im, lo_im, bt_im, hip, kn0, an0, la_raw, ka_raw):
            la = la_raw * sgn
            ka = ka_raw * sgn
            if not is_back:
                im_u = R._xform_part(up_im, hip, rdx, rdy, la)
                kn_m = _rot_pt(kn0, hip, la); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
                im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka * 0.7)
                im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka * 0.7)
                an_m = _rot_pt(an0, kn0, la + ka * 0.7); an_m = (an_m[0] + lo_dx, an_m[1] + lo_dy)
                return im_u, im_l, im_b, kn_m, an_m
            else:
                # Nas vistas de costas 3/4, a coxa fica sob o capote; canela/bota articulam a partir do joelho
                kn_m = _rot_pt(kn0, hip, la * 0.85); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                # Eleva levemente o pé na passagem (ka alto) para leitura clara do passo indo embora
                lift = -3.5 if ka_raw >= 20.0 else (0.0 if la_raw < 0 else -1.5)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1] + lift
                im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35)
                im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35)
                an_m = _rot_pt(an0, kn0, la * 0.65 + ka * 0.35); an_m = (an_m[0] + lo_dx, an_m[1] + lo_dy)
                return Image.new("RGBA", (W, H), (0, 0, 0, 0)), im_l, im_b, kn_m, an_m

        lu_l, ll_l, bt_l, kn_lm, an_lm = move_leg(parts["leg_l_up"], parts["leg_l_lo"], parts["boot_l"], hip_l, kn_l0, an_l0, lla_r, kl_r)
        lu_r, ll_r, bt_r, kn_rm, an_rm = move_leg(parts["leg_r_up"], parts["leg_r_lo"], parts["boot_r"], hip_r, kn_r0, an_r0, lra_r, kr_r)

        torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, t_ang)
        neck_m = _rot_pt((cx, 26.0), tor_piv, t_ang); neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
        head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -t_ang * 0.5)

        coat_l_im = R._xform_part(parts["coat_l"], (34.0, 64.0), rdx, rdy, cl_r * sgn)
        coat_r_im = R._xform_part(parts["coat_r"], (52.0, 64.0), rdx, rdy, cr_r * sgn)

        sh_lm = _rot_pt(sh_l, tor_piv, t_ang); sh_lm = (sh_lm[0] + rdx, sh_lm[1] + rdy)
        sh_rm = _rot_pt(sh_r, tor_piv, t_ang); sh_rm = (sh_rm[0] + rdx, sh_rm[1] + rdy)
        ala = t_ang + ala_r * sgn
        ara = t_ang + ara_r * sgn
        arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1], ala)
        arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1], ara)
        wr_lm = _rot_pt(wr_l0, sh_l, ala); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1])
        wr_rm = _rot_pt(wr_r0, sh_r, ara); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1])

        # Porrete rebitado sempre na MÃO ESQUERDA do personagem (acoplado ao centro real da mão + amortecimento pendular):
        #   - SO (frente-esquerda): mão esquerda = viewer's RIGHT (`arm_r_im`), EM PRIMEIRO PLANO!
        #   - NO (costas-esquerda): mão esquerda = viewer's LEFT (`arm_l_im`), EM PRIMEIRO PLANO!
        #   - NL (costas-direita):  mão esquerda = viewer's LEFT (`arm_l_im`), ATRÁS/LADO ESQUERDO!
        if dir_id == "so":
            wpn_wrist = _find_hand_center(arm_r_im, wr_rm)
            wpn_im, wpn_n = _place_club(wpn_wrist, -22.0 + 0.35 * ara, mirror_x=True, scale=0.92)
            stack = [
                ("coat_l", coat_l_im, None),
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_r", coat_r_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("arm_l", arm_l_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_r", arm_r_im, None),
            ]
        elif dir_id == "no":
            wpn_wrist = _find_hand_center(arm_l_im, wr_lm)
            wpn_im, wpn_n = _place_club(wpn_wrist, -14.0 + 0.35 * ala, mirror_x=True, scale=0.94)
            stack = [
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("coat_r", coat_r_im, None), ("coat_l", coat_l_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("arm_r", arm_r_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None),
            ]
        else:  # nl
            # Calcula o centro exato da mão esquerda (mesmo quando parcialmente atrás do capote em q2/q3/q4 — Pin #13!)
            hand_0_nl = _find_hand_center(parts["arm_l"], wr_l0)
            wr_nl_exact = _rot_pt(hand_0_nl, sh_l, ala)
            wr_nl_exact = (wr_nl_exact[0] + sh_lm[0] - sh_l[0], wr_nl_exact[1] + sh_lm[1] - sh_l[1])
            wpn_wrist = _find_hand_center(arm_l_im, wr_nl_exact)
            wpn_im, wpn_n = _place_club(wpn_wrist, -12.0 + 0.35 * ala, mirror_x=True, scale=0.90)
            stack = [
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None),
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None),
                ("cabeca", head_im, None),
                ("arm_r", arm_r_im, None),
            ]

        comp, comp_n = _compose_stack(stack)
        joints = {
            "pelve": (cx + rdx, 62.0 + rdy),
            "cintura": (cx + rdx, 52.0 + rdy),
            "peito": (cx + rdx, 36.0 + rdy),
            "pescoco": neck_m,
            "cabeca": (neck_m[0], neck_m[1] - 8.5),
            "ombro_l": sh_lm, "cotovelo_l": ((sh_lm[0] + wr_lm[0]) * 0.5, (sh_lm[1] + wr_lm[1]) * 0.5), "pulso_l": wr_lm,
            "ombro_r": sh_rm, "cotovelo_r": ((sh_rm[0] + wr_rm[0]) * 0.5, (sh_rm[1] + wr_rm[1]) * 0.5), "pulso_r": wr_rm,
            "quadril_l": (hip_l[0] + rdx, hip_l[1] + rdy), "joelho_l": kn_lm, "tornozelo_l": an_lm,
            "quadril_r": (hip_r[0] + rdx, hip_r[1] + rdy), "joelho_r": kn_rm, "tornozelo_r": an_rm,
            "pulso_wpn": wpn_wrist,
            "arma_ponta": (wpn_wrist[0] - 14.0, wpn_wrist[1] + 22.0),
        }
        bones = _draw_bones(joints, BONE_EDGES)
        frames.append((comp, comp_n, bones))
    return frames


def render_direction(dir_id: str) -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    # Limpa o cache Scale3x indexado por id(im) para nunca reutilizar pixels de outra direção!
    R._SCALE3X_CACHE.clear()
    if dir_id == "sl":
        return render_walk_sl()
    if dir_id in ("l", "o"):
        return render_walk_profile(dir_id)
    if dir_id in ("s", "n"):
        return render_walk_front_back(dir_id)
    return render_walk_diagonal(dir_id)


def _png_data_url(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def gerar() -> Path:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    meta_by_id = {m["id"]: m for m in DIRS_META}
    all_frames: dict[str, list[tuple[Image.Image, Image.Image, Image.Image]]] = {}

    for d_id in COMPASS_ORDER:
        frames = render_direction(d_id)
        all_frames[d_id] = frames
        n_f = len(frames)
        sheet = Image.new("RGBA", (W * n_f, H), (0, 0, 0, 0))
        nsheet = Image.new("RGBA", (W * n_f, H), (0, 0, 0, 0))
        bsheet = Image.new("RGBA", (W * n_f, H), (0, 0, 0, 0))
        gif_frames: list[Image.Image] = []

        for fi, (comp, comp_n, bones) in enumerate(frames):
            sheet.paste(comp, (fi * W, 0))
            nsheet.paste(comp_n, (fi * W, 0))
            bsheet.paste(bones, (fi * W, 0))
            bg = Image.new("RGBA", (W, H), (36, 30, 26, 255))
            gd = ImageDraw.Draw(bg)
            gd.ellipse([PIVOT[0] - 16, PIVOT[1] - 4, PIVOT[0] + 16, PIVOT[1] + 4], fill=(23, 16, 15, 130))
            bg.alpha_composite(comp)
            gif_frames.append(bg.resize((W * 3, H * 3), Image.Resampling.NEAREST))

        sheet.save(OUT_DIR / f"andar_{d_id}.png")
        nsheet.save(OUT_DIR / f"andar_{d_id}_n.png")
        bsheet.save(OUT_DIR / f"andar_{d_id}_bones.png")
        gif_frames[0].save(
            OUT_DIR / f"andar_{d_id}.gif",
            save_all=True,
            append_images=gif_frames[1:],
            duration=WALK_DURS,
            loop=0,
            disposal=2,
        )
        print(f"[OK] andar_{d_id}.png + _n.png + _bones.png + .gif ({n_f}q)")

    # Prancha completa 8 direções × (6 quadros + bones + normal _n) @ 1x (ampliada limpa)
    pad = 8
    lbl_w = 190
    cols = 8  # 6 frames + bones + normal
    bw = lbl_w + cols * (W + pad) + pad
    bh = 44 + len(COMPASS_ORDER) * (H + 14) + 12
    board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
    bd = ImageDraw.Draw(board)
    bd.text(
        (12, 10),
        "PILOTO CAMINHADA 8 DIRECOES (ROSA DOS VENTOS) | VAGANTE SEM GRACA M | 6q LOOP (145/115/135/145/115/135ms) + BONES + NORMAL _n",
        fill=(126, 240, 224, 255),
    )
    col_hdrs = ["q0 Contato", "q1 Baixo", "q2 Passagem", "q3 Contato", "q4 Baixo", "q5 Passagem", "q0 + Bones", "q0 Normal _n"]
    for ci, ch_lbl in enumerate(col_hdrs):
        bd.text((lbl_w + pad + ci * (W + pad) + 4, 28), ch_lbl, fill=(216, 188, 124, 255))

    for ri, d_id in enumerate(COMPASS_ORDER):
        m = meta_by_id[d_id]
        ry = 44 + ri * (H + 14)
        accent = (47, 184, 180, 255) if m["tipo"] == "cardinal" else (216, 188, 124, 255)
        bd.rectangle([10, ry, lbl_w - 6, ry + H - 1], fill=(34, 28, 24, 255), outline=accent)
        nome_ascii = m["nome"].replace("·", "-")
        bd.text((18, ry + 36), nome_ascii, fill=(244, 236, 220, 255))
        bd.text((18, ry + 56), f"tag: andar_{d_id}", fill=accent)
        bd.text((18, ry + 74), f"{m['tipo']} ({m['ang']} deg)", fill=(180, 168, 148, 255))
        frames = all_frames[d_id]
        for fi, (comp, _cn, _bn) in enumerate(frames):
            x0 = lbl_w + pad + fi * (W + pad)
            bd.rectangle([x0, ry, x0 + W - 1, ry + H - 1], fill=(38, 32, 28, 255), outline=(72, 54, 40, 255))
            board.alpha_composite(comp, (x0, ry))
        # Coluna 6: q0 + bones
        xb = lbl_w + pad + 6 * (W + pad)
        bd.rectangle([xb, ry, xb + W - 1, ry + H - 1], fill=(34, 28, 24, 255), outline=(47, 184, 180, 255))
        board.alpha_composite(frames[0][0], (xb, ry))
        board.alpha_composite(frames[0][2], (xb, ry))
        # Coluna 7: q0 normal map
        xn = lbl_w + pad + 7 * (W + pad)
        bd.rectangle([xn, ry, xn + W - 1, ry + H - 1], fill=(34, 28, 24, 255), outline=(111, 138, 166, 255))
        board.alpha_composite(frames[0][1], (xn, ry))

    out_board = OUT_DIR / "prancha_caminhada_8dir.png"
    board.save(out_board)
    print(f"prancha 8 direções salva: {out_board.relative_to(ROOT)} ({bw}x{bh})")

    # Salva metadados JSON
    meta = {
        "variant": "vagante_sem_graca_m",
        "frameSize": [W, H],
        "pivot": list(PIVOT),
        "durations_ms": WALK_DURS,
        "directions": {d_id: {"tag": f"andar_{d_id}", "frames": 6, "loop": True} for d_id in COMPASS_ORDER},
    }
    (OUT_DIR / "walk8.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return out_board


def auditar() -> int:
    fails = 0
    for d_id in COMPASS_ORDER:
        p = OUT_DIR / f"andar_{d_id}.png"
        chk = subprocess.run(
            ["pixely", "checar", str(p), "--paleta", str(L.PALETTE_GPL), "--sheet", f"{W}x{H}"],
            capture_output=True, text=True, check=False,
        )
        rev = subprocess.run(
            ["pixely", "revisar", str(p), "--realismo", "realista", "--paleta", str(L.PALETTE_GPL)],
            capture_output=True, text=True, check=False,
        )
        conf = 0
        try:
            conf = sum(1 for d in json.loads(rev.stdout).get("defeitos", []) if d.get("estado") == "confirmada")
        except Exception:
            conf = -1
        # Checa 0 cortes na borda 88x128
        im = Image.open(p).convert("RGBA")
        px = im.load()
        clipped = 0
        for fi in range(6):
            x0 = fi * W
            touch = any(px[x0, y][3] > 0 or px[x0 + W - 1, y][3] > 0 for y in range(H)) or any(
                px[x0 + x, 0][3] > 0 or px[x0 + x, H - 1][3] > 0 for x in range(W)
            )
            if touch:
                clipped += 1
        ok = (chk.returncode == 0 and conf == 0 and clipped == 0)
        if not ok:
            fails += 1
            print(f"[FAIL] andar_{d_id}.png | checar={chk.returncode} | conf={conf} | clipped={clipped}")
            if chk.returncode != 0:
                print("  chk:", chk.stdout.strip()[:260])
            if conf != 0:
                print("  rev:", rev.stdout.strip()[:260])
        else:
            print(f"[OK]   andar_{d_id}.png | checar=0 | conf=0 | clipped=0")
    print(f"Auditoria 8 direções concluída: {len(COMPASS_ORDER) - fails}/{len(COMPASS_ORDER)} OK | falhas={fails}")
    return fails


def paprika_push() -> None:
    """Publica a Seção 9 (Rosa dos Ventos · 8 Direções de Caminhada) na página Personagens do Paprika."""
    p = L.PaprikaClient()
    pg_res = p.call("create_page", {"workspaceId": WS_ID, "name": PAGE_NAME, "ensure": True})
    page_id = pg_res["structuredContent"]["page"]

    # Remove apenas nós anteriores da Seção 9 (`sec8_`, `Walk8 ·`)
    got = p.call("get_nodes", {"workspaceId": WS_ID, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if kids:
        kinfo = p.call("get_nodes", {"workspaceId": WS_ID, "ids": kids}).get("structuredContent", {}).get("nodes", [])
        to_del = [
            n["id"] for n in kinfo
            if any(n.get("name", "").startswith(pref) for pref in ("sec8_", "Walk8 ·"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": WS_ID, "ids": to_del, "batch": "vagantes-walk8-reset"})

    batch = "vagantes-walk8-v1"
    y_start = 10154  # logo abaixo da Seção 8 (que termina em ~10110)

    # Header Seção 9
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "sec8_header",
            "x": 40, "y": y_start, "width": 1520, "height": 98,
            "fill": "#281d17", "radius": 10, "stroke": {"color": "#d8bc7c", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {"type": "text", "name": "t", "text": "9 · PILOTO CAMINHADA 8 DIREÇÕES — ROSA DOS VENTOS (VAGANTE SEM GRAÇA · M)", "fontSize": 20, "fontWeight": 700, "color": "#d8bc7c"},
                {"type": "text", "name": "s", "width": 1472, "text": "4 cardinais (S, L, N, O) + 4 intermediárias (SL, NL, NO, SO) sem espelhamento · ombreira vermelha no ombro direito · porrete na mão esquerda · luz fixa alto-esquerda · 6 quadros em loop (145/115/135 ms) · 8/8 pixely OK · clique em qualquer sprite da rosa e aperte Play.", "fontSize": 12, "color": "#e9dfc6"},
            ],
        }],
    })

    # Rosa dos Ventos 3×3 interativa (sprites 88×128 @ 2× = 176×256 + bússola central!)
    y_rose = y_start + 120
    pscale = 2
    cw = W * pscale + 24   # 200
    ch = H * pscale + 52   # 308
    gap = 18

    # Centro da Rosa dos Ventos (célula (1, 1))
    cx_mid = 40 + 1 * (cw + gap)
    cy_mid = y_rose + 1 * (ch + gap)
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "Walk8 · Rosa dos Ventos (Centro)",
            "x": cx_mid, "y": cy_mid, "width": cw, "height": ch,
            "fill": "#221b17", "radius": 10, "stroke": {"color": "#76602f", "width": 2},
            "layout": {"mode": "column", "gap": 8, "padding": [28, 16], "align": "center", "justify": "center"},
            "children": [
                {"type": "text", "name": "n_lbl", "text": "▲ N (Costas)", "fontSize": 11, "fontWeight": 700, "color": "#7ef0e0"},
                {"type": "text", "name": "rose_t", "text": "ROSA DOS VENTOS", "fontSize": 14, "fontWeight": 700, "color": "#d8bc7c"},
                {"type": "text", "name": "ew_lbl", "text": "◀ O   •   L ▶", "fontSize": 12, "fontWeight": 700, "color": "#f4ecdc"},
                {"type": "text", "name": "sub", "width": 168, "textAlign": "center", "text": "Vagante sem Graça M\n8 direções sem espelho\n6q · 145/115/135 ms\nLuz: alto-esquerda ↘", "fontSize": 10, "color": "#cbbd9a"},
                {"type": "text", "name": "s_lbl", "text": "▼ S (Frente)", "fontSize": 11, "fontWeight": 700, "color": "#7ef0e0"},
            ],
        }],
    })

    for m in DIRS_META:
        d_id = m["id"]
        gx, gy = m["grid"]
        bx = 40 + gx * (cw + gap)
        by = y_rose + gy * (ch + gap)
        border = "#2fb8b4" if m["tipo"] == "cardinal" else "#a98a4c"
        box = p.call("create_nodes", {
            "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
            "nodes": [{
                "type": "frame", "name": f"Walk8 · {d_id.upper()} · {m['nome']}",
                "x": bx, "y": by, "width": cw, "height": ch,
                "fill": "#26201c", "radius": 8,
                "stroke": {"color": border, "width": 2 if m["tipo"] == "cardinal" else 1},
                "children": [
                    {"type": "text", "name": "lbl", "x": 10, "y": 8, "text": m["nome"], "fontSize": 11, "fontWeight": 700, "color": "#f4ecdc"},
                    {"type": "text", "name": "tag", "x": 10, "y": ch - 20, "text": f"andar_{d_id} · 6q · {m['tipo']}", "fontSize": 9, "color": "#cbbd9a"},
                ],
            }],
        })
        box_id = box["structuredContent"]["roots"][0]["id"]
        imp = p.call("import_sprite", {
            "workspaceId": WS_ID, "parentId": box_id,
            "name": f"vagante_sg_m_andar_{d_id}",
            "src": _png_data_url(OUT_DIR / f"andar_{d_id}.png"),
            "slice": {"width": W, "height": H, "count": 6},
            "colorMode": "indexed",
            "pixelScale": pscale,
            "x": 12, "y": 28, "place": "none",
            "tags": [{"name": f"andar_{d_id}", "from": 0, "to": 5, "direction": "forward"}],
            "batch": batch,
        })
        sid = imp["structuredContent"]["spriteId"]
        p.call("edit_frames", {"workspaceId": WS_ID, "id": sid, "frameDurations": WALK_DURS, "batch": batch})

    # Ao lado direito da Rosa dos Ventos: Prancha Quadro-a-Quadro + Bones + Normal Map!
    p_board = OUT_DIR / "prancha_caminhada_8dir.png"
    bim = Image.open(p_board)
    x_board = 40 + 3 * (cw + gap) + 28
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "text", "name": "Walk8 · Prancha Label",
            "x": x_board, "y": y_rose,
            "text": "PRANCHA QUADRO-A-QUADRO (8 DIREÇÕES × 6 QUADROS + OVERLAY BONES + NORMAL MAP _n.png)",
            "fontSize": 14, "fontWeight": 700, "color": "#7ef0e0",
        }],
    })
    img_res = p.call("import_image", {
        "workspaceId": WS_ID, "parentId": page_id,
        "src": _png_data_url(p_board),
        "x": x_board, "y": y_rose + 24,
        "width": bim.width,
        "rendering": "pixelated", "place": "none",
        "label": "Walk8 · Prancha 8 Direções + Bones + Normal",
        "batch": batch,
    })
    img_id = img_res["structuredContent"]["roots"][0]["id"]
    p.call("update_nodes", {
        "workspaceId": WS_ID,
        "updates": [{"id": img_id, "props": {"name": "Walk8 · Prancha 8 Direções + Bones + Normal"}}],
        "batch": batch,
    })

    p.call("release_nodes", {})
    print(f"Seção 9 (Caminhada 8 Direções · Rosa dos Ventos) publicada em '{PAGE_NAME}' ({page_id})!")


def exportar_godot() -> int:
    """Exporta `vagante_m.{png,json}` + `vagante_m_n.png` (99 quadros: 10 animações base + 8 `andar_<dir>`) para o Godot."""
    return A.exportar_vagante_composto("vagante_sem_graca_m", "vagante_m", False)


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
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
    if cmd == "exportar-godot":
        return exportar_godot()
    print("Uso: python3 tools/art/vagante_walk8.py [gerar|auditar|tudo|paprika-push|exportar-godot]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
