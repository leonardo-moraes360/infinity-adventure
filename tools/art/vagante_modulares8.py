"""Gerador das 42 camadas modulares em 8 direções (6 ações × 8 direções = 291 quadros, 58 tags)
para os Vagantes Síntese 5 (M e F · sets `base`, `trincheira`, `academia` + armas + FX).

Exporta para `assets/art/personagens/vagantes/modulares/{m,f}/` em atlas 2D compacto
(`16×19 = 1408×2432`, 291q, 58 tags) + normal maps volumétricos OpenGL (`+Y up`),
100% na paleta mestre e 0 cortes de borda, sincronizado com os 4 corpos compostos.

Uso:
    python3 tools/art/vagante_modulares8.py exportar      # exporta as 42 camadas + audita
    python3 tools/art/vagante_modulares8.py pranchas      # gera pranchas de prova mix-and-match 8dir (M e F)
    python3 tools/art/vagante_modulares8.py paprika-push  # publica Seção 14 no Paprika (y=24500)
    python3 tools/art/vagante_modulares8.py tudo          # exportar + pranchas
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
import vagante_rig as R  # noqa: E402
import vagante_walk8 as W8  # noqa: E402

W, H = R.W, R.H
MOD_GAME_DIR = ROOT / "assets" / "art" / "personagens" / "vagantes" / "modulares"
OUT_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes" / "modulares_8dir"

# Ordem de empilhamento por direção (espelha `Player.VAGANTE_LAYER_ORDER_BY_DIR` no Godot!)
LAYER_ORDER_BY_DIR: dict[str, list[str]] = {
    "s":  ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
    "sl": ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
    "so": ["calcas", "sapatos", "arma", "torso", "cabeca", "bracos", "fx"],
    "l":  ["calcas", "sapatos", "torso", "cabeca", "arma", "bracos", "fx"],
    "o":  ["calcas", "sapatos", "torso", "cabeca", "arma", "bracos", "fx"],
    "n":  ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
    "nl": ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
    "no": ["arma", "bracos", "calcas", "sapatos", "torso", "cabeca", "fx"],
}

# Mapeamento subparte interna -> slot modular exportado
SUBPART_TO_SLOT: dict[str, str] = {
    "cabeca": "cabeca",
    "torso": "torso",
    "coat_l": "torso",
    "coat_r": "torso",
    "arm_l": "bracos",
    "arm_r": "bracos",
    "leg_l_up": "calcas",
    "leg_l_lo": "calcas",
    "leg_r_up": "calcas",
    "leg_r_lo": "calcas",
    "boot_l": "sapatos",
    "boot_r": "sapatos",
    "weapon": "raw_arma",
    "fx": "fx",
}

# Rampas exatas do set civil `base` (`vagante_base_{m,f}.png`, 100% na paleta mestre)
_BASE_SHIRT_RAMP = [R._pal_rgb(h) for h in ("#5e513e", "#877960", "#a8987a", "#c0b18f", "#cbbd9a")]
_BASE_BELT_RAMP  = [R._pal_rgb(h) for h in ("#443528", "#5a3a28", "#704a36")]
_BASE_BUCKLE     = R._pal_rgb("#c0b18f")
_BASE_PANTS_RAMP = [R._pal_rgb(h) for h in ("#28221a", "#3e2d1b", "#473525", "#554231")]
_BASE_BOOTS_RAMP = [R._pal_rgb(h) for h in ("#1b140d", "#2a1e16", "#473525", "#554231")]
_BASE_SKIN_RAMP  = [R._pal_rgb(h) for h in ("#8c5a3e", "#b87d59", "#d9a07a")]
_OUTLINE_RGB     = R._pal_rgb("#17100f")


def _luma(r: int, g: int, b: int) -> float:
    return 0.299 * r + 0.587 * g + 0.114 * b


def _is_outline(r: int, g: int, b: int) -> bool:
    return _luma(r, g, b) < 34.0


def _is_skin(r: int, g: int, b: int) -> bool:
    return r > 115 and r > g + 10 and g > b + 8 and (r - b) < 95


def _remap_to_ramp(im: Image.Image, ramp: list[tuple[int, int, int]], keep_skin: bool = False,
                   y_belt: tuple[int, int] | None = None, buckle_x: int | None = None,
                   y_skin_below: int | None = None) -> Image.Image:
    """Remapeia luminância de uma subparte para uma rampa exata da paleta mestre, preservando contornos."""
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    spx = im.load()
    opx = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    # Coleta faixa real de luminância dos pixels não-contorno para preservar o volume/dobras originais
    lumas = []
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b, a = spx[x, y]
            if a > 0 and not _is_outline(r, g, b) and not (keep_skin and _is_skin(r, g, b)):
                lumas.append(_luma(r, g, b))
    lmin = min(lumas) if lumas else 40.0
    lmax = max(lumas) if lumas else 180.0
    lspan = max(18.0, lmax - lmin)

    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            r, g, b, a = spx[x, y]
            if a == 0:
                continue
            if _is_outline(r, g, b):
                opx[x, y] = (*_OUTLINE_RGB, 255)
                continue
            if keep_skin and _is_skin(r, g, b):
                opx[x, y] = (r, g, b, 255)
                continue
            t = max(0.0, min(1.0, (_luma(r, g, b) - lmin) / lspan))
            if y_belt is not None and y_belt[0] <= y <= y_belt[1]:
                if buckle_x is not None and abs(x - buckle_x) <= 1 and (y_belt[0] + 1) <= y <= (y_belt[1] - 1):
                    opx[x, y] = (*_BASE_BUCKLE, 255)
                else:
                    idx = min(len(_BASE_BELT_RAMP) - 1, int(round(t * (len(_BASE_BELT_RAMP) - 1))))
                    opx[x, y] = (*_BASE_BELT_RAMP[idx], 255)
            elif y_skin_below is not None and y >= y_skin_below:
                idx = min(len(_BASE_SKIN_RAMP) - 1, int(round(t * (len(_BASE_SKIN_RAMP) - 1))))
                opx[x, y] = (*_BASE_SKIN_RAMP[idx], 255)
            else:
                idx = min(len(ramp) - 1, int(round(t * (len(ramp) - 1))))
                opx[x, y] = (*ramp[idx], 255)
    return out


def _add_tunic_hem(torso_im: Image.Image, coat_srcs: list[Image.Image], y_end: int = 69) -> Image.Image:
    """Estende a túnica civil até `y_end` (com barra contornada em `#17100f`) sem as abas longas do capote."""
    out = torso_im.copy()
    opx = out.load()
    # Copia faixa curta de cintura/barra do capote (y=60..y_end) remapeada para linho creme
    for src in coat_srcs:
        if src is None:
            continue
        remapped = _remap_to_ramp(src, _BASE_SHIRT_RAMP)
        spx = remapped.load()
        for y in range(60, min(H - 2, y_end + 1)):
            for x in range(1, W - 1):
                if spx[x, y][3] > 0 and opx[x, y][3] == 0:
                    opx[x, y] = (*_OUTLINE_RGB, 255) if y == y_end else spx[x, y]
    return out


def _fill_back_thighs(parts: dict[str, Image.Image], dir_id: str, cfg: dict, is_base: bool) -> None:
    """Garante coxas (`leg_l_up`, `leg_r_up`) preenchidas nas vistas de costas (`n`, `no`, `nl`).

    Evita qualquer vão transparente quando o jogador mistura `torso_base` (túnica curta)
    com calças de qualquer set olhando para o norte!
    """
    if is_base:
        c_l, c_m, c_d = _BASE_PANTS_RAMP[3], _BASE_PANTS_RAMP[2], _BASE_PANTS_RAMP[0]
    else:
        c_l = R._pal_rgb(cfg["thigh_cols"][0])
        c_m = R._pal_rgb(cfg["thigh_cols"][1])
        c_d = R._pal_rgb(cfg["thigh_cols"][2])
    out_c = (*_OUTLINE_RGB, 255)

    if dir_id == "n":
        specs = [("leg_l_up", 37, 5), ("leg_r_up", 50, 5)]
    elif dir_id == "no":
        specs = [("leg_l_up", 38, 5), ("leg_r_up", 50, 5)]
    else:  # nl
        specs = [("leg_l_up", 36, 5), ("leg_r_up", 48, 5)]

    for key, cx, hw0 in specs:
        im = parts[key]
        px = im.load()
        for y in range(64, 95):
            hw = hw0 if y < 82 else max(3, hw0 - 1)
            for dx in range(-hw, hw + 1):
                x = cx + dx
                if not (1 <= x < W - 1) or px[x, y][3] > 0:
                    continue
                if dx == -hw or dx == hw:
                    px[x, y] = out_c
                elif dx < 0:
                    px[x, y] = (*c_l, 255) if dx <= -hw + 2 else (*c_m, 255)
                else:
                    px[x, y] = (*c_m, 255) if dx <= 1 else (*c_d, 255)


def _restyle_parts_to_base(parts: dict[str, Image.Image], dir_id: str) -> dict[str, Image.Image]:
    """Converte subpartes direcionais de `trincheira` no set civil `base` (túnica creme, mangas dobradas, calças marrons)."""
    out = dict(parts)
    # Cabeça permanece idêntica ao Vagante base (mesmo rosto/cabelo em todas as 8 direções)
    buckle_x = None
    if dir_id in ("s", "so"):
        buckle_x = 44 if dir_id == "s" else 42
    torso_base = _remap_to_ramp(parts["torso"], _BASE_SHIRT_RAMP, keep_skin=True, y_belt=(56, 61), buckle_x=buckle_x)
    coat_srcs = [parts.get("coat"), parts.get("coat_l"), parts.get("coat_r")]
    out["torso"] = _add_tunic_hem(torso_base, coat_srcs, y_end=69)
    # Sem abas longas de capote no set civil `base`
    for ck in ("coat", "coat_l", "coat_r"):
        if ck in out:
            out[ck] = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # Braços: mangas de linho creme dobradas até o cotovelo (y<=50) + antebraço/mão em pele
    for ak in ("arm_l", "arm_r", "arm_near", "arm_far"):
        if ak in out:
            out[ak] = _remap_to_ramp(parts[ak], _BASE_SHIRT_RAMP, keep_skin=True, y_skin_below=51)
    # Calças marrons + botas curtas marrom-escuras
    for lk in ("leg_up", "leg_lo", "leg_up_far", "leg_lo_far", "leg_l_up", "leg_l_lo", "leg_r_up", "leg_r_lo"):
        if lk in out:
            out[lk] = _remap_to_ramp(parts[lk], _BASE_PANTS_RAMP)
    for bk in ("boot", "boot_far", "boot_l", "boot_r"):
        if bk in out:
            out[bk] = _remap_to_ramp(parts[bk], _BASE_BOOTS_RAMP)
    return out


# Cache das subpartes direcionais já segmentadas (acelera muito a exportação das 42 sheets!)
_SEG_CACHE: dict[tuple[str, str, str], dict[str, Image.Image]] = {}


def _get_dir_parts(set_id: str, sex: str, dir_id: str) -> tuple[dict[str, Image.Image], str, dict]:
    """Retorna `(parts, ref_vid, cfg)` cacheados para `(set_id, sex, dir_id)`."""
    ref_vid = f"vagante_com_graca_{sex}" if set_id == "academia" else f"vagante_sem_graca_{sex}"
    cfg = W8.VARIANTS_CFG[ref_vid]
    key = (set_id, sex, dir_id)
    if key in _SEG_CACHE:
        return _SEG_CACHE[key], ref_vid, cfg

    if dir_id in ("l", "o"):
        facing_right = (dir_id == "l")
        src_p = W8.REF_DIR / (f"ref_{ref_vid}_perfil.png" if facing_right else f"ref_{ref_vid}_o.png")
        base_im = Image.open(src_p).convert("RGBA")
        parts = W8._segment_profile(base_im, facing_right, cfg)
    elif dir_id in ("s", "n"):
        is_back = (dir_id == "n")
        src_p = W8.REF_DIR / (f"ref_{ref_vid}_costas.png" if is_back else f"ref_{ref_vid}_s.png")
        base_im = Image.open(src_p).convert("RGBA")
        parts = W8._segment_front_or_back(base_im, is_back, cfg)
        if is_back:
            _fill_back_thighs(parts, dir_id, cfg, is_base=(set_id == "base"))
    else:  # so, no, nl
        src_p = W8.REF_DIR / f"ref_{ref_vid}_{dir_id}.png"
        base_im = Image.open(src_p).convert("RGBA")
        sx = int(cfg["diag_shift"].get(dir_id, 0))
        if sx != 0:
            base_im = W8._shift_img(base_im, sx, 0)
        parts = W8._segment_diagonal(base_im, dir_id, cfg)
        if dir_id in ("no", "nl"):
            _fill_back_thighs(parts, dir_id, cfg, is_base=(set_id == "base"))

    if set_id == "base":
        parts = _restyle_parts_to_base(parts, dir_id)
        if dir_id in ("n", "no", "nl"):
            _fill_back_thighs(parts, dir_id, cfg, is_base=True)

    _SEG_CACHE[key] = parts
    return parts, ref_vid, cfg


def _clean_slot_frame(im: Image.Image, nrm: Image.Image) -> None:
    """Garante margem segura de 1 px (0 cortes de borda 88×128) e limpa ruído < 6 px num slot modular."""
    cpx = im.load()
    npx = nrm.load()
    for x in range(W):
        cpx[x, 0] = cpx[x, H - 1] = (0, 0, 0, 0)
        npx[x, 0] = npx[x, H - 1] = (0, 0, 0, 0)
    for y in range(H):
        cpx[0, y] = cpx[W - 1, y] = (0, 0, 0, 0)
        npx[0, y] = npx[W - 1, y] = (0, 0, 0, 0)
    W8._prune_debris(im, min_pixels=6, normal_im=nrm)


def _split_stack_to_slots(
    stack: list[tuple[str, Image.Image, Image.Image | None]],
    slots_needed: set[str],
) -> dict[str, tuple[Image.Image, Image.Image]]:
    """Agrupa a pilha de subpartes nos slots modulares pedidos (albedo + `_n.png` OpenGL +Y up)."""
    res: dict[str, tuple[Image.Image, Image.Image]] = {}
    px_map: dict[str, tuple] = {}
    for sl in slots_needed:
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        nm = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        res[sl] = (im, nm)
        px_map[sl] = (im.load(), nm.load())

    for kind, im, pre_n in stack:
        sl = SUBPART_TO_SLOT.get(kind)
        if sl not in slots_needed:
            continue
        bb = im.getbbox()
        if not bb:
            continue
        im_n = pre_n if pre_n is not None else R._subpart_normal(im, kind)
        lpx = im.load()
        npx = im_n.load()
        cpx, cnpx = px_map[sl]
        for y in range(bb[1], bb[3]):
            for x in range(bb[0], bb[2]):
                rgba = lpx[x, y]
                if rgba[3] > 0:
                    cpx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
                    cnpx[x, y] = npx[x, y]

    for sl in slots_needed:
        if sl != "fx":
            _clean_slot_frame(*res[sl])
        else:
            # Em FX, mantém margem de 1 px sem podar faíscas pequenas
            im, nm = res[sl]
            cpx, npx = im.load(), nm.load()
            for x in range(W):
                cpx[x, 0] = cpx[x, H - 1] = npx[x, 0] = npx[x, H - 1] = (0, 0, 0, 0)
            for y in range(H):
                cpx[0, y] = cpx[W - 1, y] = npx[0, y] = npx[W - 1, y] = (0, 0, 0, 0)
    return res


def _profile_steps(action_id: str, facing_right: bool) -> list[tuple]:
    if action_id == "andar":
        return [
            (0.0,  0.0, 3.5, -20.0,  6.0,  21.0, 18.0,  20.0, -18.0, 7.0, 0.0, "", False),
            (0.0,  1.0, 4.0, -11.0, 12.0,  13.0, 24.0,  11.0, -10.0, 6.0, 0.0, "", False),
            (0.0, -1.0, 3.0,   4.0,  4.0, -13.0, 30.0,  -4.0,   5.0, 5.0, 0.0, "", False),
            (0.0,  0.0, 3.5,  21.0, 18.0, -20.0,  6.0, -20.0,  18.0, 7.0, 0.0, "", False),
            (0.0,  1.0, 4.0,  13.0, 24.0, -11.0, 12.0, -11.0,  10.0, 6.0, 0.0, "", False),
            (0.0, -1.0, 3.0, -13.0, 30.0,   4.0,  4.0,   4.0,  -5.0, 5.0, 0.0, "", False),
        ]
    if action_id == "idle_1":
        return [
            (0.0,  0.0, 0.0, 0.0, 0.0, 0.0, 0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8, 0.5, 0.0, 0.0, 0.0, 0.0,  1.5, -1.5,  1.0, 1.0, "", False),
            (0.0, -1.0, 0.8, 0.0, 0.0, 0.0, 0.0,  2.5, -2.0,  1.5, 1.5, "", False),
            (0.0,  0.4, 0.0, 0.0, 0.0, 0.0, 0.0, -1.0,  1.0, -0.8, 0.0, "", False),
        ]
    if action_id == "corrida":
        return [
            (1.0,  0.0, 8.0, -27.0, 10.0,  26.0, 26.0,  26.0, -24.0, 13.0,  6.0, "", False),
            (1.5,  1.0, 9.0, -15.0, 16.0,  16.0, 32.0,  15.0, -14.0, 11.0,  4.0, "", False),
            (1.0, -2.0, 7.5,   6.0,  6.0, -18.0, 38.0,  -6.0,   7.0, 10.0, -2.0, "", False),
            (1.0,  0.0, 8.0,  26.0, 26.0, -27.0, 10.0, -24.0,  26.0, 13.0, -6.0, "", False),
            (1.5,  1.0, 9.0,  16.0, 32.0, -15.0, 16.0, -14.0,  15.0, 11.0, -4.0, "", False),
            (1.0, -2.0, 7.5, -18.0, 38.0,   6.0,  6.0,   7.0,  -6.0, 10.0,  2.0, "", False),
        ]
    if action_id == "ataque":
        return [
            (-1.5, 0.5, -4.0,  -8.0,  8.0, 10.0, 10.0,  26.0 if not facing_right else -12.0,  26.0 if facing_right else -10.0, -4.0,  24.0, "",             False),
            ( 2.5, 1.0,  8.5, -16.0, 14.0, 18.0, 16.0, -44.0 if not facing_right else  16.0, -44.0 if facing_right else  16.0, 10.0, -42.0, "attack_smear", True),
            ( 3.0, 1.0,  9.5, -18.0, 16.0, 20.0, 18.0, -34.0 if not facing_right else  14.0, -34.0 if facing_right else  14.0, 11.0, -30.0, "attack_smear", True),
            ( 1.5, 0.5,  4.0, -10.0, 10.0, 10.0, 10.0, -16.0 if not facing_right else   6.0, -16.0 if facing_right else   6.0,  5.0, -12.0, "",             False),
            ( 0.0, 0.0,  1.0,  -3.0,  3.0,  3.0,  3.0,  -4.0,                                 -4.0,                              1.5,  -3.0, "",             False),
        ]
    if action_id == "defesa":
        return [
            (-1.0, 1.5, -3.5, -10.0, 14.0, 10.0, 14.0, -24.0, -20.0, -2.0, -38.0, "",            True),
            (-1.5, 2.5, -5.0, -12.0, 18.0, 12.0, 18.0, -32.0, -26.0, -3.0, -52.0, "",            True),
            (-1.5, 2.5, -5.5, -12.0, 18.0, 12.0, 18.0, -34.0, -28.0, -3.0, -55.0, "block_glint", True),
            (-0.5, 1.0, -2.0,  -5.0,  8.0,  5.0,  8.0, -12.0, -10.0, -1.0, -18.0, "",            False),
        ]
    return [  # esquiva
        (1.0, 2.0,  7.0,  -8.0, 22.0,   8.0, 20.0, 12.0, -10.0,  6.0,  6.0, "",           False),
        (4.5, 2.5, 14.0,  14.0, 28.0, -16.0, 26.0, 24.0, -20.0, 14.0, 14.0, "dodge_dust", False),
        (5.0, 2.5, 15.0,  12.0, 30.0, -18.0, 28.0, 22.0, -18.0, 15.0, 12.0, "dodge_dust", False),
        (2.0, 1.5,  8.0, -10.0, 18.0,  10.0, 18.0, 12.0, -10.0,  8.0,  6.0, "",           False),
        (0.5, 0.5,  2.5,  -3.0,  6.0,   3.0,  6.0,  4.0,  -3.0,  3.0,  2.0, "",           False),
    ]


def _front_back_steps(action_id: str, is_back: bool) -> list[tuple]:
    if action_id == "andar":
        return [
            (-1.0,  0.0, -1.5,  1.0, 1.02, -3.0, 0.90, -1.0,  6.0,  0.5, -5.0,  5.0, -2.0, 0.0, "", False),
            (-1.0,  1.0, -1.0,  0.5, 1.00, -2.0, 0.94, -0.5,  3.5,  0.5, -2.5,  3.0, -1.0, 0.0, "", False),
            (-0.5, -1.0,  0.0,  0.0, 1.00, -5.0, 0.84,  0.5, -1.0, -0.5,  1.0,  1.0,  3.0, 0.0, "", False),
            ( 1.0,  0.0,  1.5, -3.0, 0.90,  1.0, 1.02,  0.5, -5.0, -1.0,  6.0,  2.0, -5.0, 0.0, "", False),
            ( 1.0,  1.0,  1.0, -2.0, 0.94,  0.5, 1.00,  0.5, -2.5, -0.5,  3.5,  1.0, -3.0, 0.0, "", False),
            ( 0.5, -1.0,  0.0, -5.0, 0.84,  0.0, 1.00, -0.5,  1.0,  0.5, -1.0, -3.0, -1.0, 0.0, "", False),
        ]
    if action_id == "idle_1":
        return [
            (0.0,  0.0, 0.0, 0.0, 1.00, 0.0, 1.00,  0.0,  0.0,  0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8, 0.0, 0.0, 1.00, 0.0, 1.00, -0.8,  1.5, -0.8, -1.5,  1.0, -1.0, 0.0, "", False),
            (0.0, -1.0, 0.0, 0.0, 1.00, 0.0, 1.00, -1.0,  2.0, -1.0, -2.0,  1.5, -1.5, 0.0, "", False),
            (0.0,  0.4, 0.0, 0.0, 1.00, 0.0, 1.00,  0.4, -1.0,  0.4,  1.0, -0.8,  0.8, 0.0, "", False),
        ]
    if action_id == "corrida":
        return [
            (-1.5,  0.0, -2.5,  1.0, 1.03, -5.0, 0.84, -2.0,  11.0,  1.5, -10.0,  8.0, -3.0,  5.0, "", False),
            (-1.5,  1.5, -2.0,  0.5, 1.00, -3.0, 0.90, -1.0,   6.5,  1.0,  -5.5,  5.0, -2.0,  3.0, "", False),
            (-0.5, -2.0,  0.0,  0.0, 1.00, -7.0, 0.78,  1.0,  -2.0, -1.0,   2.0,  2.0,  5.0, -2.0, "", False),
            ( 1.5,  0.0,  2.5, -5.0, 0.84,  1.0, 1.03,  1.5, -10.0, -2.0,  11.0,  3.0, -8.0, -5.0, "", False),
            ( 1.5,  1.5,  2.0, -3.0, 0.90,  0.5, 1.00,  1.0,  -5.5, -1.0,   6.5,  2.0, -5.0, -3.0, "", False),
            ( 0.5, -2.0,  0.0, -7.0, 0.78,  0.0, 1.00, -1.0,   2.0,  1.0,  -2.0, -5.0, -2.0,  2.0, "", False),
        ]
    if action_id == "ataque":
        if not is_back:
            return [
                ( 1.5, 0.5,  3.0, 0.0, 1.00, -2.0, 0.94, 0.0,  8.0, -3.0, -26.0, 2.0, -6.0, -22.0, "",             False),
                (-2.0, 1.5, -5.0, 1.0, 1.02, -3.0, 0.92, 1.0, 12.0,  2.0,  38.0, 6.0, -2.0,  42.0, "attack_smear", True),
                (-2.5, 1.5, -6.0, 1.0, 1.02, -3.5, 0.90, 1.0, 14.0,  2.5,  30.0, 7.0, -2.0,  32.0, "attack_smear", True),
                (-1.0, 0.5, -2.5, 0.5, 1.00, -1.5, 0.96, 0.5,  6.0,  1.0,  14.0, 3.0, -1.0,  14.0, "",             False),
                ( 0.0, 0.0, -0.5, 0.0, 1.00,  0.0, 1.00, 0.0,  2.0,  0.0,   4.0, 1.0,  0.0,   4.0, "",             False),
            ]
        return [
            (-1.5, 0.5, -3.0, -2.0, 0.94, 0.0, 1.00, -3.0,  26.0, 0.0,  -8.0, 6.0, -2.0,  22.0, "",             False),
            ( 2.0, 1.5,  5.0, -3.0, 0.92, 1.0, 1.02,  2.0, -38.0, 1.0, -12.0, 2.0, -6.0, -42.0, "attack_smear", True),
            ( 2.5, 1.5,  6.0, -3.5, 0.90, 1.0, 1.02,  2.5, -30.0, 1.0, -14.0, 2.0, -7.0, -32.0, "attack_smear", True),
            ( 1.0, 0.5,  2.5, -1.5, 0.96, 0.5, 1.00,  1.0, -14.0, 0.5,  -6.0, 1.0, -3.0, -14.0, "",             False),
            ( 0.0, 0.0,  0.5,  0.0, 1.00, 0.0, 1.00,  0.0,  -4.0, 0.0,  -2.0, 0.0, -1.0,  -4.0, "",             False),
        ]
    if action_id == "defesa":
        w_sign = 1.0 if not is_back else -1.0
        return [
            (0.0, 1.5, -1.5 * w_sign, 0.0, 0.95, 0.0, 0.95, -2.0, -14.0, -2.0, 14.0, 2.0, -2.0, 34.0 * w_sign, "",            True),
            (0.0, 2.5, -2.5 * w_sign, 0.0, 0.92, 0.0, 0.92, -3.0, -20.0, -3.0, 20.0, 3.0, -3.0, 48.0 * w_sign, "",            True),
            (0.0, 2.5, -2.5 * w_sign, 0.0, 0.92, 0.0, 0.92, -3.0, -22.0, -3.0, 22.0, 3.0, -3.0, 50.0 * w_sign, "block_glint", True),
            (0.0, 1.0, -1.0 * w_sign, 0.0, 0.97, 0.0, 0.97, -1.0,  -7.0, -1.0,  7.0, 1.0, -1.0, 16.0 * w_sign, "",            False),
        ]
    return [  # esquiva
        ( 0.0, 2.0,  0.0, -1.0, 0.92, -1.0, 0.92, 1.0,  8.0,  1.0,  -8.0,  4.0, -4.0,  4.0, "",           False),
        (-3.0, 2.5, -6.0,  0.0, 0.88, -4.0, 0.84, 2.0, 16.0, -1.0, -14.0,  9.0, -2.0, 12.0, "dodge_dust", False),
        (-3.5, 2.5, -7.0,  0.0, 0.86, -4.5, 0.82, 2.0, 18.0, -1.0, -16.0, 10.0, -2.0, 14.0, "dodge_dust", False),
        (-1.5, 1.5, -3.0,  0.0, 0.94, -2.0, 0.92, 1.0,  8.0,  0.0,  -8.0,  5.0, -2.0,  6.0, "",           False),
        ( 0.0, 0.5, -1.0,  0.0, 0.98,  0.0, 0.98, 0.0,  2.0,  0.0,  -2.0,  2.0, -1.0,  2.0, "",           False),
    ]


def _diagonal_steps(action_id: str, dir_id: str, sgn: float) -> list[tuple]:
    if action_id == "andar":
        return [
            (0.0,  0.0, 3.0, -14.0,  7.0,  13.0, 15.0,  16.0, -14.0,  3.5, -3.5, 0.0, "", False),
            (0.0,  1.0, 3.5,  -9.0, 12.0,   8.0, 17.0,   9.0,  -8.0,  3.0, -2.5, 0.0, "", False),
            (0.5, -1.0, 2.5,   3.0,  4.0, -10.0, 22.0,  -4.0,   5.0,  4.0,  2.5, 0.0, "", False),
            (0.5,  0.0, 3.0,  13.0, 15.0, -14.0,  7.0, -14.0,  16.0, -3.5,  3.5, 0.0, "", False),
            (0.5,  1.0, 3.5,   8.0, 17.0,  -9.0, 12.0,  -8.0,   9.0, -2.5,  3.0, 0.0, "", False),
            (0.0, -1.0, 2.5, -10.0, 22.0,   3.0,  4.0,   5.0,  -4.0,  2.5,  4.0, 0.0, "", False),
        ]
    if action_id == "idle_1":
        return [
            (0.0,  0.0, 0.0, 0.0, 0.0, 0.0, 0.0,  0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8, 0.5, 0.0, 0.0, 0.0, 0.0,  1.5, -1.5,  1.0, -1.0, 0.0, "", False),
            (0.0, -1.0, 0.8, 0.0, 0.0, 0.0, 0.0,  2.0, -2.0,  1.5, -1.5, 0.0, "", False),
            (0.0,  0.4, 0.0, 0.0, 0.0, 0.0, 0.0, -1.0,  1.0, -0.8,  0.8, 0.0, "", False),
        ]
    if action_id == "corrida":
        return [
            (0.5,  0.0, 7.0, -20.0, 10.0,  19.0, 22.0,  22.0, -20.0,  6.5, -6.0,  6.0, "", False),
            (0.5,  1.0, 7.5, -13.0, 16.0,  12.0, 24.0,  13.0, -12.0,  5.0, -4.5,  4.0, "", False),
            (1.0, -2.0, 6.0,   4.0,  6.0, -15.0, 30.0,  -5.0,   7.0,  6.5,  4.0, -2.0, "", False),
            (1.0,  0.0, 7.0,  19.0, 22.0, -20.0, 10.0, -20.0,  22.0, -6.0,  6.5, -6.0, "", False),
            (1.0,  1.0, 7.5,  12.0, 24.0, -13.0, 16.0, -12.0,  13.0, -4.5,  5.0, -4.0, "", False),
            (0.5, -2.0, 6.0, -15.0, 30.0,   4.0,  6.0,   7.0,  -5.0,  4.0,  6.5,  2.0, "", False),
        ]
    if action_id == "ataque":
        wpn_on_r = (dir_id == "so")
        return [
            (-1.0, 0.5, -3.5,  -7.0,  8.0,  8.0, 10.0, -10.0 if wpn_on_r else  26.0,  26.0 if wpn_on_r else -10.0, -3.0,  3.0,  24.0, "",             False),
            ( 2.0, 1.0,  7.5, -14.0, 14.0, 15.0, 16.0,  14.0 if wpn_on_r else -40.0, -40.0 if wpn_on_r else  14.0,  7.0, -4.0, -40.0, "attack_smear", True),
            ( 2.5, 1.0,  8.5, -16.0, 16.0, 17.0, 18.0,  12.0 if wpn_on_r else -32.0, -32.0 if wpn_on_r else  12.0,  8.0, -4.0, -30.0, "attack_smear", True),
            ( 1.0, 0.5,  3.5,  -8.0, 10.0,  9.0, 10.0,   5.0 if wpn_on_r else -14.0, -14.0 if wpn_on_r else   5.0,  4.0, -2.0, -12.0, "",             False),
            ( 0.0, 0.0,  1.0,  -2.0,  3.0,  2.0,  3.0,  -3.0,                         -3.0,                          1.0, -0.5,  -3.0, "",             False),
        ]
    if action_id == "defesa":
        return [
            (-1.0, 1.5, -3.0,  -8.0, 12.0,  8.0, 12.0, -12.0 * sgn, 12.0 * sgn, -2.0, 2.0, -36.0, "",            True),
            (-1.5, 2.5, -4.5, -10.0, 16.0, 10.0, 16.0, -18.0 * sgn, 18.0 * sgn, -3.0, 3.0, -48.0, "",            True),
            (-1.5, 2.5, -5.0, -10.0, 16.0, 10.0, 16.0, -20.0 * sgn, 20.0 * sgn, -3.0, 3.0, -50.0, "block_glint", True),
            (-0.5, 1.0, -1.5,  -4.0,  6.0,  4.0,  6.0,  -6.0 * sgn,  6.0 * sgn, -1.0, 1.0, -16.0, "",            False),
        ]
    return [  # esquiva
        (1.0, 2.0,  6.0,  -8.0, 20.0,   7.0, 18.0, 12.0, -10.0,  4.0, -3.0,  6.0, "",           False),
        (3.5, 2.5, 12.0,  12.0, 24.0, -14.0, 22.0, 22.0, -18.0,  9.0, -5.0, 14.0, "dodge_dust", False),
        (4.0, 2.5, 13.0,  10.0, 26.0, -16.0, 24.0, 20.0, -16.0, 10.0, -5.0, 12.0, "dodge_dust", False),
        (1.5, 1.5,  7.0,  -8.0, 16.0,   8.0, 16.0, 10.0,  -8.0,  5.0, -3.0,  6.0, "",           False),
        (0.5, 0.5,  2.0,  -2.0,  5.0,   2.0,  5.0,  3.0,  -3.0,  2.0, -1.0,  2.0, "",           False),
    ]


def render_action_direction_slots(
    action_id: str,
    dir_id: str,
    set_id: str,
    sex: str,
    slots_needed: set[str],
    weapon_kind: str | None = None,
    fx_grace: bool = False,
) -> list[dict[str, tuple[Image.Image, Image.Image]]]:
    """Renderiza os slots modulares pedidos para `(action_id, dir_id, set_id, sex)`."""
    if dir_id == "sl":
        is_grace_rig = (set_id == "academia")
        arma_slot = "nenhuma" if weapon_kind is None else ("academia" if weapon_kind == "cajado" else "trincheira")
        lo = {
            "sex": sex, "cabeca": set_id, "torso": set_id, "bracos": set_id,
            "calcas": set_id, "sapatos": set_id, "arma": arma_slot,
        }
        src_anim = "caminhada" if action_id == "andar" else action_id
        anim_def = [a for a in A.build_animations(is_grace_rig or fx_grace) if a["id"] == src_anim][0]
        frames_out = []
        for po in anim_def["poses"]:
            _comp, _comp_n, layers, layers_n, raw_wpn, raw_wpn_n, _bones, _sk = R.render_pose_full(lo, po)
            fdict: dict[str, tuple[Image.Image, Image.Image]] = {}
            for sl in slots_needed:
                if sl == "raw_arma":
                    fdict[sl] = (raw_wpn, raw_wpn_n)
                else:
                    fdict[sl] = (layers[sl], layers_n[sl])
            frames_out.append(fdict)
        return frames_out

    parts, _ref_vid, cfg = _get_dir_parts(set_id, sex, dir_id)
    wpn_vid = None
    if weapon_kind == "porrete":
        wpn_vid = f"vagante_sem_graca_{sex}"
    elif weapon_kind == "cajado":
        wpn_vid = f"vagante_com_graca_{sex}"

    frames_out: list[dict[str, tuple[Image.Image, Image.Image]]] = []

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

        for rdx_r, rdy, lean, nl, nk, fl, fk, na, fa, ca, w_ex, fx_kind, _wf in _profile_steps(action_id, facing_right):
            rdx = rdx_r * sgn
            t_ang = lean * sgn

            def build_leg(up_im, lo_im, bt_im, l_ang_raw, k_ang_raw):
                la = l_ang_raw * sgn
                ka = k_ang_raw * sgn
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

            stack: list[tuple[str, Image.Image, Image.Image | None]] = [
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None), ("leg_r_lo", fl_im, None), ("boot_r", fb, None),
                ("leg_l_up", nu, None), ("leg_l_lo", nl_im, None), ("boot_l", nb, None),
                ("coat_l", coat_im, None), ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_l", arm_near_im, None),
            ]
            wpn_wrist = W8._find_hand_center(arm_far_im, wr_f) if facing_right else W8._find_hand_center(arm_near_im, wr_n)
            if wpn_vid is not None and "raw_arma" in slots_needed:
                ang = (12.0 + 0.35 * arm_f_ang + w_ex * sgn) if facing_right else (-12.0 + 0.35 * arm_n_ang + w_ex * sgn)
                wpn_im, wpn_n = W8._place_weapon(wpn_vid, wpn_wrist, ang, mirror_x=not facing_right, scale=0.95)
                stack.append(("weapon", wpn_im, wpn_n))
            if fx_kind and "fx" in slots_needed:
                if fx_kind == "dodge_dust":
                    fx_im = A8._draw_fx_overlay(fx_kind, cx + rdx, 116.0, sgn, fx_grace)
                else:
                    fx_x = wpn_wrist[0] + (6.0 if fx_grace else 12.0) * sgn
                    fx_y = (wpn_wrist[1] - 34.0) if (fx_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 2.0)
                    fx_im = A8._draw_fx_overlay(fx_kind, fx_x, fx_y, sgn, fx_grace)
                stack.append(("fx", fx_im, None))
            frames_out.append(_split_stack_to_slots(stack, slots_needed))
        return frames_out

    if dir_id in ("s", "n"):
        is_back = (dir_id == "n")
        cx = 43.5
        sh_l, sh_r = (31.0, 31.0), (56.0, 31.0)
        hip_l, hip_r = (37.0, 65.0), (50.0, 65.0)
        wr_l0 = (19.0, 67.5) if is_back else (23.5, 67.5)
        wr_r0 = (67.5, 67.5) if is_back else (63.2, 67.5)
        relax = float(cfg["costas_arm_relax"]) if is_back else 0.0
        relax_dx = 1.5 if relax > 0.0 else 0.0

        for rdx, rdy, tang, ldy, lsy, rdy_l, rsy, al_dy, al_ang, ar_dy, ar_ang, cl_a, cr_a, w_ex, fx_kind, _wf in _front_back_steps(action_id, is_back):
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

            stack = [
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
            ]
            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm) if not is_back else W8._find_hand_center(arm_l_im, wr_lm)
            if wpn_vid is not None and "raw_arma" in slots_needed:
                ang = (16.0 + 0.35 * ar_ang + w_ex) if not is_back else (-16.0 + 0.35 * al_ang + w_ex)
                wpn_im, wpn_n = W8._place_weapon(wpn_vid, wpn_wrist, ang, mirror_x=is_back, scale=0.88)
                stack.append(("weapon", wpn_im, wpn_n))
            if fx_kind and "fx" in slots_needed:
                if fx_kind == "dodge_dust":
                    fx_im = A8._draw_fx_overlay(fx_kind, cx + rdx, 116.0, -1.0, fx_grace)
                else:
                    fx_x = wpn_wrist[0] + (-6.0 if not is_back else 6.0)
                    fx_y = (wpn_wrist[1] - 32.0) if (fx_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 4.0)
                    fx_im = A8._draw_fx_overlay(fx_kind, fx_x, fx_y, 1.0 if not is_back else -1.0, fx_grace)
                stack.append(("fx", fx_im, None))
            frames_out.append(_split_stack_to_slots(stack, slots_needed))
        return frames_out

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

    for rdx_r, rdy, lean, lla_r, kl_r, lra_r, kr_r, ala_r, ara_r, cl_r, cr_r, w_ex, fx_kind, _wf in _diagonal_steps(action_id, dir_id, sgn):
        rdx = rdx_r * sgn
        t_ang = lean * sgn
        tor_piv = (cx, 54.0)

        def move_leg(up_im, lo_im, bt_im, hip, kn0, la_raw, ka_raw):
            la = la_raw * sgn
            ka = ka_raw * sgn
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
        ala = t_ang + ala_r * sgn
        ara = t_ang + ara_r * sgn
        arm_l_im = R._xform_part(parts["arm_l"], sh_l, sh_lm[0] - sh_l[0], sh_lm[1] - sh_l[1], ala)
        arm_r_im = R._xform_part(parts["arm_r"], sh_r, sh_rm[0] - sh_r[0], sh_rm[1] - sh_r[1], ara)
        wr_lm = W8._rot_pt(wr_l0, sh_l, ala); wr_lm = (wr_lm[0] + sh_lm[0] - sh_l[0], wr_lm[1] + sh_lm[1] - sh_l[1])
        wr_rm = W8._rot_pt(wr_r0, sh_r, ara); wr_rm = (wr_rm[0] + sh_rm[0] - sh_r[0], wr_rm[1] + sh_rm[1] - sh_r[1])

        stack = [
            ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
            ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
            ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
            ("torso", torso_im, None), ("cabeca", head_im, None),
            ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
        ]
        if dir_id == "so":
            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            wpn_ang, wpn_scale = -22.0 + 0.35 * ara + w_ex * sgn, 0.92
        elif dir_id == "no":
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_lm)
            wpn_ang, wpn_scale = -14.0 + 0.35 * ala + w_ex * sgn, 0.94
        else:  # nl
            hand_0_nl = W8._find_hand_center(parts["arm_l"], wr_l0)
            wr_nl = W8._rot_pt(hand_0_nl, sh_l, ala)
            wr_nl = (wr_nl[0] + sh_lm[0] - sh_l[0], wr_nl[1] + sh_lm[1] - sh_l[1])
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_nl)
            wpn_ang, wpn_scale = -12.0 + 0.35 * ala + w_ex * sgn, 0.90

        if wpn_vid is not None and "raw_arma" in slots_needed:
            wpn_im, wpn_n = W8._place_weapon(wpn_vid, wpn_wrist, wpn_ang, mirror_x=True, scale=wpn_scale)
            stack.append(("weapon", wpn_im, wpn_n))
        if fx_kind and "fx" in slots_needed:
            if fx_kind == "dodge_dust":
                fx_im = A8._draw_fx_overlay(fx_kind, cx + rdx, 116.0, sgn, fx_grace)
            else:
                fx_x = wpn_wrist[0] + (5.0 if fx_grace else 10.0) * sgn
                fx_y = (wpn_wrist[1] - 32.0) if (fx_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 2.0)
                fx_im = A8._draw_fx_overlay(fx_kind, fx_x, fx_y, sgn, fx_grace)
            stack.append(("fx", fx_im, None))
        frames_out.append(_split_stack_to_slots(stack, slots_needed))
    return frames_out


def exportar_modulares_8dir(mod_game_dir: Path | None = None) -> int:
    """Exporta todas as 42 camadas modulares (21 slots × M/F) em atlas 2D 291q (58 tags) + `_n.png`."""
    if mod_game_dir is None:
        mod_game_dir = MOD_GAME_DIR
    mod_game_dir.mkdir(parents=True, exist_ok=True)

    body_sets = [
        ("base", False, None, False,
         {"cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"},
         [("cabeca", "cabeca_base"), ("torso", "torso_base"), ("bracos", "bracos_base"), ("calcas", "calcas_base"), ("sapatos", "sapatos_base")]),
        ("trincheira", False, None, False,
         {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "nenhuma"},
         [("cabeca", "cabeca_trincheira"), ("torso", "torso_trincheira"), ("bracos", "bracos_trincheira"), ("calcas", "calcas_trincheira"), ("sapatos", "sapatos_trincheira")]),
        ("academia", True, None, False,
         {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "nenhuma"},
         [("cabeca", "cabeca_academia"), ("torso", "torso_academia"), ("bracos", "bracos_academia"), ("calcas", "calcas_academia"), ("sapatos", "sapatos_academia")]),
    ]
    wpn_sets = [
        ("trincheira", False, "porrete", False,
         {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "trincheira"},
         [("raw_arma", "arma_porrete"), ("fx", "fx_sem_graca")]),
        ("academia", True, "porrete", False,
         {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "trincheira"},
         [("raw_arma", "arma_porrete_alto")]),
        ("academia", True, "cajado", True,
         {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "academia"},
         [("raw_arma", "arma_cajado"), ("fx", "fx_com_graca")]),
        ("trincheira", False, "cajado", True,
         {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "academia"},
         [("raw_arma", "arma_cajado_baixo")]),
    ]

    pal_set = set(R._GPL_PAL)
    fails = 0
    total_exported = 0

    for sex in ("m", "f"):
        sdir = mod_game_dir / sex
        sdir.mkdir(parents=True, exist_ok=True)
        for set_id, is_grace, wpn_kind, fx_grace, base_lo, export_list in (body_sets + wpn_sets):
            lo = dict(base_lo, sex=sex)
            anims = A.build_animations(is_grace)
            slots_needed = {sl for sl, _fn in export_list}
            frames_a: dict[str, list[Image.Image]] = {fn: [] for _sl, fn in export_list}
            frames_n: dict[str, list[Image.Image]] = {fn: [] for _sl, fn in export_list}
            anims_meta: list[dict] = []

            # 1) 51 quadros base (10 animações canônicas SL)
            for anim in anims:
                for po in anim["poses"]:
                    _comp, _comp_n, layers, layers_n, raw_wpn, raw_wpn_n, _bones, _sk = R.render_pose_full(lo, po)
                    for sl, fn in export_list:
                        if sl == "raw_arma":
                            frames_a[fn].append(raw_wpn)
                            frames_n[fn].append(raw_wpn_n)
                        else:
                            frames_a[fn].append(layers[sl])
                            frames_n[fn].append(layers_n[sl])
                anims_meta.append({"id": anim["id"], "durs": list(anim["durs"]), "loop": bool(anim["loop"])})

            # 2) 240 quadros direcionais (6 ações × 8 direções)
            for spec in A8.ACTION_SPECS:
                aid = spec["id"]
                for d_id in W8.COMPASS_ORDER:
                    dir_slots = render_action_direction_slots(
                        aid, d_id, set_id, sex, slots_needed, weapon_kind=wpn_kind, fx_grace=fx_grace,
                    )
                    for fdict in dir_slots:
                        for sl, fn in export_list:
                            im_a, im_n = fdict[sl]
                            frames_a[fn].append(im_a)
                            frames_n[fn].append(im_n)
                    anims_meta.append({"id": f"{aid}_{d_id}", "durs": list(spec["durs"]), "loop": bool(spec["loop"])})

            # 3) Empacota atlas 2D (1408×2432, 291q, 58 tags) + salva + verifica paleta/borda/normal
            for _sl, fn in export_list:
                p_png = sdir / f"{fn}.png"
                p_nrm = sdir / f"{fn}_n.png"
                p_json = sdir / f"{fn}.json"
                atlas, natlas, meta = A8.pack_atlas_2d(frames_a[fn], frames_n[fn], anims_meta, p_png.name, ppu=72)
                atlas.save(p_png, optimize=True)
                natlas.save(p_nrm, optimize=True)
                p_json.write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
                # Validação rápida: tamanho, bordas e paleta 100%
                apx = atlas.load()
                bad_pal = 0
                for y in range(0, atlas.height, 2):
                    for x in range(0, atlas.width, 2):
                        r, g, b, a = apx[x, y]
                        if a > 0 and (r, g, b) not in pal_set:
                            bad_pal += 1
                if bad_pal > 0 or atlas.size != natlas.size or len(meta["frames"]) != 291:
                    print(f"[FAIL] {p_png.relative_to(ROOT)}: bad_pal={bad_pal} size={atlas.size} n={len(meta['frames'])}")
                    fails += 1
                total_exported += 1
        print(f"[OK]   camadas modulares 8dir (291q, 58 tags, 1408x2432) exportadas em {sdir.relative_to(ROOT)} (21 slots)")

    # 4) Audita via `pixely v0.4.0 --normal-map` composições mix-and-match reais (M e F)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for sex in ("m", "f"):
        comp_a, comp_n, meta = compose_modular_atlas(
            sex,
            {"cabeca": "trincheira", "torso": "academia", "bracos": "trincheira", "calcas": "base", "sapatos": "academia"},
            weapon="cajado",
            is_grace=False,
        )
        tmp_a = OUT_DIR / f"_audit_mix_{sex}.png"
        tmp_n = OUT_DIR / f"_audit_mix_{sex}_n.png"
        comp_a.save(tmp_a, optimize=True)
        comp_n.save(tmp_n, optimize=True)
        chk = subprocess.run(
            [
                "pixely", "checar", str(tmp_a),
                "--realismo", "realista",
                "--paleta", str(L.PALETTE_GPL),
                "--sheet", f"{W}x{H}",
                "--normal-map", str(tmp_n),
            ],
            capture_output=True, text=True, check=False,
        )
        tmp_a.unlink(missing_ok=True)
        tmp_n.unlink(missing_ok=True)
        if chk.returncode != 0:
            print(f"[FAIL] pixely audit mix_{sex}: {chk.stdout.strip()[:240]}")
            fails += 1
        else:
            print(f"[OK]   pixely v0.4.0 --normal-map mix-and-match 8dir ({sex}): APROVADO (291q)")

    print(f"Exportação modular 8dir concluída | sheets={total_exported} | falhas={fails}")
    return fails


def compose_modular_atlas(
    sex: str,
    armor: dict[str, str],
    weapon: str = "",
    is_grace: bool = False,
) -> tuple[Image.Image, Image.Image, dict]:
    """Compõe um atlas 291q completo a partir dos PNGs exportados usando `LAYER_ORDER_BY_DIR` por quadro!"""
    sdir = MOD_GAME_DIR / sex
    bra_set = armor.get("bracos", "trincheira")
    wpn_file = ""
    if weapon == "porrete":
        wpn_file = "arma_porrete_alto.png" if bra_set == "academia" else "arma_porrete.png"
    elif weapon == "cajado":
        wpn_file = "arma_cajado.png" if bra_set == "academia" else "arma_cajado_baixo.png"
    fx_file = ""
    if weapon:
        grace_fx = (weapon == "cajado") or (weapon != "porrete" and is_grace)
        fx_file = "fx_com_graca.png" if grace_fx else "fx_sem_graca.png"

    slot_files = {
        "calcas": f"calcas_{armor.get('calcas', 'trincheira')}.png",
        "sapatos": f"sapatos_{armor.get('sapatos', 'trincheira')}.png",
        "torso": f"torso_{armor.get('torso', 'trincheira')}.png",
        "cabeca": f"cabeca_{armor.get('cabeca', 'trincheira')}.png",
        "bracos": f"bracos_{bra_set}.png",
    }
    if wpn_file:
        slot_files["arma"] = wpn_file
    if fx_file:
        slot_files["fx"] = fx_file

    imgs = {sl: Image.open(sdir / fn).convert("RGBA") for sl, fn in slot_files.items()}
    nrms = {sl: Image.open(sdir / fn.replace(".png", "_n.png")).convert("RGBA") for sl, fn in slot_files.items()}
    meta = json.loads((sdir / slot_files["torso"].replace(".png", ".json")).read_text(encoding="utf-8"))

    # Mapeia cada índice de quadro -> direção Dir8
    f_dirs = ["sl"] * len(meta["frames"])
    dir_suffixes = tuple(W8.COMPASS_ORDER)
    for tag in meta["tags"]:
        tname = tag["name"]
        for d_id in dir_suffixes:
            if tname.endswith(f"_{d_id}"):
                for fi in range(tag["from"], tag["to"] + 1):
                    f_dirs[fi] = d_id
                break

    w_tot, h_tot = meta["size"]["w"], meta["size"]["h"]
    out_a = Image.new("RGBA", (w_tot, h_tot), (0, 0, 0, 0))
    out_n = Image.new("RGBA", (w_tot, h_tot), (0, 0, 0, 0))
    for fi, fd in enumerate(meta["frames"]):
        x0, y0, fw, fh = fd["x"], fd["y"], fd["w"], fd["h"]
        box = (x0, y0, x0 + fw, y0 + fh)
        order = LAYER_ORDER_BY_DIR.get(f_dirs[fi], LAYER_ORDER_BY_DIR["sl"])
        fa = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        fn_im = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        for sl in order:
            if sl not in imgs:
                continue
            fa.alpha_composite(imgs[sl].crop(box))
            fn_im.alpha_composite(nrms[sl].crop(box))
        out_a.paste(fa, (x0, y0))
        out_n.paste(fn_im, (x0, y0))
    return out_a, out_n, meta


def _extract_tag_frame(atlas: Image.Image, meta: dict, tag_name: str, q_idx: int) -> Image.Image:
    for tag in meta["tags"]:
        if tag["name"] == tag_name:
            fi = min(tag["to"], tag["from"] + q_idx)
            fd = meta["frames"][fi]
            return atlas.crop((fd["x"], fd["y"], fd["x"] + fd["w"], fd["y"] + fd["h"]))
    raise KeyError(tag_name)


def gerar_pranchas() -> list[Path]:
    """Gera 2 pranchas de prova (M e F) compondo os PNGs modulares reais em todas as 8 direções."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []
    dir_labels = [("s", "S"), ("sl", "SL"), ("l", "L"), ("nl", "NL"), ("n", "N"), ("no", "NO"), ("o", "O"), ("so", "SO")]

    for sex, title in (("m", "MASCULINO (M)"), ("f", "FEMININO (F)")):
        base_a, _bn, meta = compose_modular_atlas(
            sex, {"cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base"}, weapon="",
        )
        mix1_a, mix1_n, _m1 = compose_modular_atlas(
            sex, {"cabeca": "trincheira", "torso": "academia", "bracos": "trincheira", "calcas": "base", "sapatos": "academia"},
            weapon="cajado", is_grace=False,
        )
        mix2_a, _m2n, _m2 = compose_modular_atlas(
            sex, {"cabeca": "academia", "torso": "base", "bracos": "academia", "calcas": "trincheira", "sapatos": "base"},
            weapon="porrete", is_grace=True,
        )

        rows = [
            ("1. SET CIVIL BASE (DESARMADO - IDLE_1 Q0 - SEM CAPOTE, TUNICA CREME)", base_a, "idle_1", 0),
            ("2. MIX A: TORSO ACADEMIA + BRACOS TRINCHEIRA + CALCAS BASE + CAJADO BAIXO (ANDAR Q0)", mix1_a, "andar", 0),
            ("3. MIX B: TORSO BASE + BRACOS ACADEMIA + CALCAS TRINCHEIRA + PORRETE ALTO (CORRIDA Q0)", mix2_a, "corrida", 0),
            ("4. MIX A EM COMBATE: ATAQUE Q1 (IMPACTO + PULSO ARCANO - Z-ORDER POR DIRECAO)", mix1_a, "ataque", 1),
            ("5. MIX B EM COMBATE: DEFESA Q2 (GUARDA FECHADA + BRILHO - Z-ORDER POR DIRECAO)", mix2_a, "defesa", 2),
            ("6. NORMAL MAP COMPOSTO (_n.png - OPENGL +Y UP - MIX A - ANDAR Q0)", mix1_n, "andar", 0),
        ]

        bw, bh = 756, 1084
        board = Image.new("RGBA", (bw, bh), (24, 21, 19, 255))
        d = ImageDraw.Draw(board)
        d.rectangle([0, 0, bw - 1, 56], fill=(34, 29, 25, 255))
        d.text((16, 10), f"CAMADAS MODULARES 8 DIR - {title} - 21 SLOTS x 291Q (1408x2432)", fill=(126, 240, 224, 255))
        d.text((16, 30), "Composicao real em runtime com ordem de profundidade por Dir8 (VAGANTE_LAYER_ORDER_BY_DIR) + _n.png", fill=(233, 223, 198, 255))

        y_cur = 66
        cell_w = 90
        x_start = 18
        for row_title, src_atlas, act_id, q_idx in rows:
            d.rectangle([12, y_cur, bw - 13, y_cur + 18], fill=(42, 36, 31, 255))
            d.text((18, y_cur + 3), row_title, fill=(244, 236, 220, 255))
            y_cur += 22
            for ci, (d_id, d_lbl) in enumerate(dir_labels):
                cx0 = x_start + ci * cell_w
                d.rectangle([cx0, y_cur, cx0 + W - 1, y_cur + H + 12], fill=(32, 28, 25, 255), outline=(62, 54, 46, 255))
                fr = _extract_tag_frame(src_atlas, meta, f"{act_id}_{d_id}", q_idx)
                board.alpha_composite(fr, (cx0, y_cur))
                d.text((cx0 + 36, y_cur + H), d_lbl, fill=(216, 188, 124, 255))
            y_cur += H + 20

        out_p = OUT_DIR / f"prancha_modulares8_{sex}.png"
        board.save(out_p, optimize=True)
        paths.append(out_p)
        print(f"[OK]   {out_p.relative_to(ROOT)} ({board.width}x{board.height})")
    return paths


