"""Pipeline reutilizável Síntese 5 para os 14 NPCs da vila (88×128 @ 72 ppu).

Arquitetura alinhada ao pin #24 do Paprika e ao contrato dos Vagantes Síntese 5:
  - Estáticos (`mestre_de_classes`): 1 sprite frontal 3/4 (88×128, pivô 44,119, 72 ppu)
    + normal map volumétrico OpenGL `_n.png` + JSON canônico `paprika`.
  - Móveis (13 aldeões): turnaround de 5 vistas (S, SL, L, NL, N) normalizado via
    mediana do miolo na paleta mestre (`docs/arte/itens_v2/paleta_itens.gpl`), derivando
    as 8 direções (`s, sl, l, nl, n, no, o, so`) + 3 animações:
      * `parado_<dir>`   (4 quadros × 8 dir = 32q · 280/240/300/220 ms · loop)
      * `andar_<dir>`    (6 quadros × 8 dir = 48q · 145/115/135/145/115/135 ms · loop)
      * `interacao_npc`  (5 quadros · frontal S · 220/180/250/190/240 ms · loop)
    Total por NPC móvel: 85 quadros · 17 tags · normal map `_n.png` por subparte.

Uso:
    python3 tools/art/npcs_sintese.py piloto          # gera piloto (Mestre, Ferreiro, Curandeira)
    python3 tools/art/npcs_sintese.py exportar piloto # exporta para assets/art/personagens/
    python3 tools/art/npcs_sintese.py paprika piloto  # atualiza Seção 10 + prancha do piloto no Paprika
"""
from __future__ import annotations

import base64
import io
import json
import math
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402
import vagante_refs as VR  # noqa: E402
import vagante_rig as R  # noqa: E402
import vagante_walk8 as W8  # noqa: E402

W, H = 88, 128
PIVOT = (44, 119)
PPU = 72
OUT_ROOT = ROOT / "docs" / "arte" / "personagens" / "npcs"
GAME_DIR = ROOT / "assets" / "art" / "personagens"

IDLE_DURS = [280, 240, 300, 220]
WALK_DURS = [145, 115, 135, 145, 115, 135]
TALK_DURS = [220, 180, 250, 190, 240]

DIR8_ORDER = ["s", "sl", "l", "nl", "n", "no", "o", "so"]
BASE5_ORDER = ["s", "sl", "l", "nl", "n"]

# Registro de fontes brutas e parâmetros anatômicos por NPC
BRAIN_DIR = Path("/home/leonardo/.gemini/antigravity/brain/27124c75-0508-4a0d-85a6-1a029dfbc6ee")

NPC_SPECS: dict[str, dict] = {
    "mestre_de_classes": {
        "nome": "Mestre de Classes",
        "sub": "Evolução · Síntese 5 · Estático (1q)",
        "mode": "static",
        "outfit": "robe",
        "target_h": 116,
        "raw": BRAIN_DIR / "mestre_de_classes_raw_1796483098205.jpg",
    },
    "aldeao_ferreiro": {
        "nome": "Ferreiro Bruno",
        "sub": "Serviço: Conserto · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 110,
        "neck_frac": 0.21,
        "waist_frac": 0.46,
        "hem_frac": 0.72,
        "knee_frac": 0.79,
        "hand_frac": 0.65,
        "raw": BRAIN_DIR / "ferreiro_bruno_turnaround_v3_1796483195870.jpg",
    },
    "aldeao_curandeira": {
        "nome": "Curandeira Ilsa",
        "sub": "Serviço: Tratamento · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 106,
        "neck_frac": 0.21,
        "waist_frac": 0.45,
        "hem_frac": 0.90,
        "knee_frac": 0.80,
        "hand_frac": 0.56,
        "raw": BRAIN_DIR / "aldeao_curandeira_turnaround_raw_v2_1796483122535.jpg",
    },
    "aldeao_mercador": {
        "nome": "Mercador Otávio",
        "sub": "Serviço: Loja · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 112,
        "neck_frac": 0.23,
        "waist_frac": 0.48,
        "hem_frac": 0.58,
        "knee_frac": 0.78,
        "hand_frac": 0.58,
        "raw": BRAIN_DIR / "mercador_otavio_turnaround_v3_1796484707138.jpg",
    },
    "aldeao_barbeira": {
        "nome": "Barbeira Rosa",
        "sub": "Serviço: Visual (D18) · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 108,
        "neck_frac": 0.22,
        "waist_frac": 0.43,
        "hem_frac": 0.88,
        "knee_frac": 0.78,
        "hand_frac": 0.55,
        "raw": BRAIN_DIR / "barbeira_rosa_turnaround_sheet_1796484654790.jpg",
    },
    "aldeao_carpinteiro": {
        "nome": "Carpinteiro Abel",
        "sub": "Guarda-volumes · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 110,
        "neck_frac": 0.21,
        "waist_frac": 0.46,
        "hem_frac": 0.70,
        "knee_frac": 0.78,
        "hand_frac": 0.58,
        "raw": BRAIN_DIR / "carpinteiro_abel_turnaround_v2_1796484680749.jpg",
    },
    "aldeao_pescador": {
        "nome": "Pescador Tomé",
        "sub": "Ofício: Pesca · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 112,
        "neck_frac": 0.22,
        "waist_frac": 0.48,
        "hem_frac": 0.54,
        "knee_frac": 0.78,
        "hand_frac": 0.58,
        "raw": BRAIN_DIR / "pescador_tome_turnaround_sheet_v2_1796484687149.jpg",
    },
    "aldeao_herbolaria": {
        "nome": "Herbolária Joana",
        "sub": "Ofício: Ervas · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 106,
        "neck_frac": 0.21,
        "waist_frac": 0.44,
        "hem_frac": 0.89,
        "knee_frac": 0.79,
        "hand_frac": 0.56,
        "raw": BRAIN_DIR / "herbolaria_joana_turnaround_1796484656597.jpg",
    },
    "aldeao_guarda": {
        "nome": "Guarda",
        "sub": "Vigia · Portão · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 114,
        "neck_frac": 0.24,
        "waist_frac": 0.47,
        "hem_frac": 0.69,
        "knee_frac": 0.79,
        "hand_frac": 0.59,
        "raw": BRAIN_DIR / "guarda_pedravale_turnaround_final_1796484883762.jpg",
    },
    "aldeao_coveiro": {
        "nome": "Coveiro",
        "sub": "Marcos · Portão · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 112,
        "neck_frac": 0.22,
        "waist_frac": 0.44,
        "hem_frac": 0.78,
        "knee_frac": 0.80,
        "hand_frac": 0.59,
        "raw": BRAIN_DIR / "coveiro_turnaround_sheet_v2_1796484852214.jpg",
    },
    "aldeao_camponesa": {
        "nome": "Marta",
        "sub": "Aldeã · Praça · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 106,
        "neck_frac": 0.21,
        "waist_frac": 0.44,
        "hem_frac": 0.89,
        "knee_frac": 0.80,
        "hand_frac": 0.56,
        "raw": BRAIN_DIR / "marta_turnaround_5views_1796484819084.jpg",
    },
    "aldeao_viuva": {
        "nome": "Viúva do moleiro",
        "sub": "Aldeã · Poço · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 106,
        "neck_frac": 0.22,
        "waist_frac": 0.44,
        "hem_frac": 0.89,
        "knee_frac": 0.80,
        "hand_frac": 0.56,
        "raw": BRAIN_DIR / "viuva_do_moleiro_turnaround_1796484817178.jpg",
    },
    "aldeao_crianca": {
        "nome": "Lia",
        "sub": "Criança · Praça (0,72×) · Síntese 5 · 85q",
        "mode": "mobile",
        "outfit": "dress",
        "target_h": 78,
        "neck_frac": 0.25,
        "waist_frac": 0.46,
        "hem_frac": 0.74,
        "knee_frac": 0.80,
        "hand_frac": 0.58,
        "raw": BRAIN_DIR / "lia_turnaround_sheet_v2_1796484843343.jpg",
    },
    "aldeao_passante": {
        "nome": "Passante",
        "sub": "Rodízio · Estrada · Síntese 5 · 85q (8 dir)",
        "mode": "mobile",
        "outfit": "trousers",
        "target_h": 110,
        "neck_frac": 0.21,
        "waist_frac": 0.46,
        "hem_frac": 0.56,
        "knee_frac": 0.78,
        "hand_frac": 0.58,
        "flip_nl": True,
        "raw": BRAIN_DIR / "passante_turnaround_sheet_1796484818512.jpg",
    },
}

PILOTO_IDS = ["mestre_de_classes", "aldeao_ferreiro", "aldeao_curandeira"]
LOTE_A_IDS = ["aldeao_mercador", "aldeao_barbeira", "aldeao_carpinteiro", "aldeao_pescador", "aldeao_herbolaria"]
LOTE_B_IDS = ["aldeao_guarda", "aldeao_coveiro", "aldeao_camponesa", "aldeao_viuva", "aldeao_crianca", "aldeao_passante"]

_PAL_CACHE: list[tuple[int, int, int]] | None = None
_SNAP_CACHE: dict[tuple[int, int, int], tuple[int, int, int]] = {}


def _palette() -> list[tuple[int, int, int]]:
    global _PAL_CACHE
    if _PAL_CACHE is None:
        _PAL_CACHE = VR._load_gpl_palette()
    return _PAL_CACHE


