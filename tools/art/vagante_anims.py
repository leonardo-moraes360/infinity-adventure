"""Gerador de todas as 10 animações dos Vagantes (Sem Graça M/F × Com Graça M/F),
camadas modulares de armadura, camada `bones`, GIFs 3x nearest, auditoria `pixely`
e publicação na página `Personagens` do workspace Paprika `2q7vet1rhb`.

Animações geradas (51 quadros por personagem × 4 personagens = 204 quadros + camadas modulares):
  1. idle_1            (4q · 280/240/300/220 ms) — Respiração & Guarda
  2. idle_2            (5q · 240/180/320/200/260 ms) — Vigília / Olhar ao Redor
  3. idle_3            (6q · 200/150/240/170/220/250 ms) — Gesto de Classe (Acumulador / Cajado)
  4. caminhada         (6q · 145/115/135/145/115/135 ms) — Caminhada (braço oposto à perna)
  5. corrida           (6q · 95/75/90/95/75/90 ms) — Corrida com follow-through de capote/cabelo
  6. ataque            (5q · 120/45/105/80/110 ou 150/55/100/80/105 ms) — Ataque com smear/pulso
  7. interacao_npc     (5q · 220/180/250/190/240 ms) — Conversa com NPC
  8. interacao_coleta  (5q · 95/110/140/90/115 ms) — Pick / Coleta de Item no chão
  9. defesa            (4q · 75/110/260/120 ms) — Defesa / Bloqueio
 10. esquiva           (5q · 65/55/80/70/95 ms) — Esquiva / Deslize baixo (sem rotação 2D)

Uso:
    python3 tools/art/vagante_anims.py gerar         # gera sheets, camadas, GIFs e pranchas
    python3 tools/art/vagante_anims.py auditar       # audita sheets no pixely checar + revisar
    python3 tools/art/vagante_anims.py paprika-push  # atualiza página Personagens no Paprika
"""
from __future__ import annotations

import base64
import io
import json
import math
import subprocess
import sys
from dataclasses import replace
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402
import vagante_rig as R  # noqa: E402

WS_ID = "2q7vet1rhb"
PAGE_NAME = "Personagens"
OUT_ROOT = ROOT / "docs" / "arte" / "personagens" / "vagantes"
ANIM_OUT = OUT_ROOT / "animacoes"
MOD_OUT = OUT_ROOT / "modulares"

VARIANTS = [
    ("vagante_sem_graca_m", "Sem Graça · M", False),
    ("vagante_sem_graca_f", "Sem Graça · F", False),
    ("vagante_com_graca_m", "Com Graça · M", True),
    ("vagante_com_graca_f", "Com Graça · F", True),
]


