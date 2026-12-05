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
WALK8_ROOT = ROOT / "docs" / "arte" / "personagens" / "vagantes" / "caminhada_8dir"
OUT_DIR = WALK8_ROOT / "vagante_sem_graca_m"

# Configuração por variante (4 Vagantes Síntese 5: M/F × Sem Graça/Com Graça)
VARIANTS_ORDER = [
    "vagante_sem_graca_m",
    "vagante_sem_graca_f",
    "vagante_com_graca_m",
    "vagante_com_graca_f",
]

VARIANTS_CFG: dict[str, dict] = {
    "vagante_sem_graca_m": {
        "godot_base": "vagante_m",
        "label": "Vagante sem Graça · M",
        "label_ascii": "VAGANTE SEM GRACA M",
        "is_grace": False,
        "sex": "m",
        "set_id": "trincheira",
        "weapon": "porrete",
        "grip": (57.5, 62.5),
        "has_pauldron": True,
        "coat_y_prof": 97,
        "coat_y_fb": 98,
        "coat_y_diag": 98,
        "prof_arm_l": (36, 48),
        "prof_arm_o": (38, 51),
        "prof_cx": (44.0, 43.0),
        "thigh_cols": ("#544535", "#3e3326", "#2b231b"),
        "costas_arm_relax": 0.0,
        "diag_shift": {"so": 5, "no": 0, "nl": 1},
        "diag_cuts": {"so": (30, 55, 42, 29, 54), "no": (31, 56, 44, 28, 58), "nl": (30, 54, 42, 29, 59)},
        "accent": "#d8bc7c",
    },
    "vagante_sem_graca_f": {
        "godot_base": "vagante_f",
        "label": "Vagante sem Graça · F",
        "label_ascii": "VAGANTE SEM GRACA F",
        "is_grace": False,
        "sex": "f",
        "set_id": "trincheira",
        "weapon": "porrete",
        "grip": (57.0, 62.5),
        "has_pauldron": True,
        "coat_y_prof": 97,
        "coat_y_fb": 98,
        "coat_y_diag": 98,
        "prof_arm_l": (38, 49),
        "prof_arm_o": (37, 48),
        "prof_cx": (44.0, 43.0),
        "thigh_cols": ("#544535", "#3e3326", "#2b231b"),
        "costas_arm_relax": 11.0,
        "diag_shift": {"so": 0, "no": 0, "nl": 0},
        "diag_cuts": {"so": (32, 54, 43, 30, 53), "no": (31, 56, 44, 29, 57), "nl": (31, 56, 44, 29, 57)},
        "accent": "#d8bc7c",
    },
    "vagante_com_graca_m": {
        "godot_base": "vagante_graca_m",
        "label": "Vagante com Graça · M",
        "label_ascii": "VAGANTE COM GRACA M",
        "is_grace": True,
        "sex": "m",
        "set_id": "academia",
        "weapon": "cajado",
        "grip": (65.0, 62.0),
        "has_pauldron": False,
        "coat_y_prof": 104,
        "coat_y_fb": 104,
        "coat_y_diag": 104,
        "prof_arm_l": (40, 51),
        "prof_arm_o": (37, 48),
        "prof_cx": (45.0, 43.0),
        "thigh_cols": ("#3f4c5e", "#2c3543", "#1f2530"),
        "costas_arm_relax": 12.0,
        "diag_shift": {"so": 0, "no": 0, "nl": 0},
        "diag_cuts": {"so": (31, 54, 43, 30, 53), "no": (31, 56, 44, 29, 58), "nl": (31, 56, 44, 29, 58)},
        "accent": "#7ef0e0",
    },
    "vagante_com_graca_f": {
        "godot_base": "vagante_graca_f",
        "label": "Vagante com Graça · F",
        "label_ascii": "VAGANTE COM GRACA F",
        "is_grace": True,
        "sex": "f",
        "set_id": "academia",
        "weapon": "cajado",
        "grip": (64.0, 62.0),
        "has_pauldron": False,
        "coat_y_prof": 104,
        "coat_y_fb": 104,
        "coat_y_diag": 104,
        "prof_arm_l": (44, 55),
        "prof_arm_o": (36, 47),
        "prof_cx": (47.0, 42.0),
        "thigh_cols": ("#3f4c5e", "#2c3543", "#1f2530"),
        "costas_arm_relax": 10.0,
        "diag_shift": {"so": 0, "no": 0, "nl": 0},
        "diag_cuts": {"so": (33, 54, 43, 31, 53), "no": (32, 55, 44, 30, 57), "nl": (32, 55, 44, 30, 57)},
        "accent": "#7ef0e0",
    },
}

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