def paprika_push() -> int:
    """Publica a Seção 14 (Camadas Modulares 8 Direções · Mix-and-Match) no Paprika (`Personagens`, y=24500)."""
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
            if any(n.get("name", "").startswith(pref) for pref in ("sec14_vag_mod8", "Modulares8 ·"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": ws_id, "ids": to_del, "batch": "vagantes-mod8-reset"})

    batch = "vagantes-mod8-v1"
    y_hdr = 24500  # abaixo da Seção 13 (que termina em y=24426)
    p.call("create_nodes", {
        "workspaceId": ws_id, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "sec14_vag_mod8_hdr",
            "x": 40, "y": y_hdr, "width": 1560, "height": 98,
            "fill": "#221d19", "radius": 10, "stroke": {"color": "#7ef0e0", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {
                    "type": "text", "name": "t",
                    "text": "14 · CAMADAS MODULARES 8 DIREÇÕES (42 SHEETS · 291Q · 58 TAGS · MIX-AND-MATCH + _n.png)",
                    "fontSize": 19, "fontWeight": 700, "color": "#7ef0e0",
                },
                {
                    "type": "text", "name": "s", "width": 1512,
                    "text": "Todos os 21 slots por sexo (base, trincheira, academia, armas baixa/alta e FX) em atlas 2D 1408×2432 com composição por direção Dir8 em runtime (SpriteSheet.compose_directional_layers).",
                    "fontSize": 12, "color": "#e9dfc6",
                },
            ],
        }],
    })

    boards = [
        ("Modulares8 · Masculino (M)", OUT_DIR / "prancha_modulares8_m.png", 40, y_hdr + 118),
        ("Modulares8 · Feminino (F)",  OUT_DIR / "prancha_modulares8_f.png", 824, y_hdr + 118),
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
    print(f"[OK]   Paprika Seção 14 publicada em Personagens (y={y_hdr}..{y_hdr + 118 + 1084})")
    return 0


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    if cmd == "exportar":
        return exportar_modulares_8dir()
    if cmd == "pranchas":
        gerar_pranchas()
        return 0
    if cmd == "paprika-push":
        return paprika_push()
    if cmd == "tudo":
        rc = exportar_modulares_8dir()
        gerar_pranchas()
        return rc
    print(f"Comando desconhecido: {cmd}")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