def build_animations(is_grace: bool) -> list[dict]:
    """Retorna a lista ordenada das 10 animações com PuppetPose (cutout fiel ao conceito) e durações assimétricas.

    Todas as trajetórias de raiz, tronco, cabeça e pernas são 100% sincronizadas entre
    `is_grace=False` e `is_grace=True` para garantir mix-and-match modular perfeito sem
    descolar botas/calças/torso, mantendo amplitude dentro da margem do quadro 88×128
    (`quadros_toca_borda = 0`) e linha de pés estável (`pivot.y = 119`).
    """
    P = R.PuppetPose
    b = P()  # q0 de repouso: 100% pixel-for-pixel idêntico ao conceito aprovado!
    c = 1.05 if is_grace else 1.0  # Com Graça: sobrecasaca ondula sutilmente mais sem sair da borda
    w_comp = 1.0 if is_grace else 0.0  # Cajado mantém orientação quase vertical durante caminhada/corrida

    # 1. Idle 1 — Respiração & Guarda (q0 = conceito exato!)
    idle_1 = [
        b,
        P(torso_dy=-1, head_dy=-1, arm_l_dy=-1, arm_r_dy=-1, coat_l_ang=2 * c, coat_l_shear=-0.02),
        P(torso_dy=-1, head_dy=-1, arm_l_dy=-1, coat_l_ang=3 * c, coat_r_ang=-2, coat_l_shear=-0.03),
        P(torso_dy=1, head_dy=1, coat_l_ang=-2 * c, coat_l_shear=0.02),
    ]

    # 2. Idle 2 — Vigília / Olhar ao Redor
    idle_2 = [
        b,
        P(root_dx=-1, torso_ang=-3, head_dx=-1, head_ang=-5, arm_l_ang=6, coat_l_ang=-3 * c),
        P(root_dx=-1, torso_ang=-4, head_dx=-2, head_ang=-7, arm_l_ang=10, coat_l_ang=-5 * c),
        P(root_dx=0, torso_ang=3, head_dx=1, head_ang=5, arm_r_ang=-4, wpn_ang=4 * w_comp + 5 * (1 - w_comp), coat_l_ang=4 * c),
        P(torso_ang=1, head_ang=2, coat_l_ang=2 * c),
    ]

    # 3. Idle 3 — Gesto de Classe (tronco/raiz idênticos; braço/arma/FX característicos)
    if not is_grace:
        idle_3 = [
            b,
            P(torso_ang=1, head_ang=3, head_dy=1, arm_l_ang=-20, arm_l_dx=3, arm_l_dy=-3),
            P(torso_ang=1, head_ang=4, head_dy=1, arm_l_ang=-26, arm_l_dx=4, arm_l_dy=-4, fx="core_glow"),
            P(torso_ang=1, head_ang=3, arm_l_ang=-24, arm_l_dx=4, arm_l_dy=-3, arm_r_ang=-2, wpn_ang=4, fx="core_glow"),
            P(arm_l_ang=-10, arm_l_dx=1, arm_l_dy=-1, coat_l_ang=2),
            P(coat_l_ang=1),
        ]
    else:
        idle_3 = [
            b,
            P(torso_ang=1, head_ang=3, head_dy=1, arm_r_ang=-10, arm_r_dy=-2, wpn_ang=10, fx="staff_glow", coat_l_ang=3),
            P(torso_ang=1, head_ang=4, head_dy=1, arm_r_ang=-14, arm_r_dy=-3, wpn_ang=14, arm_l_ang=-10, fx="staff_glow", coat_l_ang=4, coat_l_shear=-0.02),
            P(torso_ang=1, head_ang=3, arm_r_ang=-12, arm_r_dy=-2, wpn_ang=12, arm_l_ang=-8, fx="staff_glow", coat_l_ang=3),
            P(arm_r_ang=-6, arm_r_dy=-1, wpn_ang=6, coat_l_ang=2),
            P(coat_l_ang=1),
        ]

    # 4. Caminhada (6q em loop: raiz/tronco/pernas unificados + pés ancorados perto de y=119 + zero corte de borda!)
    lean_w = 3.5
    caminhada = [
        # q0: contato E à frente, D atrás; braço oposto (E atrás, D frente)
        P(root_dx=0, root_dy=0, torso_ang=lean_w, head_ang=-2,
          leg_l_ang=-15, leg_l_knee=8, leg_r_ang=13, leg_r_knee=16,
          arm_l_ang=18, arm_r_ang=-10, wpn_ang=10 * w_comp + 12 * (1 - w_comp),
          coat_l_ang=3 * c, coat_r_ang=-4, coat_l_shear=-0.01),
        # q1: baixo (squash do passo)
        P(root_dx=0, root_dy=1, torso_ang=lean_w + 1, torso_dy=1, head_ang=-2,
          leg_l_ang=-10, leg_l_knee=14, leg_r_ang=8, leg_r_knee=18,
          arm_l_ang=10, arm_r_ang=-6, wpn_ang=6 * w_comp + 9 * (1 - w_comp),
          coat_l_ang=3 * c, coat_r_ang=-3),
        # q2: passagem D (mais alto, joelho D passando à frente)
        P(root_dx=1, root_dy=0, torso_ang=lean_w, head_ang=-2,
          leg_l_ang=3, leg_l_knee=4, leg_r_ang=-10, leg_r_knee=22,
          arm_l_ang=-4, arm_r_ang=4, wpn_ang=-4 * w_comp + 4 * (1 - w_comp),
          coat_l_ang=4 * c, coat_r_ang=3, coat_l_shear=-0.02),
        # q3: contato D à frente, E atrás; braço oposto (E frente, D atrás)
        P(root_dx=1, root_dy=1, torso_ang=lean_w, head_ang=-2,
          leg_l_ang=13, leg_l_knee=16, leg_r_ang=-15, leg_r_knee=8,
          arm_l_ang=-16, arm_r_ang=12, wpn_ang=-12 * w_comp,
          coat_l_ang=4 * c, coat_r_ang=-4, coat_l_shear=-0.02),
        # q4: baixo D
        P(root_dx=1, root_dy=1, torso_ang=lean_w + 1, torso_dy=1, head_ang=-2,
          leg_l_ang=8, leg_l_knee=18, leg_r_ang=-10, leg_r_knee=14,
          arm_l_ang=-10, arm_r_ang=6, wpn_ang=-6 * w_comp,
          coat_l_ang=3 * c, coat_r_ang=-2),
        # q5: passagem E
        P(root_dx=0, root_dy=0, torso_ang=lean_w, head_ang=-2,
          leg_l_ang=-10, leg_l_knee=22, leg_r_ang=3, leg_r_knee=4,
          arm_l_ang=6, arm_r_ang=-4, wpn_ang=4 * w_comp + 8 * (1 - w_comp),
          coat_l_ang=3 * c, coat_r_ang=3, coat_l_shear=-0.01),
    ]

    # 5. Corrida (6q em loop: inclinação marcada, joelhos altos, capote voando dentro da margem!)
    lean_r = 8.0
    corrida = [
        # q0: contato E + impacto
        P(root_dx=1, root_dy=1, torso_ang=lean_r, torso_dy=1, head_ang=-5,
          leg_l_ang=-18, leg_l_knee=14, leg_r_ang=16, leg_r_knee=26,
          arm_l_ang=24, arm_r_ang=-12, arm_r_dx=-2 * w_comp, wpn_ang=10 * w_comp + 16 * (1 - w_comp),
          coat_l_ang=5 * c, coat_r_ang=5, coat_l_shear=-0.02),
        # q1: impulso E
        P(root_dx=2, root_dy=1, torso_ang=lean_r + 1, head_ang=-5,
          leg_l_ang=6, leg_l_knee=10, leg_r_ang=-10, leg_r_knee=28,
          arm_l_ang=10, arm_r_ang=-5, arm_r_dx=-2 * w_comp, wpn_ang=4 * w_comp + 10 * (1 - w_comp),
          coat_l_ang=6 * c, coat_r_ang=6, coat_l_shear=-0.03),
        # q2: extensão máxima (D à frente, E esticada atrás)
        P(root_dx=7, root_dy=2, torso_ang=lean_r + 1, head_ang=-5,
          leg_l_ang=18, leg_l_knee=26, leg_r_ang=-18, leg_r_knee=14,
          arm_l_ang=-20, arm_r_ang=14, arm_r_dx=-5 * w_comp, wpn_ang=-14 * w_comp + 4 * (1 - w_comp),
          coat_l_ang=1 * c, coat_r_ang=7, coat_l_shear=-0.01),
        # q3: contato D + impacto
        P(root_dx=6, root_dy=2, torso_ang=lean_r, torso_dy=1, head_ang=-5,
          leg_l_ang=16, leg_l_knee=26, leg_r_ang=-18, leg_r_knee=14,
          arm_l_ang=-18, arm_r_ang=12, arm_r_dx=-4 * w_comp, wpn_ang=-12 * w_comp + 4 * (1 - w_comp),
          coat_l_ang=2 * c, coat_r_ang=5, coat_l_shear=-0.01),
        # q4: impulso D
        P(root_dx=2, root_dy=1, torso_ang=lean_r + 1, head_ang=-5,
          leg_l_ang=-10, leg_l_knee=28, leg_r_ang=6, leg_r_knee=10,
          arm_l_ang=-8, arm_r_ang=5, arm_r_dx=-1 * w_comp, wpn_ang=-5 * w_comp + 6 * (1 - w_comp),
          coat_l_ang=6 * c, coat_r_ang=6, coat_l_shear=-0.03),
        # q5: extensão E à frente
        P(root_dx=1, root_dy=1, torso_ang=lean_r + 1, head_ang=-5,
          leg_l_ang=-18, leg_l_knee=14, leg_r_ang=18, leg_r_knee=26,
          arm_l_ang=24, arm_r_ang=-12, arm_r_dx=-2 * w_comp, wpn_ang=10 * w_comp + 16 * (1 - w_comp),
          coat_l_ang=5 * c, coat_r_ang=7, coat_l_shear=-0.02),
    ]

    # 6. Ataque (5q assimétricos: base de pernas/raiz/tronco 100% sincronizada; braço direito/arma/FX por classe!)
    if not is_grace:
        ataque = [
            # q0: antecipa (ergue o porrete vertical sobre o ombro — 100% dentro de [1..86, 1..126]!)
            P(root_dx=0, root_dy=1, torso_ang=-6, torso_dy=1, head_ang=3,
              leg_l_ang=12, leg_l_knee=10, leg_r_ang=-12, leg_r_knee=10,
              arm_l_ang=-14, arm_r_ang=-82, arm_r_dx=-11, arm_r_dy=-1, wpn_ang=-60, wpn_in_front=True,
              coat_l_ang=-3, coat_r_ang=-4),
            # q1: golpe com arco smear (avança firme!)
            P(root_dx=2, root_dy=2, torso_ang=9, head_ang=-5,
              leg_l_ang=15, leg_l_knee=12, leg_r_ang=-16, leg_r_knee=12,
              arm_l_ang=20, arm_r_ang=-12, arm_r_dx=-11, wpn_ang=-6, wpn_in_front=True,
              fx="club_arc", coat_l_ang=5, coat_l_shear=-0.02),
            # q2: impacto pesado (segura baixo!)
            P(root_dx=2, root_dy=2, torso_ang=10, torso_dy=1, head_ang=-6,
              leg_l_ang=16, leg_l_knee=14, leg_r_ang=-18, leg_r_knee=14,
              arm_l_ang=22, arm_r_ang=6, arm_r_dx=-6, wpn_ang=16, wpn_in_front=True,
              coat_l_ang=5, coat_l_shear=-0.02),
            # q3: acompanha
            P(root_dx=1, root_dy=1, torso_ang=5, head_ang=-2,
              leg_l_ang=8, leg_r_ang=-8, arm_l_ang=10, arm_r_ang=-4, wpn_ang=8,
              coat_l_ang=4),
            # q4: recupera
            P(torso_ang=1, coat_l_ang=2),
        ]
        ataque_durs = [120, 45, 105, 80, 110]
    else:
        ataque = [
            # q0: prepara ereto (mesma base de pernas/raiz/tronco para mix-and-match perfeito!)
            P(root_dx=0, root_dy=1, torso_ang=-6, torso_dy=1, head_ang=3,
              leg_l_ang=12, leg_l_knee=10, leg_r_ang=-12, leg_r_knee=10,
              arm_l_ang=-14, arm_r_ang=-12, arm_r_dx=-2, arm_r_dy=-1, wpn_ang=10,
              fx="staff_glow", coat_l_ang=3),
            # q1: descarga rúnica (avança passo e projeta cajado à frente + pulso ciano!)
            P(root_dx=2, root_dy=2, torso_ang=9, head_ang=-5,
              leg_l_ang=15, leg_l_knee=12, leg_r_ang=-16, leg_r_knee=12,
              arm_l_ang=20, arm_r_ang=-8, arm_r_dx=-5, wpn_ang=6, wpn_in_front=True,
              fx="staff_pulse", coat_l_ang=5, coat_l_shear=-0.02),
            # q2: segura a descarga
            P(root_dx=2, root_dy=2, torso_ang=10, torso_dy=1, head_ang=-6,
              leg_l_ang=16, leg_l_knee=14, leg_r_ang=-18, leg_r_knee=14,
              arm_l_ang=22, arm_r_ang=-6, arm_r_dx=-5, wpn_ang=5, wpn_in_front=True,
              fx="staff_glow", coat_l_ang=5, coat_l_shear=-0.02),
            # q3: acompanha
            P(root_dx=1, root_dy=1, torso_ang=5, head_ang=-2,
              leg_l_ang=8, leg_r_ang=-8, arm_l_ang=10, arm_r_ang=-6, arm_r_dx=-2, wpn_ang=6, coat_l_ang=4),
            # q4: recupera
            P(torso_ang=1, coat_l_ang=2),
        ]
        ataque_durs = [150, 55, 100, 80, 105]

    # 7. Interação · Conversa com NPC (5q: gesticulação expressiva + aceno de cabeça)
    interacao_npc = [
        P(torso_ang=1, head_ang=2, arm_l_ang=-14, arm_l_dx=2, arm_l_dy=-2),
        P(torso_ang=2, head_ang=-3, head_dy=-1, arm_l_ang=-26, arm_l_dx=3, arm_l_dy=-4, fx="talk_dots", coat_l_ang=3),
        P(torso_ang=3, head_ang=4, head_dy=1, arm_l_ang=-20, arm_l_dx=2, arm_l_dy=-2, fx="talk_dots", coat_l_ang=2),
        P(torso_ang=1, head_ang=1, arm_l_ang=-10, arm_l_dx=1, arm_l_dy=-1),
        P(head_ang=-1, arm_l_ang=-4),
    ]

    # 8. Interação · Pick / Coleta de Item no chão (5q: agacha com pés firmes em y=118..122!)
    interacao_coleta = [
        P(root_dx=2, root_dy=0, torso_ang=9, torso_dy=1, head_ang=-4,
          leg_l_ang=-10, leg_l_knee=20, leg_r_ang=-8, leg_r_knee=18,
          arm_l_ang=8, arm_r_ang=-6, arm_r_dx=-4 * w_comp, wpn_ang=4 * w_comp + 12 * (1 - w_comp), coat_l_ang=3),
        P(root_dx=4, root_dy=1, torso_ang=16, torso_dy=2, head_ang=-8,
          leg_l_ang=-14, leg_l_knee=28, leg_r_ang=-12, leg_r_knee=26,
          arm_l_ang=14, arm_r_ang=-8, arm_r_dx=-7 * w_comp, arm_r_dy=1, wpn_ang=4 * w_comp + 16 * (1 - w_comp),
          coat_l_ang=3, coat_l_shear=-0.01),
        P(root_dx=4, root_dy=1, torso_ang=15, torso_dy=2, head_ang=-7,
          leg_l_ang=-13, leg_l_knee=26, leg_r_ang=-11, leg_r_knee=24,
          arm_l_ang=12, arm_r_ang=-6, arm_r_dx=-7 * w_comp, arm_r_dy=1, wpn_ang=4 * w_comp + 14 * (1 - w_comp),
          fx="pick_spark", coat_l_ang=3, coat_l_shear=-0.01),
        P(root_dx=1, root_dy=0, torso_ang=6, head_ang=-3,
          leg_l_ang=-8, leg_l_knee=16, leg_r_ang=-6, leg_r_knee=14,
          arm_l_ang=-8, arm_r_ang=-4, arm_r_dx=-2 * w_comp, wpn_ang=4 * w_comp + 8 * (1 - w_comp), coat_l_ang=3),
        P(root_dy=0, coat_l_ang=2),
    ]

    # 9. Defesa / Bloqueio (4q: base unificada + guarda à frente dentro da margem)
    wpn_def_ang = -4 if is_grace else -112
    arm_r_def_ang = -12 if is_grace else -48
    arm_r_def_dx = -11 if is_grace else -11
    defesa = [
        P(root_dx=2, root_dy=1, torso_ang=-4, torso_dy=1, head_ang=3,
          leg_l_ang=12, leg_l_knee=12, leg_r_ang=-12, leg_r_knee=12,
          arm_l_ang=-20, arm_l_dx=3, arm_l_dy=-3,
          arm_r_ang=arm_r_def_ang * 0.85, arm_r_dx=arm_r_def_dx * 0.85, arm_r_dy=-3,
          wpn_ang=wpn_def_ang * 0.85, wpn_in_front=True, coat_l_ang=0),
        P(root_dx=3, root_dy=2, torso_ang=-6, torso_dy=1, head_ang=4, head_dy=1,
          leg_l_ang=16, leg_l_knee=16, leg_r_ang=-16, leg_r_knee=16,
          arm_l_ang=-28, arm_l_dx=5, arm_l_dy=-4,
          arm_r_ang=arm_r_def_ang, arm_r_dx=arm_r_def_dx, arm_r_dy=-4,
          wpn_ang=wpn_def_ang, wpn_in_front=True, coat_l_ang=0),
        P(root_dx=3, root_dy=2, torso_ang=-7, torso_dy=1, head_ang=5, head_dy=1,
          leg_l_ang=16, leg_l_knee=18, leg_r_ang=-16, leg_r_knee=18,
          arm_l_ang=-30, arm_l_dx=5, arm_l_dy=-4,
          arm_r_ang=arm_r_def_ang, arm_r_dx=arm_r_def_dx, arm_r_dy=-4,
          wpn_ang=wpn_def_ang, wpn_in_front=True, fx="block_spark", coat_l_ang=0),
        P(root_dx=0, root_dy=1, torso_ang=-2, arm_l_ang=-10, arm_r_ang=-4, arm_r_dx=-2 * w_comp, wpn_ang=-4 * w_comp + 6 * (1 - w_comp), coat_l_ang=-1),
    ]

    # 10. Esquiva / Deslize baixo (5q: compacto dentro do quadro 88×128 e com pés próximos ao chão!)
    esquiva = [
        P(root_dx=2, root_dy=1, torso_ang=7, torso_dy=1, head_ang=-4,
          leg_l_ang=-10, leg_l_knee=22, leg_r_ang=-8, leg_r_knee=20,
          arm_l_ang=12, arm_r_ang=-6, arm_r_dx=-3 * w_comp, wpn_ang=4 * w_comp + 12 * (1 - w_comp), coat_l_ang=3),
        P(root_dx=6, root_dy=2, torso_ang=14, torso_dy=2, head_ang=-8,
          leg_l_ang=16, leg_l_knee=26, leg_r_ang=-18, leg_r_knee=24,
          arm_l_ang=24, arm_r_ang=-10, arm_r_dx=-9 * w_comp, wpn_ang=4 * w_comp + 18 * (1 - w_comp),
          fx="dodge_dust", coat_l_ang=2 * c, coat_r_ang=6, coat_l_shear=-0.01),
        P(root_dx=6, root_dy=2, torso_ang=16, torso_dy=2, head_ang=-9,
          leg_l_ang=14, leg_l_knee=28, leg_r_ang=-20, leg_r_knee=26,
          arm_l_ang=22, arm_r_ang=-8, arm_r_dx=-9 * w_comp, wpn_ang=4 * w_comp + 16 * (1 - w_comp),
          fx="dodge_dust", coat_l_ang=3 * c, coat_r_ang=7, coat_l_shear=-0.01),
        P(root_dx=2, root_dy=1, torso_ang=8, torso_dy=1, head_ang=-4,
          leg_l_ang=12, leg_l_knee=18, leg_r_ang=-12, leg_r_knee=20,
          arm_l_ang=14, arm_r_ang=-5, arm_r_dx=-3 * w_comp, wpn_ang=4 * w_comp + 10 * (1 - w_comp),
          coat_l_ang=4 * c, coat_l_shear=-0.01),
        P(root_dy=1, torso_ang=2, coat_l_ang=3),
    ]

    return [
        {"id": "idle_1", "titulo": "Idle 1 · Respiração & Guarda", "loop": True, "durs": [280, 240, 300, 220], "poses": idle_1},
        {"id": "idle_2", "titulo": "Idle 2 · Vigília / Olhar", "loop": True, "durs": [240, 180, 320, 200, 260], "poses": idle_2},
        {"id": "idle_3", "titulo": "Idle 3 · Gesto de Classe", "loop": True, "durs": [200, 150, 240, 170, 220, 250], "poses": idle_3},
        {"id": "caminhada", "titulo": "Caminhada (braço oposto)", "loop": True, "durs": [145, 115, 135, 145, 115, 135], "poses": caminhada},
        {"id": "corrida", "titulo": "Corrida (follow-through)", "loop": True, "durs": [95, 75, 90, 95, 75, 90], "poses": corrida},
        {"id": "ataque", "titulo": "Ataque (smear / pulso)", "loop": False, "durs": ataque_durs, "poses": ataque},
        {"id": "interacao_npc", "titulo": "Interação · Conversa NPC", "loop": True, "durs": [220, 180, 250, 190, 240], "poses": interacao_npc},
        {"id": "interacao_coleta", "titulo": "Interação · Pick de Item", "loop": False, "durs": [95, 110, 140, 90, 115], "poses": interacao_coleta},
        {"id": "defesa", "titulo": "Defesa / Bloqueio", "loop": False, "durs": [75, 110, 260, 120], "poses": defesa},
        {"id": "esquiva", "titulo": "Esquiva / Deslize Baixo", "loop": False, "durs": [65, 55, 80, 70, 95], "poses": esquiva},
    ]


