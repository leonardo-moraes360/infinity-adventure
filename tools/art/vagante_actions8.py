"""Gerador das 6 ações completas em 8 direções (Rosa dos Ventos · Dir8) para os 4 Vagantes Síntese 5:
  - `idle_1_<dir>`  (4q · 280/240/300/220 ms · loop)
  - `andar_<dir>`   (6q · 145/115/135/145/115/135 ms · loop)
  - `corrida_<dir>` (6q · 95/75/90/95/75/90 ms · loop)
  - `ataque_<dir>`  (5q · 110/65/85/100/120 ms · oneshot · smear / pulso arcano)
  - `defesa_<dir>`  (4q · 75/110/260/120 ms · oneshot · bloqueio / égide)
  - `esquiva_<dir>` (5q · 65/55/80/70/95 ms · oneshot · deslize baixo + poeira)

Exporta os 4 Vagantes em atlas 2D compacto (`16×19 = 1408×2432`, 291 quadros, 58 tags) +
normal maps volumétricos OpenGL (`+Y up`), 100% na paleta mestre e 0 cortes de borda.

Uso:
    python3 tools/art/vagante_actions8.py exportar      # exporta 4 Vagantes (291q/58 tags) + audita pixely v0.4
    python3 tools/art/vagante_actions8.py pranchas      # gera pranchas 8 dir × 6 ações por Vagante
    python3 tools/art/vagante_actions8.py paprika-push  # publica Seção 13 no Paprika (y=21960, 0 sobreposições)
    python3 tools/art/vagante_actions8.py tudo          # exportar + pranchas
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
import vagante_anims as A  # noqa: E402
import vagante_rig as R  # noqa: E402
import vagante_walk8 as W8  # noqa: E402

W, H = R.W, R.H
PIVOT = R.PIVOT
OUT_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes" / "acoes_8dir"
ATLAS_COLS = 16

ACTION_SPECS: list[dict] = [
    {"id": "andar",   "anim_src": "caminhada", "durs": [145, 115, 135, 145, 115, 135], "loop": True},
    {"id": "idle_1",  "anim_src": "idle_1",    "durs": [280, 240, 300, 220],           "loop": True},
    {"id": "corrida", "anim_src": "corrida",   "durs": [95, 75, 90, 95, 75, 90],       "loop": True},
    {"id": "ataque",  "anim_src": "ataque",    "durs": [110, 65, 85, 100, 120],        "loop": False},
    {"id": "defesa",  "anim_src": "defesa",    "durs": [75, 110, 260, 120],            "loop": False},
    {"id": "esquiva", "anim_src": "esquiva",   "durs": [65, 55, 80, 70, 95],           "loop": False},
]


def _draw_fx_overlay(fx_kind: str, cx: float, cy: float, sgn: float, is_grace: bool) -> Image.Image:
    """Desenha FX pontual 100% na paleta mestre (alfa binário, margem segura 3..84 × 3..124)."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ix = max(10, min(W - 11, int(round(cx))))
    iy = max(10, min(H - 11, int(round(cy))))

    if fx_kind == "attack_smear":
        if is_grace:
            # Pulso arcano ciano + miolo claro na ponta do cajado
            c_out = (*R._pal_rgb("#2fb8b4"), 255)
            c_in = (*R._pal_rgb("#7ef0e0"), 255)
            c_hi = (*R._pal_rgb("#f4ecdc"), 255)
            d.ellipse([ix - 6, iy - 6, ix + 6, iy + 6], outline=c_out, width=2)
            d.ellipse([ix - 3, iy - 3, ix + 3, iy + 3], fill=c_in)
            d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=c_hi)
            # Faíscas direcionais (conectadas em cruz para evitar ruído isolado)
            d.line([(ix - 8, iy), (ix + 8, iy)], fill=c_in, width=1)
            d.line([(ix, iy - 8), (ix, iy + 8)], fill=c_in, width=1)
        else:
            # Arco de smear metálico/marfim acompanhando o golpe do porrete
            c_warm = (*R._pal_rgb("#d8bc7c"), 255)
            c_hi = (*R._pal_rgb("#f4ecdc"), 255)
            sx = int(round(sgn)) if abs(sgn) > 0.1 else 1
            pts1 = [(ix - 6 * sx, iy - 9), (ix + 2 * sx, iy - 3), (ix + 6 * sx, iy + 5), (ix + 1 * sx, iy + 11)]
            pts2 = [(ix - 4 * sx, iy - 7), (ix + 1 * sx, iy - 2), (ix + 4 * sx, iy + 4), (ix, iy + 9)]
            d.line(pts1, fill=c_warm, width=3)
            d.line(pts2, fill=c_hi, width=1)
    elif fx_kind == "block_glint":
        c_out = (*R._pal_rgb("#7ef0e0" if is_grace else "#d8bc7c"), 255)
        c_hi = (*R._pal_rgb("#f4ecdc"), 255)
        d.line([(ix - 5, iy), (ix + 5, iy)], fill=c_out, width=2)
        d.line([(ix, iy - 5), (ix, iy + 5)], fill=c_out, width=2)
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=c_hi)
    elif fx_kind == "dodge_dust":
        c_d = (*R._pal_rgb("#605344"), 255)
        c_l = (*R._pal_rgb("#8c7d65"), 255)
        sx = int(round(sgn)) if abs(sgn) > 0.1 else 1
        bx = max(8, min(W - 16, ix - 8 * sx))
        by = min(H - 10, max(108, iy))
        d.ellipse([bx - 5, by - 3, bx + 5, by + 3], fill=c_d)
        d.ellipse([bx - 3, by - 4, bx + 3, by + 1], fill=c_l)
    return im