def _get_weapon_sprite(vid: str) -> tuple[Image.Image, tuple[float, float]]:
    """Extrai a arma oficial (porrete ou cajado) do conceito aprovado + coordenada central da empunhadura."""
    cfg = VARIANTS_CFG[vid]
    parts = R.get_concept_parts(cfg["set_id"], cfg["sex"])
    wpn = parts["weapon"].copy()
    return wpn, cfg["grip"]


def _find_hand_center(arm_im: Image.Image, fallback: tuple[float, float]) -> tuple[float, float]:
    """Encontra o centro exato (hx, hy) dos pixels de pele da mão já transformada em `arm_im`.

    Garante acoplamento 0-px entre o punho e o cabo da arma em todos os quadros e direções!
    """
    bb = arm_im.getbbox()
    if not bb:
        return fallback
    px = arm_im.load()
    pts: list[tuple[int, int]] = []
    y_min = max(bb[1], bb[3] - 14)
    for y in range(y_min, bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b, a = px[x, y]
            if a > 0 and r > 105 and r > g + 8 and g > b + 6:
                pts.append((x, y))
    if len(pts) < 2:
        return fallback
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


_WPN_VARIANTS: dict[tuple[str, bool, float], tuple[Image.Image, tuple[float, float]]] = {}


def _place_weapon(
    vid: str,
    wrist: tuple[float, float],
    angle_deg: float,
    mirror_x: bool = False,
    scale: float = 1.0,
) -> tuple[Image.Image, Image.Image]:
    """Posiciona e gira a arma do Vagante (porrete ou cajado) na mão esquerda usando RotSprite Scale3x."""
    cfg = VARIANTS_CFG[vid]
    is_staff = (cfg["weapon"] == "cajado")
    eff_scale = (0.86 if is_staff else scale)
    # Cajado é empunhado quase vertical como cajado de caminhada (nunca corta borda superior/inferior!)
    eff_angle = (max(-14.0, min(14.0, angle_deg * 0.32)) if is_staff else angle_deg)
    key = (vid, mirror_x, round(eff_scale, 2))
    if key not in _WPN_VARIANTS:
        wpn, grip = _get_weapon_sprite(vid)
        gx, gy = grip
        if mirror_x:
            wpn = wpn.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            gx = (W - 1) - gx
        if abs(eff_scale - 1.0) > 0.01:
            spx = wpn.load()
            sc_im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            opx = sc_im.load()
            bb = wpn.getbbox()
            if bb:
                for y in range(H):
                    sy = int(round((y - gy) / eff_scale + gy))
                    if bb[1] <= sy < bb[3]:
                        for x in range(W):
                            sx = int(round((x - gx) / eff_scale + gx))
                            if bb[0] <= sx < bb[2] and spx[sx, sy][3] > 0:
                                opx[x, y] = spx[sx, sy]
            wpn = sc_im
        _WPN_VARIANTS[key] = (wpn, (gx, gy))
    wpn, (gx, gy) = _WPN_VARIANTS[key]
    dx = wrist[0] - gx
    dy = wrist[1] - gy
    # Para cajado alto, garante margem vertical segura de 2 px dentro de 88x128
    if is_staff:
        bb = wpn.getbbox()
        if bb:
            top_y = bb[1] + dy
            bot_y = bb[3] + dy
            if top_y < 3:
                dy += (3 - top_y)
            elif bot_y > H - 4:
                dy -= (bot_y - (H - 4))
    placed = R._xform_part(wpn, (gx, gy), dx, dy, eff_angle)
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
# 1) SL (Sudeste · 3/4 frente-direita): reutiliza diretamente o rig aprovado!
# ---------------------------------------------------------------------------
def render_walk_sl(vid: str = "vagante_sem_graca_m") -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    cfg = VARIANTS_CFG[vid]
    lo = R.default_loadout(vid)
    walk = [a for a in A.build_animations(cfg["is_grace"]) if a["id"] == "caminhada"][0]
    frames = []
    for po in walk["poses"]:
        comp, comp_n, _layers, _layers_n, _wpn, _wpn_n, bones, _sk = R.render_pose_full(lo, po)
        frames.append((comp, comp_n, bones))
    return frames


# ---------------------------------------------------------------------------
# 2) Perfis puros: L (Leste -> +1) e O (Oeste -> -1)
# ---------------------------------------------------------------------------
def _segment_profile(im: Image.Image, facing_right: bool, cfg: dict) -> dict[str, Image.Image]:
    """Recorta o perfil puro (L ou O) em cabeça, tronco, capote, braço perto/longe e perna perto/longe."""
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat", "arm_near", "leg_up", "leg_lo", "boot"
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    arm_x0, arm_x1 = cfg["prof_arm_l"] if facing_right else cfg["prof_arm_o"]
    coat_y = int(cfg["coat_y_prof"])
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
                ppx["arm_near"][x, y] = rgba
            elif y <= coat_y:
                ppx["coat"][x, y] = rgba
            elif y <= 108:
                ppx["leg_lo"][x, y] = rgba
            else:
                ppx["boot"][x, y] = rgba

    _prune_debris(parts["arm_near"], min_pixels=12)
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

    thigh_col_l = (*R._pal_rgb(cfg["thigh_cols"][0]), 255)
    thigh_col_m = (*R._pal_rgb(cfg["thigh_cols"][1]), 255)
    thigh_col_d = (*R._pal_rgb(cfg["thigh_cols"][2]), 255)
    out_c = (*R._pal_rgb("#17100f"), 255)
    cx_leg = int(round(cfg["prof_cx"][0] if facing_right else cfg["prof_cx"][1]))
    lup = ppx["leg_up"]
    for y in range(66, coat_y + 2):
        hw = 5 if y < 82 else 4
        for dx in range(-hw, hw + 1):
            x = cx_leg + dx
            if not (0 <= x < W):
                continue
            if dx == -hw or dx == hw:
                lup[x, y] = out_c
            elif dx < 0:
                lup[x, y] = thigh_col_l if dx <= -hw + 2 else thigh_col_m
            else:
                lup[x, y] = thigh_col_m if dx <= 1 else thigh_col_d

    # Extensão do topo da perneira sob a barra do capote usando colunas reais abaixo do capote!
    llo = ppx["leg_lo"]
    sample_y = min(107, coat_y + 2)
    for y in range(93, sample_y):
        for x in range(max(0, cx_leg - 4), min(W, cx_leg + 5)):
            if llo[x, y][3] == 0 and llo[x, sample_y][3] > 0:
                llo[x, y] = llo[x, sample_y]

    parts["arm_far"] = _darken_part(parts["arm_near"], 0.74)
    afpx = parts["arm_far"].load()
    olive_d = (*R._pal_rgb("#3d4234"), 255)
    olive_dd = (*R._pal_rgb("#2b2f26"), 255)
    for y in range(26, 63):
        for x in range(W):
            r, g, b, a = afpx[x, y]
            if a == 0:
                continue
            if cfg["has_pauldron"] and facing_right and y < 46 and r > g + 12 and r > b + 12:
                afpx[x, y] = olive_d if r > 90 else olive_dd
            if 50 <= y <= 63 and ((facing_right and x >= arm_x1) or (not facing_right and x <= arm_x0)):
                afpx[x, y] = (0, 0, 0, 0)
    _prune_debris(parts["arm_far"], min_pixels=12)

    parts["leg_up_far"] = _darken_part(parts["leg_up"], 0.72)
    parts["leg_lo_far"] = _darken_part(parts["leg_lo"], 0.72)
    parts["boot_far"] = _darken_part(parts["boot"], 0.72)
    return parts


def render_walk_profile(dir_id: str, vid: str = "vagante_sem_graca_m") -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    cfg = VARIANTS_CFG[vid]
    facing_right = (dir_id == "l")
    sgn = 1.0 if facing_right else -1.0
    src_p = REF_DIR / (f"ref_{vid}_perfil.png" if facing_right else f"ref_{vid}_o.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = _segment_profile(base_im, facing_right, cfg)

    cx = cfg["prof_cx"][0] if facing_right else cfg["prof_cx"][1]
    arm_x0, arm_x1 = cfg["prof_arm_l"] if facing_right else cfg["prof_arm_o"]
    sh_x = (arm_x0 + arm_x1) * 0.5
    sh = (sh_x, 32.0)
    el0 = (sh_x, 49.0)
    wr0 = (sh_x + 2.0 * sgn, 65.0)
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

        # Arma (porrete ou cajado) sempre na MÃO ESQUERDA do personagem (acoplada ao centro real da mão):
        #   - Em L (facing_right=True):  mão esquerda é `arm_far` (atrás do tronco)
        #   - Em O (facing_right=False): mão esquerda é `arm_near` (EM PRIMEIRO PLANO!)
        if facing_right:
            wpn_wrist = _find_hand_center(arm_far_im, wr_f)
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, 12.0 + 0.35 * arm_f_ang, mirror_x=False, scale=0.95)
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
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, -12.0 + 0.35 * arm_n_ang, mirror_x=True, scale=0.95)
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
def _segment_front_or_back(im: Image.Image, is_back: bool, cfg: dict) -> dict[str, Image.Image]:
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat_l", "coat_r", "arm_l", "arm_r",
        "leg_l_up", "leg_l_lo", "boot_l", "leg_r_up", "leg_r_lo", "boot_r",
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    cx = 44
    coat_y = int(cfg["coat_y_fb"])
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
                if x <= 29:
                    ppx["arm_l"][x, y] = rgba
                else:
                    ppx["arm_r"][x, y] = rgba
            else:
                if not is_back:
                    is_coat_l = (y <= coat_y and x <= 33 and (y >= 70 or x <= 31))
                    is_coat_r = (y <= coat_y and x >= 54 and (y >= 70 or x >= 56))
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
                    if y <= coat_y:
                        ppx["coat_l" if x < cx else "coat_r"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < cx else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < cx else "boot_r"][x, y] = rgba

    if is_back:
        sample_y = min(107, coat_y + 3)
        for side_lo in ("leg_l_lo", "leg_r_lo"):
            lpx = ppx[side_lo]
            leg_xs = [x for x in range(28, 60) if lpx[x, sample_y][3] > 0]
            if leg_xs:
                for y in range(91, sample_y):
                    for x in range(leg_xs[0], leg_xs[-1] + 1):
                        if lpx[x, y][3] == 0 and lpx[x, sample_y][3] > 0:
                            lpx[x, y] = lpx[x, sample_y]
    else:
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