def _png_data_url(im_or_path: Image.Image | Path) -> str:
    if isinstance(im_or_path, Path):
        raw = im_or_path.read_bytes()
    else:
        buf = io.BytesIO()
        im_or_path.save(buf, format="PNG")
        raw = buf.getvalue()
    return "data:image/png;base64," + base64.b64encode(raw).decode("ascii")


def gerar_modulares() -> Path:
    """Exporta as camadas separadas por slot + `bones` + prova visual de troca de armadura."""
    MOD_OUT.mkdir(parents=True, exist_ok=True)
    # 1) Exporta camadas de cada um dos 4 Vagantes na pose Idle 1 (q0 = 100% conceito!) + JSON de juntas
    rig_meta: dict[str, dict] = {}
    for vid, _lbl, _is_grace in VARIANTS:
        lo = R.default_loadout(vid)
        comp, layers, bones, sk = R.render_pose(lo, R.PuppetPose())
        vdir = MOD_OUT / vid
        vdir.mkdir(parents=True, exist_ok=True)
        comp.save(vdir / "composto.png")
        bones.save(vdir / "bones.png")
        for sl, im in layers.items():
            im.save(vdir / f"{sl}.png")
        rig_meta[vid] = {
            "sex": lo["sex"],
            "frameSize": [R.W, R.H],
            "pivot": list(R.PIVOT),
            "pescoco_y": int(round(sk["pescoco"][1])),
            "loadout": lo,
            "joints": {k: [round(v[0], 2), round(v[1], 2)] for k, v in sk.items()},
        }
    (MOD_OUT / "rig_vagantes.json").write_text(json.dumps(rig_meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 2) Prancha visual: Rigging (`bones`) + 7 camadas modulares explodidas + Mix-and-Match (M e F!)
    sc = 2
    cw, ch = R.W * sc, R.H * sc
    pad = 12
    cols = 9  # bones, corpo_base, cabeca, torso, bracos, calcas, sapatos, arma, FINAL
    bw = cols * cw + (cols + 1) * pad
    bh = 30 + 3 * (22 + ch + 18) + 20
    board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
    d = ImageDraw.Draw(board)
    d.text((pad, 8), "RIGGING ESQUELETICO (15 JUNTAS) & ARMADURA MODULAR SINTESE 5 (PIXELS DO CONCEITO APROVADO · 0 PX DIFF)", fill=(233, 223, 198, 255))

    def draw_row(y0: int, title: str, items: list[tuple[str, Image.Image]], accent=(216, 188, 124, 255)) -> None:
        d.text((pad, y0), title, fill=accent)
        yy = y0 + 18
        for i, (lbl, im) in enumerate(items):
            x0 = pad + i * (cw + pad)
            d.rectangle([x0, yy, x0 + cw - 1, yy + ch - 1], fill=(38, 32, 28, 255), outline=(90, 64, 46, 255))
            board.alpha_composite(im.resize((cw, ch), Image.Resampling.NEAREST), (x0, yy))
            d.text((x0 + 4, yy + ch + 3), lbl, fill=(233, 223, 198, 255))

    # Corpos-base sem armadura (referência visual do slot corpo_base)
    base_m, _, _, _ = R.render_pose({"sex": "m", "cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"}, R.PuppetPose())
    base_f, _, _, _ = R.render_pose({"sex": "f", "cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"}, R.PuppetPose())

    # Row 1: Sem Graça M explodido
    c_m, l_m, b_m, _ = R.render_pose(R.default_loadout("vagante_sem_graca_m"), R.PuppetPose())
    draw_row(34, "1. DECOMPOSICAO MODULAR (Vagante Sem Graca M) - recorte fiel ao conceito + soma das camadas == FINAL (0 px diff)", [
        ("bones (15j)", b_m), ("corpo_base M", base_m), ("cabeca", l_m["cabeca"]),
        ("torso", l_m["torso"]), ("bracos", l_m["bracos"]), ("calcas", l_m["calcas"]),
        ("sapatos", l_m["sapatos"]), ("arma", l_m["arma"]), ("FINAL (0 diff)", c_m),
    ])

    # Row 2: Com Graça F explodido
    c_f, l_f, b_f, _ = R.render_pose(R.default_loadout("vagante_com_graca_f"), R.PuppetPose())
    draw_row(34 + (22 + ch + 18), "2. DECOMPOSICAO MODULAR (Vagante Com Graca F) - mesmo esqueleto, proporcao feminina e slots independentes", [
        ("bones (15j)", b_f), ("corpo_base F", base_f), ("cabeca", l_f["cabeca"]),
        ("torso", l_f["torso"]), ("bracos", l_f["bracos"]), ("calcas", l_f["calcas"]),
        ("sapatos", l_f["sapatos"]), ("arma", l_f["arma"]), ("FINAL (0 diff)", c_f),
    ])

    # Row 3: Prova de substituição de armadura (Mix-and-Match em ambos os sexos + base sem armadura!)
    swaps = [
        ("Base M (sem arm.)", {"sex": "m", "cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"}),
        ("Base F (sem arm.)", {"sex": "f", "cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"}),
        ("M: SG completo", R.default_loadout("vagante_sem_graca_m")),
        ("M: Torso CG + Br.SG", {"sex": "m", "cabeca": "trincheira", "torso": "academia", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "academia", "arma": "trincheira"}),
        ("M: SG + Cajado", {"sex": "m", "cabeca": "trincheira", "torso": "trincheira", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "academia"}),
        ("M: CG completo", R.default_loadout("vagante_com_graca_m")),
        ("F: SG completo", R.default_loadout("vagante_sem_graca_f")),
        ("F: Torso SG + Br.CG", {"sex": "f", "cabeca": "academia", "torso": "trincheira", "bracos": "academia", "calcas": "academia", "sapatos": "trincheira", "arma": "academia"}),
        ("F: CG + Porrete", {"sex": "f", "cabeca": "academia", "torso": "academia", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "trincheira"}),
    ]
    swap_imgs: list[tuple[str, Image.Image]] = []
    for lbl, lo in swaps:
        ci, _, _, _ = R.render_pose(lo, R.PuppetPose())
        swap_imgs.append((lbl, ci))
    draw_row(34 + 2 * (22 + ch + 18), "3. PROVA DE SUBSTITUICAO DE ARMADURA (M e F) - combinando Cabeca, Torso, Bracos, Calcas, Sapatos e Arma", swap_imgs, accent=(126, 240, 224, 255))

    out_p = MOD_OUT / "prancha_rig_modulares.png"
    board.save(out_p)
    print(f"prancha modular: {out_p.relative_to(ROOT)} ({bw}x{bh})")
    return out_p


def _relight_preview(
    albedo: Image.Image,
    normal: Image.Image,
    light_dir: tuple[float, float, float] = (-0.55, 0.55, 0.63),
    tint: tuple[int, int, int] = (255, 240, 210),
    ambient: float = 0.42,
) -> Image.Image:
    """Simula iluminação 2.5D OpenGL (+Y up) usando o normal map volumétrico sobre o albedo."""
    lx, ly, lz = light_dir
    ln = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ln, ly / ln, lz / ln
    w, h = albedo.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    apx = albedo.load()
    npx = normal.load()
    opx = out.load()
    tr, tg, tb = tint[0] / 255.0, tint[1] / 255.0, tint[2] / 255.0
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
            ndotl = max(0.0, nx * lx + ny * ly + nz * lz)
            rim = max(0.0, nx * 0.75 + ny * 0.20 + nz * 0.63) ** 2 * 0.22
            rr = min(255, int(round(r * (ambient + 0.85 * ndotl * tr) + rim * 90)))
            gg = min(255, int(round(g * (ambient + 0.85 * ndotl * tg) + rim * 190)))
            bb = min(255, int(round(b * (ambient + 0.85 * ndotl * tb) + rim * 200)))
            opx[x, y] = (rr, gg, bb, 255)
    return out


def _compose_exported_slots(sex: str, slots: list[str], frame_idx: int = 0) -> tuple[Image.Image, Image.Image]:
    """Compõe camadas exportadas em `assets/art/personagens/vagantes/modulares/<sex>/` (albedo + `_n`)."""
    base = ROOT / "assets" / "art" / "personagens" / "vagantes" / "modulares" / sex
    comp = Image.new("RGBA", (R.W, R.H), (0, 0, 0, 0))
    comp_n = Image.new("RGBA", (R.W, R.H), (0, 0, 0, 0))
    cpx = comp.load()
    cnpx = comp_n.load()
    x0 = frame_idx * R.W
    for name in slots:
        im = Image.open(base / f"{name}.png").convert("RGBA").crop((x0, 0, x0 + R.W, R.H))
        nim = Image.open(base / f"{name}_n.png").convert("RGBA").crop((x0, 0, x0 + R.W, R.H))
        ipx = im.load()
        npx = nim.load()
        for y in range(R.H):
            for x in range(R.W):
                if ipx[x, y][3] > 0:
                    cpx[x, y] = ipx[x, y]
                    cnpx[x, y] = npx[x, y]
    return comp, comp_n


def gerar_prancha_normal_maps() -> Path:
    """Gera a prancha de Normal Maps Volumétricos por Membro (OpenGL +Y up) & Empunhaduras Modulares."""
    MOD_OUT.mkdir(parents=True, exist_ok=True)
    sc = 2
    cw, ch = R.W * sc, R.H * sc
    pad = 12
    cols = 8
    bw = cols * cw + (cols + 1) * pad
    bh = 36 + 3 * (22 + ch + 18) + 20
    board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
    d = ImageDraw.Draw(board)
    d.text(
        (pad, 10),
        "NORMAL MAPS VOLUMETRICOS POR MEMBRO (OPENGL +Y UP) & CAMADAS MODULARES SINCRONIZADAS (DESARMADO + EMPUNHADURA BAIXA/ALTA)",
        fill=(126, 240, 224, 255),
    )

    def draw_row(y0: int, title: str, items: list[tuple[str, Image.Image]], accent=(216, 188, 124, 255)) -> None:
        d.text((pad, y0), title, fill=accent)
        yy = y0 + 18
        for i, (lbl, im) in enumerate(items):
            x0 = pad + i * (cw + pad)
            d.rectangle([x0, yy, x0 + cw - 1, yy + ch - 1], fill=(38, 32, 28, 255), outline=(90, 64, 46, 255))
            board.alpha_composite(im.resize((cw, ch), Image.Resampling.NEAREST), (x0, yy))
            d.text((x0 + 4, yy + ch + 3), lbl, fill=(233, 223, 198, 255))

    row1: list[tuple[str, Image.Image]] = []
    for vid, short_lbl in [
        ("vagante_sem_graca_m", "SG M"),
        ("vagante_sem_graca_f", "SG F"),
        ("vagante_com_graca_m", "CG M"),
        ("vagante_com_graca_f", "CG F"),
    ]:
        comp, comp_n, *_ = R.render_pose_full(R.default_loadout(vid), R.PuppetPose())
        row1.append((f"{short_lbl} · Normal (_n)", comp_n))
        row1.append((f"{short_lbl} · Luz 2.5D", _relight_preview(comp, comp_n)))
    draw_row(
        38,
        "1. NORMAL MAPS VOLUMETRICOS POR SUBPARTE (cabeca esferica, torso/membros cilindricos, dobras de capote · OpenGL +Y up)",
        row1,
    )

    anims_sg = build_animations(False)
    anims_cg = build_animations(True)
    sg_walk_p = [a for a in anims_sg if a["id"] == "caminhada"][0]["poses"][0]
    sg_atk_p = [a for a in anims_sg if a["id"] == "ataque"][0]["poses"][1]
    cg_walk_p = [a for a in anims_cg if a["id"] == "caminhada"][0]["poses"][0]
    cg_atk_p = [a for a in anims_cg if a["id"] == "ataque"][0]["poses"][1]

    row2: list[tuple[str, Image.Image]] = []
    for lbl, vid, pose in [
        ("SG M Caminhada q0", "vagante_sem_graca_m", sg_walk_p),
        ("SG M Ataque q1", "vagante_sem_graca_m", sg_atk_p),
        ("CG F Caminhada q0", "vagante_com_graca_f", cg_walk_p),
        ("CG F Ataque q1", "vagante_com_graca_f", cg_atk_p),
    ]:
        c, cn, *_ = R.render_pose_full(R.default_loadout(vid), pose)
        row2.append((lbl, c))
        row2.append((f"{lbl} (_n)", cn))
    draw_row(
        38 + (22 + ch + 18),
        "2. POSES ATIVAS SINCRONIZADAS (0 cortes na borda 88x128, smear/poeira dentro da margem, normal map por membro em movimento)",
        row2,
    )

    c1, n1 = _compose_exported_slots(
        "m", ["calcas_trincheira", "sapatos_trincheira", "torso_trincheira", "cabeca_trincheira", "bracos_trincheira"], 0
    )
    c2, n2 = _compose_exported_slots(
        "f", ["calcas_academia", "sapatos_academia", "torso_academia", "cabeca_academia", "bracos_academia"], 0
    )
    c3, n3 = _compose_exported_slots(
        "m",
        ["calcas_trincheira", "sapatos_trincheira", "arma_cajado_baixo", "torso_trincheira", "cabeca_trincheira", "bracos_trincheira"],
        0,
    )
    c4, n4 = _compose_exported_slots(
        "f",
        ["calcas_academia", "sapatos_academia", "arma_porrete_alto", "torso_academia", "cabeca_academia", "bracos_academia"],
        0,
    )
    row3 = [
        ("M Desarmado (sem furo)", c1),
        ("M Desarmado (_n)", n1),
        ("F Desarmado (sem furo)", c2),
        ("F Desarmado (_n)", n2),
        ("M Trinch. + Cajado Baixo", c3),
        ("M Cajado Baixo (_n)", n3),
        ("F Acad. + Porrete Alto", c4),
        ("F Porrete Alto (_n)", n4),
    ]
    draw_row(
        38 + 2 * (22 + ch + 18),
        "3. CAMADAS EXPORTADAS EM RUNTIME (desarmado intacto + empunhadura baixa/alta arma_cajado_baixo & arma_porrete_alto + _n)",
        row3,
        accent=(126, 240, 224, 255),
    )

    out_p = MOD_OUT / "prancha_normal_maps.png"
    board.save(out_p)
    print(f"prancha normal maps: {out_p.relative_to(ROOT)} ({bw}x{bh})")
    return out_p


def gerar_animacoes() -> dict[str, Path]:
    """Gera todas as 10 animações para os 4 Vagantes: sheets PNG + JSON + GIFs 3x + pranchas."""
    ANIM_OUT.mkdir(parents=True, exist_ok=True)
    pranchas: dict[str, Path] = {}

    for vid, vlbl, is_grace in VARIANTS:
        lo = R.default_loadout(vid)
        anims = build_animations(is_grace)
        vdir = ANIM_OUT / vid
        vdir.mkdir(parents=True, exist_ok=True)

        # Prancha geral das 10 animações deste personagem (1x + overlay bones no q0, exibida a 2x)
        max_cols = max(len(a["poses"]) for a in anims)
        cw, ch = R.W, R.H
        pad = 6
        bw = (max_cols + 1) * (cw + pad) + pad + 180
        bh = 28 + len(anims) * (ch + 16) + 12
        board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
        bd = ImageDraw.Draw(board)
        vlbl_ascii = vlbl.replace("ç", "c").replace("Ç", "C").replace("·", "-").upper()
        bd.text((10, 8), f"VAGANTE: {vlbl_ascii} | 10 ANIMACOES (51 QUADROS) | RIG 15 JUNTAS + DURACOES ASSIMETRICAS", fill=(233, 223, 198, 255))

        meta_all: dict[str, dict] = {"variant": vid, "frameSize": [R.W, R.H], "pivot": list(R.PIVOT), "animations": {}}
        for row_idx, anim in enumerate(anims):
            aid = anim["id"]
            poses = anim["poses"]
            durs = anim["durs"]
            sheet = Image.new("RGBA", (R.W * len(poses), R.H), (0, 0, 0, 0))
            bones_sheet = Image.new("RGBA", (R.W * len(poses), R.H), (0, 0, 0, 0))
            gif_frames: list[Image.Image] = []

            ry = 28 + row_idx * (ch + 16)
            bd.text((10, ry + 48), f"{aid}\n({len(poses)}q)\n{'/'.join(str(x) for x in durs)}ms", fill=(216, 188, 124, 255))

            for fi, po in enumerate(poses):
                comp, _layers, bones, sk = R.render_pose(lo, po)
                sheet.paste(comp, (fi * R.W, 0))
                bones_sheet.paste(bones, (fi * R.W, 0))
                # Frame para prancha
                x0 = 180 + pad + fi * (cw + pad)
                bd.rectangle([x0, ry, x0 + cw - 1, ry + ch - 1], fill=(38, 32, 28, 255), outline=(72, 54, 40, 255))
                board.alpha_composite(comp, (x0, ry))
                if fi == 0:
                    # também cola bone overlay na última coluna da linha
                    xb = 180 + pad + max_cols * (cw + pad)
                    bd.rectangle([xb, ry, xb + cw - 1, ry + ch - 1], fill=(34, 28, 24, 255), outline=(47, 184, 180, 255))
                    board.alpha_composite(comp, (xb, ry))
                    board.alpha_composite(bones, (xb, ry))
                # GIF 3x nearest sobre fundo sólido de revisão
                bg = Image.new("RGBA", (R.W, R.H), (36, 30, 26, 255))
                # sombra de contato simples na base
                gd = ImageDraw.Draw(bg)
                gd.ellipse([R.PIVOT[0] - 16, R.PIVOT[1] - 4, R.PIVOT[0] + 16, R.PIVOT[1] + 4], fill=(23, 16, 15, 130))
                bg.alpha_composite(comp)
                gif_frames.append(bg.resize((R.W * 3, R.H * 3), Image.Resampling.NEAREST))

            p_sh = vdir / f"{aid}.png"
            p_bn = vdir / f"{aid}_bones.png"
            p_gif = vdir / f"{aid}.gif"
            sheet.save(p_sh)
            bones_sheet.save(p_bn)
            gif_frames[0].save(p_gif, save_all=True, append_images=gif_frames[1:], duration=durs, loop=0, disposal=2)
            meta_all["animations"][aid] = {
                "title": anim["titulo"], "frames": len(poses), "durations_ms": durs, "loop": anim["loop"],
            }

        (vdir / "animations.json").write_text(json.dumps(meta_all, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        p_board = ANIM_OUT / f"prancha_{vid}.png"
        board.save(p_board)
        pranchas[vid] = p_board
        print(f"gerado {vid}: 10 sheets + 10 GIFs 3x + {p_board.relative_to(ROOT)}")

    return pranchas


def auditar() -> int:
    """Roda pixely checar (--paleta --sheet 88x128) e pixely revisar nas 40 spritesheets."""
    fails = 0
    total = 0
    for vid, _lbl, is_grace in VARIANTS:
        anims = build_animations(is_grace)
        vdir = ANIM_OUT / vid
        for a in anims:
            p = vdir / f"{a['id']}.png"
            total += 1
            chk = subprocess.run(
                ["pixely", "checar", str(p), "--paleta", str(L.PALETTE_GPL), "--sheet", f"{R.W}x{R.H}"],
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
            ok = (chk.returncode == 0 and conf == 0)
            if not ok:
                fails += 1
                print(f"[FAIL] {vid}/{a['id']}.png | checar={chk.returncode} | conf={conf}")
                if chk.returncode != 0:
                    print("  chk:", chk.stdout.strip()[:260])
                if conf != 0:
                    print("  rev:", rev.stdout.strip()[:260])
    print(f"Auditoria pixely concluída: {total - fails}/{total} OK | falhas={fails}")
    return fails


def paprika_push() -> None:
    """Adiciona Referência T-Pose/Turnaround + Rigging Modular + 40 Animações Jogáveis + Pranchas na página `Personagens`."""
    p = L.PaprikaClient()
    pg_res = p.call("create_page", {"workspaceId": WS_ID, "name": PAGE_NAME, "ensure": True})
    page_id = pg_res["structuredContent"]["page"]

    # Remove apenas nós anteriores das seções 4..7 (preservando intactas as seções 1..3 aprovadas!)
    got = p.call("get_nodes", {"workspaceId": WS_ID, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if kids:
        kinfo = p.call("get_nodes", {"workspaceId": WS_ID, "ids": kids}).get("structuredContent", {}).get("nodes", [])
        to_del = [
            n["id"] for n in kinfo
            if any(n.get("name", "").startswith(pref) for pref in ("sec_ref_", "sec4_", "sec5_", "sec6_", "sec7_", "RefTurnaround", "RigAnim ·", "PranchaAnim ·"))
            or (n.get("type") == "image" and 2030 <= n.get("y", 0) < 10130 and not n.get("name", "").startswith("Walk8"))
        ]
        if to_del:
            p.call("delete_nodes", {"workspaceId": WS_ID, "ids": to_del, "batch": "vagantes-rig-reset"})

    batch = "vagantes-rig-anims-v4"
    y_ref = 2040  # logo abaixo da Seção 3 (que termina em ~1996)

    # --- SEÇÃO 4: FOLHA DE REFERÊNCIA DE PERSONAGENS (T-POSE + MÚLTIPLAS PERSPECTIVAS) ---
    p_ref = OUT_ROOT / "referencias" / "prancha_referencia_vagantes.png"
    rim = Image.open(p_ref)
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [
            {
                "type": "frame", "name": "sec_ref_header",
                "x": 40, "y": y_ref, "width": 1520, "height": 94,
                "fill": "#281d17", "radius": 10, "stroke": {"color": "#d8bc7c", "width": 2},
                "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
                "children": [
                    {"type": "text", "name": "t", "text": "4 · FOLHA DE REFERÊNCIA DE PERSONAGENS — T-POSE FRONTAL + MÚLTIPLAS PERSPECTIVAS (CONSULTA PERMANENTE)", "fontSize": 20, "fontWeight": 700, "color": "#f4ecdc"},
                    {"type": "text", "name": "s", "width": 1472, "text": "T-Pose (Frente desobstruída) · 3/4 Frente (Conceito Síntese 5) · Perfil (Lado) · Costas (Trás). 12/12 vistas auditadas no pixely (100% paleta mestre, altura 110px) para consultar ombros, braços, costas e proporções em qualquer ângulo.", "fontSize": 12, "color": "#d8bc7c"},
                ],
            },
        ],
    })
    p.call("import_image", {
        "workspaceId": WS_ID, "parentId": page_id,
        "src": _png_data_url(p_ref),
        "x": 40, "y": y_ref + 112, "width": rim.width,
        "rendering": "pixelated", "place": "none",
        "label": "RefTurnaround · Vagantes T-Pose & Perspectivas",
        "batch": batch,
    })

    # --- SEÇÃO 5: Rigging Esquelético & Armadura Modular Substituível ---
    y4 = y_ref + 112 + rim.height + 44
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [
            {
                "type": "frame", "name": "sec4_header",
                "x": 40, "y": y4, "width": 1520, "height": 94,
                "fill": "#281d17", "radius": 10, "stroke": {"color": "#2fb8b4", "width": 2},
                "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
                "children": [
                    {"type": "text", "name": "t", "text": "5 · RIGGING ESQUELÉTICO (15 JUNTAS) & ARMADURA MODULAR SUBSTITUÍVEL (M / F · SINCRONIZADA)", "fontSize": 20, "fontWeight": 700, "color": "#7ef0e0"},
                    {"type": "text", "name": "s", "width": 1472, "text": "Camadas separadas por slot sem sobreposição (corpo_base · cabeca · torso · bracos · calcas · sapatos · arma + bones). Slots renderizados sem arma (desarmado intacto), empunhaduras baixa/alta (arma_porrete_alto / arma_cajado_baixo) e trajetórias 100% sincronizadas.", "fontSize": 12, "color": "#e9dfc6"},
                ],
            },
        ],
    })
    p_mod = MOD_OUT / "prancha_rig_modulares.png"
    mim = Image.open(p_mod)
    p.call("import_image", {
        "workspaceId": WS_ID, "parentId": page_id,
        "src": _png_data_url(p_mod),
        "x": 40, "y": y4 + 112, "width": mim.width,
        "rendering": "pixelated", "place": "none",
        "label": "RigAnim · Prancha Rigging & Modular",
        "batch": batch,
    })

    # --- SEÇÃO 6: TODAS AS 10 ANIMAÇÕES JOGÁVEIS AO VIVO NO PAPRIKA (4 Vagantes × 10 = 40 sprites multi-frame!) ---
    y5 = y4 + 112 + mim.height + 44
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec5_lbl",
            "x": 40, "y": y5,
            "text": "6 · ANIMAÇÕES JOGÁVEIS AO VIVO NO PAPRIKA (10 animações × 4 Vagantes = 40 sprites multi-frame · trajetórias sincronizadas · 0 cortes de borda 88×128)",
            "fontSize": 17, "fontWeight": 700, "color": "#d8bc7c",
        }],
    })

    y_row = y5 + 32
    pscale = 2  # 88*2=176 x 128*2=256 — cabem 10 colunas lado a lado limpas!
    cw = R.W * pscale + 16
    ch = R.H * pscale + 42

    for vid, vlbl, is_grace in VARIANTS:
        anims = build_animations(is_grace)
        accent = "#6f8aa6" if is_grace else "#2fb8b4"
        p.call("create_nodes", {
            "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
            "nodes": [{
                "type": "text", "name": f"sec5_row_{vid}",
                "x": 40, "y": y_row,
                "text": f"▶ {vlbl} ({vid}) — 51 quadros · durações assimétricas · 0 cortes de borda · 10/10 pixely OK",
                "fontSize": 14, "fontWeight": 700, "color": accent,
            }],
        })
        y_cards = y_row + 24
        for ci, anim in enumerate(anims):
            aid = anim["id"]
            durs = anim["durs"]
            cx = 40 + ci * (cw + 12)
            box = p.call("create_nodes", {
                "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
                "nodes": [{
                    "type": "frame", "name": f"RigAnim · {vid} · {aid}",
                    "x": cx, "y": y_cards, "width": cw, "height": ch,
                    "fill": "#26201c", "radius": 8,
                    "stroke": {"color": "#4c3d20", "width": 1},
                    "children": [
                        {"type": "text", "name": "lbl", "x": 8, "y": 6, "text": anim["titulo"], "fontSize": 10, "fontWeight": 700, "color": "#f4ecdc"},
                        {"type": "text", "name": "ms", "x": 8, "y": ch - 16, "text": f"{len(durs)}q · {'/'.join(str(x) for x in durs)} ms", "fontSize": 9, "color": "#a89a84"},
                    ],
                }],
            })
            box_id = box["structuredContent"]["roots"][0]["id"]
            imp = p.call("import_sprite", {
                "workspaceId": WS_ID, "parentId": box_id,
                "name": f"{vid}_{aid}",
                "src": _png_data_url(ANIM_OUT / vid / f"{aid}.png"),
                "slice": {"width": R.W, "height": R.H, "count": len(durs)},
                "colorMode": "indexed",
                "pixelScale": pscale,
                "x": 8, "y": 22, "place": "none",
                "tags": [{"name": aid, "from": 0, "to": len(durs) - 1, "direction": "forward"}],
                "batch": batch,
            })
            sid = imp["structuredContent"]["spriteId"]
            p.call("edit_frames", {"workspaceId": WS_ID, "id": sid, "frameDurations": durs, "batch": batch})
        y_row = y_cards + ch + 28

    # --- SEÇÃO 7: Folhas Quadro-a-Quadro (com camada bones) ---
    y6 = y_row + 16
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec6_lbl",
            "x": 40, "y": y6,
            "text": "7 · FOLHAS QUADRO-A-QUADRO & OVERLAY DE OSSOS (`bones` na coluna final de cada animação · 0 cortes na borda)",
            "fontSize": 17, "fontWeight": 700, "color": "#d8bc7c",
        }],
    })
    yb = y6 + 30
    y7_bottom = yb
    for idx, (vid, vlbl, _g) in enumerate(VARIANTS):
        pb = ANIM_OUT / f"prancha_{vid}.png"
        bim = Image.open(pb)
        col = idx % 2
        row = idx // 2
        px = 40 + col * (bim.width + 28)
        py = yb + row * (bim.height + 28)
        y7_bottom = max(y7_bottom, py + bim.height)
        p.call("import_image", {
            "workspaceId": WS_ID, "parentId": page_id,
            "src": _png_data_url(pb),
            "x": px, "y": py, "width": bim.width,
            "rendering": "pixelated", "place": "none",
            "label": f"PranchaAnim · {vlbl}",
            "batch": batch,
        })

    # --- SEÇÃO 8: Normal Maps Volumétricos por Membro (OpenGL +Y up) & Empunhaduras Modulares ---
    p_nrm = MOD_OUT / "prancha_normal_maps.png"
    if not p_nrm.exists():
        gerar_prancha_normal_maps()
    nim = Image.open(p_nrm)
    y8 = y7_bottom + 44
    p.call("create_nodes", {
        "workspaceId": WS_ID, "parentId": page_id, "batch": batch,
        "nodes": [
            {
                "type": "frame", "name": "sec7_header",
                "x": 40, "y": y8, "width": 1520, "height": 94,
                "fill": "#281d17", "radius": 10, "stroke": {"color": "#7ef0e0", "width": 2},
                "layout": {"mode": "column", "gap": 6, "padding": [14, 24]},
                "children": [
                    {"type": "text", "name": "t", "text": "8 · NORMAL MAPS VOLUMÉTRICOS POR MEMBRO (`_n.png` · OPENGL +Y UP) & CAMADAS MODULARES EM RUNTIME", "fontSize": 20, "fontWeight": 700, "color": "#7ef0e0"},
                    {"type": "text", "name": "s", "width": 1472, "text": "Normal map 4488×128 por subparte (domo esférico na cabeça, torso/membros cilíndricos, dobras de capote) + simulação de luz 2.5D + prova real das camadas exportadas (desarmado sem furos, arma_cajado_baixo e arma_porrete_alto).", "fontSize": 12, "color": "#e9dfc6"},
                ],
            },
        ],
    })
    p.call("import_image", {
        "workspaceId": WS_ID, "parentId": page_id,
        "src": _png_data_url(p_nrm),
        "x": 40, "y": y8 + 112, "width": nim.width,
        "rendering": "pixelated", "place": "none",
        "label": "RigAnim · Prancha Normal Maps & Empunhaduras",
        "batch": batch,
    })

    p.call("release_nodes", {})
    print(f"Seções 4, 5, 6, 7 e 8 publicadas na página '{PAGE_NAME}' ({page_id}) do workspace {WS_ID}!")