def _render_profile_action(action_id: str, dir_id: str, vid: str) -> list[tuple[Image.Image, Image.Image]]:
    cfg = W8.VARIANTS_CFG[vid]
    is_grace = cfg["is_grace"]
    facing_right = (dir_id == "l")
    sgn = 1.0 if facing_right else -1.0
    src_p = W8.REF_DIR / (f"ref_{vid}_perfil.png" if facing_right else f"ref_{vid}_o.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = W8._segment_profile(base_im, facing_right, cfg)

    cx = cfg["prof_cx"][0] if facing_right else cfg["prof_cx"][1]
    arm_x0, arm_x1 = cfg["prof_arm_l"] if facing_right else cfg["prof_arm_o"]
    sh_x = (arm_x0 + arm_x1) * 0.5
    sh = (sh_x, 32.0)
    wr0 = (sh_x + 2.0 * sgn, 65.0)
    hip = (cx, 66.0)
    kn0 = (cx, 89.0)

    # Tupla: (rdx, rdy, lean, nl, nk, fl, fk, na, fa, ca, wpn_extra, fx_kind, wpn_front)
    if action_id == "idle_1":
        steps = [
            (0.0,  0.0,  0.0,  0.0, 0.0,  0.0, 0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8,  0.5,  0.0, 0.0,  0.0, 0.0,  1.5, -1.5,  1.0, 1.0, "", False),
            (0.0, -1.0,  0.8,  0.0, 0.0,  0.0, 0.0,  2.5, -2.0,  1.5, 1.5, "", False),
            (0.0,  0.4,  0.0,  0.0, 0.0,  0.0, 0.0, -1.0,  1.0, -0.8, 0.0, "", False),
        ]
    elif action_id == "corrida":
        steps = [
            (1.0,  0.0,  8.0, -27.0, 10.0,  26.0, 26.0,  26.0, -24.0, 13.0,  6.0, "", False),
            (1.5,  1.0,  9.0, -15.0, 16.0,  16.0, 32.0,  15.0, -14.0, 11.0,  4.0, "", False),
            (1.0, -2.0,  7.5,   6.0,  6.0, -18.0, 38.0,  -6.0,   7.0, 10.0, -2.0, "", False),
            (1.0,  0.0,  8.0,  26.0, 26.0, -27.0, 10.0, -24.0,  26.0, 13.0, -6.0, "", False),
            (1.5,  1.0,  9.0,  16.0, 32.0, -15.0, 16.0, -14.0,  15.0, 11.0, -4.0, "", False),
            (1.0, -2.0,  7.5, -18.0, 38.0,   6.0,  6.0,   7.0,  -6.0, 10.0,  2.0, "", False),
        ]
    elif action_id == "ataque":
        # Em L, arma está no arm_far (`fa`); em O, está no arm_near (`na`)
        # Negativo gira para FRENTE no referencial `sgn`!
        steps = [
            (-1.5,  0.5, -4.0,  -8.0,  8.0,  10.0, 10.0,  26.0 if not facing_right else -12.0,  26.0 if facing_right else -10.0, -4.0,  24.0, "",             False),
            ( 2.5,  1.0,  8.5, -16.0, 14.0,  18.0, 16.0, -44.0 if not facing_right else  16.0, -44.0 if facing_right else  16.0, 10.0, -42.0, "attack_smear", True),
            ( 3.0,  1.0,  9.5, -18.0, 16.0,  20.0, 18.0, -34.0 if not facing_right else  14.0, -34.0 if facing_right else  14.0, 11.0, -30.0, "attack_smear", True),
            ( 1.5,  0.5,  4.0, -10.0, 10.0,  10.0, 10.0, -16.0 if not facing_right else   6.0, -16.0 if facing_right else   6.0,  5.0, -12.0, "",             False),
            ( 0.0,  0.0,  1.0,  -3.0,  3.0,   3.0,  3.0,  -4.0,                                 -4.0,                              1.5,  -3.0, "",             False),
        ]
    elif action_id == "defesa":
        steps = [
            (-1.0, 1.5, -3.5, -10.0, 14.0, 10.0, 14.0, -24.0, -20.0, -2.0, -38.0, "",            True),
            (-1.5, 2.5, -5.0, -12.0, 18.0, 12.0, 18.0, -32.0, -26.0, -3.0, -52.0, "",            True),
            (-1.5, 2.5, -5.5, -12.0, 18.0, 12.0, 18.0, -34.0, -28.0, -3.0, -55.0, "block_glint", True),
            (-0.5, 1.0, -2.0,  -5.0,  8.0,  5.0,  8.0, -12.0, -10.0, -1.0, -18.0, "",            False),
        ]
    else:  # esquiva
        steps = [
            (1.0, 2.0,  7.0,  -8.0, 22.0,  8.0, 20.0,  12.0, -10.0,  6.0,  6.0, "",           False),
            (4.5, 2.5, 14.0,  14.0, 28.0, -16.0, 26.0, 24.0, -20.0, 14.0, 14.0, "dodge_dust", False),
            (5.0, 2.5, 15.0,  12.0, 30.0, -18.0, 28.0, 22.0, -18.0, 15.0, 12.0, "dodge_dust", False),
            (2.0, 1.5,  8.0, -10.0, 18.0,  10.0, 18.0, 12.0, -10.0,  8.0,  6.0, "",           False),
            (0.5, 0.5,  2.5,  -3.0,  6.0,   3.0,  6.0,  4.0,  -3.0,  3.0,  2.0, "",           False),
        ]

    frames: list[tuple[Image.Image, Image.Image]] = []
    for rdx_r, rdy, lean, nl, nk, fl, fk, na, fa, ca, w_ex, fx_kind, w_front in steps:
        rdx = rdx_r * sgn
        t_ang = lean * sgn

        def build_leg(up_im, lo_im, bt_im, l_ang_raw, k_ang_raw):
            la = l_ang_raw * sgn
            ka = k_ang_raw * sgn
            im_u = R._xform_part(up_im, hip, rdx, rdy, la)
            kn_m = W8._rot_pt(kn0, hip, la)
            kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
            lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
            im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka)
            im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka)
            return im_u, im_l, im_b

        nu, nl_im, nb = build_leg(parts["leg_up"], parts["leg_lo"], parts["boot"], nl, nk)
        fu, fl_im, fb = build_leg(parts["leg_up_far"], parts["leg_lo_far"], parts["boot_far"], fl, fk)

        tor_piv = (cx, 56.0)
        torso_im = R._xform_part(parts["torso"], tor_piv, rdx, rdy, t_ang)
        neck_m = W8._rot_pt((cx, 26.0), tor_piv, t_ang)
        neck_m = (neck_m[0] + rdx, neck_m[1] + rdy)
        head_im = R._xform_part(parts["head"], (cx, 26.0), neck_m[0] - cx, neck_m[1] - 26.0, -t_ang * 0.45)
        coat_im = R._xform_part(parts["coat"], (cx, 63.0), rdx, rdy, ca * sgn)

        sh_m = W8._rot_pt(sh, tor_piv, t_ang)
        sh_m = (sh_m[0] + rdx, sh_m[1] + rdy)
        arm_n_ang = t_ang + na * sgn
        arm_f_ang = t_ang + fa * sgn
        arm_near_im = R._xform_part(parts["arm_near"], sh, sh_m[0] - sh[0], sh_m[1] - sh[1], arm_n_ang)
        arm_far_im = R._xform_part(parts["arm_far"], sh, sh_m[0] - sh[0] + 2.0 * sgn, sh_m[1] - sh[1], arm_f_ang)

        wr_n = W8._rot_pt(wr0, sh, arm_n_ang); wr_n = (wr_n[0] + sh_m[0] - sh[0], wr_n[1] + sh_m[1] - sh[1])
        wr_f = W8._rot_pt(wr0, sh, arm_f_ang); wr_f = (wr_f[0] + sh_m[0] - sh[0] + 2.0 * sgn, wr_f[1] + sh_m[1] - sh[1])

        if facing_right:
            wpn_wrist = W8._find_hand_center(arm_far_im, wr_f)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, 12.0 + 0.35 * arm_f_ang + w_ex * sgn, mirror_x=False, scale=0.95)
            stack = [
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None), ("leg_r_lo", fl_im, None), ("boot_r", fb, None),
                ("leg_l_up", nu, None), ("leg_l_lo", nl_im, None), ("boot_l", nb, None),
                ("coat_l", coat_im, None), ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_l", arm_near_im, None),
            ]
            if w_front:
                stack.append(("weapon", wpn_im, wpn_n))
            else:
                stack.insert(0, ("weapon", wpn_im, wpn_n))
        else:
            wpn_wrist = W8._find_hand_center(arm_near_im, wr_n)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, -12.0 + 0.35 * arm_n_ang + w_ex * sgn, mirror_x=True, scale=0.95)
            stack = [
                ("arm_r", arm_far_im, None),
                ("leg_r_up", fu, None), ("leg_r_lo", fl_im, None), ("boot_r", fb, None),
                ("leg_l_up", nu, None), ("leg_l_lo", nl_im, None), ("boot_l", nb, None),
                ("coat_l", coat_im, None), ("torso", torso_im, None), ("cabeca", head_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_near_im, None),
            ]

        if fx_kind:
            if fx_kind == "dodge_dust":
                fx_im = _draw_fx_overlay(fx_kind, cx + rdx, 116.0, sgn, is_grace)
            else:
                fx_x = wpn_wrist[0] + (12.0 if not is_grace else 6.0) * sgn
                fx_y = (wpn_wrist[1] - 34.0) if (is_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 2.0)
                fx_im = _draw_fx_overlay(fx_kind, fx_x, fx_y, sgn, is_grace)
            stack.append(("fx", fx_im, None))

        comp, comp_n = W8._compose_stack(stack)
        frames.append((comp, comp_n))
    return frames