def _snap_rgb(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
    if rgb not in _SNAP_CACHE:
        r, g, b = rgb
        _SNAP_CACHE[rgb] = min(
            _palette(),
            key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2,
        )
    return _SNAP_CACHE[rgb]


def split_n_figures(im: Image.Image, n: int) -> list[Image.Image]:
    """Separa exatamente N figuras em ordem da esquerda para a direita via componentes conexos."""
    w, h = im.size
    px = im.load()
    sw, sh = max(1, w // 4), max(1, h // 4)
    small = im.resize((sw, sh), Image.Resampling.BOX)
    spx = small.load()
    vis = bytearray(sw * sh)
    comps: list[tuple[int, float, list[tuple[int, int]]]] = []
    for sy in range(sh):
        for sx in range(sw):
            if spx[sx, sy][3] > 30 and not vis[sy * sw + sx]:
                stack = [(sx, sy)]
                vis[sy * sw + sx] = 1
                pts: list[tuple[int, int]] = []
                sum_x = 0
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    sum_x += cx
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < sw and 0 <= ny < sh and not vis[ny * sw + nx] and spx[nx, ny][3] > 30:
                                vis[ny * sw + nx] = 1
                                stack.append((nx, ny))
                if len(pts) > 50:
                    comps.append((len(pts), sum_x / len(pts), pts))
    top_n = sorted(sorted(comps, key=lambda c: c[0], reverse=True)[:n], key=lambda c: c[1])
    crops: list[Image.Image] = []
    for _area, _cx, pts in top_n:
        mask_s = Image.new("L", (sw, sh), 0)
        mpx = mask_s.load()
        for x, y in pts:
            mpx[x, y] = 255
        mask_full = mask_s.resize((w, h), Image.Resampling.NEAREST)
        mf = mask_full.load()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0 = max(0, min(xs) * 4 - 4)
        y0 = max(0, min(ys) * 4 - 4)
        x1 = min(w, (max(xs) + 1) * 4 + 4)
        y1 = min(h, (max(ys) + 1) * 4 + 4)
        sub = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        subpx = sub.load()
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mf[x, y] > 0 and px[x, y][3] > 0:
                    subpx[x - x0, y - y0] = px[x, y]
        bb = sub.getbbox()
        if bb:
            sub = sub.crop(bb)
        crops.append(sub)
    return crops


def normalize_median(
    fig: Image.Image,
    tw: int = W,
    th: int = H,
    target_h: int = 108,
    foot_y: int = PIVOT[1],
) -> Image.Image:
    """Downscale por mediana do miolo da célula + quantização estrita na paleta mestre."""
    fw, fh = fig.size
    scale = target_h / float(fh)
    nw = max(1, int(round(fw * scale)))
    nh = max(1, int(round(fh * scale)))
    if nw > tw - 8:
        scale = (tw - 8) / float(fw)
        nw = max(1, int(round(fw * scale)))
        nh = max(1, int(round(fh * scale)))
    spx = fig.load()
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    opx = out.load()
    ox = (tw - nw) // 2
    oy = foot_y - nh
    cell_w = fw / float(nw)
    cell_h = fh / float(nh)
    for y in range(nh):
        sy0 = max(0, int(y * cell_h + cell_h * 0.25))
        sy1 = min(fh, max(sy0 + 1, int((y + 1) * cell_h - cell_h * 0.25)))
        for x in range(nw):
            sx0 = max(0, int(x * cell_w + cell_w * 0.25))
            sx1 = min(fw, max(sx0 + 1, int((x + 1) * cell_w - cell_w * 0.25)))
            rs, gs, bs = [], [], []
            total = 0
            for sy in range(sy0, sy1):
                for sx in range(sx0, sx1):
                    total += 1
                    r, g, b, a = spx[sx, sy]
                    if a >= 140 and not VR._is_magenta(r, g, b):
                        rs.append(r)
                        gs.append(g)
                        bs.append(b)
            if not rs or len(rs) * 2 < total:
                continue
            rs.sort()
            gs.sort()
            bs.sort()
            m = len(rs) // 2
            rgb = _snap_rgb((rs[m], gs[m], bs[m]))
            dx, dy = ox + x, oy + y
            if 1 <= dx < tw - 1 and 1 <= dy < th - 1:
                opx[dx, dy] = (*rgb, 255)
    _clean_alpha_holes(out)
    return out


def _clean_alpha_holes(im: Image.Image) -> None:
    """Garante alfa binário, fecha buracos de 1 px cercados por 4 vizinhos e remove órfãos."""
    w, h = im.size
    px = im.load()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y][3] == 0:
                if (
                    px[x - 1, y][3] > 0
                    and px[x + 1, y][3] > 0
                    and px[x, y - 1][3] > 0
                    and px[x, y + 1][3] > 0
                ):
                    px[x, y] = px[x, y - 1]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y][3] > 0:
                n8 = sum(
                    1
                    for dy in (-1, 0, 1)
                    for dx in (-1, 0, 1)
                    if (dx or dy) and px[x + dx, y + dy][3] > 0
                )
                if n8 == 0:
                    px[x, y] = (0, 0, 0, 0)


def _clamp_margin(im: Image.Image, nrm: Image.Image) -> tuple[Image.Image, Image.Image]:
    """Garante >= 1 px de margem livre nas 4 bordas do quadro 88×128."""
    bb = im.getbbox()
    if not bb:
        return im, nrm
    dx, dy = 0, 0
    if bb[0] < 1:
        dx = 1 - bb[0]
    elif bb[2] > W - 1:
        dx = (W - 1) - bb[2]
    if bb[1] < 1:
        dy = 1 - bb[1]
    elif bb[3] > H - 1:
        dy = (H - 1) - bb[3]
    if dx == 0 and dy == 0:
        return im, nrm
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out_n = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(im, (dx, dy))
    out_n.alpha_composite(nrm, (dx, dy))
    return out, out_n