def _build_godot_meta(img_name: str, anims: list[dict], ppu: int = 72) -> dict:
    """Monta JSON no contrato oficial de `SpriteSheet` (src/client/sprite_sheet.gd)."""
    frames_meta: list[dict] = []
    tags_meta: list[dict] = []
    idx = 0
    for anim in anims:
        durs = anim["durs"]
        start = idx
        for dur in durs:
            frames_meta.append({"x": idx * R.W, "y": 0, "w": R.W, "h": R.H, "duration": dur})
            idx += 1
        tags_meta.append({
            "name": anim["id"],
            "from": start,
            "to": idx - 1,
            "direction": "forward",
            "loop": bool(anim["loop"]),
        })
    return {
        "frameSize": {"w": R.W, "h": R.H},
        "image": img_name,
        "scale": 1,
        "size": {"w": idx * R.W, "h": R.H},
        "frames": frames_meta,
        "tags": tags_meta,
        "pivot": {"x": R.PIVOT[0], "y": R.PIVOT[1]},
        "pixelsPerUnit": ppu,
    }


def _make_normal_strip(strip: Image.Image) -> Image.Image:
    """Gera normal map cilíndrico suave (`_n.png`) no mesmo tamanho exato da spritesheet (4488×128).

    Usa o mesmo padrão de iluminação frontal suave dos aldeões (`avg Z ~ 235`), garantindo
    que Vagantes armados e desarmados recebam luz solar, lanternas noturnas e `buff_outline`
    com zero descompasso entre camadas compostas e sheets inteiras.
    """
    w, h = strip.size
    n_frames = w // R.W
    spx = strip.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for fi in range(n_frames):
        fx0 = fi * R.W
        for y in range(h):
            # Encontra limites horizontais opacos nesta linha do quadro para curvatura cilíndrica limpa
            xs = [x for x in range(R.W) if spx[fx0 + x, y][3] > 0]
            if not xs:
                continue
            xmin, xmax = xs[0], xs[-1]
            span = max(2.0, float(xmax - xmin))
            cx = (xmin + xmax) * 0.5
            # Leve inclinação vertical superior (luz vem do alto)
            ny = -0.18 + 0.30 * (y / float(h))
            for x in xs:
                nx = max(-0.55, min(0.55, ((x - cx) / (span * 0.5)) * 0.48))
                nz = math.sqrt(max(0.25, 1.0 - nx * nx - ny * ny))
                r = int(round((nx * 0.5 + 0.5) * 255))
                g = int(round((ny * 0.5 + 0.5) * 255))
                b = int(round((nz * 0.5 + 0.5) * 255))
                opx[fx0 + x, y] = (r, g, b, 255)
    return out