def _render_front_back_action(action_id: str, dir_id: str, vid: str) -> list[tuple[Image.Image, Image.Image]]:
    cfg = W8.VARIANTS_CFG[vid]
    is_grace = cfg["is_grace"]
    is_back = (dir_id == "n")
    src_p = W8.REF_DIR / (f"ref_{vid}_costas.png" if is_back else f"ref_{vid}_s.png")
    base_im = Image.open(src_p).convert("RGBA")
    parts = W8._segment_front_or_back(base_im, is_back, cfg)

    cx = 43.5
    sh_l, sh_r = (31.0, 31.0), (56.0, 31.0)
    hip_l, hip_r = (37.0, 65.0), (50.0, 65.0)
    wr_l0 = (19.0, 67.5) if is_back else (23.5, 67.5)
    wr_r0 = (67.5, 67.5) if is_back else (63.2, 67.5)
    relax = float(cfg["costas_arm_relax"]) if is_back else 0.0
    relax_dx = 1.5 if relax > 0.0 else 0.0

    # (rdx, rdy, tang, ldy, lsy, rdy_l, rsy, al_dy, al_ang, ar_dy, ar_ang, cl_a, cr_a, w_ex, fx_kind, w_front)
    if action_id == "idle_1":
        steps = [
            (0.0,  0.0,  0.0,  0.0, 1.00,  0.0, 1.00,  0.0,  0.0,  0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8,  0.0,  0.0, 1.00,  0.0, 1.00, -0.8,  1.5, -0.8, -1.5,  1.0, -1.0, 0.0, "", False),
            (0.0, -1.0,  0.0,  0.0, 1.00,  0.0, 1.00, -1.0,  2.0, -1.0, -2.0,  1.5, -1.5, 0.0, "", False),
            (0.0,  0.4,  0.0,  0.0, 1.00,  0.0, 1.00,  0.4, -1.0,  0.4,  1.0, -0.8,  0.8, 0.0, "", False),
        ]
    elif action_id == "corrida":
        steps = [
            (-1.5,  0.0, -2.5,  1.0, 1.03, -5.0, 0.84, -2.0,  11.0,  1.5, -10.0,  8.0, -3.0,  5.0, "", False),
            (-1.5,  1.5, -2.0,  0.5, 1.00, -3.0, 0.90, -1.0,   6.5,  1.0,  -5.5,  5.0, -2.0,  3.0, "", False),
            (-0.5, -2.0,  0.0,  0.0, 1.00, -7.0, 0.78,  1.0,  -2.0, -1.0,   2.0,  2.0,  5.0, -2.0, "", False),
            ( 1.5,  0.0,  2.5, -5.0, 0.84,  1.0, 1.03,  1.5, -10.0, -2.0,  11.0,  3.0, -8.0, -5.0, "", False),
            ( 1.5,  1.5,  2.0, -3.0, 0.90,  0.5, 1.00,  1.0,  -5.5, -1.0,   6.5,  2.0, -5.0, -3.0, "", False),
            ( 0.5, -2.0,  0.0, -7.0, 0.78,  0.0, 1.00, -1.0,   2.0,  1.0,  -2.0, -5.0, -2.0,  2.0, "", False),
        ]
    elif action_id == "ataque":
        # Em S: mão esquerda = arm_r; em N: mão esquerda = arm_l
        if not is_back:
            steps = [
                ( 1.5,  0.5,  3.0,  0.0, 1.00, -2.0, 0.94,  0.0,  8.0, -3.0, -26.0,  2.0, -6.0, -22.0, "",             False),
                (-2.0,  1.5, -5.0,  1.0, 1.02, -3.0, 0.92,  1.0, 12.0,  2.0,  38.0,  6.0, -2.0,  42.0, "attack_smear", True),
                (-2.5,  1.5, -6.0,  1.0, 1.02, -3.5, 0.90,  1.0, 14.0,  2.5,  30.0,  7.0, -2.0,  32.0, "attack_smear", True),
                (-1.0,  0.5, -2.5,  0.5, 1.00, -1.5, 0.96,  0.5,  6.0,  1.0,  14.0,  3.0, -1.0,  14.0, "",             False),
                ( 0.0,  0.0, -0.5,  0.0, 1.00,  0.0, 1.00,  0.0,  2.0,  0.0,   4.0,  1.0,  0.0,   4.0, "",             False),
            ]
        else:
            steps = [
                (-1.5,  0.5, -3.0, -2.0, 0.94,  0.0, 1.00, -3.0,  26.0,  0.0,  -8.0,  6.0, -2.0,  22.0, "",             False),
                ( 2.0,  1.5,  5.0, -3.0, 0.92,  1.0, 1.02,  2.0, -38.0,  1.0, -12.0,  2.0, -6.0, -42.0, "attack_smear", True),
                ( 2.5,  1.5,  6.0, -3.5, 0.90,  1.0, 1.02,  2.5, -30.0,  1.0, -14.0,  2.0, -7.0, -32.0, "attack_smear", True),
                ( 1.0,  0.5,  2.5, -1.5, 0.96,  0.5, 1.00,  1.0, -14.0,  0.5,  -6.0,  1.0, -3.0, -14.0, "",             False),
                ( 0.0,  0.0,  0.5,  0.0, 1.00,  0.0, 1.00,  0.0,  -4.0,  0.0,  -2.0,  0.0, -1.0,  -4.0, "",             False),
            ]
    elif action_id == "defesa":
        w_sign = 1.0 if not is_back else -1.0
        # Em R._xform_part (+ang = horário): arm_l (-ang = anti-horário -> p/ direita/dentro), arm_r (+ang = horário -> p/ esquerda/dentro)!
        steps = [
            (0.0, 1.5, -1.5 * w_sign, 0.0, 0.95, 0.0, 0.95, -2.0, -14.0, -2.0,  14.0,  2.0, -2.0,  34.0 * w_sign, "",            True),
            (0.0, 2.5, -2.5 * w_sign, 0.0, 0.92, 0.0, 0.92, -3.0, -20.0, -3.0,  20.0,  3.0, -3.0,  48.0 * w_sign, "",            True),
            (0.0, 2.5, -2.5 * w_sign, 0.0, 0.92, 0.0, 0.92, -3.0, -22.0, -3.0,  22.0,  3.0, -3.0,  50.0 * w_sign, "block_glint", True),
            (0.0, 1.0, -1.0 * w_sign, 0.0, 0.97, 0.0, 0.97, -1.0,  -7.0, -1.0,   7.0,  1.0, -1.0,  16.0 * w_sign, "",            False),
        ]
    else:  # esquiva
        steps = [
            ( 0.0, 2.0,  0.0, -1.0, 0.92, -1.0, 0.92,  1.0,  8.0,  1.0,  -8.0,  4.0, -4.0,   4.0, "",           False),
            (-3.0, 2.5, -6.0,  0.0, 0.88, -4.0, 0.84,  2.0, 16.0, -1.0, -14.0,  9.0, -2.0,  12.0, "dodge_dust", False),
            (-3.5, 2.5, -7.0,  0.0, 0.86, -4.5, 0.82,  2.0, 18.0, -1.0, -16.0, 10.0, -2.0,  14.0, "dodge_dust", False),
            (-1.5, 1.5, -3.0,  0.0, 0.94, -2.0, 0.92,  1.0,  8.0,  0.0,  -8.0,  5.0, -2.0,   6.0, "",           False),
            ( 0.0, 0.5, -1.0,  0.0, 0.98,  0.0, 0.98,  0.0,  2.0,  0.0,  -2.0,  2.0, -1.0,   2.0, "",           False),
        ]

    frames: list[tuple[Image.Image, Image.Image]] = []
    for rdx, rdy, tang, ldy, lsy, rdy_l, rsy, al_dy, al_ang, ar_dy, ar_ang, cl_a, cr_a, w_ex, fx_kind, w_front in steps:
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

        if not is_back:
            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, 16.0 + 0.35 * ar_ang + w_ex, mirror_x=False, scale=0.88)
            stack = [
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_l", arm_l_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_r", arm_r_im, None),
            ]
            if w_front:
                stack.append(("weapon", wpn_im, wpn_n))
        else:
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_lm)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, -16.0 + 0.35 * al_ang + w_ex, mirror_x=True, scale=0.88)
            stack = [
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
                ("weapon", wpn_im, wpn_n),
                ("arm_l", arm_l_im, None), ("arm_r", arm_r_im, None),
            ]
            if w_front:
                stack.append(("weapon", wpn_im, wpn_n))

        if fx_kind:
            if fx_kind == "dodge_dust":
                fx_im = _draw_fx_overlay(fx_kind, cx + rdx, 116.0, -1.0, is_grace)
            else:
                fx_x = wpn_wrist[0] + (-6.0 if not is_back else 6.0)
                fx_y = (wpn_wrist[1] - 32.0) if (is_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 4.0)
                fx_im = _draw_fx_overlay(fx_kind, fx_x, fx_y, 1.0 if not is_back else -1.0, is_grace)
            stack.append(("fx", fx_im, None))

        comp, comp_n = W8._compose_stack(stack)
        frames.append((comp, comp_n))
    return frames