def render_walk_front_back(dir_id: str, vid: str = "vagante_sem_graca_m") -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    cfg = VARIANTS_CFG[vid]
    is_back = (dir_id == "n")
    src_p = REF_DIR / (f"ref_{vid}_costas.png" if is_back else f"ref_{vid}_s.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = _segment_front_or_back(base_im, is_back, cfg)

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
    # Relaxa bracos em A-pose leve nas costas (costas_arm_relax=0 em sg_m, 10..12 nos demais)
    relax = float(cfg["costas_arm_relax"]) if is_back else 0.0
    relax_dx = 1.5 if relax > 0.0 else 0.0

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
        sh_lm = _rot_pt(sh_l, tor_piv, tang); sh_lm = (sh_lm[0] + rdx + relax_dx, sh_lm[1] + rdy)
        sh_rm = _rot_pt(sh_r, tor_piv, tang); sh_rm = (sh_rm[0] + rdx - relax_dx, sh_rm[1] + rdy)
        arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1] + al_dy, al_ang - relax)
        arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1] + ar_dy, ar_ang + relax)

        wr_lm = _rot_pt(wr_l0, sh_l, al_ang - relax); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1] + al_dy)
        wr_rm = _rot_pt(wr_r0, sh_r, ar_ang + relax); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1] + ar_dy)

        # Arma (porrete ou cajado) sempre na MÃO ESQUERDA do personagem:
        #   - Em S (Frente): mão esquerda = viewer's RIGHT (`arm_r_im`)
        #   - Em N (Costas): mão esquerda = viewer's LEFT (`arm_l_im`)
        if not is_back:
            wpn_wrist = _find_hand_center(arm_r_im, wr_rm)
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, 16.0 + 0.35 * ar_ang, mirror_x=False, scale=0.88)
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
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, -16.0 + 0.35 * al_ang, mirror_x=True, scale=0.88)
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
def _segment_diagonal(im: Image.Image, dir_id: str, cfg: dict) -> dict[str, Image.Image]:
    spx = im.load()
    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in (
        "head", "torso", "coat_l", "coat_r", "arm_l", "arm_r",
        "leg_l_up", "leg_l_lo", "boot_l", "leg_r_up", "leg_r_lo", "boot_r",
    )}
    ppx = {k: v.load() for k, v in parts.items()}

    is_back = dir_id in ("no", "nl")
    al_x, ar_x, leg_mid, hand_l_x, hand_r_x = cfg["diag_cuts"][dir_id]
    coat_y = int(cfg["coat_y_diag"])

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
                in_hand_l = (x <= hand_l_x)
                in_hand_r = (x >= hand_r_x)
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
                    is_cl = (y <= coat_y + 1 and x <= 34)
                    is_cr = (y <= coat_y + 1 and x >= 52)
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
                    if y <= coat_y:
                        ppx["coat_l" if x < leg_mid else "coat_r"][x, y] = rgba
                    elif y <= 108:
                        ppx["leg_l_lo" if x < leg_mid else "leg_r_lo"][x, y] = rgba
                    else:
                        ppx["boot_l" if x < leg_mid else "boot_r"][x, y] = rgba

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
        sample_y = min(107, coat_y + 3)
        for side_lo in ("leg_l_lo", "leg_r_lo"):
            lpx = ppx[side_lo]
            leg_xs = [x for x in range(25, 63) if lpx[x, sample_y][3] > 0]
            if leg_xs:
                for y in range(90, sample_y):
                    for x in range(leg_xs[0], leg_xs[-1] + 1):
                        if lpx[x, y][3] == 0 and lpx[x, sample_y][3] > 0:
                            lpx[x, y] = lpx[x, sample_y]
    for k in ("coat_l", "coat_r", "arm_l", "arm_r", "leg_l_lo", "leg_r_lo"):
        _prune_debris(parts[k], min_pixels=10)
    return parts