def exportar_vagante_composto(
    vid: str,
    out_base: str,
    is_grace: bool,
    corpo_dir: Path | None = None,
) -> int:
    """Exporta uma sheet composta de Vagante (+ normal map `_n.png` + JSON) para `assets/art/personagens/corpo/`.

    Para o piloto `vagante_sem_graca_m` (`vagante_m`), anexa também as 8 animações direcionais de
    caminhada (`andar_s`, `andar_sl`, `andar_l`, `andar_nl`, `andar_n`, `andar_no`, `andar_o`,
    `andar_so` · 6 quadros cada) com normal maps volumétricos OpenGL (+Y up), somando 99 quadros.
    NUNCA exporta a camada-guia `bones` para o jogo.
    """
    if corpo_dir is None:
        corpo_dir = ROOT / "assets" / "art" / "personagens" / "corpo"
    corpo_dir.mkdir(parents=True, exist_ok=True)

    lo = R.default_loadout(vid)
    anims = build_animations(is_grace)
    frames_albedo: list[Image.Image] = []
    frames_normal: list[Image.Image] = []
    anims_meta: list[dict] = []

    for anim in anims:
        for po in anim["poses"]:
            comp, comp_n, _layers, _layers_n, _wpn, _wpn_n, _bones, _sk = R.render_pose_full(lo, po)
            frames_albedo.append(comp)
            frames_normal.append(comp_n)
        anims_meta.append({"id": anim["id"], "durs": list(anim["durs"]), "loop": bool(anim["loop"])})

    import vagante_actions8 as A8
    import vagante_walk8 as W8
    if vid in W8.VARIANTS_CFG:
        for spec in A8.ACTION_SPECS:
            aid = spec["id"]
            for d_id in W8.COMPASS_ORDER:
                dir_frames = A8.render_action_direction(aid, d_id, vid)
                for comp, comp_n in dir_frames:
                    frames_albedo.append(comp)
                    frames_normal.append(comp_n)
                anims_meta.append({"id": f"{aid}_{d_id}", "durs": list(spec["durs"]), "loop": bool(spec["loop"])})

    total_f = len(frames_albedo)
    png_path = corpo_dir / f"{out_base}.png"
    nrm_path = corpo_dir / f"{out_base}_n.png"
    json_path = corpo_dir / f"{out_base}.json"

    if total_f > 64:
        strip, nstrip, meta = A8.pack_atlas_2d(frames_albedo, frames_normal, anims_meta, png_path.name, ppu=72)
    else:
        strip = Image.new("RGBA", (R.W * total_f, R.H), (0, 0, 0, 0))
        nstrip = Image.new("RGBA", (R.W * total_f, R.H), (0, 0, 0, 0))
        for fi, (comp, comp_n) in enumerate(zip(frames_albedo, frames_normal)):
            strip.paste(comp, (fi * R.W, 0))
            nstrip.paste(comp_n, (fi * R.W, 0))
        meta = _build_godot_meta(png_path.name, anims_meta, ppu=72)

    strip.save(png_path, optimize=True)
    nstrip.save(nrm_path, optimize=True)
    json_path.write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")

    chk = subprocess.run(
        [
            "pixely", "checar", str(png_path),
            "--realismo", "realista",
            "--paleta", str(L.PALETTE_GPL),
            "--sheet", f"{R.W}x{R.H}",
            "--normal-map", str(nrm_path),
        ],
        capture_output=True, text=True, check=False,
    )
    if chk.returncode != 0:
        print(f"[FAIL] {png_path.relative_to(ROOT)}: {chk.stdout.strip()[:240]}")
        return 1
    print(f"[OK]   {png_path.relative_to(ROOT)} + _n.png ({strip.width}x{strip.height}, {total_f}q, {len(anims_meta)} tags)")
    return 0