def _render_diagonal_action(action_id: str, dir_id: str, vid: str) -> list[tuple[Image.Image, Image.Image]]:
    cfg = W8.VARIANTS_CFG[vid]
    is_grace = cfg["is_grace"]
    is_back = dir_id in ("no", "nl")
    faces_right = (dir_id == "nl")
    sgn = 1.0 if faces_right else -1.0

    src_p = W8.REF_DIR / f"ref_{vid}_{dir_id}.png"
    base_im = Image.open(src_p).convert("RGBA")
    sx = int(cfg["diag_shift"].get(dir_id, 0))
    if sx != 0:
        base_im = W8._shift_img(base_im, sx, 0)
    parts = W8._segment_diagonal(base_im, dir_id, cfg)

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

    # (rdx, rdy, lean, lla, kl, lra, kr, ala, ara, cl, cr, w_ex, fx_kind, w_front)
    if action_id == "idle_1":
        steps = [
            (0.0,  0.0, 0.0,  0.0, 0.0,  0.0, 0.0,  0.0,  0.0,  0.0,  0.0, 0.0, "", False),
            (0.0, -0.8, 0.5,  0.0, 0.0,  0.0, 0.0,  1.5, -1.5,  1.0, -1.0, 0.0, "", False),
            (0.0, -1.0, 0.8,  0.0, 0.0,  0.0, 0.0,  2.0, -2.0,  1.5, -1.5, 0.0, "", False),
            (0.0,  0.4, 0.0,  0.0, 0.0,  0.0, 0.0, -1.0,  1.0, -0.8,  0.8, 0.0, "", False),
        ]
    elif action_id == "corrida":
        steps = [
            (0.5,  0.0, 7.0, -20.0, 10.0,  19.0, 22.0,  22.0, -20.0,  6.5, -6.0,  6.0, "", False),
            (0.5,  1.0, 7.5, -13.0, 16.0,  12.0, 24.0,  13.0, -12.0,  5.0, -4.5,  4.0, "", False),
            (1.0, -2.0, 6.0,   4.0,  6.0, -15.0, 30.0,  -5.0,   7.0,  6.5,  4.0, -2.0, "", False),
            (1.0,  0.0, 7.0,  19.0, 22.0, -20.0, 10.0, -20.0,  22.0, -6.0,  6.5, -6.0, "", False),
            (1.0,  1.0, 7.5,  12.0, 24.0, -13.0, 16.0, -12.0,  13.0, -4.5,  5.0, -4.0, "", False),
            (0.5, -2.0, 6.0, -15.0, 30.0,   4.0,  6.0,   7.0,  -5.0,  4.0,  6.5,  2.0, "", False),
        ]
    elif action_id == "ataque":
        wpn_on_r = (dir_id == "so")
        steps = [
            (-1.0, 0.5, -3.5,  -7.0,  8.0,  8.0, 10.0, -10.0 if wpn_on_r else  26.0,  26.0 if wpn_on_r else -10.0, -3.0,  3.0,  24.0, "",             False),
            ( 2.0, 1.0,  7.5, -14.0, 14.0, 15.0, 16.0,  14.0 if wpn_on_r else -40.0, -40.0 if wpn_on_r else  14.0,  7.0, -4.0, -40.0, "attack_smear", True),
            ( 2.5, 1.0,  8.5, -16.0, 16.0, 17.0, 18.0,  12.0 if wpn_on_r else -32.0, -32.0 if wpn_on_r else  12.0,  8.0, -4.0, -30.0, "attack_smear", True),
            ( 1.0, 0.5,  3.5,  -8.0, 10.0,  9.0, 10.0,   5.0 if wpn_on_r else -14.0, -14.0 if wpn_on_r else   5.0,  4.0, -2.0, -12.0, "",             False),
            ( 0.0, 0.0,  1.0,  -2.0,  3.0,  2.0,  3.0,  -3.0,                         -3.0,                          1.0, -0.5,  -3.0, "",             False),
        ]
    elif action_id == "defesa":
        # Multiplica por sgn: após `* sgn` vira (-18°, +18°) na tela -> ambos os braços fecham PARA DENTRO em guarda!
        steps = [
            (-1.0, 1.5, -3.0,  -8.0, 12.0,  8.0, 12.0, -12.0 * sgn,  12.0 * sgn, -2.0, 2.0, -36.0, "",            True),
            (-1.5, 2.5, -4.5, -10.0, 16.0, 10.0, 16.0, -18.0 * sgn,  18.0 * sgn, -3.0, 3.0, -48.0, "",            True),
            (-1.5, 2.5, -5.0, -10.0, 16.0, 10.0, 16.0, -20.0 * sgn,  20.0 * sgn, -3.0, 3.0, -50.0, "block_glint", True),
            (-0.5, 1.0, -1.5,  -4.0,  6.0,  4.0,  6.0,  -6.0 * sgn,   6.0 * sgn, -1.0, 1.0, -16.0, "",            False),
        ]
    else:  # esquiva
        steps = [
            (1.0, 2.0,  6.0,  -8.0, 20.0,   7.0, 18.0,  12.0, -10.0,  4.0, -3.0,  6.0, "",           False),
            (3.5, 2.5, 12.0,  12.0, 24.0, -14.0, 22.0,  22.0, -18.0,  9.0, -5.0, 14.0, "dodge_dust", False),
            (4.0, 2.5, 13.0,  10.0, 26.0, -16.0, 24.0,  20.0, -16.0, 10.0, -5.0, 12.0, "dodge_dust", False),
            (1.5, 1.5,  7.0,  -8.0, 16.0,   8.0, 16.0,  10.0,  -8.0,  5.0, -3.0,  6.0, "",           False),
            (0.5, 0.5,  2.0,  -2.0,  5.0,   2.0,  5.0,   3.0,  -3.0,  2.0, -1.0,  2.0, "",           False),
        ]

    frames: list[tuple[Image.Image, Image.Image]] = []
    for rdx_r, rdy, lean, lla_r, kl_r, lra_r, kr_r, ala_r, ara_r, cl_r, cr_r, w_ex, fx_kind, w_front in steps:
        rdx = rdx_r * sgn
        t_ang = lean * sgn
        tor_piv = (cx, 54.0)

        def move_leg(up_im, lo_im, bt_im, hip, kn0, la_raw, ka_raw):
            la = la_raw * sgn
            ka = ka_raw * sgn
            if not is_back:
                im_u = R._xform_part(up_im, hip, rdx, rdy, la)
                kn_m = W8._rot_pt(kn0, hip, la); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1]
                im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la + ka * 0.7)
                im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la + ka * 0.7)
                return im_u, im_l, im_b
            else:
                kn_m = W8._rot_pt(kn0, hip, la * 0.85); kn_m = (kn_m[0] + rdx, kn_m[1] + rdy)
                lift = -3.5 if ka_raw >= 20.0 else (0.0 if la_raw <= 0 else -1.5)
                lo_dx, lo_dy = kn_m[0] - kn0[0], kn_m[1] - kn0[1] + lift
                im_l = R._xform_part(lo_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35)
                im_b = R._xform_part(bt_im, kn0, lo_dx, lo_dy, la * 0.65 + ka * 0.35)
                return Image.new("RGBA", (W, H), (0, 0, 0, 0)), im_l, im_b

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

        if dir_id == "so":
            wpn_wrist = W8._find_hand_center(arm_r_im, wr_rm)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, -22.0 + 0.35 * ara + w_ex * sgn, mirror_x=True, scale=0.92)
            stack = [
                ("coat_l", coat_l_im, None),
                ("leg_l_up", lu_l, None), ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_up", lu_r, None), ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_r", coat_r_im, None), ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_l", arm_l_im, None), ("weapon", wpn_im, wpn_n), ("arm_r", arm_r_im, None),
            ]
        elif dir_id == "no":
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_lm)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, -14.0 + 0.35 * ala + w_ex * sgn, mirror_x=True, scale=0.94)
            stack = [
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("coat_r", coat_r_im, None), ("coat_l", coat_l_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_r", arm_r_im, None), ("weapon", wpn_im, wpn_n), ("arm_l", arm_l_im, None),
            ]
        else:  # nl
            hand_0_nl = W8._find_hand_center(parts["arm_l"], wr_l0)
            wr_nl_exact = W8._rot_pt(hand_0_nl, sh_l, ala)
            wr_nl_exact = (wr_nl_exact[0] + sh_lm[0] - sh_l[0], wr_nl_exact[1] + sh_lm[1] - sh_l[1])
            wpn_wrist = W8._find_hand_center(arm_l_im, wr_nl_exact)
            wpn_im, wpn_n = W8._place_weapon(vid, wpn_wrist, -12.0 + 0.35 * ala + w_ex * sgn, mirror_x=True, scale=0.90)
            stack = [
                ("arm_l", arm_l_im, None),
                ("leg_l_lo", ll_l, None), ("boot_l", bt_l, None),
                ("leg_r_lo", ll_r, None), ("boot_r", bt_r, None),
                ("coat_l", coat_l_im, None), ("coat_r", coat_r_im, None),
                ("torso", torso_im, None), ("cabeca", head_im, None),
                ("arm_r", arm_r_im, None),
            ]
            if w_front:
                stack.append(("weapon", wpn_im, wpn_n))
            else:
                stack.insert(0, ("weapon", wpn_im, wpn_n))

        if fx_kind:
            if fx_kind == "dodge_dust":
                fx_im = _draw_fx_overlay(fx_kind, cx + rdx, 116.0, sgn, is_grace)
            else:
                fx_x = wpn_wrist[0] + (10.0 if not is_grace else 5.0) * sgn
                fx_y = (wpn_wrist[1] - 32.0) if (is_grace and fx_kind == "attack_smear") else (wpn_wrist[1] + 2.0)
                fx_im = _draw_fx_overlay(fx_kind, fx_x, fx_y, sgn, is_grace)
            stack.append(("fx", fx_im, None))

        comp, comp_n = W8._compose_stack(stack)
        frames.append((comp, comp_n))
    return frames


def render_action_direction(action_id: str, dir_id: str, vid: str) -> list[tuple[Image.Image, Image.Image]]:
    """Renderiza (albedo, normal_n) de qualquer uma das 6 ações em qualquer uma das 8 direções."""
    R._SCALE3X_CACHE.clear()
    if action_id == "andar":
        return [(c, cn) for c, cn, _b in W8.render_direction(dir_id, vid)]
    if dir_id == "sl":
        cfg = W8.VARIANTS_CFG[vid]
        lo = R.default_loadout(vid)
        src_id = [sp["anim_src"] for sp in ACTION_SPECS if sp["id"] == action_id][0]
        anim = [a for a in A.build_animations(cfg["is_grace"]) if a["id"] == src_id][0]
        out = []
        for po in anim["poses"]:
            comp, comp_n, *_ = R.render_pose_full(lo, po)
            out.append((comp, comp_n))
        return out
    if dir_id in ("l", "o"):
        return _render_profile_action(action_id, dir_id, vid)
    if dir_id in ("s", "n"):
        return _render_front_back_action(action_id, dir_id, vid)
    return _render_diagonal_action(action_id, dir_id, vid)


def pack_atlas_2d(
    frames_albedo: list[Image.Image],
    frames_normal: list[Image.Image],
    anims_meta: list[dict],
    img_name: str,
    cols: int = ATLAS_COLS,
    ppu: int = 72,
) -> tuple[Image.Image, Image.Image, dict]:
    """Empacota lista de quadros 88×128 em um atlas 2D compacto (cols × rows) + JSON oficial `SpriteSheet`."""
    total_f = len(frames_albedo)
    rows = math.ceil(total_f / cols)
    aw, ah = cols * W, rows * H
    atlas = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    natlas = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))

    frames_meta: list[dict] = []
    tags_meta: list[dict] = []
    idx = 0
    for anim in anims_meta:
        durs = anim["durs"]
        start = idx
        for dur in durs:
            r, c = divmod(idx, cols)
            x, y = c * W, r * H
            atlas.paste(frames_albedo[idx], (x, y))
            natlas.paste(frames_normal[idx], (x, y))
            frames_meta.append({"x": x, "y": y, "w": W, "h": H, "duration": dur})
            idx += 1
        tags_meta.append({
            "name": anim["id"],
            "from": start,
            "to": idx - 1,
            "direction": "forward",
            "loop": bool(anim["loop"]),
        })

    meta = {
        "frameSize": {"w": W, "h": H},
        "image": img_name,
        "scale": 1,
        "size": {"w": aw, "h": ah},
        "frames": frames_meta,
        "tags": tags_meta,
        "pivot": {"x": PIVOT[0], "y": PIVOT[1]},
        "pixelsPerUnit": ppu,
    }
    return atlas, natlas, meta