def render_walk_diagonal(dir_id: str, vid: str = "vagante_sem_graca_m") -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    cfg = VARIANTS_CFG[vid]
    is_back = dir_id in ("no", "nl")
    faces_right = (dir_id == "nl")
    sgn = 1.0 if faces_right else -1.0

    src_p = REF_DIR / f"ref_{vid}_{dir_id}.png"
    base_im = Image.open(src_p).convert("RGBA")
    sx = int(cfg["diag_shift"].get(dir_id, 0))
    if sx != 0:
        base_im = _shift_img(base_im, sx, 0)
    parts = _segment_diagonal(base_im, dir_id, cfg)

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
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, -22.0 + 0.35 * ara, mirror_x=True, scale=0.92)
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
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, -14.0 + 0.35 * ala, mirror_x=True, scale=0.94)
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
            hand_0_nl = _find_hand_center(parts["arm_l"], wr_l0)
            wr_nl_exact = _rot_pt(hand_0_nl, sh_l, ala)
            wr_nl_exact = (wr_nl_exact[0] + sh_lm[0] - sh_l[0], wr_nl_exact[1] + sh_lm[1] - sh_l[1])
            wpn_wrist = _find_hand_center(arm_l_im, wr_nl_exact)
            wpn_im, wpn_n = _place_weapon(vid, wpn_wrist, -12.0 + 0.35 * ala, mirror_x=True, scale=0.90)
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


