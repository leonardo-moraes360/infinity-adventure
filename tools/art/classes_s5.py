"""Gerador Síntese 5 das 5 Classes Evoluídas (M e F = 10 spritesheets definitivas 88×128, 72 ppu):
  - Guerreiro (`guerreiro_m`, `guerreiro_f`) — Sem Graça · aço + carmesim · capacete de aba, ombreiras largas, escudo e espada larga
  - Arqueiro  (`arqueiro_m`,  `arqueiro_f`)  — Sem Graça · verde-musgo + couro · capuz de caçador, aljava nas costas e arco longo alto
  - Mago      (`mago_m`,      `mago_f`)      — Com Graça · índigo + dourado · chapéu pontudo de aba larga, gola alta e cajado de afinidade
  - Curador   (`curador_m`,   `curador_f`)   — Com Graça · marfim + verde-sálvia · sobrecasaca clara, estola e cajado de folha luminosa
  - Invocador (`invocador_m`, `invocador_f`) — Com Graça · ameixa sombria + ciano · capuz em ponta, mangas largas e grimório espectral

Cada personagem exporta 291 quadros / 58 tags em atlas 2D compacto (`16×19 = 1408×2432 px`) com:
  - 10 animações canônicas (51q) + 6 ações completas em 8 direções (`idle_1`, `andar`, `corrida`, `ataque`, `defesa`, `esquiva` · 240q)
  - Normal maps volumétricos OpenGL (`+Y up`, `*_n.png`), 100% na paleta mestre e 0 cortes de borda.

Uso:
    python3 tools/art/classes_s5.py exportar      # exporta as 10 sheets + audita pixely v0.4.0 --normal-map
    python3 tools/art/classes_s5.py pranchas      # gera pranchas de silhueta + 8 direções (M e F)
    python3 tools/art/classes_s5.py paprika-push  # publica Seção 15 no Paprika (Personagens, y=25780)
    python3 tools/art/classes_s5.py tudo          # exportar + pranchas
"""
from __future__ import annotations

import base64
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
import vagante_actions8 as A8  # noqa: E402
import vagante_anims as A  # noqa: E402
import vagante_modulares8 as M8  # noqa: E402
import vagante_rig as R  # noqa: E402
import vagante_walk8 as W8  # noqa: E402

W, H = R.W, R.H
CORPO_DIR = ROOT / "assets" / "art" / "personagens" / "corpo"
OUT_DIR = ROOT / "docs" / "arte" / "personagens" / "classes_s5"

# Paleta 100% snapped para `paleta_itens.gpl`
OUT_C = (*R._pal_rgb("#17100f"), 255)
RAMPS = {
    "steel":   [R._pal_rgb(h) for h in ("#30323e", "#4a4d5c", "#767486", "#9f9daa", "#c8d1d6")],
    "crimson": [R._pal_rgb(h) for h in ("#4e141c", "#692824", "#8a3a34", "#bc433f")],
    "forest":  [R._pal_rgb(h) for h in ("#28221a", "#363f2a", "#424e2f", "#5d6f3c", "#7d8a52")],
    "leather": [R._pal_rgb(h) for h in ("#28221a", "#473525", "#704a36", "#a8844a")],
    "indigo":  [R._pal_rgb(h) for h in ("#1f242f", "#2d364e", "#2e4a74", "#56678a")],
    "ivory":   [R._pal_rgb(h) for h in ("#786c58", "#968d76", "#bfb69e", "#d8d2c4", "#f4ecd0")],
    "sage":    [R._pal_rgb(h) for h in ("#234d2f", "#346a3e", "#5a9a5a", "#74c462")],
    "plum":    [R._pal_rgb(h) for h in ("#1c1c24", "#31273a", "#473a51", "#60506a")],
    "gold":    [R._pal_rgb(h) for h in ("#76602f", "#a8844a", "#d8bc7c", "#ecdcb8")],
    "cyan":    [R._pal_rgb(h) for h in ("#1a6e78", "#2fb8b4", "#7ef0e0", "#e6fff8")],
    "fire":    [R._pal_rgb(h) for h in ("#7e3028", "#c06212", "#ea8a40", "#f0d060")],
    "boots":   [R._pal_rgb(h) for h in ("#1b140d", "#2a1e16", "#473525", "#554231")],
}

CLASS_ORDER = ["guerreiro", "arqueiro", "mago", "curador", "invocador"]
CLASS_SPECS: dict[str, dict] = {
    "guerreiro": {
        "label": "GUERREIRO",
        "is_grace": False,
        "base_set": "trincheira",
        "torso_ramp": "steel",
        "coat_ramp": "crimson",
        "arm_ramp": "steel",
        "leg_ramp": "steel",
        "boot_ramp": "steel",
        "accent_ramp": "crimson",
        "fx_theme": "steel",
    },
    "arqueiro": {
        "label": "ARQUEIRO",
        "is_grace": False,
        "base_set": "trincheira",
        "torso_ramp": "forest",
        "coat_ramp": "forest",
        "arm_ramp": "forest",
        "leg_ramp": "leather",
        "boot_ramp": "boots",
        "accent_ramp": "leather",
        "fx_theme": "arrow",
    },
    "mago": {
        "label": "MAGO",
        "is_grace": True,
        "base_set": "academia",
        "torso_ramp": "indigo",
        "coat_ramp": "indigo",
        "arm_ramp": "indigo",
        "leg_ramp": "plum",
        "boot_ramp": "boots",
        "accent_ramp": "gold",
        "fx_theme": "affinity",
    },
    "curador": {
        "label": "CURADOR",
        "is_grace": True,
        "base_set": "academia",
        "torso_ramp": "ivory",
        "coat_ramp": "ivory",
        "arm_ramp": "ivory",
        "leg_ramp": "ivory",
        "boot_ramp": "leather",
        "accent_ramp": "sage",
        "fx_theme": "heal",
    },
    "invocador": {
        "label": "INVOCADOR",
        "is_grace": True,
        "base_set": "academia",
        "torso_ramp": "plum",
        "coat_ramp": "plum",
        "arm_ramp": "plum",
        "leg_ramp": "plum",
        "boot_ramp": "boots",
        "accent_ramp": "cyan",
        "fx_theme": "shadow",
    },
}