def gerar_pranchas(vids: list[str] | None = None) -> list[Path]:
    """Gera pranchas 8 direções × 6 ações (quadro de destaque de cada ação) para revisão visual e Paprika."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    targets = vids or W8.VARIANTS_ORDER
    key_frame = {"idle_1": 0, "andar": 0, "corrida": 0, "ataque": 1, "defesa": 2, "esquiva": 1}
    act_order = ["idle_1", "andar", "corrida", "ataque", "defesa", "esquiva"]
    act_lbls = ["Idle 8dir (q0)", "Andar (q0)", "Corrida (q0)", "Ataque (q1 golpe)", "Defesa (q2 guarda)", "Esquiva (q1 dash)"]
    meta_by_id = {m["id"]: m for m in W8.DIRS_META}

    out_paths: list[Path] = []
    for vid in targets:
        cfg = W8.VARIANTS_CFG[vid]
        pad = 8
        lbl_w = 172
        bw = lbl_w + len(act_order) * (W + pad) + pad
        bh = 44 + len(W8.COMPASS_ORDER) * (H + 10) + 12
        board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
        bd = ImageDraw.Draw(board)
        bd.text(
            (12, 10),
            f"6 ACOES x 8 DIRECOES | {cfg['label_ascii']} | 291q / 58 TAGS (ATLAS 2D 1408x2432)",
            fill=(126, 240, 224, 255),
        )
        for ci, albl in enumerate(act_lbls):
            bd.text((lbl_w + pad + ci * (W + pad) + 2, 27), albl, fill=(216, 188, 124, 255))

        for ri, d_id in enumerate(W8.COMPASS_ORDER):
            m = meta_by_id[d_id]
            ry = 44 + ri * (H + 10)
            accent = (47, 184, 180, 255) if m["tipo"] == "cardinal" else (216, 188, 124, 255)
            bd.rectangle([10, ry, lbl_w - 6, ry + H - 1], fill=(34, 28, 24, 255), outline=accent)
            bd.text((18, ry + 42), m["nome"].replace("·", "-"), fill=(244, 236, 220, 255))
            bd.text((18, ry + 62), f"dir: {d_id} ({m['ang']} deg)", fill=accent)
            for ci, aid in enumerate(act_order):
                frs = render_action_direction(aid, d_id, vid)
                comp = frs[key_frame[aid]][0]
                x0 = lbl_w + pad + ci * (W + pad)
                bd.rectangle([x0, ry, x0 + W - 1, ry + H - 1], fill=(38, 32, 28, 255), outline=(72, 54, 40, 255))
                board.alpha_composite(comp, (x0, ry))

        p_out = OUT_DIR / f"prancha_acoes8_{vid}.png"
        board.save(p_out)
        out_paths.append(p_out)
        print(f"[OK] prancha 6 ações × 8 dir salva: {p_out.relative_to(ROOT)} ({bw}x{bh})")
    return out_paths


def exportar_godot(vids: list[str] | None = None) -> int:
    targets = vids or W8.VARIANTS_ORDER
    fails = 0
    for vid in targets:
        cfg = W8.VARIANTS_CFG[vid]
        fails += A.exportar_vagante_composto(vid, cfg["godot_base"], cfg["is_grace"])
    return fails


def _png_data_url(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def paprika_push() -> None:
    """Publica a Seção 13 (6 Ações × 8 Direções dos 4 Vagantes) abaixo da Seção 12 na página Personagens."""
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
            if any(n.get("name", "").startswith(pref) for pref in ("sec13_vag_acoes8", "Acoes8 ·"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": ws_id, "ids": to_del, "batch": "vagantes-acoes8-reset"})

    batch = "vagantes-acoes8-v1"
    y0 = 21960  # abaixo da Seção 12 (que termina em y=21896)

    p.call("create_nodes", {
        "workspaceId": ws_id, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "frame", "name": "sec13_vag_acoes8_hdr",
            "x": 40, "y": y0, "width": 1560, "height": 98,
            "fill": "#281d17", "radius": 10, "stroke": {"color": "#d8bc7c", "width": 2},
            "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
            "children": [
                {"type": "text", "name": "t", "text": "13 · AÇÕES COMPLETAS EM 8 DIREÇÕES — 4 VAGANTES (IDLE · ANDAR · CORRIDA · ATAQUE · DEFESA · ESQUIVA)", "fontSize": 19, "fontWeight": 700, "color": "#d8bc7c"},
                {"type": "text", "name": "s", "width": 1512, "text": "291 quadros / 58 tags por Vagante em atlas 2D compacto (1408×2432 · 16×19) com normal maps volumétricos OpenGL (+Y up) · sem espelhamento · 0 cortes de borda · 4/4 válidos no pixely v0.4.0 --normal-map.", "fontSize": 12, "color": "#e9dfc6"},
            ],
        }],
    })

    # Grade 2×2 com as 4 pranchas (cada uma 756×1152 -> cabem 2 lado a lado em 1560 px!)
    y_grid = y0 + 118
    for idx, vid in enumerate(W8.VARIANTS_ORDER):
        p_board = OUT_DIR / f"prancha_acoes8_{vid}.png"
        if not p_board.exists():
            gerar_pranchas([vid])
        bim = Image.open(p_board)
        col = idx % 2
        row = idx // 2
        px = 40 + col * (bim.width + 28)
        py = y_grid + row * (bim.height + 28)
        res = p.call("import_image", {
            "workspaceId": ws_id, "parentId": page_id,
            "src": _png_data_url(p_board),
            "x": px, "y": py, "width": bim.width,
            "rendering": "pixelated", "place": "none",
            "label": f"Acoes8 · {W8.VARIANTS_CFG[vid]['label']}",
            "batch": batch,
        })
        nid = res["structuredContent"]["roots"][0]["id"]
        p.call("update_nodes", {
            "workspaceId": ws_id,
            "updates": [{"id": nid, "props": {"name": f"Acoes8 · {W8.VARIANTS_CFG[vid]['label']}"}}],
            "batch": batch,
        })

    p.call("release_nodes", {})
    print(f"Paprika Seção 13 (6 Ações × 8 Direções dos 4 Vagantes) publicada em '{W8.PAGE_NAME}' ({page_id})!")


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    vids = [a for a in sys.argv[2:] if a in W8.VARIANTS_CFG] or None
    if cmd == "exportar":
        return exportar_godot(vids)
    if cmd == "pranchas":
        gerar_pranchas(vids)
        return 0
    if cmd == "paprika-push":
        paprika_push()
        return 0
    if cmd == "tudo":
        gerar_pranchas(vids)
        return exportar_godot(vids)
    print("Uso: python3 tools/art/vagante_actions8.py [exportar|pranchas|paprika-push|tudo] [vid...]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