def render_direction(dir_id: str, vid: str = "vagante_sem_graca_m") -> list[tuple[Image.Image, Image.Image, Image.Image]]:
    # Limpa o cache Scale3x indexado por id(im) para nunca reutilizar pixels de outra direção/variante!
    R._SCALE3X_CACHE.clear()
    if dir_id == "sl":
        return render_walk_sl(vid)
    if dir_id in ("l", "o"):
        return render_walk_profile(dir_id, vid)
    if dir_id in ("s", "n"):
        return render_walk_front_back(dir_id, vid)
    return render_walk_diagonal(dir_id, vid)


def _png_data_url(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def gerar_variante(vid: str) -> Path:
    cfg = VARIANTS_CFG[vid]
    out_dir = WALK8_ROOT / vid
    out_dir.mkdir(parents=True, exist_ok=True)
    meta_by_id = {m["id"]: m for m in DIRS_META}
    all_frames: dict[str, list[tuple[Image.Image, Image.Image, Image.Image]]] = {}

    for d_id in COMPASS_ORDER:
        frames = render_direction(d_id, vid)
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

        sheet.save(out_dir / f"andar_{d_id}.png")
        nsheet.save(out_dir / f"andar_{d_id}_n.png")
        bsheet.save(out_dir / f"andar_{d_id}_bones.png")
        gif_frames[0].save(
            out_dir / f"andar_{d_id}.gif",
            save_all=True,
            append_images=gif_frames[1:],
            duration=WALK_DURS,
            loop=0,
            disposal=2,
        )
        print(f"[OK] {vid}/andar_{d_id}.png + _n.png + _bones.png + .gif ({n_f}q)")

    pad = 8
    lbl_w = 190
    cols = 8
    bw = lbl_w + cols * (W + pad) + pad
    bh = 44 + len(COMPASS_ORDER) * (H + 14) + 12
    board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
    bd = ImageDraw.Draw(board)
    bd.text(
        (12, 10),
        f"CAMINHADA 8 DIRECOES (ROSA DOS VENTOS) | {cfg['label_ascii']} | 6q LOOP (145/115/135ms) + BONES + NORMAL _n",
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
        xb = lbl_w + pad + 6 * (W + pad)
        bd.rectangle([xb, ry, xb + W - 1, ry + H - 1], fill=(34, 28, 24, 255), outline=(47, 184, 180, 255))
        board.alpha_composite(frames[0][0], (xb, ry))
        board.alpha_composite(frames[0][2], (xb, ry))
        xn = lbl_w + pad + 7 * (W + pad)
        bd.rectangle([xn, ry, xn + W - 1, ry + H - 1], fill=(34, 28, 24, 255), outline=(111, 138, 166, 255))
        board.alpha_composite(frames[0][1], (xn, ry))

    out_board = out_dir / "prancha_caminhada_8dir.png"
    board.save(out_board)
    print(f"prancha 8 direções salva: {out_board.relative_to(ROOT)} ({bw}x{bh})")

    meta = {
        "variant": vid,
        "frameSize": [W, H],
        "pivot": list(PIVOT),
        "durations_ms": WALK_DURS,
        "directions": {d_id: {"tag": f"andar_{d_id}", "frames": 6, "loop": True} for d_id in COMPASS_ORDER},
    }
    (out_dir / "walk8.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return out_board


def gerar(vids: list[str] | None = None) -> list[Path]:
    targets = vids or VARIANTS_ORDER
    return [gerar_variante(v) for v in targets]


def auditar(vids: list[str] | None = None) -> int:
    targets = vids or VARIANTS_ORDER
    fails = 0
    total = 0
    for vid in targets:
        out_dir = WALK8_ROOT / vid
        for d_id in COMPASS_ORDER:
            total += 1
            p = out_dir / f"andar_{d_id}.png"
            pn = out_dir / f"andar_{d_id}_n.png"
            chk = subprocess.run(
                [
                    "pixely", "checar", str(p),
                    "--realismo", "realista",
                    "--paleta", str(L.PALETTE_GPL),
                    "--sheet", f"{W}x{H}",
                    "--normal-map", str(pn),
                ],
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
                print(f"[FAIL] {vid}/andar_{d_id}.png | checar={chk.returncode} | conf={conf} | clipped={clipped}")
                if chk.returncode != 0:
                    print("  chk:", chk.stdout.strip()[:260])
                if conf != 0:
                    print("  rev:", rev.stdout.strip()[:260])
            else:
                print(f"[OK]   {vid}/andar_{d_id}.png | checar=0 | conf=0 | clipped=0")
    print(f"Auditoria 8 direções concluída: {total - fails}/{total} OK | falhas={fails}")
    return fails


def paprika_push() -> None:
    """Publica a Seção 9 (Rosa dos Ventos · 8 Direções de Caminhada dos 4 Vagantes) na página Personagens do Paprika."""
    p = L.PaprikaClient()
    pg_res = p.call("create_page", {"workspaceId": WS_ID, "name": PAGE_NAME, "ensure": True})
    page_id = pg_res["structuredContent"]["page"]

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

    batch = "vagantes-walk8-all4-v1"
    y_cursor = 10154  # logo abaixo da Seção 8

    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "sec8_header",
            "x": 40, "y": y_cursor, "width": 1620, "height": 98,
            "fill": "#281d17", "radius": 10, "stroke": {"color": "#d8bc7c", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {"type": "text", "name": "t", "text": "9 · CAMINHADA EM 8 DIREÇÕES — ROSA DOS VENTOS (TODOS OS 4 VAGANTES SÍNTESE 5)", "fontSize": 20, "fontWeight": 700, "color": "#d8bc7c"},
                {"type": "text", "name": "s", "width": 1572, "text": "4 cardinais (S, L, N, O) + 4 intermediárias (SL, NL, NO, SO) sem espelhamento para Sem Graça (M/F · porrete + ombreira direita) e Com Graça (M/F · cajado de carvalho) · luz fixa alto-esquerda · 6 quadros em loop (145/115/135 ms) · 32/32 pixely OK.", "fontSize": 12, "color": "#e9dfc6"},
            ],
        }],
    })
    y_cursor += 122

    pscale = 2
    cw = W * pscale + 24   # 200
    ch = H * pscale + 52   # 308
    gap = 18

    for vidx, vid in enumerate(VARIANTS_ORDER):
        cfg = VARIANTS_CFG[vid]
        out_dir = WALK8_ROOT / vid
        short_tag = vid.replace("vagante_", "")
        accent = cfg["accent"]

        # Sub-header da variante
        p.call("create_nodes", {
            "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
            "nodes": [{
                "type": "frame", "name": f"Walk8 · {short_tag} · Header",
                "x": 40, "y": y_cursor, "width": 1620, "height": 46,
                "fill": "#231c18", "radius": 8, "stroke": {"color": accent, "width": 1},
                "layout": {"mode": "row", "gap": 12, "padding": [12, 18], "align": "center"},
                "children": [
                    {"type": "text", "name": "t", "text": f"9.{vidx + 1} · {cfg['label'].upper()} (`{cfg['godot_base']}.png` · 99q / 18 tags · arma: {cfg['weapon']})", "fontSize": 15, "fontWeight": 700, "color": accent},
                ],
            }],
        })
        y_rose = y_cursor + 60

        # Centro da Rosa dos Ventos (célula (1, 1))
        cx_mid = 40 + 1 * (cw + gap)
        cy_mid = y_rose + 1 * (ch + gap)
        p.call("create_nodes", {
            "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
            "nodes": [{
                "type": "frame", "name": f"Walk8 · {short_tag} · Rosa Centro",
                "x": cx_mid, "y": cy_mid, "width": cw, "height": ch,
                "fill": "#221b17", "radius": 10, "stroke": {"color": accent, "width": 2},
                "layout": {"mode": "column", "gap": 8, "padding": [28, 16], "align": "center", "justify": "center"},
                "children": [
                    {"type": "text", "name": "n_lbl", "text": "▲ N (Costas)", "fontSize": 11, "fontWeight": 700, "color": "#7ef0e0"},
                    {"type": "text", "name": "rose_t", "text": "ROSA DOS VENTOS", "fontSize": 14, "fontWeight": 700, "color": accent},
                    {"type": "text", "name": "ew_lbl", "text": "◀ O   •   L ▶", "fontSize": 12, "fontWeight": 700, "color": "#f4ecdc"},
                    {"type": "text", "name": "sub", "width": 168, "textAlign": "center", "text": f"{cfg['label']}\n8 direções sem espelho\n6q · 145/115/135 ms\nLuz: alto-esquerda ↘", "fontSize": 10, "color": "#cbbd9a"},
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
                    "type": "frame", "name": f"Walk8 · {short_tag} · {d_id.upper()}",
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
                "name": f"{short_tag}_andar_{d_id}",
                "src": _png_data_url(out_dir / f"andar_{d_id}.png"),
                "slice": {"width": W, "height": H, "count": 6},
                "colorMode": "indexed",
                "pixelScale": pscale,
                "x": 12, "y": 28, "place": "none",
                "tags": [{"name": f"andar_{d_id}", "from": 0, "to": 5, "direction": "forward"}],
                "batch": batch,
            })
            sid = imp["structuredContent"]["spriteId"]
            p.call("edit_frames", {"workspaceId": WS_ID, "id": sid, "frameDurations": WALK_DURS, "batch": batch})

        p_board = out_dir / "prancha_caminhada_8dir.png"
        bim = Image.open(p_board)
        x_board = 40 + 3 * (cw + gap) + 28
        p.call("create_nodes", {
            "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
            "nodes": [{
                "type": "text", "name": f"Walk8 · {short_tag} · Prancha Label",
                "x": x_board, "y": y_rose,
                "text": f"PRANCHA QUADRO-A-QUADRO · {cfg['label'].upper()} (8 DIREÇÕES × 6q + BONES + NORMAL _n)",
                "fontSize": 13, "fontWeight": 700, "color": accent,
            }],
        })
        img_res = p.call("import_image", {
            "workspaceId": WS_ID, "parentId": page_id,
            "src": _png_data_url(p_board),
            "x": x_board, "y": y_rose + 24,
            "width": bim.width,
            "rendering": "pixelated", "place": "none",
            "label": f"Walk8 · {short_tag} · Prancha 8 Direções",
            "batch": batch,
        })
        img_id = img_res["structuredContent"]["roots"][0]["id"]
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": img_id, "props": {"name": f"Walk8 · {short_tag} · Prancha 8 Direções"}}],
            "batch": batch,
        })

        rose_h = 3 * ch + 2 * gap
        block_h = max(rose_h, bim.height + 24)
        y_cursor = y_rose + block_h + 56

    p.call("release_nodes", {})
    print(f"Seção 9 (Caminhada 8 Direções · 4 Vagantes) publicada em '{PAGE_NAME}' ({page_id})!")


def exportar_godot(vids: list[str] | None = None) -> int:
    """Exporta os Vagantes (99 quadros: 10 animações base + 8 `andar_<dir>`) para `assets/art/personagens/corpo/`."""
    targets = vids or VARIANTS_ORDER
    fails = 0
    for vid in targets:
        cfg = VARIANTS_CFG[vid]
        fails += A.exportar_vagante_composto(vid, cfg["godot_base"], cfg["is_grace"])
    return fails


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    vids = [a for a in sys.argv[2:] if a in VARIANTS_CFG] or None
    if cmd == "gerar":
        gerar(vids)
        return 0
    if cmd == "auditar":
        return auditar(vids)
    if cmd == "tudo":
        gerar(vids)
        return auditar(vids)
    if cmd == "paprika-push":
        paprika_push()
        return 0
    if cmd == "exportar-godot":
        return exportar_godot(vids)
    print("Uso: python3 tools/art/vagante_walk8.py [gerar|auditar|tudo|paprika-push|exportar-godot] [vid...]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