def _row_span(im: Image.Image, y0: int, y1: int) -> tuple[int, int, float]:
    bb = im.getbbox()
    if not bb:
        return (W // 2 - 6, W // 2 + 6, W / 2.0)
    px = im.load()
    xs: list[int] = []
    for y in range(max(bb[1], y0), min(bb[3], y1)):
        for x in range(bb[0], bb[2]):
            if px[x, y][3] > 0:
                xs.append(x)
    if not xs:
        return (bb[0], bb[2], (bb[0] + bb[2]) / 2.0)
    return (min(xs), max(xs), sum(xs) / len(xs))


def _segment_view(im: Image.Image, dir_id: str, spec: dict) -> tuple[dict[str, Image.Image], dict[str, tuple[float, float]]]:
    """Segmenta uma vista 88×128 em partes articuláveis (cabeça, tronco, braços, pernas/saia) + juntas."""
    bb = im.getbbox()
    assert bb is not None
    top_y, bot_y = bb[1], bb[3]
    fig_h = bot_y - top_y
    neck_y = int(round(top_y + fig_h * spec["neck_frac"]))
    waist_y = int(round(top_y + fig_h * spec["waist_frac"]))
    hem_y = int(round(top_y + fig_h * spec["hem_frac"]))
    knee_y = int(round(top_y + fig_h * spec["knee_frac"]))
    outfit = spec["outfit"]

    # Centro horizontal do tronco (medido no peito/cintura)
    tx0, tx1, cx = _row_span(im, neck_y + 4, waist_y)
    # Largura do núcleo do torso (excluindo braços laterais)
    if dir_id in ("l", "o"):
        core_half = 0.0  # perfil: braço central na lateral do tronco
    elif dir_id in ("sl", "so", "nl", "no"):
        core_half = max(8.5, (tx1 - tx0) * 0.31)
    else:
        core_half = max(8.5, (tx1 - tx0) * 0.27)

    px = im.load()

    def make_empty() -> Image.Image:
        return Image.new("RGBA", (W, H), (0, 0, 0, 0))

    parts = {
        "head": make_empty(),
        "torso": make_empty(),
        "arm_l": make_empty(),
        "arm_r": make_empty(),
        "skirt": make_empty(),
        "leg_l": make_empty(),
        "leg_r": make_empty(),
    }
    ppx = {k: v.load() for k, v in parts.items()}

    is_profile = dir_id in ("l", "o")
    is_dress = outfit == "dress"

    hip_y = int(round(waist_y + fig_h * 0.08))
    shoulder_y = int(round(neck_y + fig_h * 0.06))
    hand_end_y = int(round(top_y + fig_h * spec.get("hand_frac", 0.60)))
    # No perfil, o braço fica estritamente na faixa vertical do ombro até a mão, sem invadir saia/calça!
    prof_arm_y_max = min(hand_end_y, waist_y + int(round(fig_h * (0.12 if is_dress else 0.16))))

    for y in range(top_y, bot_y):
        # Na faixa de braços, detecta eventuais fendas transparentes entre tronco e braço!
        if not is_profile and shoulder_y <= y <= hand_end_y:
            left_arm_cut = int(round(cx - core_half))
            right_arm_cut = int(round(cx + core_half))
            # Abaixo da cintura (onde há bolsas/frascos/saia), só separa braço se houver gap transparente real!
            require_gap = y > waist_y - 2
            found_l = False
            for x in range(int(round(cx)) - 4, bb[0], -1):
                if px[x, y][3] == 0:
                    left_arm_cut = x
                    found_l = True
                    break
            found_r = False
            for x in range(int(round(cx)) + 4, bb[2]):
                if px[x, y][3] == 0:
                    right_arm_cut = x
                    found_r = True
                    break
            if require_gap:
                if not found_l:
                    left_arm_cut = -1
                if not found_r:
                    right_arm_cut = W + 1
        else:
            left_arm_cut = -1
            right_arm_cut = W + 1

        for x in range(bb[0], bb[2]):
            rgba = px[x, y]
            if rgba[3] == 0:
                continue

            if y < neck_y:
                ppx["head"][x, y] = rgba
            elif is_profile:
                # Perfil: braço estreito só dentro da faixa ombro..pulso (sem pegar saia/calça!)
                arm_cx = cx - 1.5 if dir_id == "l" else cx + 1.5
                in_arm = shoulder_y <= y <= prof_arm_y_max and abs(x - arm_cx) <= 3.6
                if y < hip_y:
                    if in_arm:
                        ppx["arm_l"][x, y] = rgba
                    ppx["torso"][x, y] = rgba
                elif is_dress:
                    if in_arm:
                        ppx["arm_l"][x, y] = rgba
                    if y < hem_y:
                        ppx["skirt"][x, y] = rgba
                    else:
                        ppx["leg_l"][x, y] = rgba
                        ppx["leg_r"][x, y] = rgba
                else:
                    if in_arm:
                        ppx["arm_l"][x, y] = rgba
                    if y < hem_y - 2:
                        ppx["skirt"][x, y] = rgba
                    if y >= hip_y + 2:
                        ppx["leg_l"][x, y] = rgba
                        ppx["leg_r"][x, y] = rgba
            else:
                # Vistas frontal, costas e 3/4
                if shoulder_y <= y <= hand_end_y and x <= left_arm_cut:
                    ppx["arm_l"][x, y] = rgba
                elif shoulder_y <= y <= hand_end_y and x >= right_arm_cut:
                    ppx["arm_r"][x, y] = rgba
                elif y < (waist_y + 2 if is_dress else hip_y):
                    ppx["torso"][x, y] = rgba
                elif is_dress:
                    if y < hem_y:
                        ppx["skirt"][x, y] = rgba
                    else:
                        if x < cx:
                            ppx["leg_l"][x, y] = rgba
                        else:
                            ppx["leg_r"][x, y] = rgba
                else:
                    if y < hem_y and abs(x - cx) <= core_half + 1.5:
                        ppx["skirt"][x, y] = rgba
                    if x < cx:
                        ppx["leg_l"][x, y] = rgba
                    else:
                        ppx["leg_r"][x, y] = rgba

    # Nas vistas de perfil, cria perna de trás escurecida; o braço de trás fica sutil (só manga/ombro)
    if is_profile:
        parts["arm_r"] = W8._darken_part(parts["arm_l"], 0.76)
        parts["leg_r"] = W8._darken_part(parts["leg_r"], 0.76)

    joints = {
        "topo": (cx, float(top_y)),
        "pescoco": (cx, float(neck_y)),
        "ombro_e": (cx - (2.0 if is_profile else core_half), float(shoulder_y + 2)),
        "ombro_d": (cx + (2.0 if is_profile else core_half), float(shoulder_y + 2)),
        "cintura": (cx, float(waist_y)),
        "quadril_e": (cx - (1.0 if is_profile else 4.5), float(hip_y)),
        "quadril_d": (cx + (1.0 if is_profile else 4.5), float(hip_y)),
        "joelho_e": (cx - (1.0 if is_profile else 4.5), float(knee_y)),
        "joelho_d": (cx + (1.0 if is_profile else 4.5), float(knee_y)),
        "pe_e": (cx - (1.0 if is_profile else 5.0), float(bot_y - 2)),
        "pe_d": (cx + (1.0 if is_profile else 5.0), float(bot_y - 2)),
    }
    return parts, joints


def _npc_subpart_normal(im: Image.Image, kind: str) -> Image.Image:
    """Normal map volumétrico OpenGL (+Y up) dedicado por subparte de NPC (inclui dobras reais em saia/manto)."""
    if kind in ("skirt", "robe"):
        return R._subpart_normal(im, "coat_l")
    return R._subpart_normal(im, kind)


def _blend_albedo_relief(comp: Image.Image, comp_n: Image.Image, strength: float = 0.22) -> Image.Image:
    """Adiciona micro-relevo escultórico derivado do albedo (dobras, cintos, aventais, barbas, chapéus)
    ao normal map volumétrico por subparte, mantendo convenção OpenGL (+Y up) e Z > 0.48."""
    w, h = comp.size
    apx = comp.load()
    npx = comp_n.load()
    lum = [[0.0] * w for _ in range(h)]
    alpha = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = apx[x, y]
            if a > 0:
                alpha[y][x] = 1
                lum[y][x] = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if not alpha[y][x]:
                continue
            nr, ng, nb, na = npx[x, y]
            if na == 0:
                nx, ny, nz = 0.0, 0.10, 0.995
            else:
                nx = (nr / 255.0) * 2.0 - 1.0
                ny = (ng / 255.0) * 2.0 - 1.0
                nz = max(0.30, (nb / 255.0) * 2.0 - 1.0)
            # Evita distorcer contorno escuro #17100f ou bordas da silhueta
            r, g, b, _ = apx[x, y]
            is_outline = (r < 32 and g < 26 and b < 26)
            if not is_outline and 1 <= x < w - 1 and 1 <= y < h - 1:
                if alpha[y][x - 1] and alpha[y][x + 1] and alpha[y - 1][x] and alpha[y + 1][x]:
                    # Gradiente de luminância suave (Sobel 3x3)
                    tl = lum[y - 1][x - 1] if alpha[y - 1][x - 1] else lum[y][x]
                    tc = lum[y - 1][x]
                    tr = lum[y - 1][x + 1] if alpha[y - 1][x + 1] else lum[y][x]
                    ml = lum[y][x - 1]
                    mr = lum[y][x + 1]
                    bl = lum[y + 1][x - 1] if alpha[y + 1][x - 1] else lum[y][x]
                    bc = lum[y + 1][x]
                    br = lum[y + 1][x + 1] if alpha[y + 1][x + 1] else lum[y][x]
                    gx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * 0.25
                    gy = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25
                    # OpenGL: +X direita, +Y PARA CIMA (topo mais claro -> ny positivo)
                    nx = max(-0.78, min(0.78, nx - gx * strength))
                    ny = max(-0.68, min(0.72, ny + gy * strength))
            nz = math.sqrt(max(0.24, 1.0 - nx * nx - ny * ny))
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            nx, ny, nz = nx * inv, ny * inv, nz * inv
            opx[x, y] = (
                int(round((nx * 0.5 + 0.5) * 255)),
                int(round((ny * 0.5 + 0.5) * 255)),
                int(round((nz * 0.5 + 0.5) * 255)),
                255,
            )
    return out


def _build_static_volumetric_normal(im: Image.Image) -> Image.Image:
    """Gera normal map volumétrico segmentado para NPC estático (`mestre_de_classes`):
    domo esférico no capuz/cabeça, cilindro anatômico no torso/ombros, dobras verticais no manto e cajado."""
    bb = im.getbbox()
    if not bb:
        return Image.new("RGBA", im.size, (0, 0, 0, 0))
    px = im.load()
    x0, y0, x1, y1 = bb
    bh = float(y1 - y0)
    neck_y = int(round(y0 + bh * 0.24))
    waist_y = int(round(y0 + bh * 0.48))

    parts = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in ("cabeca", "torso", "robe", "weapon")}
    ppx = {k: v.load() for k, v in parts.items()}
    # Detecta centro do tronco em y=neck_y..waist_y para separar cajado lateral (se houver)
    txs = [x for y in range(neck_y, waist_y) for x in range(x0, x1) if px[x, y][3] > 0]
    cx = (min(txs) + max(txs)) * 0.5 if txs else (x0 + x1) * 0.5
    for y in range(y0, y1):
        xs = [x for x in range(x0, x1) if px[x, y][3] > 0]
        if not xs:
            continue
        for x in xs:
            rgba = px[x, y]
            # Haste fina isolada na borda externa (cajado/báculo do Mestre de Classes)
            if y < y1 - 8 and abs(x - cx) > 16 and (x - 1 < 0 or px[x - 1, y][3] == 0 or x + 1 >= W or px[x + 1, y][3] == 0):
                # Verifica se está separado do corpo central por um vão transparente na linha
                step = -1 if x > cx else 1
                has_gap = any(px[xx, y][3] == 0 for xx in range(x + step, int(cx), step)) if abs(x - cx) > 16 else False
                if has_gap:
                    ppx["weapon"][x, y] = rgba
                    continue
            if y < neck_y:
                ppx["cabeca"][x, y] = rgba
            elif y < waist_y:
                ppx["torso"][x, y] = rgba
            else:
                ppx["robe"][x, y] = rgba

    comp_n = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cnpx = comp_n.load()
    for kind in ("robe", "torso", "cabeca", "weapon"):
        sub_n = _npc_subpart_normal(parts[kind], kind)
        spx = sub_n.load()
        lpx = parts[kind].load()
        sbb = parts[kind].getbbox()
        if not sbb:
            continue
        for y in range(sbb[1], sbb[3]):
            for x in range(sbb[0], sbb[2]):
                if lpx[x, y][3] > 0:
                    cnpx[x, y] = spx[x, y]
    return _blend_albedo_relief(im, comp_n, strength=0.22)


def _compose_parts(
    stack: list[tuple[str, Image.Image]],
) -> tuple[Image.Image, Image.Image]:
    """Compõe lista (kind, img) de trás para frente com normal map volumétrico OpenGL por peça + micro-relevo."""
    comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    comp_n = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cpx = comp.load()
    cnpx = comp_n.load()
    for kind, im in stack:
        bb = im.getbbox()
        if not bb:
            continue
        im_n = _npc_subpart_normal(im, kind)
        lpx = im.load()
        npx = im_n.load()
        for y in range(bb[1], bb[3]):
            for x in range(bb[0], bb[2]):
                rgba = lpx[x, y]
                if rgba[3] > 0:
                    cpx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
                    cnpx[x, y] = npx[x, y]
    _clean_alpha_holes(comp)
    # Garante paridade estrita alfa do normal map == albedo + micro-relevo escultórico
    apx = comp.load()
    npx = comp_n.load()
    for y in range(H):
        for x in range(W):
            if apx[x, y][3] == 0:
                npx[x, y] = (0, 0, 0, 0)
            elif npx[x, y][3] == 0:
                npx[x, y] = (128, 138, 252, 255)
    comp_n = _blend_albedo_relief(comp, comp_n, strength=0.22)
    return _clamp_margin(comp, comp_n)


def _draw_bones_overlay(joints: dict[str, tuple[float, float]]) -> Image.Image:
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    edges = [
        ("topo", "pescoco", (126, 240, 224, 220)),
        ("pescoco", "cintura", (126, 240, 224, 220)),
        ("pescoco", "ombro_e", (216, 188, 124, 220)),
        ("pescoco", "ombro_d", (216, 188, 124, 220)),
        ("cintura", "quadril_e", (216, 188, 124, 220)),
        ("cintura", "quadril_d", (216, 188, 124, 220)),
        ("quadril_e", "joelho_e", (240, 150, 110, 220)),
        ("joelho_e", "pe_e", (240, 150, 110, 220)),
        ("quadril_d", "joelho_d", (120, 180, 240, 220)),
        ("joelho_d", "pe_d", (120, 180, 240, 220)),
    ]
    for a, b, col in edges:
        p0 = (int(round(joints[a][0])), int(round(joints[a][1])))
        p1 = (int(round(joints[b][0])), int(round(joints[b][1])))
        d.line([p0, p1], fill=col, width=1)
    for k, (jx, jy) in joints.items():
        ix, iy = int(round(jx)), int(round(jy))
        c = (126, 240, 224, 255) if k in ("cintura", "pescoco") else (244, 236, 220, 255)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=c)
    return im