def _outline_sprite(im: Image.Image) -> Image.Image:
    """Adiciona contorno externo de 1 px em `#17100f` onde houver pixels opacos sem contorno."""
    out = im.copy()
    spx = im.load()
    opx = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    for y in range(max(1, bb[1] - 1), min(H - 1, bb[3] + 1)):
        for x in range(max(1, bb[0] - 1), min(W - 1, bb[2] + 1)):
            if spx[x, y][3] == 0:
                if any(spx[x + dx, y + dy][3] > 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                    opx[x, y] = OUT_C
    return out


# ---------------------------------------------------------------------------
# 1) Armas assinatura + escudo + aljava (100% paleta mestre, 0 cortes)
# ---------------------------------------------------------------------------
_WEAPON_CACHE: dict[tuple[str, bool], tuple[Image.Image, tuple[float, float]]] = {}


def _build_class_weapon(cls_id: str, mirror_x: bool = False) -> tuple[Image.Image, tuple[float, float]]:
    """Constroi o sprite da arma assinatura (no canvas 88×128) + pivô exato da empunhadura."""
    key = (cls_id, mirror_x)
    if key in _WEAPON_CACHE:
        return _WEAPON_CACHE[key]

    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    gx, gy = 44.0, 68.0

    if cls_id == "guerreiro":
        # Espada larga de aço: empunhadura em (44, 68), lâmina forte apontando para cima-direita
        st = [(*c, 255) for c in RAMPS["steel"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        lt = [(*c, 255) for c in RAMPS["leather"]]
        # Cabo + pomo dourado
        d.rectangle([43, 66, 45, 76], fill=lt[1])
        d.rectangle([42, 76, 46, 79], fill=gd[2])
        # Guarda cruzada larga dourada
        d.rectangle([37, 63, 51, 66], fill=gd[1])
        d.rectangle([38, 63, 50, 64], fill=gd[3])
        # Lâmina de aço de 36 px de comprimento com chanfro iluminado à esquerda
        d.polygon([(41, 63), (47, 63), (46, 30), (44, 24), (42, 30)], fill=st[2])
        d.polygon([(41, 63), (44, 63), (44, 25), (42, 30)], fill=st[4])
        d.line([(44, 29), (44, 61)], fill=st[1], width=1)
        im = _outline_sprite(im)

    elif cls_id == "arqueiro":
        # Arco longo recurvo alto (48 px, sobe bem acima da cabeça/ombro!) + corda tensa
        lt = [(*c, 255) for c in RAMPS["leather"]]
        iv = [(*c, 255) for c in RAMPS["ivory"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        # Corda do arco (vertical à esquerda da curva)
        d.line([(39, 34), (39, 94)], fill=iv[3], width=1)
        # Limbo recurvo em madeira quente com pontas de chifre marfim
        pts = [
            (39, 34), (44, 38), (48, 47), (49, 58), (47, 68),
            (49, 78), (48, 86), (44, 92), (39, 94),
        ]
        d.line(pts, fill=lt[2], width=3)
        d.line([(40, 35), (44, 39), (47, 48), (48, 58), (46, 68), (48, 78), (47, 86), (44, 91)], fill=lt[3], width=1)
        # Empunhadura envolta em couro escuro + pontas claras
        d.rectangle([45, 64, 49, 72], fill=lt[1])
        d.rectangle([38, 32, 41, 35], fill=iv[4])
        d.rectangle([38, 93, 41, 96], fill=iv[4])
        # Flecha engatilhada curta na altura da mão
        d.line([(38, 67), (54, 67)], fill=gd[2], width=1)
        d.polygon([(53, 65), (57, 67), (53, 69)], fill=RAMPS["steel"][4] + (255,))
        gx, gy = 47.0, 68.0
        im = _outline_sprite(im)

    elif cls_id == "mago":
        # Cajado arcano de oficial: haste escura com virolas douradas e orbe duplo fogo+ciano no topo
        lt = [(*c, 255) for c in RAMPS["leather"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        cy = [(*c, 255) for c in RAMPS["cyan"]]
        fi = [(*c, 255) for c in RAMPS["fire"]]
        d.rectangle([43, 30, 45, 98], fill=lt[1])
        d.line([(43, 30), (43, 98)], fill=lt[2], width=1)
        # Virolas douradas
        for vy in (42, 66, 86):
            d.rectangle([42, vy, 46, vy + 2], fill=gd[2])
        # Berço metálico dourado em crescente no topo
        d.arc([37, 16, 51, 32], start=20, end=160, fill=gd[2], width=2)
        d.rectangle([41, 29, 47, 32], fill=gd[3])
        # Orbe de afinidade (metade ciano luminoso + núcleo brasa quente)
        d.ellipse([40, 17, 48, 25], fill=cy[1])
        d.ellipse([41, 18, 46, 23], fill=cy[2])
        d.ellipse([44, 21, 48, 25], fill=fi[2])
        d.rectangle([42, 19, 44, 21], fill=cy[3])
        gx, gy = 44.0, 66.0
        im = _outline_sprite(im)

    elif cls_id == "curador":
        # Cajado de folha: haste de carvalho curvada no topo com grande folha esmeralda-dourada luminosa
        lt = [(*c, 255) for c in RAMPS["leather"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        sg = [(*c, 255) for c in RAMPS["sage"]]
        d.rectangle([43, 32, 45, 98], fill=lt[2])
        d.line([(43, 32), (43, 98)], fill=lt[3], width=1)
        d.rectangle([42, 64, 46, 68], fill=gd[2])
        # Gancho curvo orgânico + folha luminosa no topo
        d.line([(44, 34), (44, 26), (48, 21), (52, 22), (51, 27)], fill=lt[2], width=2)
        d.polygon([(40, 27), (43, 17), (50, 15), (49, 24), (44, 29)], fill=sg[1])
        d.polygon([(42, 25), (44, 18), (49, 17), (47, 23)], fill=sg[2])
        d.line([(43, 27), (48, 17)], fill=gd[3], width=1)
        d.rectangle([46, 18, 48, 20], fill=sg[3])
        gx, gy = 44.0, 66.0
        im = _outline_sprite(im)

    else:  # invocador
        # Grimório sombrio espesso aberto/semi-aberto com fecho dourado e páginas em brilho ciano espectral
        pl = [(*c, 255) for c in RAMPS["plum"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        cy = [(*c, 255) for c in RAMPS["cyan"]]
        iv = [(*c, 255) for c in RAMPS["ivory"]]
        # Capa escura encadernada (14×18 px — leitura clara a 64 px!)
        d.polygon([(38, 56), (52, 54), (54, 72), (40, 74)], fill=pl[1])
        d.polygon([(39, 57), (47, 56), (48, 72), (40, 73)], fill=pl[2])
        # Lombada + cantoneiras douradas
        d.line([(39, 57), (41, 73)], fill=gd[1], width=2)
        d.rectangle([49, 55, 52, 57], fill=gd[2])
        d.rectangle([50, 70, 53, 72], fill=gd[2])
        # Corte das páginas + runa ciano espectral brilhando no centro do grimório
        d.line([(52, 56), (53, 70)], fill=iv[3], width=1)
        d.ellipse([43, 60, 49, 68], fill=cy[1])
        d.rectangle([45, 62, 47, 66], fill=cy[2])
        d.point((46, 63), fill=cy[3])
        gx, gy = 42.0, 67.0
        im = _outline_sprite(im)

    if mirror_x:
        im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        gx = (W - 1) - gx
    _WEAPON_CACHE[key] = (im, (gx, gy))
    return im, (gx, gy)


def _place_class_weapon(cls_id: str, wrist: tuple[float, float], angle_deg: float, mirror_x: bool = False) -> tuple[Image.Image, Image.Image]:
    wpn, (gx, gy) = _build_class_weapon(cls_id, mirror_x=mirror_x)
    eff_angle = angle_deg * (0.28 if cls_id in ("mago", "curador", "arqueiro") else 0.72 if cls_id == "guerreiro" else 0.35)
    dx = wrist[0] - gx
    dy = wrist[1] - gy
    bb = wpn.getbbox()
    if bb:
        if bb[1] + dy < 3:
            dy += 3 - (bb[1] + dy)
        elif bb[3] + dy > H - 4:
            dy -= (bb[3] + dy) - (H - 4)
        if bb[0] + dx < 3:
            dx += 3 - (bb[0] + dx)
        elif bb[2] + dx > W - 4:
            dx -= (bb[2] + dx) - (W - 4)
    placed = R._xform_part(wpn, (gx, gy), dx, dy, eff_angle)
    placed_n = R._subpart_normal(placed, "weapon")
    return placed, placed_n


_SHIELD_CACHE: dict[bool, tuple[Image.Image, tuple[float, float]]] = {}


def _place_warrior_shield(wrist: tuple[float, float], angle_deg: float, narrow: bool = False) -> tuple[Image.Image, Image.Image]:
    """Escudo heater de aço e carmesim do Guerreiro (quebra de silhueta + guarda fechada em defesa)."""
    if narrow not in _SHIELD_CACHE:
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        st = [(*c, 255) for c in RAMPS["steel"]]
        cr = [(*c, 255) for c in RAMPS["crimson"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        hw = 5 if narrow else 8
        pts = [(44 - hw, 54), (44 + hw, 54), (44 + hw, 68), (44, 77), (44 - hw, 68)]
        d.polygon(pts, fill=cr[1])
        d.polygon([(44 - hw + 2, 56), (44 + hw - 2, 56), (44 + hw - 2, 67), (44, 74), (44 - hw + 2, 67)], fill=cr[2])
        # Borda de aço rebitada + cruz/boss central dourado
        d.line(pts + [pts[0]], fill=st[3], width=2)
        d.line([(44, 56), (44, 73)], fill=gd[2], width=2)
        d.line([(44 - hw + 2, 63), (44 + hw - 2, 63)], fill=gd[2], width=2)
        d.rectangle([43, 62, 45, 64], fill=gd[3])
        im = _outline_sprite(im)
        _SHIELD_CACHE[narrow] = (im, (44.0, 64.0))
    sh_im, (gx, gy) = _SHIELD_CACHE[narrow]
    placed = R._xform_part(sh_im, (gx, gy), wrist[0] - gx, wrist[1] - gy, angle_deg * 0.35)
    placed_n = R._subpart_normal(placed, "torso")
    return placed, placed_n


def _build_archer_quiver(cx: float, top_y: float, mirror_x: bool = False) -> tuple[Image.Image, Image.Image]:
    """Aljava diagonal com 3 flechas emplumadas em marfim saindo sobre o ombro do Arqueiro."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    lt = [(*c, 255) for c in RAMPS["leather"]]
    iv = [(*c, 255) for c in RAMPS["ivory"]]
    gd = [(*c, 255) for c in RAMPS["gold"]]
    sx = -1 if mirror_x else 1
    x0 = int(round(cx))
    y0 = int(round(top_y))
    # Tubo de couro inclinado nas costas
    d.line([(x0 + 7 * sx, y0 + 2), (x0 - 4 * sx, y0 + 26)], fill=lt[1], width=5)
    d.line([(x0 + 6 * sx, y0 + 2), (x0 - 5 * sx, y0 + 25)], fill=lt[2], width=2)
    d.line([(x0 + 4 * sx, y0 + 7), (x0 + 9 * sx, y0 + 9)], fill=gd[2], width=2)
    # 3 penas de flecha marfim sobressaindo acima do ombro!
    for ox, oy in ((7, -3), (10, -1), (5, -5)):
        ax = x0 + ox * sx
        ay = y0 + oy
        d.line([(ax, ay), (ax - 2 * sx, ay + 6)], fill=lt[3], width=1)
        d.rectangle([ax - 1, ay - 2, ax + 1, ay], fill=iv[4])
    im = _outline_sprite(im)
    return im, R._subpart_normal(im, "torso")


# ---------------------------------------------------------------------------
# 2) Estilização das subpartes por classe (cabeça, tronco, capote, braços, pernas)
# ---------------------------------------------------------------------------
def _remap_with_skin_zone(im: Image.Image, ramp: list[tuple[int, int, int]], skin_y_range: tuple[int, int] | None = None) -> Image.Image:
    """Remapeia luminância para `ramp` preservando pele SOMENTE dentro da faixa vertical `skin_y_range` (nunca na ombreira!)."""
    out = M8._remap_to_ramp(im, ramp, keep_skin=False)
    if skin_y_range is None:
        return out
    y0, y1 = skin_y_range
    spx, opx = im.load(), out.load()
    bb = im.getbbox()
    if not bb:
        return out
    for y in range(max(bb[1], y0), min(bb[3], y1 + 1)):
        for x in range(bb[0], bb[2]):
            r, g, b, a = spx[x, y]
            if a > 0 and M8._is_skin(r, g, b):
                opx[x, y] = (r, g, b, 255)
    return out


def _draw_headgear(head_im: Image.Image, cls_id: str, dir_id: str, cx_override: int | None = None) -> Image.Image:
    """Desenha capacete / capuz / chapéu pontudo / diadema na cabeça 88×128 com 0 cortes de borda."""
    out = head_im.copy()
    bb = out.getbbox()
    if not bb:
        return out
    cx = cx_override if cx_override is not None else int(round((bb[0] + bb[2]) * 0.5))
    top_y = bb[1]
    d = ImageDraw.Draw(out)

    if cls_id == "guerreiro":
        # Capacete de aba (sallet de aço) com cume, aba frontal/lateral e protetor de nuca
        st = [(*c, 255) for c in RAMPS["steel"]]
        cr = [(*c, 255) for c in RAMPS["crimson"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        y_dome = max(3, top_y - 2)
        hw = 9 if dir_id in ("s", "n", "sl", "so", "no", "nl") else 8
        # Domo metálico
        d.ellipse([cx - hw, y_dome, cx + hw, y_dome + 13], fill=st[2], outline=OUT_C)
        d.ellipse([cx - hw + 2, y_dome + 1, cx + hw - 4, y_dome + 9], fill=st[3])
        d.line([(cx - hw + 3, y_dome + 2), (cx + 2, y_dome + 2)], fill=st[4], width=2)
        # Aba curva do capacete (sallet brim — quebra a silhueta!)
        brim_y = y_dome + 10
        d.polygon([(cx - hw - 3, brim_y + 2), (cx - hw, brim_y - 1), (cx + hw, brim_y - 1), (cx + hw + 3, brim_y + 2), (cx, brim_y + 3)], fill=st[1], outline=OUT_C)
        d.line([(cx - hw - 1, brim_y), (cx + hw + 1, brim_y)], fill=gd[2], width=1)
        # Crista carmesim sutil no topo do elmo
        d.rectangle([cx - 2, max(2, y_dome - 2), cx + 2, y_dome + 1], fill=cr[2], outline=OUT_C)
        if dir_id in ("n", "no", "nl"):
            # Protetor de nuca traseiro
            d.rectangle([cx - hw + 1, brim_y + 1, cx + hw - 1, brim_y + 6], fill=st[1], outline=OUT_C)

    elif cls_id == "arqueiro":
        # Capuz/boina de caçador verde-musgo + faixa de couro (preserva rosto nas vistas frontais)
        fo = [(*c, 255) for c in RAMPS["forest"]]
        lt = [(*c, 255) for c in RAMPS["leather"]]
        y0 = max(4, top_y - 1)
        hw = 9
        d.chord([cx - hw, y0, cx + hw, y0 + 13], start=180, end=360, fill=fo[3], outline=OUT_C)
        d.line([(cx - hw + 2, y0 + 2), (cx + 2, y0 + 2)], fill=fo[4], width=2)
        d.rectangle([cx - hw, y0 + 6, cx + hw, y0 + 8], fill=lt[2], outline=OUT_C)
        # Pontinha traseira do capuz de caçador
        if dir_id in ("l", "nl", "sl"):
            d.polygon([(cx - hw, y0 + 3), (cx - hw - 5, y0 + 8), (cx - hw + 1, y0 + 10)], fill=fo[2], outline=OUT_C)
        elif dir_id in ("o", "no", "so"):
            d.polygon([(cx + hw, y0 + 3), (cx + hw + 5, y0 + 8), (cx + hw - 1, y0 + 10)], fill=fo[2], outline=OUT_C)
        elif dir_id == "n":
            d.polygon([(cx - hw + 1, y0 + 6), (cx + hw - 1, y0 + 6), (cx + hw - 2, y0 + 15), (cx - hw + 2, y0 + 15)], fill=fo[2], outline=OUT_C)

    elif cls_id == "mago":
        # Chapéu arcano de aba larga e ponta dobrada (silhueta mais icônica do Mago!)
        ind = [(*c, 255) for c in RAMPS["indigo"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        brim_y = max(10, top_y + 4)
        # Aba larga oval (28 px de largura!)
        d.ellipse([cx - 14, brim_y - 2, cx + 14, brim_y + 5], fill=ind[1], outline=OUT_C)
        d.line([(cx - 12, brim_y), (cx + 12, brim_y)], fill=ind[3], width=1)
        # Cone pontudo levemente inclinado (garantindo y >= 2, 0 cortes!)
        tilt = -4 if dir_id in ("l", "nl", "sl") else (4 if dir_id in ("o", "no", "so") else -2)
        cone_pts = [(cx - 8, brim_y), (cx - 4, max(4, brim_y - 8)), (cx + tilt, max(2, brim_y - 12)), (cx + 5, max(5, brim_y - 6)), (cx + 8, brim_y)]
        d.polygon(cone_pts, fill=ind[2], outline=OUT_C)
        d.line([(cx - 6, brim_y - 1), (cx + tilt, max(3, brim_y - 11))], fill=ind[3], width=2)
        # Faixa dourada com fivela na base do cone
        d.rectangle([cx - 8, brim_y - 2, cx + 8, brim_y], fill=gd[2], outline=OUT_C)
        d.rectangle([cx - 1, brim_y - 3, cx + 2, brim_y], fill=gd[3])

    elif cls_id == "curador":
        # Diadema dourado + véu/gola clara de curador (silhueta limpa e luminosa)
        iv = [(*c, 255) for c in RAMPS["ivory"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        sg = [(*c, 255) for c in RAMPS["sage"]]
        y0 = max(5, top_y)
        d.line([(cx - 7, y0 + 5), (cx + 7, y0 + 5)], fill=gd[2], width=2)
        d.rectangle([cx - 1, y0 + 4, cx + 1, y0 + 6], fill=sg[3])
        if dir_id in ("n", "no", "nl"):
            d.polygon([(cx - 7, y0 + 5), (cx + 7, y0 + 5), (cx + 8, y0 + 16), (cx - 8, y0 + 16)], fill=iv[3], outline=OUT_C)

    else:  # invocador
        # Capuz alto em ponta (GDD: "capuz em ponta") cobrindo o topo/laterais com sombra arcana
        pl = [(*c, 255) for c in RAMPS["plum"]]
        cy = [(*c, 255) for c in RAMPS["cyan"]]
        iv = [(*c, 255) for c in RAMPS["ivory"]]
        y_base = max(13, top_y + 9)
        peak_y = max(2, top_y - 6)
        tilt = -3 if dir_id in ("l", "nl", "sl") else (3 if dir_id in ("o", "no", "so") else 0)
        hood_pts = [(cx - 10, y_base + 5), (cx - 9, y_base - 4), (cx + tilt, peak_y), (cx + 9, y_base - 4), (cx + 10, y_base + 5)]
        if dir_id in ("n", "no", "nl"):
            d.polygon(hood_pts, fill=pl[2], outline=OUT_C)
            d.line([(cx - 6, y_base), (cx + tilt, peak_y + 1)], fill=pl[3], width=2)
        else:
            # Desenha aro externo do capuz em ponta preservando o centro do rosto sombreado
            d.polygon([(cx - 10, y_base + 4), (cx - 9, y_base - 4), (cx + tilt, peak_y), (cx + 9, y_base - 4), (cx + 10, y_base + 4), (cx + 6, y_base + 2), (cx + 5, y_base - 4), (cx, y_base - 6), (cx - 5, y_base - 4), (cx - 6, y_base + 2)], fill=pl[2], outline=OUT_C)
            d.line([(cx - 8, y_base - 2), (cx + tilt, peak_y + 1)], fill=pl[3], width=2)
            # Friso prata/ciano na borda do capuz
            d.line([(cx - 6, y_base - 3), (cx, y_base - 6), (cx + 6, y_base - 3)], fill=iv[2], width=1)
            # Sutil brilho espectral nos olhos sob o capuz (frente/diagonais frontais)
            if dir_id in ("s", "sl", "so"):
                d.point((cx - 2, y_base - 1), fill=cy[2])
                d.point((cx + 2, y_base - 1), fill=cy[2])
    return out


def _add_class_torso_details(torso_im: Image.Image, cls_id: str, dir_id: str, cx_override: int | None = None) -> Image.Image:
    """Adiciona marcadores de silhueta e leitura no tronco (ombreiras largas, estola, gola alta, runas)."""
    out = torso_im.copy()
    bb = out.getbbox()
    if not bb:
        return out
    cx = cx_override if cx_override is not None else int(round((bb[0] + bb[2]) * 0.5))
    d = ImageDraw.Draw(out)

    if cls_id == "guerreiro":
        # Ombreiras largas de aço + faixa central carmesim (triângulo invertido!)
        st = [(*c, 255) for c in RAMPS["steel"]]
        cr = [(*c, 255) for c in RAMPS["crimson"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        if dir_id in ("s", "n", "sl", "so", "no", "nl"):
            for sx in (-13, 13):
                px = cx + sx
                d.ellipse([px - 5, 27, px + 5, 39], fill=st[2], outline=OUT_C)
                d.ellipse([px - 3, 28, px + 2, 35], fill=st[4])
                d.line([(px - 4, 37), (px + 4, 37)], fill=gd[2], width=1)
            # Tabardo carmesim central + cinto metálico
            d.rectangle([cx - 4, 34, cx + 4, 62], fill=cr[1])
            d.rectangle([cx - 3, 35, cx + 2, 61], fill=cr[2])
            d.rectangle([cx - 9, 55, cx + 9, 60], fill=st[1], outline=OUT_C)
            d.rectangle([cx - 2, 56, cx + 2, 59], fill=gd[2])
        else:
            d.ellipse([cx - 7, 27, cx + 7, 39], fill=st[2], outline=OUT_C)
            d.ellipse([cx - 5, 28, cx + 3, 34], fill=st[4])

    elif cls_id == "arqueiro":
        # Bandoleira diagonal de couro da aljava + fivela dourada
        lt = [(*c, 255) for c in RAMPS["leather"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        if dir_id in ("s", "n", "sl", "so", "no", "nl"):
            d.line([(cx - 9, 30), (cx + 8, 58)], fill=lt[1], width=3)
            d.line([(cx - 9, 30), (cx + 7, 57)], fill=lt[2], width=1)
            d.rectangle([cx - 2, 43, cx + 2, 46], fill=gd[2])

    elif cls_id == "mago":
        # Gola alta rígida com friso dourado + lapelas de oficial
        ind = [(*c, 255) for c in RAMPS["indigo"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        cr = [(*c, 255) for c in RAMPS["crimson"]]
        d.polygon([(cx - 9, 26), (cx - 6, 33), (cx + 6, 33), (cx + 9, 26), (cx + 6, 25), (cx - 6, 25)], fill=ind[1], outline=OUT_C)
        d.line([(cx - 8, 26), (cx + 8, 26)], fill=gd[2], width=1)
        if dir_id in ("s", "sl", "so"):
            d.line([(cx - 3, 33), (cx - 3, 60)], fill=gd[2], width=1)
            d.line([(cx + 3, 33), (cx + 3, 60)], fill=gd[2], width=1)
            d.rectangle([cx - 2, 34, cx + 2, 58], fill=cr[1])

    elif cls_id == "curador":
        # Estola vertical verde-sálvia com friso dourado + fecho solar
        sg = [(*c, 255) for c in RAMPS["sage"]]
        gd = [(*c, 255) for c in RAMPS["gold"]]
        if dir_id in ("s", "n", "sl", "so", "no", "nl"):
            d.rectangle([cx - 4, 30, cx + 4, 62], fill=sg[1], outline=OUT_C)
            d.rectangle([cx - 2, 31, cx + 2, 61], fill=sg[2])
            d.line([(cx - 4, 31), (cx - 4, 61)], fill=gd[2], width=1)
            d.line([(cx + 4, 31), (cx + 4, 61)], fill=gd[2], width=1)
            d.rectangle([cx - 2, 34, cx + 2, 37], fill=gd[3])

    else:  # invocador
        # Faixa central com runas ciano espectrais + ombreiras de osso/prata
        cy = [(*c, 255) for c in RAMPS["cyan"]]
        iv = [(*c, 255) for c in RAMPS["ivory"]]
        if dir_id in ("s", "n", "sl", "so", "no", "nl"):
            d.rectangle([cx - 3, 34, cx + 3, 62], fill=RAMPS["plum"][0] + (255,))
            for ry in (38, 46, 54):
                d.rectangle([cx - 1, ry, cx + 1, ry + 3], fill=cy[2])
            d.rectangle([cx - 11, 29, cx - 7, 34], fill=iv[2], outline=OUT_C)
            d.rectangle([cx + 7, 29, cx + 11, 34], fill=iv[2], outline=OUT_C)
    return out


def _restyle_parts_for_class(parts: dict[str, Image.Image], cls_id: str, dir_id: str) -> dict[str, Image.Image]:
    """Remapeia subpartes do turnaround para a paleta e acessórios da classe evoluída."""
    spec = CLASS_SPECS[cls_id]
    out: dict[str, Image.Image] = {}
    for k, im in parts.items():
        if k in ("head", "cabeca"):
            out[k] = _draw_headgear(im, cls_id, dir_id)
        elif k == "torso":
            rem = _remap_with_skin_zone(im, RAMPS[spec["torso_ramp"]], skin_y_range=(22, 33))
            out[k] = _add_class_torso_details(rem, cls_id, dir_id)
        elif k in ("coat", "coat_l", "coat_r"):
            rem = M8._remap_to_ramp(im, RAMPS[spec["coat_ramp"]])
            # Guerreiro e Arqueiro têm barra de tabardo/túnica mais curta e limpa que Mago/Curador/Invocador
            if cls_id in ("guerreiro", "arqueiro"):
                crop_y = 84 if cls_id == "guerreiro" else 88
                px = rem.load()
                for y in range(crop_y, H):
                    for x in range(W):
                        px[x, y] = (0, 0, 0, 0)
            out[k] = rem
        elif k in ("arm_l", "arm_r", "arm_near", "arm_far"):
            out[k] = _remap_with_skin_zone(im, RAMPS[spec["arm_ramp"]], skin_y_range=(55, 76))
        elif k.startswith("leg_"):
            out[k] = M8._remap_to_ramp(im, RAMPS[spec["leg_ramp"]])
        elif k.startswith("boot"):
            out[k] = M8._remap_to_ramp(im, RAMPS[spec["boot_ramp"]])
        else:
            out[k] = im.copy()
    return out


def _draw_class_fx(fx_kind: str, cx: float, cy: float, sgn: float, cls_id: str) -> Image.Image:
    """Desenha FX de combate assinatura da classe (100% na paleta mestre, 0 cortes)."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ix = max(10, min(W - 11, int(round(cx))))
    iy = max(10, min(H - 11, int(round(cy))))
    sx = int(round(sgn)) if abs(sgn) > 0.1 else 1
    theme = CLASS_SPECS[cls_id]["fx_theme"]

    if fx_kind == "dodge_dust":
        return A8._draw_fx_overlay("dodge_dust", cx, cy, sgn, False)

    if fx_kind == "block_glint":
        col_map = {"steel": "#d8bc7c", "arrow": "#d8bc7c", "affinity": "#7ef0e0", "heal": "#74c462", "shadow": "#7ef0e0"}
        c_out = (*R._pal_rgb(col_map[theme]), 255)
        c_hi = (*R._pal_rgb("#f4ecd0"), 255)
        d.line([(ix - 6, iy), (ix + 6, iy)], fill=c_out, width=2)
        d.line([(ix, iy - 6), (ix, iy + 6)], fill=c_out, width=2)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=c_hi)
        return im

    # attack_smear por classe
    if theme == "steel":
        # Arco de corte amplo metálico/dourado da espada larga
        c1 = (*RAMPS["steel"][4], 255)
        c2 = (*RAMPS["gold"][3], 255)
        pts = [(ix - 7 * sx, iy - 11), (ix + 3 * sx, iy - 4), (ix + 7 * sx, iy + 5), (ix + 2 * sx, iy + 12)]
        d.line(pts, fill=c1, width=3)
        d.line([(p[0] - sx, p[1]) for p in pts], fill=c2, width=1)
    elif theme == "arrow":
        # Disparo luminoso horizontal (Pé Firme)
        c1 = (*RAMPS["gold"][2], 255)
        c2 = (*RAMPS["ivory"][4], 255)
        d.line([(ix - 8 * sx, iy), (ix + 9 * sx, iy)], fill=c1, width=3)
        d.line([(ix - 5 * sx, iy), (ix + 8 * sx, iy)], fill=c2, width=1)
    elif theme == "affinity":
        # Explosão dupla fogo + ciano (Afinidade do Mago)
        cf = (*RAMPS["fire"][2], 255)
        cc = (*RAMPS["cyan"][2], 255)
        ch = (*RAMPS["fire"][3], 255)
        d.ellipse([ix - 7, iy - 7, ix + 7, iy + 7], outline=cf, width=2)
        d.ellipse([ix - 4, iy - 4, ix + 4, iy + 4], fill=cc)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=ch)
    elif theme == "heal":
        # Pulso sacro verde-esmeralda + dourado (Curador)
        cs = (*RAMPS["sage"][2], 255)
        cg = (*RAMPS["gold"][3], 255)
        d.ellipse([ix - 6, iy - 6, ix + 6, iy + 6], outline=cs, width=2)
        d.line([(ix - 8, iy), (ix + 8, iy)], fill=cg, width=2)
        d.line([(ix, iy - 8), (ix, iy + 8)], fill=cg, width=2)
    else:  # shadow (Invocador)
        cc = (*RAMPS["cyan"][2], 255)
        cp = (*RAMPS["plum"][3], 255)
        ch = (*RAMPS["cyan"][3], 255)
        d.ellipse([ix - 7, iy - 7, ix + 7, iy + 7], outline=cp, width=2)
        d.line([(ix - 6, iy - 6), (ix + 6, iy + 6)], fill=cc, width=2)
        d.line([(ix + 6, iy - 6), (ix - 6, iy + 6)], fill=cc, width=2)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=ch)
    return im


# ---------------------------------------------------------------------------
# 3) Renderização das 10 animações base (SL) + 6 ações × 8 direções
# ---------------------------------------------------------------------------
_CLASS_PARTS_CACHE: dict[tuple[str, str, str], dict[str, Image.Image]] = {}


def _get_class_dir_parts(cls_id: str, sex: str, dir_id: str) -> tuple[dict[str, Image.Image], dict]:
    spec = CLASS_SPECS[cls_id]
    key = (cls_id, sex, dir_id)
    base_set = spec["base_set"]
    raw_parts, _ref_vid, cfg = M8._get_dir_parts(base_set, sex, dir_id)
    if key not in _CLASS_PARTS_CACHE:
        _CLASS_PARTS_CACHE[key] = _restyle_parts_for_class(raw_parts, cls_id, dir_id)
    return _CLASS_PARTS_CACHE[key], cfg


def _render_sl_pose(cls_id: str, sex: str, po: dict) -> tuple[Image.Image, Image.Image]:
    """Renderiza uma pose canônica SL (quadros 0..50 e tags *_sl) usando o rig Síntese 5 + estilo da classe."""
    spec = CLASS_SPECS[cls_id]
    base_set = spec["base_set"]
    # Usa rig sem arma original (`arma="nenhuma"`) para encaixar a arma assinatura da classe + escudo/aljava!
    lo = {
        "sex": sex, "cabeca": base_set, "torso": base_set, "bracos": base_set,
        "calcas": base_set, "sapatos": base_set, "arma": "nenhuma",
    }
    _comp, _comp_n, layers, _layers_n, _rw, _rwn, _bones, sk = R.render_pose_full(lo, po)

    # Remapeia cada camada já animada para a paleta/acessórios da classe (usando pivôs reais do esqueleto!)
    head_cx = int(round(sk["cabeca"][0]))
    chest_cx = int(round(sk["peito"][0]))
    head_c = _draw_headgear(layers["cabeca"], cls_id, "sl", cx_override=head_cx)
    torso_base = _remap_with_skin_zone(layers["torso"], RAMPS[spec["torso_ramp"]], skin_y_range=(22, 33))
    if cls_id == "guerreiro":
        # Em SL, a saia do capote (y>=63) vira tabardo carmesim curto (y<86) idêntico às demais 7 direções!
        skirt_crim = M8._remap_to_ramp(layers["torso"], RAMPS["crimson"])
        tpx, spx = torso_base.load(), skirt_crim.load()
        for y in range(63, H):
            for x in range(W):
                if y >= 86:
                    tpx[x, y] = (0, 0, 0, 0)
                elif spx[x, y][3] > 0:
                    tpx[x, y] = spx[x, y]
    elif cls_id == "arqueiro":
        tpx = torso_base.load()
        for y in range(88, H):
            for x in range(W):
                tpx[x, y] = (0, 0, 0, 0)
    torso_c = _add_class_torso_details(torso_base, cls_id, "sl", cx_override=chest_cx)
    arms_c = _remap_with_skin_zone(layers["bracos"], RAMPS[spec["arm_ramp"]], skin_y_range=(55, 76))
    legs_c = M8._remap_to_ramp(layers["calcas"], RAMPS[spec["leg_ramp"]])
    boots_c = M8._remap_to_ramp(layers["sapatos"], RAMPS[spec["boot_ramp"]])

    wr_r = sk["pulso_d"]
    wr_l = sk["pulso_e"]
    wpn_ang = float(getattr(po, "wpn_ang", 0.0)) + 10.0
    wpn_im, wpn_n = _place_class_weapon(cls_id, wr_r, wpn_ang, mirror_x=False)

    stack: list[tuple[str, Image.Image, Image.Image | None]] = []
    if cls_id == "arqueiro":
        q_im, q_n = _build_archer_quiver(sk["pescoco"][0] - 4.0, sk["pescoco"][1] + 2.0, mirror_x=True)
        stack.append(("torso", q_im, q_n))
    stack.extend([
        ("leg_l_up", legs_c, None),
        ("boot_l", boots_c, None),
        ("torso", torso_c, None),
        ("cabeca", head_c, None),
        ("weapon", wpn_im, wpn_n),
        ("arm_l", arms_c, None),
    ])
    if cls_id == "guerreiro":
        arm_l_a = float(getattr(po, "arm_l_ang", 0.0))
        is_def = arm_l_a < -18.0
        sh_pt = (wr_l[0] + (8.0 if is_def else -2.0), wr_l[1] - (10.0 if is_def else 2.0))
        sh_im, sh_n = _place_warrior_shield(sh_pt, arm_l_a, narrow=False)
        stack.append(("torso", sh_im, sh_n))
    fx_raw = getattr(po, "fx", "")
    if fx_raw:
        fx_kind = "block_glint" if "def" in str(fx_raw) else ("dodge_dust" if "dust" in str(fx_raw) else "attack_smear")
        fx_x = wr_r[0] + 6.0
        fx_y = wr_r[1] - (28.0 if cls_id in ("mago", "curador") else 4.0)
        if fx_kind == "dodge_dust":
            fx_x, fx_y = 34.0, 116.0
        stack.append(("fx", _draw_class_fx(fx_kind, fx_x, fx_y, 1.0, cls_id), None))

    return W8._compose_stack(stack)


def render_class_action_direction(cls_id: str, sex: str, action_id: str, dir_id: str) -> list[tuple[Image.Image, Image.Image]]:
    """Renderiza os quadros de `(action_id, dir_id)` para a classe evoluída `(cls_id, sex)`."""
    spec = CLASS_SPECS[cls_id]
    if dir_id == "sl":
        src_anim = "caminhada" if action_id == "andar" else action_id
        anim_def = [a for a in A.build_animations(spec["is_grace"]) if a["id"] == src_anim][0]
        return [_render_sl_pose(cls_id, sex, po) for po in anim_def["poses"]]

    parts, cfg = _get_class_dir_parts(cls_id, sex, dir_id)
    frames: list[tuple[Image.Image, Image.Image]] = []

    if dir_id in ("l", "o"):
        facing_right = (dir_id == "l")
        sgn = 1.0 if facing_right else -1.0
        cx = cfg["prof_cx"][0] if facing_right else cfg["prof_cx"][1]
        arm_x0, arm_x1 = cfg["prof_arm_l"] if facing_right else cfg["prof_arm_o"]
        sh_x = (arm_x0 + arm_x1) * 0.5
        sh = (sh_x, 32.0)
        wr0 = (sh_x + 2.0 * sgn, 65.0)
        hip = (cx, 66.0)
        kn0 = (cx, 89.0)

        for rdx_r, rdy, lean, nl, nk, fl, fk, na, fa, ca, w_ex, fx_kind, w_front in M8._profile_steps(action_id, facing_right):
            rdx = rdx_r * sgn
            t_ang = lean * sgn

            def build_leg(up_im, lo_im, bt_im, l_ang_raw, k_ang_raw):
                la, ka = l_ang_raw * sgn, k_ang_raw * sgn
                im_u = R._xform_part(up_im, hip, rdx, rdy, la)
                kn_m = W8._rot_pt(kn0, hip, la); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
                return im_u, R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka), R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka)

            nu, nl_im, nb = build_leg(parts["leg_up"], parts["leg_lo"], parts["boot"], nl, nk)
            fu, fl_im, fb = build_leg(parts["leg_up_far"], parts["leg_lo_far"], parts["boot_far"], fl, fk)

            tor_piv = (cx, 56.0)
            torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, t_ang)
            neck_m = W8._rot_pt((cx, 26.0), tor_piv, t_ang); neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
            head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -t_ang * 0.45)
            coat_im = R._xform_part(parts["coat"], (cx, 63.0), rdx, rdy, ca * sgn)

            sh_m = W8._rot_pt(sh, tor_piv, t_ang); sh_m = (sh_m[0] + rdx, sh_m[1] + rdy)
            arm_n_ang = t_ang + na * sgn
            arm_f_ang = t_ang + fa * sgn
            arm_near_im = R._xform_part(parts["arm_near"], sh, sh_m[0] - sh[0], sh_m[1] - sh[1], arm_n_ang)
            arm_far_im = R._xform_part(parts["arm_far"], sh, sh_m[0] - sh[0] + 2.0 * sgn, sh_m[1] - sh[1], arm_f_ang)
            wr_n = W8._rot_pt(wr0, sh, arm_n_ang); wr_n = (wr_n[0] + sh_m[0] - sh[0], wr_n[1] + sh_m[1] - sh[1])
            wr_f = W8._rot_pt(wr0, sh, arm_f_ang); wr_f = (wr_f[0] + sh_m[0] - sh[0] + 2.0 * sgn, wr_f[1] + sh_m[1] - sh[1])

            wpn_wrist = W8._find_hand_center(arm_far_im, wr_f) if facing_right else W8._find_hand_center(arm_near_im, wr_n)
            off_wrist = W8._find_hand_center(arm_near_im, wr_n) if facing_right else W8._find_hand_center(arm_far_im, wr_f)
            ang = (12.0 + 0.35 * arm_f_ang + w_ex * sgn) if facing_right else (-12.0 + 0.35 * arm_n_ang + w_ex * sgn)
            wpn_im, wpn_n = _place_class_weapon(cls_id, wpn_wrist, ang, mirror_x=not facing_right)

            stack: list[tuple[str, Image.Image, Image.Image | None]] = []
            if cls_id == "arqueiro":
                q_im, q_n = _build_archer_quiver(neck_m[0] - 5.0 * sgn, neck_m[1] + 4.0, mirror_x=facing_right)
                stack.append(("torso", q_im, q_n))
            if facing_right and not w_front:
                stack.append(("weapon", wpn_im, wpn_n))
            stack.extend([
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None), ("leg_r_lo", fl_im, None), ("boot_r", fb, None),
                ("leg_l_up", nu, None), ("leg_l_lo", nl_im, None), ("boot_l", nb, None),
                ("coat_l", coat_im, None), ("torso", torso_im, None), ("cabeca", head_im, None),
            ])
            if not facing_right or w_front:
                stack.append(("weapon", wpn_im, wpn_n))
            stack.append(("arm_l", arm_near_im, None))
            if cls_id == "guerreiro":
                sh_pt = (off_wrist[0] + (5.0 * sgn if action_id == "defesa" else 0.0), off_wrist[1] - (8.0 if action_id == "defesa" else 2.0))
                sh_im, sh_n = _place_warrior_shield(sh_pt, arm_n_ang if facing_right else arm_f_ang, narrow=True)
                if facing_right or action_id == "defesa":
                    stack.append(("torso", sh_im, sh_n))
                else:
                    stack.insert(0, ("torso", sh_im, sh_n))
            if fx_kind:
                fx_x = (cx + rdx) if fx_kind == "dodge_dust" else (wpn_wrist[0] + 10.0 * sgn)
                fx_y = 116.0 if fx_kind == "dodge_dust" else (wpn_wrist[1] - (28.0 if cls_id in ("mago", "curador") else 0.0))
                stack.append(("fx", _draw_class_fx(fx_kind, fx_x, fx_y, sgn, cls_id), None))
            frames.append(W8._compose_stack(stack))
        return frames

    if dir_id in ("s", "n"):
        is_back = (dir_id == "n")
        cx = 43.5
        sh_l, sh_r = (31.0, 31.0), (56.0, 31.0)
        hip_l, hip_r = (37.0, 65.0), (50.0, 65.0)
        wr_l0 = (19.0, 67.5) if is_back else (23.5, 67.5)
        wr_r0 = (67.5, 67.5) if is_back else (63.2, 67.5)
        relax = float(cfg["costas_arm_relax"]) if is_back else 0.0
        relax_dx = 1.5 if relax > 0.0 else 0.0

        for rdx, rdy, tang, ldy, lsy, rdy_l, rsy, al_dy, al_ang, ar_dy, ar_ang, cl_a, cr_a, w_ex, fx_kind, w_front in M8._front_back_steps(action_id, is_back):
            tor_piv = (cx, 54.0)
            torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, tang)
            neck_m = W8._rot_pt((cx, 26.0), tor_piv, tang); neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
            head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -tang * 0.5)
            coat_l_im = R._xform_part(parts["coat_l"], (33.0, 64.0), rdx, rdy, cl_a)
            coat_r_im = R._xform_part(parts["coat_r"], (54.0, 64.0), rdx, rdy, cr_a)

            lu_l = W8._shift_img(W8._scale_y_part(parts["leg_l_up"], hip_l, lsy), int(round(rdx)), int(round(rdy)))
            l_bt_dy = int(round(rdy + (108.0 - hip_l[1]) * (lsy - 1.0))) if not is_back else int(round(min(1.0, rdy + ldy)))
            ll_l = W8._shift_img(W8._scale_y_part(parts["leg_l_lo"], hip_l, lsy), int(round(rdx)), int(round(rdy)) if not is_back else int(round(rdy + ldy * 0.85)))
            bt_l = W8._shift_img(parts["boot_l"], int(round(rdx)), l_bt_dy)

            lu_r = W8._shift_img(W8._scale_y_part(parts["leg_r_up"], hip_r, rsy), int(round(rdx)), int(round(rdy)))
            r_bt_dy = int(round(rdy + (108.0 - hip_r[1]) * (rsy - 1.0))) if not is_back else int(round(min(1.0, rdy + rdy_l)))
            ll_r = W8._shift_img(W8._scale_y_part(parts["leg_r_lo"], hip_r, rsy), int(round(rdx)), int(round(rdy)) if not is_back else int(round(rdy + rdy_l * 0.85)))
            bt_r = W8._shift_img(parts["boot_r"], int(round(rdx)), r_bt_dy)

            sh_lm = W8._rot_pt(sh_l, tor_piv, tang); sh_lm = (sh_lm[0] + rdx + relax_dx, sh_lm[1] + rdy)
            sh_rm = W8._rot_pt(sh_r, tor_piv, tang); sh_rm = (sh_rm[0] + rdx - relax_dx, sh_rm[1] + rdy)
            arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1] + al_dy, al_ang - relax)
            arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1] + ar_dy, ar_ang + relax)
            wr_lm = W8._rot_pt(wr_l0, sh_l, al_ang - relax); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1] + al_dy)
            wr_rm = W8._rot_pt(wr_r0, sh_r, ar_ang + relax); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1] + ar_dy)

            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm) if not is_back else W8._find_hand_center(arm_l_im, wr_lm)
            off_wrist = W8._find_hand_center(arm_l_im, wr_lm) if not is_back else W8._find_hand_center(arm_r_im, wr_rm)
            ang = (14.0 + 0.35 * ar_ang + w_ex) if not is_back else (-14.0 + 0.35 * al_ang + w_ex)
            wpn_im, wpn_n = _place_class_weapon(cls_id, wpn_wrist, ang, mirror_x=is_back)

            stack = []
            if cls_id == "arqueiro" and not is_back:
                q_im, q_n = _build_archer_quiver(neck_m[0], neck_m[1] + 2.0, mirror_x=True)
                stack.append(("torso", q_im, q_n))
            stack.extend([
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
            ])
            if cls_id == "arqueiro" and is_back:
                q_im, q_n = _build_archer_quiver(neck_m[0], neck_m[1] + 4.0, mirror_x=False)
                stack.append(("torso", q_im, q_n))
            stack.extend([
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
            ])
            if w_front:
                stack.append(("weapon", wpn_im, wpn_n))
            if cls_id == "guerreiro":
                sh_dx = (10.0 if not is_back else -10.0) if action_id == "defesa" else (-2.0 if not is_back else 2.0)
                sh_im, sh_n = _place_warrior_shield((off_wrist[0] + sh_dx, off_wrist[1] - (8.0 if action_id == "defesa" else 2.0)), al_ang if not is_back else ar_ang, narrow=False)
                if not is_back:
                    stack.append(("torso", sh_im, sh_n))
                else:
                    stack.insert(0, ("torso", sh_im, sh_n))
            if fx_kind:
                fx_x = (cx + rdx) if fx_kind == "dodge_dust" else (wpn_wrist[0] + (-6.0 if not is_back else 6.0))
                fx_y = 116.0 if fx_kind == "dodge_dust" else (wpn_wrist[1] - (28.0 if cls_id in ("mago", "curador") else 0.0))
                stack.append(("fx", _draw_class_fx(fx_kind, fx_x, fx_y, 1.0 if not is_back else -1.0, cls_id), None))
            frames.append(W8._compose_stack(stack))
        return frames

    # Diagonais: so, no, nl
    is_back = dir_id in ("no", "nl")
    faces_right = (dir_id == "nl")
    sgn = 1.0 if faces_right else -1.0
    cx = 43.0
    if dir_id == "so":
        sh_l, sh_r = (30.5, 31.0), (56.5, 31.0)
        wr_l0, wr_r0 = (24.5, 67.0), (58.4, 66.8)
        hip_l, hip_r = (36.0, 65.0), (49.0, 65.0)
        kn_l0, kn_r0 = (36.0, 88.0), (51.0, 88.0)
    elif dir_id == "no":
        sh_l, sh_r = (31.0, 31.0), (56.0, 31.0)
        wr_l0, wr_r0 = (22.2, 67.7), (60.0, 67.0)
        hip_l, hip_r = (38.0, 66.0), (50.0, 66.0)
        kn_l0, kn_r0 = (38.0, 89.0), (51.0, 89.0)
    else:  # nl
        sh_l, sh_r = (30.5, 31.0), (54.0, 31.0)
        wr_l0, wr_r0 = (26.4, 68.0), (63.0, 68.0)
        hip_l, hip_r = (36.0, 66.0), (48.0, 66.0)
        kn_l0, kn_r0 = (36.0, 89.0), (49.0, 89.0)

    for rdx_r, rdy, lean, lla_r, kl_r, lra_r, kr_r, ala_r, ara_r, cl_r, cr_r, w_ex, fx_kind, w_front in M8._diagonal_steps(action_id, dir_id, sgn):
        rdx = rdx_r * sgn
        t_ang = lean * sgn
        tor_piv = (cx, 54.0)

        def move_leg(up_im, lo_im, bt_im, hip, kn0, la_raw, ka_raw):
            la, ka = la_raw * sgn, ka_raw * sgn
            im_u = R._xform_part(up_im, hip, rdx, rdy, la if not is_back else la * 0.85)
            if not is_back:
                kn_m = W8._rot_pt(kn0, hip, la); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
                return im_u, R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka * 0.7), R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka * 0.7)
            kn_m = W8._rot_pt(kn0, hip, la * 0.85); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
            lift = -3.5 if ka_raw >= 20.0 else (0.0 if la_raw <= 0 else -1.5)
            lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1] + lift
            return im_u, R._xform_part(lo_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35), R._xform_part(bt_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35)

        lu_l, ll_l, bt_l = move_leg(parts["leg_l_up"], parts["leg_l_lo"], parts["boot_l"], hip_l, kn_l0, lla_r, kl_r)
        lu_r, ll_r, bt_r = move_leg(parts["leg_r_up"], parts["leg_r_lo"], parts["boot_r"], hip_r, kn_r0, lra_r, kr_r)
        torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, t_ang)
        neck_m = W8._rot_pt((cx, 26.0), tor_piv, t_ang); neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
        head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -t_ang * 0.5)
        coat_l_im = R._xform_part(parts["coat_l"], (34.0, 64.0), rdx, rdy, cl_r * sgn)
        coat_r_im = R._xform_part(parts["coat_r"], (52.0, 64.0), rdx, rdy, cr_r * sgn)

        sh_lm = W8._rot_pt(sh_l, tor_piv, t_ang); sh_lm = (sh_lm[0] + rdx, sh_lm[1] + rdy)
        sh_rm = W8._rot_pt(sh_r, tor_piv, t_ang); sh_rm = (sh_rm[0] + rdx, sh_rm[1] + rdy)
        ala, ara = t_ang + ala_r * sgn, t_ang + ara_r * sgn
        arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1], ala)
        arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1], ara)
        wr_lm = W8._rot_pt(wr_l0, sh_l, ala); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1])
        wr_rm = W8._rot_pt(wr_r0, sh_r, ara); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1])

        if dir_id == "so":
            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            off_wrist = W8._find_hand_center(arm_l_im, wr_lm)
            wpn_ang = -18.0 + 0.35 * ara + w_ex * sgn
        elif dir_id == "no":
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_lm)
            off_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            wpn_ang = -14.0 + 0.35 * ala + w_ex * sgn
        else:  # nl
            hand_0_nl = W8._find_hand_center(parts["arm_l"], wr_l0)
            wr_nl = W8._rot_pt(hand_0_nl, sh_l, ala)
            wr_nl = (wr_nl[0] + sh_lm[0] - sh_l[0], wr_nl[1] + sh_lm[1] - sh_l[1])
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_nl)
            off_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            wpn_ang = -12.0 + 0.35 * ala + w_ex * sgn

        wpn_im, wpn_n = _place_class_weapon(cls_id, wpn_wrist, wpn_ang, mirror_x=True)
        stack = []
        if cls_id == "arqueiro" and not is_back:
            q_im, q_n = _build_archer_quiver(neck_m[0] + 3.0, neck_m[1] + 2.0, mirror_x=False)
            stack.append(("torso", q_im, q_n))
        if dir_id == "nl" and not w_front:
            stack.append(("weapon", wpn_im, wpn_n))
        stack.extend([
            ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
            ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
            ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
            ("torso", torso_im, None), ("cabeca", head_im, None),
        ])
        if cls_id == "arqueiro" and is_back:
            q_im, q_n = _build_archer_quiver(neck_m[0], neck_m[1] + 4.0, mirror_x=(dir_id == "nl"))
            stack.append(("torso", q_im, q_n))
        if dir_id != "nl" or w_front:
            stack.append(("weapon", wpn_im, wpn_n))
        stack.extend([("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None)])
        if w_front:
            stack.append(("weapon", wpn_im, wpn_n))
        if cls_id == "guerreiro":
            sh_im, sh_n = _place_warrior_shield((off_wrist[0] + (4.0 * sgn if action_id == "defesa" else 0.0), off_wrist[1] - (7.0 if action_id == "defesa" else 2.0)), ala if dir_id == "so" else ara, narrow=False)
            if not is_back or dir_id == "nl":
                stack.append(("torso", sh_im, sh_n))
            else:
                stack.insert(0, ("torso", sh_im, sh_n))
        if fx_kind:
            fx_x = (cx + rdx) if fx_kind == "dodge_dust" else (wpn_wrist[0] + 8.0 * sgn)
            fx_y = 116.0 if fx_kind == "dodge_dust" else (wpn_wrist[1] - (28.0 if cls_id in ("mago", "curador") else 0.0))
            stack.append(("fx", _draw_class_fx(fx_kind, fx_x, fx_y, sgn, cls_id), None))
        frames.append(W8._compose_stack(stack))
    return frames


def exportar_classes(classes: list[str] | None = None) -> int:
    """Exporta as 10 sheets Síntese 5 (`{guerreiro,arqueiro,mago,curador,invocador}_{m,f}`) + audita pixely."""
    targets = classes or CLASS_ORDER
    CORPO_DIR.mkdir(parents=True, exist_ok=True)
    fails = 0
    for cls_id in targets:
        spec = CLASS_SPECS[cls_id]
        for sex in ("m", "f"):
            out_base = f"{cls_id}_{sex}"
            anims = A.build_animations(spec["is_grace"])
            frames_a: list[Image.Image] = []
            frames_n: list[Image.Image] = []
            anims_meta: list[dict] = []

            # 1) 51 quadros canônicos SL
            for anim in anims:
                for po in anim["poses"]:
                    comp, comp_n = _render_sl_pose(cls_id, sex, po)
                    frames_a.append(comp)
                    frames_n.append(comp_n)
                anims_meta.append({"id": anim["id"], "durs": list(anim["durs"]), "loop": bool(anim["loop"])})

            # 2) 240 quadros direcionais (6 ações × 8 direções)
            for aspec in A8.ACTION_SPECS:
                aid = aspec["id"]
                for d_id in W8.COMPASS_ORDER:
                    dframes = render_class_action_direction(cls_id, sex, aid, d_id)
                    for comp, comp_n in dframes:
                        frames_a.append(comp)
                        frames_n.append(comp_n)
                    anims_meta.append({"id": f"{aid}_{d_id}", "durs": list(aspec["durs"]), "loop": bool(aspec["loop"])})

            png_path = CORPO_DIR / f"{out_base}.png"
            nrm_path = CORPO_DIR / f"{out_base}_n.png"
            json_path = CORPO_DIR / f"{out_base}.json"
            atlas, natlas, meta = A8.pack_atlas_2d(frames_a, frames_n, anims_meta, png_path.name, ppu=72)
            atlas.save(png_path, optimize=True)
            natlas.save(nrm_path, optimize=True)
            json_path.write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")

            chk = subprocess.run(
                [
                    "pixely", "checar", str(png_path),
                    "--realismo", "realista",
                    "--paleta", str(L.PALETTE_GPL),
                    "--sheet", f"{W}x{H}",
                    "--normal-map", str(nrm_path),
                ],
                capture_output=True, text=True, check=False,
            )
            if chk.returncode != 0:
                print(f"[FAIL] {png_path.relative_to(ROOT)}: {chk.stdout.strip()[:240]}")
                fails += 1
            else:
                print(f"[OK]   {png_path.relative_to(ROOT)} + _n.png ({atlas.width}x{atlas.height}, {len(frames_a)}q, {len(anims_meta)} tags)")
    print(f"Exportação das 5 classes concluída | falhas={fails}")
    return fails


def _extract_frame(png_path: Path, tag_name: str, q_idx: int) -> Image.Image:
    im = Image.open(png_path).convert("RGBA")
    meta = json.loads(png_path.with_suffix(".json").read_text(encoding="utf-8"))
    for tag in meta["tags"]:
        if tag["name"] == tag_name:
            fi = min(tag["to"], tag["from"] + q_idx)
            fd = meta["frames"][fi]
            return im.crop((fd["x"], fd["y"], fd["x"] + fd["w"], fd["y"] + fd["h"]))
    raise KeyError(tag_name)


def _silhouette_black(im: Image.Image) -> Image.Image:
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    spx, opx = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            if spx[x, y][3] > 0:
                opx[x, y] = (18, 16, 15, 255)
    return out


def gerar_pranchas() -> list[Path]:
    """Gera 3 pranchas: Teste de Silhueta GDD §3.5 + 8 direções M + 8 direções F."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []

    # 1) Prancha de Silhueta + Albedo + Normal Map das 5 classes (M e F)
    bw, bh = 1560, 740
    sb = Image.new("RGBA", (bw, bh), (24, 21, 19, 255))
    d = ImageDraw.Draw(sb)
    d.rectangle([0, 0, bw - 1, 56], fill=(34, 29, 25, 255))
    d.text((18, 10), "5 CLASSES EVOLUIDAS SINTESE 5 (M/F) - TESTE DE SILHUETA GDD 3.5 + ALBEDO + NORMAL MAP (+Y UP)", fill=(216, 188, 124, 255))
    d.text((18, 30), "Guerreiro (elmo+escudo+espada) | Arqueiro (arco longo+aljava) | Mago (chapeu+cajado) | Curador (sobrecasaca marfim+folha) | Invocador (capuz ponta+grimorio)", fill=(233, 223, 198, 255))

    slots = [(c, s) for c in CLASS_ORDER for s in ("m", "f")]
    cell_w = 150
    x0_start = 30
    row_specs = [
        ("1. ALBEDO DEFINITIVO (88x128 - SL IDLE_1 Q0)", 66, "albedo"),
        ("2. TESTE DE SILHUETA PURA (GDD 3.5 - LEITURA INSTANTANEA)", 236, "sil"),
        ("3. ATAQUE ASSINATURA (SL ATAQUE Q1 - IMPACTO + FX DA CLASSE)", 406, "atk"),
        ("4. NORMAL MAP VOLUMETRICO (_n.png - OPENGL +Y UP)", 576, "nrm"),
    ]
    for rtitle, ry, mode in row_specs:
        d.rectangle([16, ry, bw - 17, ry + 18], fill=(42, 36, 31, 255))
        d.text((24, ry + 3), rtitle, fill=(126, 240, 224, 255))
        y_img = ry + 22
        for idx, (cls_id, sex) in enumerate(slots):
            cx0 = x0_start + idx * cell_w
            bg = (212, 204, 188, 255) if mode == "sil" else (32, 28, 25, 255)
            d.rectangle([cx0, y_img, cx0 + 138, y_img + H + 12], fill=bg, outline=(62, 54, 46, 255))
            p_png = CORPO_DIR / f"{cls_id}_{sex}.png"
            p_nrm = CORPO_DIR / f"{cls_id}_{sex}_n.png"
            if mode == "albedo":
                fr = _extract_frame(p_png, "idle_1_sl", 0)
            elif mode == "sil":
                fr = _silhouette_black(_extract_frame(p_png, "idle_1_sl", 0))
            elif mode == "atk":
                fr = _extract_frame(p_png, "ataque_sl", 1)
            else:
                meta = json.loads(p_png.with_suffix(".json").read_text(encoding="utf-8"))
                im_n = Image.open(p_nrm).convert("RGBA")
                fd = meta["frames"][0]
                fr = im_n.crop((fd["x"], fd["y"], fd["x"] + fd["w"], fd["y"] + fd["h"]))
            sb.alpha_composite(fr, (cx0 + 25, y_img))
            lbl_col = (24, 20, 18, 255) if mode == "sil" else (216, 188, 124, 255)
            d.text((cx0 + 28, y_img + H), f"{CLASS_SPECS[cls_id]['label']} {sex.upper()}", fill=lbl_col)

    p_sil = OUT_DIR / "prancha_classes_s5_silhuetas.png"
    sb.save(p_sil, optimize=True)
    paths.append(p_sil)
    print(f"[OK]   {p_sil.relative_to(ROOT)} ({sb.width}x{sb.height})")

    # 2) Pranchas 8 direções (M e F): 5 classes × 8 direções (`andar` q0)
    dir_labels = [("s", "S"), ("sl", "SL"), ("l", "L"), ("nl", "NL"), ("n", "N"), ("no", "NO"), ("o", "O"), ("so", "SO")]
    for sex, title in (("m", "MASCULINO (M)"), ("f", "FEMININO (F)")):
        gw, gh = 756, 920
        gb = Image.new("RGBA", (gw, gh), (24, 21, 19, 255))
        gd = ImageDraw.Draw(gb)
        gd.rectangle([0, 0, gw - 1, 56], fill=(34, 29, 25, 255))
        gd.text((16, 10), f"5 CLASSES EVOLUIDAS 8 DIRECOES - {title} - 291Q / 58 TAGS (1408x2432)", fill=(126, 240, 224, 255))
        gd.text((16, 30), "Caminhada (andar_<dir> q0) nas 8 direcoes da rosa dos ventos - sem espelhamento - 0 cortes de borda", fill=(233, 223, 198, 255))

        y_cur = 66
        for cls_id in CLASS_ORDER:
            gd.rectangle([12, y_cur, gw - 13, y_cur + 18], fill=(42, 36, 31, 255))
            gd.text((18, y_cur + 3), f"{CLASS_SPECS[cls_id]['label']} ({sex.upper()}) - ANDAR 8 DIRECOES", fill=(244, 236, 220, 255))
            y_cur += 22
            p_png = CORPO_DIR / f"{cls_id}_{sex}.png"
            for ci, (d_id, d_lbl) in enumerate(dir_labels):
                cx0 = 18 + ci * 90
                gd.rectangle([cx0, y_cur, cx0 + W - 1, y_cur + H + 12], fill=(32, 28, 25, 255), outline=(62, 54, 46, 255))
                fr = _extract_frame(p_png, f"andar_{d_id}", 0)
                gb.alpha_composite(fr, (cx0, y_cur))
                gd.text((cx0 + 36, y_cur + H), d_lbl, fill=(216, 188, 124, 255))
            y_cur += H + 20

        out_g = OUT_DIR / f"prancha_classes_s5_8dir_{sex}.png"
        gb.save(out_g, optimize=True)
        paths.append(out_g)
        print(f"[OK]   {out_g.relative_to(ROOT)} ({gb.width}x{gb.height})")
    return paths


def paprika_push() -> int:
    """Publica a Seção 15 (5 Classes Evoluídas Síntese 5) no Paprika (`Personagens`, y=25780)."""
    p = L.PaprikaClient()
    ws_id = W8.WS_ID
    page_id = "xr1dnrpqo8"

    got = p.call("get_nodes", {"workspaceId": ws_id, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if kids:
        kinfo = p.call("get_nodes", {"workspaceId": ws_id, "ids": kids}).get("structuredContent", {}).get("nodes", [])
        to_del = [
            n["id"] for n in kinfo
            if any(n.get("name", "").startswith(pref) for pref in ("sec15_classes_s5", "ClassesS5 ·"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": ws_id, "ids": to_del, "batch": "classes-s5-reset"})

    batch = "classes-s5-v1"
    y_hdr = 25780  # abaixo da Seção 14 (que termina em y=25702)
    p.call("create_nodes", {
        "workspaceId": ws_id, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "sec15_classes_s5_hdr",
            "x": 40, "y": y_hdr, "width": 1560, "height": 98,
            "fill": "#281d17", "radius": 10, "stroke": {"color": "#d8bc7c", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {
                    "type": "text", "name": "t",
                    "text": "15 · CLASSES EVOLUÍDAS SÍNTESE 5 — GUERREIRO · ARQUEIRO · MAGO · CURADOR · INVOCADOR (M/F · 291Q · 8 DIR)",
                    "fontSize": 19, "fontWeight": 700, "color": "#d8bc7c",
                },
                {
                    "type": "text", "name": "s", "width": 1512,
                    "text": "10 spritesheets definitivas 88×128 (72 ppu · 291q / 58 tags · atlas 2D 1408×2432 + _n.png OpenGL +Y up) cumprindo o teste de silhueta GDD §3.5 e 10/10 aprovadas no pixely v0.4.0 --normal-map.",
                    "fontSize": 12, "color": "#e9dfc6",
                },
            ],
        }],
    })

    boards = [
        ("ClassesS5 · Silhuetas e Normal Maps", OUT_DIR / "prancha_classes_s5_silhuetas.png", 40, y_hdr + 118),
        ("ClassesS5 · 8 Direções Masculino (M)", OUT_DIR / "prancha_classes_s5_8dir_m.png", 40, y_hdr + 118 + 740 + 28),
        ("ClassesS5 · 8 Direções Feminino (F)",  OUT_DIR / "prancha_classes_s5_8dir_f.png", 824, y_hdr + 118 + 740 + 28),
    ]
    for bname, bpath, bx, by in boards:
        if not bpath.exists():
            gerar_pranchas()
        bim = Image.open(bpath)
        src_url = "data:image/png;base64," + base64.b64encode(bpath.read_bytes()).decode("ascii")
        res = p.call("import_image", {
            "workspaceId": ws_id, "parentId": page_id,
            "src": src_url,
            "x": bx, "y": by, "width": bim.width,
            "rendering": "pixelated", "place": "none",
            "label": bname,
            "batch": batch,
        })
        nid = res["structuredContent"]["roots"][0]["id"]
        p.call("update_nodes", {
            "workspaceId": ws_id,
            "updates": [{"id": nid, "props": {"name": bname}}],
            "batch": batch,
        })

    p.call("release_nodes", {})
    print(f"[OK]   Paprika Seção 15 publicada em Personagens (y={y_hdr}..{y_hdr + 118 + 740 + 28 + 920})")
    return 0


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    targets = [a for a in sys.argv[2:] if a in CLASS_SPECS] or None
    if cmd == "exportar":
        return exportar_classes(targets)
    if cmd == "pranchas":
        gerar_pranchas()
        return 0
    if cmd == "paprika-push":
        return paprika_push()
    if cmd == "tudo":
        rc = exportar_classes(targets)
        gerar_pranchas()
        return rc
    print(f"Comando desconhecido: {cmd}")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