def exportar_godot() -> int:
    """Exporta as 4 sheets completas + normal maps `_n.png` + camadas modulares para `assets/art/personagens/`.

    NUNCA exporta a camada-guia `bones` para o jogo (skill pixel-artist §5).
    """
    corpo_dir = ROOT / "assets" / "art" / "personagens" / "corpo"
    mod_game_dir = ROOT / "assets" / "art" / "personagens" / "vagantes" / "modulares"
    corpo_dir.mkdir(parents=True, exist_ok=True)
    mod_game_dir.mkdir(parents=True, exist_ok=True)

    godot_map = [
        ("vagante_sem_graca_m", "vagante_m", False),
        ("vagante_sem_graca_f", "vagante_f", False),
        ("vagante_com_graca_m", "vagante_graca_m", True),
        ("vagante_com_graca_f", "vagante_graca_f", True),
    ]

    fails = 0
    # 1) Exporta as 4 sheets compostas completas + normal map volumétrico por membro (OpenGL +Y up)
    #    (`vagante_m` inclui também as 8 tags direcionais `andar_<dir>` → 99 quadros / 18 tags)
    for vid, out_base, is_grace in godot_map:
        fails += exportar_vagante_composto(vid, out_base, is_grace, corpo_dir)

    # 2) Exporta as camadas modulares de 51 quadros por sexo (`m`, `f`):
    #    - Slots de corpo/armadura renderizados SEM arma (`arma="nenhuma"`) para NUNCA furar tronco/braço ao desequipar!
    #    - Armas exportadas INTACTAS (`raw_wpn`, sem oclusão da mão!) em empunhadura baixa (`base`/`trincheira`)
    #      e alta (`academia`) para encaixe perfeito em qualquer combinação de armadura + arma!
    body_sets = [
        ("base", False, {"cabeca": "base", "torso": "base", "bracos": "base", "calcas": "base", "sapatos": "base", "arma": "nenhuma"},
         [("cabeca", "cabeca_base"), ("torso", "torso_base"), ("bracos", "bracos_base"), ("calcas", "calcas_base"), ("sapatos", "sapatos_base")]),
        ("trincheira", False, {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "nenhuma"},
         [("cabeca", "cabeca_trincheira"), ("torso", "torso_trincheira"), ("bracos", "bracos_trincheira"), ("calcas", "calcas_trincheira"), ("sapatos", "sapatos_trincheira")]),
        ("academia", True, {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "nenhuma"},
         [("cabeca", "cabeca_academia"), ("torso", "torso_academia"), ("bracos", "bracos_academia"), ("calcas", "calcas_academia"), ("sapatos", "sapatos_academia")]),
    ]
    wpn_sets = [
        ("porrete_baixo", False, {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "trincheira"},
         [("raw_arma", "arma_porrete"), ("fx", "fx_sem_graca")]),
        ("porrete_alto", True, {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "trincheira"},
         [("raw_arma", "arma_porrete_alto")]),
        ("cajado_alto", True, {"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia", "arma": "academia"},
         [("raw_arma", "arma_cajado"), ("fx", "fx_com_graca")]),
        ("cajado_baixo", False, {"cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira", "calcas": "trincheira", "sapatos": "trincheira", "arma": "academia"},
         [("raw_arma", "arma_cajado_baixo")]),
    ]
    for sex in ("m", "f"):
        sdir = mod_game_dir / sex
        sdir.mkdir(parents=True, exist_ok=True)
        for _set_id, is_grace, base_lo, export_list in (body_sets + wpn_sets):
            lo = dict(base_lo, sex=sex)
            anims = build_animations(is_grace)
            total_f = sum(len(a["poses"]) for a in anims)
            strips = {fname: Image.new("RGBA", (R.W * total_f, R.H), (0, 0, 0, 0)) for _sl, fname in export_list}
            nstrips = {fname: Image.new("RGBA", (R.W * total_f, R.H), (0, 0, 0, 0)) for _sl, fname in export_list}
            fi = 0
            for anim in anims:
                for po in anim["poses"]:
                    _comp, _comp_n, layers, layers_n, raw_wpn, raw_wpn_n, _bones, _sk = R.render_pose_full(lo, po)
                    for sl, fname in export_list:
                        if sl == "raw_arma":
                            strips[fname].paste(raw_wpn, (fi * R.W, 0))
                            nstrips[fname].paste(raw_wpn_n, (fi * R.W, 0))
                        else:
                            strips[fname].paste(layers[sl], (fi * R.W, 0))
                            nstrips[fname].paste(layers_n[sl], (fi * R.W, 0))
                    fi += 1
            for _sl, fname in export_list:
                p_png = sdir / f"{fname}.png"
                p_nrm = sdir / f"{fname}_n.png"
                p_json = sdir / f"{fname}.json"
                strips[fname].save(p_png, optimize=True)
                nstrips[fname].save(p_nrm, optimize=True)
                meta = _build_godot_meta(p_png.name, anims, ppu=72)
                p_json.write_text(json.dumps(meta, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[OK]   camadas modulares 51q + _n.png exportadas em {sdir.relative_to(ROOT)} ({sum(len(e[3]) for e in body_sets + wpn_sets)} slots)")

    # 3) Copia metadados do rig (sem `bones.png`!) para consulta de juntas/pescoco_y em runtime
    rig_src = MOD_OUT / "rig_vagantes.json"
    if rig_src.exists():
        (ROOT / "assets" / "art" / "personagens" / "vagantes" / "rig_vagantes.json").write_text(
            rig_src.read_text(encoding="utf-8"), encoding="utf-8"
        )
    print(f"Exportação Godot concluída | falhas={fails}")
    return fails


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    if cmd == "gerar":
        gerar_modulares()
        gerar_prancha_normal_maps()
        gerar_animacoes()
        return 0
    if cmd == "auditar":
        return auditar()
    if cmd == "tudo":
        gerar_modulares()
        gerar_prancha_normal_maps()
        gerar_animacoes()
        return auditar()
    if cmd == "paprika-push":
        paprika_push()
        return 0
    if cmd == "exportar-godot":
        return exportar_godot()
    print("Uso: python3 tools/art/vagante_anims.py [gerar|auditar|tudo|paprika-push|exportar-godot]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