def _animate_idle(
    parts: dict[str, Image.Image],
    joints: dict[str, tuple[float, float]],
    dir_id: str,
    spec: dict,
) -> list[tuple[Image.Image, Image.Image]]:
    """4 quadros de respiração sutil (`parado_<dir>` · 280/240/300/220 ms)."""
    is_profile = dir_id in ("l", "o")
    is_dress = spec["outfit"] == "dress"
    # (chest_dy, head_dy, arm_l_ang, arm_r_ang, skirt_shear)
    poses = [
        (0.0, 0.0, 0.0, 0.0, 0.0),
        (0.0, 0.0, -1.5, 1.5, 0.01),
        (-1.0, -1.0, -2.5, 2.5, 0.0),
        (0.0, -0.5, -1.0, 1.0, -0.01),
    ]
    frames: list[tuple[Image.Image, Image.Image]] = []
    for cdy, hdy, ala, ara, ssh in poses:
        torso = R._xform_part(parts["torso"], joints["cintura"], 0.0, cdy, 0.0)
        head = R._xform_part(parts["head"], joints["pescoco"], 0.0, hdy, 0.0)
        arm_l = R._xform_part(parts["arm_l"], joints["ombro_e"], 0.0, cdy, ala)
        arm_r = R._xform_part(parts["arm_r"], joints["ombro_d"], 0.0, cdy, ara)
        skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, cdy * 0.5, 0.0, shear_x=ssh)
        leg_l = parts["leg_l"]
        leg_r = parts["leg_r"]
        if is_profile:
            stack = [("arm_r", arm_r), ("leg_r", leg_r), ("leg_l", leg_l), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_l)]
        elif is_dress:
            stack = [("leg_l", leg_l), ("leg_r", leg_r), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
        else:
            stack = [("leg_l", leg_l), ("leg_r", leg_r), ("torso", torso), ("skirt", skirt), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
        frames.append(_compose_parts(stack))
    return frames


def _animate_walk(
    parts: dict[str, Image.Image],
    joints: dict[str, tuple[float, float]],
    dir_id: str,
    spec: dict,
) -> list[tuple[Image.Image, Image.Image]]:
    """6 quadros de caminhada (`andar_<dir>` · 145/115/135/145/115/135 ms)."""
    is_profile = dir_id in ("l", "o")
    is_diag = dir_id in ("sl", "so", "nl", "no")
    is_dress = spec["outfit"] == "dress"
    sgn = -1.0 if dir_id in ("o", "so", "no") else 1.0

    frames: list[tuple[Image.Image, Image.Image]] = []
    if is_profile:
        # Perfil: passada lateral ampla (perna frente vs perna trás escurecida) + braço oposto!
        # (bob, lean, leg_f_ang, leg_b_ang, arm_f_ang, arm_b_ang, skirt_ang)
        steps = [
            (0.0,  2.0, -18.0,  16.0,  16.0, -14.0,  3.5),  # q0 contato
            (1.0,  2.5, -10.0,  10.0,   9.0,  -8.0,  2.0),  # q1 baixo
            (-1.0, 1.5,   4.0,  -6.0,  -4.0,   4.0, -2.0),  # q2 passagem
            (0.0,  2.0,  16.0, -18.0, -14.0,  16.0, -3.5),  # q3 contato oposto
            (1.0,  2.5,  10.0, -10.0,  -8.0,   9.0, -2.0),  # q4 baixo oposto
            (-1.0, 1.5,  -6.0,   4.0,   4.0,  -4.0,  2.0),  # q5 passagem oposta
        ]
        for bob, lean, lfa, lba, afa, aba, ska in steps:
            t_ang = lean * sgn
            torso = R._xform_part(parts["torso"], joints["cintura"], 0.0, bob, t_ang)
            head = R._xform_part(parts["head"], joints["pescoco"], 0.0, bob, -t_ang * 0.4)
            arm_b = R._xform_part(parts["arm_r"], joints["ombro_d"], 0.0, bob, t_ang + aba * sgn)
            arm_f = R._xform_part(parts["arm_l"], joints["ombro_e"], 0.0, bob, t_ang + afa * sgn)
            if is_dress:
                skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, bob, ska * sgn, shear_x=0.04 * (ska / 3.5) * sgn)
                leg_b = R._xform_part(parts["leg_r"], joints["pe_d"], -3.0 * (lba / 18.0) * sgn, bob * 0.5, 0.0)
                leg_f = R._xform_part(parts["leg_l"], joints["pe_e"], -3.0 * (lfa / 18.0) * sgn, bob * 0.5, 0.0)
            else:
                skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, bob, ska * sgn)
                leg_b = R._xform_part(parts["leg_r"], joints["quadril_d"], 0.0, bob, lba * sgn)
                leg_f = R._xform_part(parts["leg_l"], joints["quadril_e"], 0.0, bob, lfa * sgn)
            stack = [("arm_r", arm_b), ("leg_r", leg_b), ("leg_l", leg_f), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_f)]
            frames.append(_compose_parts(stack))
    elif is_diag:
        # 3/4 diagonal: passada com ângulo moderado + balanço oposto dos braços
        # (bob, lean, leg_l_ang, leg_r_ang, arm_l_ang, arm_r_ang, skirt_shear)
        steps = [
            (0.0,  1.8, -11.0,  10.0,  12.0, -11.0,  0.04),
            (1.0,  2.2,  -6.0,   6.0,   7.0,  -6.0,  0.02),
            (-1.0, 1.2,   2.0,  -5.0,  -3.0,   4.0, -0.02),
            (0.0,  1.8,  10.0, -11.0, -11.0,  12.0, -0.04),
            (1.0,  2.2,   6.0,  -6.0,  -6.0,   7.0, -0.02),
            (-1.0, 1.2,  -5.0,   2.0,   4.0,  -3.0,  0.02),
        ]
        for bob, lean, lla, lra, ala, ara, ssh in steps:
            t_ang = lean * sgn
            torso = R._xform_part(parts["torso"], joints["cintura"], 0.0, bob, t_ang)
            head = R._xform_part(parts["head"], joints["pescoco"], 0.0, bob, -t_ang * 0.4)
            arm_l = R._xform_part(parts["arm_l"], joints["ombro_e"], 0.0, bob, t_ang + ala * sgn)
            arm_r = R._xform_part(parts["arm_r"], joints["ombro_d"], 0.0, bob, t_ang + ara * sgn)
            if is_dress:
                skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, bob, 0.0, shear_x=ssh * sgn)
                leg_l = R._xform_part(parts["leg_l"], joints["pe_e"], -2.0 * (lla / 11.0) * sgn, -1.5 if lla < -4 else 0.0, 0.0)
                leg_r = R._xform_part(parts["leg_r"], joints["pe_d"], -2.0 * (lra / 11.0) * sgn, -1.5 if lra < -4 else 0.0, 0.0)
                stack = [("leg_l", leg_l), ("leg_r", leg_r), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
            else:
                skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, bob, 0.0, shear_x=ssh * sgn)
                leg_l = R._xform_part(parts["leg_l"], joints["quadril_e"], 0.0, bob, lla * sgn)
                leg_r = R._xform_part(parts["leg_r"], joints["quadril_d"], 0.0, bob, lra * sgn)
                stack = [("leg_l", leg_l), ("leg_r", leg_r), ("torso", torso), ("skirt", skirt), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
            frames.append(_compose_parts(stack))
    else:
        # Frontal (S) e Costas (N): escorço vertical alternado nas pernas + balanço alternado de braços/ombros
        # (bob, torso_ang, leg_l_dy, leg_l_sy, leg_r_dy, leg_r_sy, arm_l_ang, arm_r_ang, skirt_shear)
        steps = [
            (0.0,  1.2,  1.0, 1.00, -1.5, 0.94,  9.0, -8.0,  0.03),
            (1.0,  0.8,  0.5, 1.00, -0.5, 0.97,  5.0, -4.0,  0.015),
            (-1.0, 0.0, -2.5, 0.91,  0.5, 1.00, -2.0,  2.0, -0.015),
            (0.0, -1.2, -1.5, 0.94,  1.0, 1.00, -8.0,  9.0, -0.03),
            (1.0, -0.8, -0.5, 0.97,  0.5, 1.00, -4.0,  5.0, -0.015),
            (-1.0, 0.0,  0.5, 1.00, -2.5, 0.91,  2.0, -2.0,  0.015),
        ]
        for bob, tang, ldy, lsy, rdy, rsy, ala, ara, ssh in steps:
            torso = R._xform_part(parts["torso"], joints["cintura"], 0.0, bob, tang)
            head = R._xform_part(parts["head"], joints["pescoco"], 0.0, bob, -tang * 0.5)
            arm_l = R._xform_part(parts["arm_l"], joints["ombro_e"], 0.0, bob, ala)
            arm_r = R._xform_part(parts["arm_r"], joints["ombro_d"], 0.0, bob, ara)
            skirt = R._xform_part(parts["skirt"], joints["cintura"], 0.0, bob, 0.0, shear_x=ssh)
            leg_l = R._xform_part(parts["leg_l"], joints["quadril_e"], 0.0, ldy, 0.0, scale_y=lsy)
            leg_r = R._xform_part(parts["leg_r"], joints["quadril_d"], 0.0, rdy, 0.0, scale_y=rsy)
            if is_dress:
                stack = [("leg_l", leg_l), ("leg_r", leg_r), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
            else:
                stack = [("leg_l", leg_l), ("leg_r", leg_r), ("torso", torso), ("skirt", skirt), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
            frames.append(_compose_parts(stack))
    return frames


def _animate_talk(
    parts: dict[str, Image.Image],
    joints: dict[str, tuple[float, float]],
    spec: dict,
) -> list[tuple[Image.Image, Image.Image]]:
    """5 quadros de interação / conversa frontal (`interacao_npc` · 220/180/250/190/240 ms)."""
    is_dress = spec["outfit"] == "dress"
    # (chest_dy, head_ang, arm_l_ang, arm_r_ang)
    poses = [
        (0.0,  0.0,  0.0,   0.0),
        (-0.5, 2.5, -14.0,  8.0),
        (-1.0, 3.5, -24.0, 14.0),
        (-0.5, 1.5, -12.0,  6.0),
        (0.0, -1.5,  -4.0,  2.0),
    ]
    frames: list[tuple[Image.Image, Image.Image]] = []
    for cdy, hang, ala, ara in poses:
        torso = R._xform_part(parts["torso"], joints["cintura"], 0.0, cdy, 0.0)
        head = R._xform_part(parts["head"], joints["pescoco"], 0.0, cdy, hang)
        arm_l = R._xform_part(parts["arm_l"], joints["ombro_e"], 0.0, cdy, ala)
        arm_r = R._xform_part(parts["arm_r"], joints["ombro_d"], 0.0, cdy, ara)
        skirt = parts["skirt"]
        leg_l = parts["leg_l"]
        leg_r = parts["leg_r"]
        if is_dress:
            stack = [("leg_l", leg_l), ("leg_r", leg_r), ("skirt", skirt), ("torso", torso), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
        else:
            stack = [("leg_l", leg_l), ("leg_r", leg_r), ("torso", torso), ("skirt", skirt), ("cabeca", head), ("arm_l", arm_l), ("arm_r", arm_r)]
        frames.append(_compose_parts(stack))
    return frames


def build_npc(npc_id: str) -> dict:
    spec = NPC_SPECS[npc_id]
    npc_dir = OUT_ROOT / npc_id
    npc_dir.mkdir(parents=True, exist_ok=True)
    raw_im = Image.open(spec["raw"])
    clean = VR._strip_magenta(raw_im)

    if spec["mode"] == "static":
        bb = clean.getbbox()
        assert bb is not None
        fig = clean.crop(bb)
        im = normalize_median(fig, W, H, target_h=spec["target_h"], foot_y=PIVOT[1])
        nrm = _build_static_volumetric_normal(im)
        im, nrm = _clamp_margin(im, nrm)
        out_png = npc_dir / f"{npc_id}.png"
        out_n = npc_dir / f"{npc_id}_n.png"
        out_js = npc_dir / f"{npc_id}.json"
        im.save(out_png)
        nrm.save(out_n)
        meta = {
            "image": f"{npc_id}.png",
            "size": {"w": W, "h": H},
            "frameSize": {"w": W, "h": H},
            "pivot": {"x": PIVOT[0], "y": PIVOT[1]},
            "pixelsPerUnit": PPU,
            "scale": 1,
            "frames": [{"frame": 0, "x": 0, "y": 0, "w": W, "h": H, "duration": 200}],
            "tags": [],
        }
        out_js.write_text(json.dumps(meta, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[static] {npc_id}: {W}x{H}, 1q, bbox={im.getbbox()}")
        return {"id": npc_id, "png": out_png, "n": out_n, "json": out_js, "frames": 1, "tags": 0}

    # Móvel: separa 5 vistas -> gera 8 direções -> monta 85 quadros (parado_* + andar_* + interacao_npc)
    figs = split_n_figures(clean, 5)
    if len(figs) != 5:
        raise RuntimeError(f"{npc_id}: esperava 5 figuras no turnaround, achou {len(figs)}")

    base_views: dict[str, Image.Image] = {}
    for d, fig in zip(BASE5_ORDER, figs):
        if d == "nl" and spec.get("flip_nl"):
            fig = fig.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        im = normalize_median(fig, W, H, target_h=spec["target_h"], foot_y=PIVOT[1])
        base_views[d] = im
        im.save(npc_dir / f"ref_{d}.png")

    # Deriva as 3 direções restantes (espelhamento horizontal limpo)
    views8: dict[str, Image.Image] = dict(base_views)
    views8["so"] = base_views["sl"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    views8["o"] = base_views["l"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    views8["no"] = base_views["nl"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    for d in ("so", "o", "no"):
        views8[d].save(npc_dir / f"ref_{d}.png")

    all_frames: list[tuple[Image.Image, Image.Image, int]] = []
    tags_meta: list[dict] = []

    seg_cache: dict[str, tuple[dict[str, Image.Image], dict[str, tuple[float, float]]]] = {}
    for d in DIR8_ORDER:
        seg_cache[d] = _segment_view(views8[d], d, spec)

    # Salva prancha bones + 8 direções estáticas para auditoria visual
    bones_strip = Image.new("RGBA", (W * 8, H), (30, 26, 24, 255))
    for i, d in enumerate(DIR8_ORDER):
        bones_strip.paste(views8[d], (i * W, 0), views8[d])
        bo = _draw_bones_overlay(seg_cache[d][1])
        bones_strip.paste(bo, (i * W, 0), bo)
    bones_strip.resize((W * 8 * 2, H * 2), Image.Resampling.NEAREST).save(npc_dir / f"{npc_id}_bones8.png")

    # 1. parado_<dir> (4q × 8)
    for d in DIR8_ORDER:
        start = len(all_frames)
        parts, joints = seg_cache[d]
        frs = _animate_idle(parts, joints, d, spec)
        for (im, nrm), dur in zip(frs, IDLE_DURS):
            all_frames.append((im, nrm, dur))
        tags_meta.append({"name": f"parado_{d}", "from": start, "to": len(all_frames) - 1, "loop": True})

    # 2. andar_<dir> (6q × 8)
    for d in DIR8_ORDER:
        start = len(all_frames)
        parts, joints = seg_cache[d]
        frs = _animate_walk(parts, joints, d, spec)
        for (im, nrm), dur in zip(frs, WALK_DURS):
            all_frames.append((im, nrm, dur))
        tags_meta.append({"name": f"andar_{d}", "from": start, "to": len(all_frames) - 1, "loop": True})

    # 3. interacao_npc (5q, frontal S)
    start = len(all_frames)
    parts_s, joints_s = seg_cache["s"]
    frs_talk = _animate_talk(parts_s, joints_s, spec)
    for (im, nrm), dur in zip(frs_talk, TALK_DURS):
        all_frames.append((im, nrm, dur))
    tags_meta.append({"name": "interacao_npc", "from": start, "to": len(all_frames) - 1, "loop": True})

    n_total = len(all_frames)
    sheet = Image.new("RGBA", (W * n_total, H), (0, 0, 0, 0))
    sheet_n = Image.new("RGBA", (W * n_total, H), (0, 0, 0, 0))
    frames_meta = []
    clips = 0
    for idx, (im, nrm, dur) in enumerate(all_frames):
        sheet.paste(im, (idx * W, 0))
        sheet_n.paste(nrm, (idx * W, 0))
        bb = im.getbbox()
        if bb and (bb[0] <= 0 or bb[1] <= 0 or bb[2] >= W or bb[3] >= H):
            clips += 1
        frames_meta.append({"frame": idx, "x": idx * W, "y": 0, "w": W, "h": H, "duration": dur})

    out_png = npc_dir / f"{npc_id}.png"
    out_n = npc_dir / f"{npc_id}_n.png"
    out_js = npc_dir / f"{npc_id}.json"
    sheet.save(out_png)
    sheet_n.save(out_n)
    meta = {
        "image": f"{npc_id}.png",
        "size": {"w": W * n_total, "h": H},
        "frameSize": {"w": W, "h": H},
        "pivot": {"x": PIVOT[0], "y": PIVOT[1]},
        "pixelsPerUnit": PPU,
        "scale": 1,
        "frames": frames_meta,
        "tags": tags_meta,
    }
    out_js.write_text(json.dumps(meta, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")

    # Também exporta tiras separadas de caminhada por direção (para o Paprika dar Play por direção se quiser)
    # e uma prancha visual 8×6 de caminhada para inspeção humana rápida
    prancha = Image.new("RGBA", (W * 6, H * 8), (30, 26, 24, 255))
    walk_offset = 32
    for di in range(8):
        for fi in range(6):
            im = all_frames[walk_offset + di * 6 + fi][0]
            prancha.paste(im, (fi * W, di * H), im)
    prancha.save(npc_dir / f"{npc_id}_walk8_prancha.png")

    print(f"[mobile] {npc_id}: {W*n_total}x{H}, {n_total}q, {len(tags_meta)} tags, clips={clips}")
    return {"id": npc_id, "png": out_png, "n": out_n, "json": out_js, "frames": n_total, "tags": len(tags_meta), "clips": clips}


def export_to_game(ids: list[str]) -> None:
    GAME_DIR.mkdir(parents=True, exist_ok=True)
    for npc_id in ids:
        src_dir = OUT_ROOT / npc_id
        for suf in (".png", "_n.png", ".json"):
            shutil.copy2(src_dir / f"{npc_id}{suf}", GAME_DIR / f"{npc_id}{suf}")
        print(f"  [export] {npc_id} -> assets/art/personagens/{npc_id}.{{png,_n.png,json}}")


def _png_data_url(p: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(p.read_bytes()).decode("ascii")


def paprika_push_piloto(ids: list[str]) -> None:
    """Atualiza os cards do piloto na Seção 10 de Personagens + adiciona Seção 11 (Piloto NPCs Síntese 5)."""
    p = L.PaprikaClient()
    ws_id = "2q7vet1rhb"
    page_id = "xr1dnrpqo8"
    batch = "npcs-sintese5-piloto"

    # 1. Atualiza os 3 cards na Seção 10 com os novos sprites Síntese 5 (88×128 @2x = 176×256 -> cabe em card!)
    # Espera: na Seção 10 os cards têm 200×312 e palco 176×232! Em 88×128 @2x dá 176×256 (passa 24px de 232),
    # então vamos ajustar os 3 cards do piloto OU atualizar a Seção 10 para 1x (88×128)? Não, 1x fica menor que os outros.
    # Solução limpa: aumentar o palco/altura dos 3 cards atualizados? Melhor ainda: na Seção 10, manter os 14 cards
    # alinhados na grade (200×312) com os 3 NPCs novos em pixelScale 2 alinhados em y=36 (176×256 cabe perfeitamente
    # dentro da altura 312 do card, ficando 12px abaixo do subtítulo e 20px acima do rodapé!) e criar a Seção 11
    # dedicada ao Piloto Síntese 5 com Rosa dos Ventos / Animações ao vivo em destaque para aprovação!
    for npc_id in ids:
        spec = NPC_SPECS[npc_id]
        card_id = f"npc_card_{npc_id}"
        got = p.call("get_nodes", {"workspaceId": ws_id, "ids": [card_id]})
        node = got.get("structuredContent", {}).get("nodes", [{}])[0]
        kids = node.get("children", [])
        if kids:
            kinfo = p.call("get_nodes", {"workspaceId": ws_id, "ids": kids}).get("structuredContent", {}).get("nodes", [])
            old_sp = [k["id"] for k in kinfo if k.get("type") == "sprite"]
            if old_sp:
                p.call("delete_nodes", {"workspaceId": ws_id, "ids": old_sp, "batch": batch})
            for k in kinfo:
                if k.get("name") == "s":
                    p.call("update_nodes", {
                        "workspaceId": ws_id,
                        "updates": [{"id": k["id"], "props": {"text": "Síntese 5 · PILOTO" + (" (1q)" if spec["mode"] == "static" else " (85q)"), "color": "#7ef0e0"}}],
                        "batch": batch,
                    })
                elif k.get("name") == "meta":
                    meta_txt = f"{npc_id} · 88×128 · 1q" if spec["mode"] == "static" else f"{npc_id} · 88×128 · 85q · 8 dir"
                    p.call("update_nodes", {
                        "workspaceId": ws_id,
                        "updates": [{"id": k["id"], "props": {"text": meta_txt}}],
                        "batch": batch,
                    })
            p.call("update_nodes", {
                "workspaceId": ws_id,
                "updates": [{"id": card_id, "props": {"stroke": {"color": "#7ef0e0", "width": 2}}}],
                "batch": batch,
            })
        png_path = OUT_ROOT / npc_id / f"{npc_id}.png"
        meta = json.loads(png_path.with_suffix(".json").read_text(encoding="utf-8"))
        nfr = len(meta["frames"])
        tags = [{"name": t["name"], "from": t["from"], "to": t["to"], "direction": "forward"} for t in meta.get("tags", [])]
        args = {
            "workspaceId": ws_id,
            "parentId": card_id,
            "name": f"{npc_id}_sintese5",
            "src": _png_data_url(png_path),
            "colorMode": "auto",
            "duration": int(meta["frames"][0].get("duration", 145)),
            "pixelScale": 2,
            "x": 12,
            "y": 38,
            "place": "none",
            "batch": batch,
        }
        if nfr > 1:
            args["slice"] = {"width": W, "height": H, "count": nfr}
        if tags:
            args["tags"] = tags
        p.call("import_sprite", args)
        print(f"  [paprika sec10] atualizado {npc_id}")

    # 2. Seção 11 · PILOTO NPCS SÍNTESE 5 (posicionado abaixo da Seção 10 — zero sobreposição!)
    y0 = 16500
    sec11_nodes = [
        {
            "type": "frame",
            "id": "sec11_npc_piloto_hdr",
            "name": "sec11_npc_piloto_hdr",
            "x": 40,
            "y": y0,
            "width": 1520,
            "height": 100,
            "fill": "#281d17",
            "radius": 10,
            "stroke": {"color": "#7ef0e0", "width": 2},
            "clip": True,
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24, 14, 24], "align": "start", "justify": "start", "wrap": False},
            "children": [
                {"type": "text", "id": "sec11_t", "name": "t", "text": "11 · PILOTO NPCS SÍNTESE 5 — APROVAÇÃO ANTES DE ESCALAR OS 14 (88×128 @ 72 ppu)", "fontSize": 20, "fontWeight": 700, "color": "#7ef0e0"},
                {"type": "text", "id": "sec11_s", "name": "s", "text": "Mestre de Classes (estático · 1q) + Ferreiro Bruno & Curandeira Ilsa (móveis · 8 direções: parado_* 4q + andar_* 6q + interacao_npc 5q = 85q) · paleta mestre estrita · 0 defeitos pixely · normal maps _n.png.", "fontSize": 12, "fontWeight": 400, "color": "#e9dfc6"},
            ],
        },
    ]

    # 3 cards grandes em destaque (@3x = 264×384, igual aos Vagantes da Seção 1!)
    card_w = 492
    card_h = 476
    y_cards = y0 + 124
    for idx, npc_id in enumerate(ids):
        spec = NPC_SPECS[npc_id]
        cx = 40 + idx * (card_w + 22)
        sec11_nodes.append({
            "type": "frame",
            "id": f"piloto_npc_hero_{npc_id}",
            "name": f"Piloto Síntese 5 · {spec['nome']}",
            "x": cx,
            "y": y_cards,
            "width": card_w,
            "height": card_h,
            "fill": "#2a231f",
            "radius": 10,
            "stroke": {"color": "#7ef0e0" if spec["mode"] == "mobile" else "$latao_300", "width": 2},
            "clip": True,
            "children": [
                {"type": "text", "name": "t", "x": 18, "y": 14, "text": spec["nome"], "fontSize": 16, "fontWeight": 700, "color": "#f4ecdc"},
                {"type": "text", "name": "s", "x": 18, "y": 36, "text": spec["sub"], "fontSize": 11, "fontWeight": 400, "color": "#d8bc7c"},
                {"type": "frame", "name": "palco", "x": 18, "y": 58, "width": 456, "height": 392, "fill": "#221d1a", "radius": 8},
                {"type": "text", "name": "meta", "x": 18, "y": 454, "text": "Escala 3× (264×384) · mesma escala da Seção 1 (Vagantes) · Play nas tags!", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })

    p.call("create_nodes", {
        "workspaceId": ws_id,
        "parentId": page_id,
        "nodes": sec11_nodes,
        "place": "none",
        "upsert": True,
        "batch": batch,
    })

    for npc_id in ids:
        hero_id = f"piloto_npc_hero_{npc_id}"
        got = p.call("get_nodes", {"workspaceId": ws_id, "ids": [hero_id]})
        node = got.get("structuredContent", {}).get("nodes", [{}])[0]
        kids = node.get("children", [])
        if kids:
            kinfo = p.call("get_nodes", {"workspaceId": ws_id, "ids": kids}).get("structuredContent", {}).get("nodes", [])
            old_sp = [k["id"] for k in kinfo if k.get("type") == "sprite"]
            if old_sp:
                p.call("delete_nodes", {"workspaceId": ws_id, "ids": old_sp, "batch": batch})
        png_path = OUT_ROOT / npc_id / f"{npc_id}.png"
        meta = json.loads(png_path.with_suffix(".json").read_text(encoding="utf-8"))
        nfr = len(meta["frames"])
        tags = [{"name": t["name"], "from": t["from"], "to": t["to"], "direction": "forward"} for t in meta.get("tags", [])]
        args = {
            "workspaceId": ws_id,
            "parentId": hero_id,
            "name": f"hero_{npc_id}",
            "src": _png_data_url(png_path),
            "colorMode": "auto",
            "duration": int(meta["frames"][0].get("duration", 145)),
            "pixelScale": 3,
            "x": 114,
            "y": 62,
            "place": "none",
            "batch": batch,
        }
        if nfr > 1:
            args["slice"] = {"width": W, "height": H, "count": nfr}
        if tags:
            args["tags"] = tags
        p.call("import_sprite", args)

    # Pranchas de 8 direções + overlay de ossos (`bones`) para os 2 NPCs móveis logo abaixo!
    y_bones = y_cards + card_h + 28
    for idx, npc_id in enumerate([i for i in ids if NPC_SPECS[i]["mode"] == "mobile"]):
        bones_png = OUT_ROOT / npc_id / f"{npc_id}_bones8.png"
        walk_png = OUT_ROOT / npc_id / f"{npc_id}_walk8_prancha.png"
        # Prancha 8 dir + bones (1408×256)
        p.call("create_nodes", {
            "workspaceId": ws_id,
            "parentId": page_id,
            "nodes": [{
                "type": "text",
                "id": f"piloto_bones_lbl_{npc_id}",
                "name": f"piloto_bones_lbl_{npc_id}",
                "x": 40,
                "y": y_bones,
                "text": f"▶ {NPC_SPECS[npc_id]['nome']} — 8 Direções (S · SL · L · NL · N · NO · O · SO) + Overlay de Ossos (`bones`)",
                "fontSize": 14,
                "fontWeight": 700,
                "color": "#d8bc7c",
            }],
            "place": "none",
            "upsert": True,
            "batch": batch,
        })
        p.call("import_image", {
            "workspaceId": ws_id,
            "parentId": page_id,
            "src": _png_data_url(bones_png),
            "x": 40,
            "y": y_bones + 24,
            "width": 1520,
            "rendering": "pixelated",
            "place": "none",
            "label": f"Bones8 · {npc_id}",
            "batch": batch,
        })
        y_bones += 304

    print("Paprika Seção 10 + Seção 11 (Piloto NPCs Síntese 5) atualizadas!")


def paprika_push_all(ids: list[str]) -> None:
    """Atualiza todos os cards da Seção 10 de Personagens para Síntese 5 (88×128 @ 72 ppu)."""
    p = L.PaprikaClient()
    ws_id = "2q7vet1rhb"
    page_id = "xr1dnrpqo8"
    batch = "npcs-sintese5-all14"

    # Atualiza header da Seção 10 para refletir o contrato definitivo 14/14 Síntese 5
    p.call("update_nodes", {
        "workspaceId": ws_id,
        "updates": [
            {
                "id": "sec10_npcs_title",
                "props": {"text": "10 · NPCS DA VILA — 14/14 SÍNTESE 5 (88×128 px · 72 ppu · 1 ESTÁTICO + 13 MÓVEIS 8 DIR)"},
            },
            {
                "id": "sec10_npcs_sub",
                "props": {"text": "Todos os 13 aldeões de data/npcs/*.json redesenhados em 8 direções (parado_* 4q + andar_* 6q + interacao_npc 5q = 85q) + Mestre de Classes estático (1q) · paleta mestre estrita · 0 defeitos pixely · _n.png OpenGL."},
            },
            {
                "id": "sec10_npcs_header",
                "props": {"stroke": {"color": "#7ef0e0", "width": 2}},
            },
        ],
        "batch": batch,
    })

    for npc_id in ids:
        spec = NPC_SPECS[npc_id]
        card_id = f"npc_card_{npc_id}"
        got = p.call("get_nodes", {"workspaceId": ws_id, "ids": [card_id]})
        node = got.get("structuredContent", {}).get("nodes", [{}])[0]
        kids = node.get("children", [])
        if kids:
            kinfo = p.call("get_nodes", {"workspaceId": ws_id, "ids": kids}).get("structuredContent", {}).get("nodes", [])
            old_sp = [k["id"] for k in kinfo if k.get("type") == "sprite"]
            if old_sp:
                p.call("delete_nodes", {"workspaceId": ws_id, "ids": old_sp, "batch": batch})
            for k in kinfo:
                if k.get("name") == "s":
                    short_sub = spec["sub"].replace(" · Síntese 5 · 85q (8 dir)", "").replace(" · Síntese 5 · Estático (1q)", "").replace(" · Síntese 5 · 85q", "")
                    badge = " · 1q" if spec["mode"] == "static" else " · 85q"
                    p.call("update_nodes", {
                        "workspaceId": ws_id,
                        "updates": [{"id": k["id"], "props": {"text": f"{short_sub}{badge}", "color": "#7ef0e0" if spec["mode"] == "mobile" else "$latao_300"}}],
                        "batch": batch,
                    })
                elif k.get("name") == "meta":
                    meta_txt = f"{npc_id} · 88×128 · 1q · DEF" if spec["mode"] == "static" else f"{npc_id} · 88×128 · 85q · 8 dir"
                    p.call("update_nodes", {
                        "workspaceId": ws_id,
                        "updates": [{"id": k["id"], "props": {"text": meta_txt}}],
                        "batch": batch,
                    })
            p.call("update_nodes", {
                "workspaceId": ws_id,
                "updates": [{"id": card_id, "props": {"stroke": {"color": "#2fb8b4" if spec["mode"] == "mobile" else "$latao_300", "width": 1.5}}}],
                "batch": batch,
            })
        png_path = OUT_ROOT / npc_id / f"{npc_id}.png"
        meta = json.loads(png_path.with_suffix(".json").read_text(encoding="utf-8"))
        nfr = len(meta["frames"])
        tags = [{"name": t["name"], "from": t["from"], "to": t["to"], "direction": "forward"} for t in meta.get("tags", [])]
        args = {
            "workspaceId": ws_id,
            "parentId": card_id,
            "name": f"{npc_id}_sintese5",
            "src": _png_data_url(png_path),
            "colorMode": "auto",
            "duration": int(meta["frames"][0].get("duration", 145)),
            "pixelScale": 2,
            "x": 12,
            "y": 38,
            "place": "none",
            "batch": batch,
        }
        if nfr > 1:
            args["slice"] = {"width": W, "height": H, "count": nfr}
        if tags:
            args["tags"] = tags
        p.call("import_sprite", args)
        print(f"  [paprika sec10] {npc_id} ({nfr}q)")

    # Atualiza título da Seção 11 para refletir piloto aprovado (referência de escala 3× + bones)
    p.call("update_nodes", {
        "workspaceId": ws_id,
        "updates": [
            {"id": "sec11_t", "props": {"text": "11 · DESTAQUE 3× & RIG 8 DIREÇÕES — NPCS SÍNTESE 5 (PILOTO APROVADO · 14/14 APLICADOS NA SEÇÃO 10)"}},
        ],
        "batch": batch,
    })
    print("Paprika Seção 10 atualizada para 14/14 NPCs Síntese 5!")


def _simular_sprite_lit_godot(
    albedo: Image.Image,
    normal: Image.Image,
    light_dir: tuple[float, float, float],
    light_color: tuple[float, float, float],
    ambient_color: tuple[float, float, float],
    rim_color: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> Image.Image:
    """Reproduz exatamente a equação de luz de `src/client/sprite_lit.gdshader` (Godot):
      wrap = 0.5, terminator_softness = 0.6, terminator_tint = (0.55, 0.28, 0.12), terminator_strength = 0.35.
    """
    lx, ly, lz = light_dir
    ln = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ln, ly / ln, lz / ln
    wrap = 0.5
    term_soft = 0.6
    term_str = 0.35
    tt_r, tt_g, tt_b = 0.55, 0.28, 0.12
    lr, lg, lb = light_color
    ar, ag, ab = ambient_color
    rr_c, rg_c, rb_c = rim_color

    def smoothstep(e0: float, e1: float, x: float) -> float:
        t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
        return t * t * (3.0 - 2.0 * t)

    w, h = albedo.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    apx = albedo.load()
    npx = normal.load()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = apx[x, y]
            if a == 0:
                continue
            nr, ng, nb, na = npx[x, y]
            if na == 0:
                opx[x, y] = (r, g, b, 255)
                continue
            nx = (nr / 255.0) * 2.0 - 1.0
            ny = (ng / 255.0) * 2.0 - 1.0
            nz = (nb / 255.0) * 2.0 - 1.0
            ndl = nx * lx + ny * ly + nz * lz
            wv = max(0.0, min(1.0, (ndl + wrap) / (1.0 + wrap)))
            sm = smoothstep(0.0, term_soft, wv)
            d = sm * (1.0 - 0.35 + 0.35 * wv)
            band = wv * (1.0 - sm) * 4.0
            # Rim suave nas bordas laterais para luar/contraluz
            rim = ((1.0 - max(0.0, nz)) ** 1.8) * 0.55
            fr = ar + lr * (d + band * term_str * tt_r) + rim * rr_c
            fg = ag + lg * (d + band * term_str * tt_g) + rim * rg_c
            fb = ab + lb * (d + band * term_str * tt_b) + rim * rb_c
            opx[x, y] = (
                max(0, min(255, int(round(r * fr)))),
                max(0, min(255, int(round(g * fg)))),
                max(0, min(255, int(round(b * fb)))),
                255,
            )
    return out


def rebuild_volumetria_all(ids: list[str] | None = None) -> int:
    """Reconstrói os normal maps volumétricos (`_n.png`) de todos os 14 NPCs direto das referências
    normalizadas em `docs/arte/personagens/npcs/<id>/`, exporta para `assets/art/personagens/`,
    audita 14/14 com `pixely v0.4.0 --normal-map` e gera as pranchas de simulação de luz 2.5D."""
    import subprocess
    targets = ids or list(NPC_SPECS.keys())
    fails = 0
    for npc_id in targets:
        spec = NPC_SPECS[npc_id]
        npc_dir = OUT_ROOT / npc_id
        if spec["mode"] == "static":
            im = Image.open(npc_dir / f"{npc_id}.png").convert("RGBA")
            nrm = _build_static_volumetric_normal(im)
            im, nrm = _clamp_margin(im, nrm)
            im.save(npc_dir / f"{npc_id}.png")
            nrm.save(npc_dir / f"{npc_id}_n.png")
        else:
            views8 = {d: Image.open(npc_dir / f"ref_{d}.png").convert("RGBA") for d in DIR8_ORDER}
            seg_cache = {d: _segment_view(views8[d], d, spec) for d in DIR8_ORDER}
            all_n: list[Image.Image] = []
            all_a: list[Image.Image] = []
            for d in DIR8_ORDER:
                for im, nrm in _animate_idle(seg_cache[d][0], seg_cache[d][1], d, spec):
                    all_a.append(im)
                    all_n.append(nrm)
            for d in DIR8_ORDER:
                for im, nrm in _animate_walk(seg_cache[d][0], seg_cache[d][1], d, spec):
                    all_a.append(im)
                    all_n.append(nrm)
            for im, nrm in _animate_talk(seg_cache["s"][0], seg_cache["s"][1], spec):
                all_a.append(im)
                all_n.append(nrm)
            n_total = len(all_a)
            sheet = Image.new("RGBA", (W * n_total, H), (0, 0, 0, 0))
            sheet_n = Image.new("RGBA", (W * n_total, H), (0, 0, 0, 0))
            for idx, (im, nrm) in enumerate(zip(all_a, all_n)):
                sheet.paste(im, (idx * W, 0))
                sheet_n.paste(nrm, (idx * W, 0))
            sheet.save(npc_dir / f"{npc_id}.png")
            sheet_n.save(npc_dir / f"{npc_id}_n.png")

        # Exporta imediatamente para o jogo
        export_to_game([npc_id])
        p_game = GAME_DIR / f"{npc_id}.png"
        n_game = GAME_DIR / f"{npc_id}_n.png"
        chk = subprocess.run(
            [
                "pixely", "checar", str(p_game),
                "--realismo", "realista",
                "--paleta", str(L.PALETTE_GPL),
                "--sheet", f"{W}x{H}",
                "--normal-map", str(n_game),
            ],
            capture_output=True, text=True, check=False,
        )
        nm = json.loads(chk.stdout).get("normal_map", {}) if chk.stdout.strip().startswith("{") else {}
        if chk.returncode != 0 or not nm.get("valido", False):
            fails += 1
            print(f"[FAIL] {npc_id}: rc={chk.returncode} nm={nm}")
        else:
            print(f"[OK]   {npc_id:20s} | pixely v0.4 normal_map valido=True | b={nm.get('b_medio')} | dxy={nm.get('desvio_xy')}")

    gerar_pranchas_luz_npcs()
    print(f"Volumetria & luz dos {len(targets)} NPCs concluída | falhas={fails}")
    return fails


def gerar_pranchas_luz_npcs() -> tuple[Path, Path]:
    """Gera duas pranchas de Simulação de Luz 2.5D (`sprite_lit.gdshader`) e Volumetria (`_n.png`):
      1) `prancha_luz_destaque_npcs.png`: 4 NPCs em destaque @ 2× com 5 passes de iluminação.
      2) `prancha_luz_todos_14_npcs.png`: Todos os 14 NPCs (Albedo + Normal `_n` + Sol + Lanterna Noturna).
    """
    SUN_DAY = ((-0.62, 0.52, 0.58), (1.08, 1.00, 0.88), (0.34, 0.32, 0.30), (0.0, 0.0, 0.0))
    LANTERN = ((0.76, 0.14, 0.63), (1.30, 0.82, 0.36), (0.16, 0.17, 0.24), (0.12, 0.18, 0.30))
    MOONLIT = ((-0.52, 0.62, 0.58), (0.62, 0.78, 1.06), (0.18, 0.21, 0.30), (0.28, 0.45, 0.65))

    def load_frame0(npc_id: str) -> tuple[Image.Image, Image.Image]:
        a = Image.open(GAME_DIR / f"{npc_id}.png").convert("RGBA").crop((0, 0, W, H))
        n = Image.open(GAME_DIR / f"{npc_id}_n.png").convert("RGBA").crop((0, 0, W, H))
        return a, n

    # --- Prancha 12A: 4 NPCs em destaque @ 2× (5 colunas: Albedo, Normal _n, Sol Manhã, Lanterna Noturna, Luar Frio) ---
    featured = ["mestre_de_classes", "aldeao_ferreiro", "aldeao_curandeira", "aldeao_guarda"]
    sc = 2
    cw, ch = W * sc, H * sc  # 176 x 256
    pad = 12
    lbl_w = 210
    bw_a = lbl_w + 5 * (cw + pad) + pad
    bh_a = 48 + len(featured) * (ch + 16) + 12
    board_a = Image.new("RGBA", (bw_a, bh_a), (26, 21, 18, 255))
    da = ImageDraw.Draw(board_a)
    da.text(
        (14, 10),
        "SIMULACAO DE LUZ 2.5D (SHADER REAL sprite_lit.gdshader) & VOLUMETRIA _n.png - DESTAQUE 2x (4 NPCS-CHAVE)",
        fill=(126, 240, 224, 255),
    )
    hdrs_a = ["1. Albedo (Base)", "2. Normal OpenGL (_n)", "3. Sol Manha (Alto-Esq)", "4. Lanterna Noturna (Dir)", "5. Luar Frio + Rim"]
    for ci, h_txt in enumerate(hdrs_a):
        da.text((lbl_w + pad + ci * (cw + pad) + 4, 28), h_txt, fill=(216, 188, 124, 255))

    def _ascii(txt: str) -> str:
        import unicodedata
        return "".join(c for c in unicodedata.normalize("NFKD", txt) if not unicodedata.combining(c))

    for ri, nid in enumerate(featured):
        spec = NPC_SPECS[nid]
        ry = 48 + ri * (ch + 16)
        da.rectangle([12, ry, lbl_w - 6, ry + ch - 1], fill=(34, 28, 24, 255), outline=(47, 184, 180, 255))
        da.text((22, ry + 86), _ascii(spec["nome"]), fill=(244, 236, 220, 255))
        da.text((22, ry + 106), f"id: {nid}", fill=(126, 240, 224, 255))
        da.text((22, ry + 124), f"outfit: {spec['outfit']}", fill=(216, 188, 124, 255))
        da.text((22, ry + 142), "OpenGL +Y up + relevo", fill=(180, 168, 148, 255))
        a, n = load_frame0(nid)
        passes = [
            (a, (38, 32, 28, 255)),
            (n, (30, 26, 24, 255)),
            (_simular_sprite_lit_godot(a, n, *SUN_DAY), (44, 38, 32, 255)),
            (_simular_sprite_lit_godot(a, n, *LANTERN), (24, 20, 22, 255)),
            (_simular_sprite_lit_godot(a, n, *MOONLIT), (18, 22, 32, 255)),
        ]
        for ci, (pim, bg_c) in enumerate(passes):
            x0 = lbl_w + pad + ci * (cw + pad)
            da.rectangle([x0, ry, x0 + cw - 1, ry + ch - 1], fill=bg_c, outline=(82, 66, 48, 255))
            board_a.alpha_composite(pim.resize((cw, ch), Image.Resampling.NEAREST), (x0, ry))

    out_a = OUT_ROOT / "prancha_luz_destaque_npcs.png"
    board_a.save(out_a)
    print(f"prancha luz destaque salva: {out_a.relative_to(ROOT)} ({bw_a}x{bh_a})")

    # --- Prancha 12B: Matriz completa dos 14 NPCs (2 colunas de 7 NPCs × 4 passes @ 1×: Albedo, _n, Sol, Lanterna) ---
    all_ids = list(NPC_SPECS.keys())
    col_lbl_w = 178
    slot_w = col_lbl_w + 4 * (W + 6) + 12  # 566 px por NPC
    bw_b = 2 * slot_w + 3 * 16  # 1180 px
    bh_b = 48 + 7 * (H + 12) + 14
    board_b = Image.new("RGBA", (bw_b, bh_b), (26, 21, 18, 255))
    db = ImageDraw.Draw(board_b)
    db.text(
        (16, 10),
        "MATRIZ COMPLETA 14/14 NPCS - VOLUMETRIA _n.png (OPENGL +Y UP + MICRO-RELEVO) & SIMULACAO SOL / LANTERNA",
        fill=(216, 188, 124, 255),
    )
    for half in range(2):
        hx = 16 + half * (slot_w + 16)
        for ci, lbl in enumerate(("Albedo", "Normal _n", "Sol 2.5D", "Lanterna")):
            db.text((hx + col_lbl_w + ci * (W + 6) + 6, 28), lbl, fill=(126, 240, 224, 255))

    for idx, nid in enumerate(all_ids):
        spec = NPC_SPECS[nid]
        half = idx // 7
        row = idx % 7
        hx = 16 + half * (slot_w + 16)
        ry = 48 + row * (H + 12)
        db.rectangle([hx, ry, hx + col_lbl_w - 8, ry + H - 1], fill=(34, 28, 24, 255), outline=(74, 58, 44, 255))
        db.text((hx + 8, ry + 34), _ascii(spec["nome"]), fill=(244, 236, 220, 255))
        db.text((hx + 8, ry + 54), nid, fill=(126, 240, 224, 255))
        db.text((hx + 8, ry + 72), f"{spec['outfit']} - {'1q' if spec['mode'] == 'static' else '85q'}", fill=(190, 178, 158, 255))
        a, n = load_frame0(nid)
        passes = [
            (a, (38, 32, 28, 255)),
            (n, (30, 26, 24, 255)),
            (_simular_sprite_lit_godot(a, n, *SUN_DAY), (44, 38, 32, 255)),
            (_simular_sprite_lit_godot(a, n, *LANTERN), (24, 20, 22, 255)),
        ]
        for ci, (pim, bg_c) in enumerate(passes):
            x0 = hx + col_lbl_w + ci * (W + 6)
            db.rectangle([x0, ry, x0 + W - 1, ry + H - 1], fill=bg_c, outline=(72, 56, 42, 255))
            board_b.alpha_composite(pim, (x0, ry))

    out_b = OUT_ROOT / "prancha_luz_todos_14_npcs.png"
    board_b.save(out_b)
    print(f"prancha luz 14 NPCs salva: {out_b.relative_to(ROOT)} ({bw_b}x{bh_b})")
    return out_a, out_b


def paprika_push_luz() -> None:
    """Publica a Seção 12 (Simulação de Luz 2.5D & Volumetria dos 14 NPCs) abaixo da Seção 11 no Paprika."""
    p = L.PaprikaClient()
    ws_id = "2q7vet1rhb"
    page_id = "xr1dnrpqo8"

    # Remove nós anteriores da Seção 12 para idempotência
    got = p.call("get_nodes", {"workspaceId": ws_id, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if kids:
        kinfo = p.call("get_nodes", {"workspaceId": ws_id, "ids": kids}).get("structuredContent", {}).get("nodes", [])
        to_del = [
            n["id"] for n in kinfo
            if any(n.get("name", "").startswith(pref) for pref in ("sec12_npc_luz", "NpcLuz ·"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": ws_id, "ids": to_del, "batch": "npcs-luz-reset"})

    out_a = OUT_ROOT / "prancha_luz_destaque_npcs.png"
    out_b = OUT_ROOT / "prancha_luz_todos_14_npcs.png"
    if not out_a.exists() or not out_b.exists():
        gerar_pranchas_luz_npcs()
    im_a = Image.open(out_a)
    im_b = Image.open(out_b)

    batch = "npcs-luz-volumetria-v1"
    y0 = 19560  # abaixo da Seção 11 (que termina em y=19494)

    p.call("create_nodes", {
        "workspaceId": ws_id,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "frame",
            "name": "sec12_npc_luz_hdr",
            "x": 40,
            "y": y0,
            "width": 1520,
            "height": 98,
            "fill": "#281d17",
            "radius": 10,
            "stroke": {"color": "#7ef0e0", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {"type": "text", "name": "t", "text": "12 · SIMULAÇÃO DE LUZ 2.5D & VOLUMETRIA DOS 14 NPCS (`_n.png` · OPENGL +Y UP · SHADER `sprite_lit.gdshader`)", "fontSize": 19, "fontWeight": 700, "color": "#7ef0e0"},
                {"type": "text", "name": "s", "width": 1472, "text": "Normal maps volumétricos por subparte (domo esférico na cabeça, torso cilíndrico, dobras verticais em saias/mantos, membros independentes + micro-relevo escultórico do albedo) ligados em runtime nos 14 NPCs · 14/14 válidos no pixely v0.4.0 --normal-map.", "fontSize": 12, "color": "#e9dfc6"},
            ],
        }],
    })

    ya = y0 + 118
    res_a = p.call("import_image", {
        "workspaceId": ws_id,
        "parentId": page_id,
        "src": _png_data_url(out_a),
        "x": 40,
        "y": ya,
        "width": im_a.width,
        "rendering": "pixelated",
        "place": "none",
        "label": "NpcLuz · Destaque 2x (4 NPCs · 5 Passes de Luz)",
        "batch": batch,
    })
    id_a = res_a["structuredContent"]["roots"][0]["id"]
    p.call("update_nodes", {
        "workspaceId": ws_id,
        "updates": [{"id": id_a, "props": {"name": "NpcLuz · Destaque 2x (4 NPCs · 5 Passes de Luz)"}}],
        "batch": batch,
    })

    yb = ya + im_a.height + 28
    res_b = p.call("import_image", {
        "workspaceId": ws_id,
        "parentId": page_id,
        "src": _png_data_url(out_b),
        "x": 40,
        "y": yb,
        "width": im_b.width,
        "rendering": "pixelated",
        "place": "none",
        "label": "NpcLuz · Matriz Completa 14/14 NPCs (Albedo · _n · Sol · Lanterna)",
        "batch": batch,
    })
    id_b = res_b["structuredContent"]["roots"][0]["id"]
    p.call("update_nodes", {
        "workspaceId": ws_id,
        "updates": [{"id": id_b, "props": {"name": "NpcLuz · Matriz Completa 14/14 NPCs (Albedo · _n · Sol · Lanterna)"}}],
        "batch": batch,
    })

    p.call("release_nodes", {})
    print(f"Paprika Seção 12 (Simulação de Luz 2.5D & Volumetria dos 14 NPCs) publicada em y={y0}..{yb + im_b.height}!")


def main(argv: list[str]) -> None:
    cmd = argv[0] if argv else "piloto"
    if cmd == "piloto":
        for nid in PILOTO_IDS:
            build_npc(nid)
    elif cmd == "build":
        if len(argv) < 2 or argv[1] == "all":
            ids = list(NPC_SPECS.keys())
        elif argv[1] == "lote_a":
            ids = LOTE_A_IDS
        elif argv[1] == "lote_b":
            ids = LOTE_B_IDS
        else:
            ids = argv[1:]
        for nid in ids:
            build_npc(nid)
    elif cmd == "exportar":
        ids = list(NPC_SPECS.keys()) if (len(argv) < 2 or argv[1] == "all") else (PILOTO_IDS if argv[1] == "piloto" else argv[1:])
        export_to_game(ids)
    elif cmd == "volumetria":
        ids = None if len(argv) < 2 or argv[1] == "all" else argv[1:]
        rc = rebuild_volumetria_all(ids)
        if rc != 0:
            raise SystemExit(1)
    elif cmd == "paprika-luz":
        paprika_push_luz()
    elif cmd == "paprika":
        if len(argv) >= 2 and argv[1] == "all":
            paprika_push_all(list(NPC_SPECS.keys()))
        elif len(argv) >= 2 and argv[1] == "restantes":
            paprika_push_all(LOTE_A_IDS + LOTE_B_IDS)
        else:
            ids = PILOTO_IDS if (len(argv) < 2 or argv[1] == "piloto") else argv[1:]
            paprika_push_piloto(ids)
    else:
        print("Uso: python3 tools/art/npcs_sintese.py [piloto|build all|exportar all|volumetria|paprika-luz|paprika all]")


if __name__ == "__main__":
    main(sys.argv[1:])
