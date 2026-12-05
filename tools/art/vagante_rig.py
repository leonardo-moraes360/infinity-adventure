"""Rig esquelético 2D/2.5D por Recorte de Pixels do Conceito (Concept-Pixel Cutout Rig)
para os 4 Vagantes aprovados (Síntese 5) + corpos-base M/F.

Diferente de cápsulas 3D procedurais, CADA PEÇA (`cabeca`, `torso`, `capote_aba_e/d`,
`bracos`, `calcas`, `sapatos`, `arma`) é recortada diretamente dos pixels finais
aprovados no conceito (`docs/arte/personagens/vagantes/vagante_*.png`), garantindo:
  1. Fidelidade visual 100% idêntica ao conceito aprovado (mesmo rosto, cabelo,
     sombreamento, dobras de capote, ombreira lascada, acumulador e botas).
  2. Troca modular real de armadura em ambos os sexos (`m`/`f`): Cabeça, Torso,
     Braços, Calças, Sapatos e Arma podem ser misturados livremente sobre
     `vagante_base_m/f` mantendo o acabamento Síntese 5.
  3. Rigging real de 15 juntas com Cinemática Direta (FK), camada `bones` e
     reamostragem limpa estilo RotSprite (3× nearest -> rotação/inclinação -> modo
     central -> alfa binário + fechamento de furos + contorno seletivo `#17100f`).
  4. Recompilação verificada por código: todas as cores ficam estritamente em
     `docs/arte/itens_v2/paleta_itens.gpl`, 0 pixels semitransparentes, 0 furos.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402

W, H = 88, 128
PIVOT = (44, 119)
VAG_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes"
OUTLINE_DARK = L.hex_to_rgb("#17100f")

_GPL_PAL: list[tuple[int, int, int]] | None = None
_PAL_SNAP_CACHE: dict[str, tuple[int, int, int]] = {}


def _pal_rgb(hex_c: str) -> tuple[int, int, int]:
    """Retorna a cor exata mais próxima dentro de `docs/arte/itens_v2/paleta_itens.gpl`."""
    if hex_c in _PAL_SNAP_CACHE:
        return _PAL_SNAP_CACHE[hex_c]
    global _GPL_PAL
    if _GPL_PAL is None:
        cols: list[tuple[int, int, int]] = []
        for line in L.PALETTE_GPL.read_text(encoding="utf-8").splitlines():
            s = line.strip()
            if not s or s.startswith(("#", "GIMP", "Name:", "Columns:")):
                continue
            ps = s.split()
            if len(ps) >= 3 and ps[0].isdigit():
                cols.append((int(ps[0]), int(ps[1]), int(ps[2])))
        _GPL_PAL = cols
    r, g, b = L.hex_to_rgb(hex_c)
    best = min(_GPL_PAL, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
    _PAL_SNAP_CACHE[hex_c] = best
    return best

SLOTS = ("corpo_base", "cabeca", "torso", "bracos", "calcas", "sapatos", "arma", "fx")

# Juntas canônicas no quadro 88×128 (medidas diretamente na grade dos 4 conceitos aprovados!)
REST_JOINTS: dict[str, dict[str, tuple[float, float]]] = {
    "m": {
        "topo_cabeca": (43.0, 9.0),
        "cabeca": (43.0, 17.5),
        "pescoco": (43.0, 25.5),
        "peito": (43.0, 36.0),
        "cintura": (43.0, 52.0),
        "pelve": (42.0, 62.0),
        "ombro_e": (30.0, 29.5),
        "cotovelo_e": (22.5, 43.0),
        "pulso_e": (33.5, 52.0),
        "ombro_d": (53.5, 30.5),
        "cotovelo_d": (56.5, 46.5),
        "pulso_d": (58.0, 62.0),
        "quadril_e": (35.5, 65.0),
        "joelho_e": (32.0, 88.0),
        "tornozelo_e": (28.0, 108.0),
        "quadril_d": (47.5, 65.0),
        "joelho_d": (49.0, 88.0),
        "tornozelo_d": (50.5, 108.0),
    },
    "f": {
        "topo_cabeca": (43.5, 10.0),
        "cabeca": (43.5, 18.0),
        "pescoco": (43.5, 26.0),
        "peito": (43.5, 36.5),
        "cintura": (43.5, 52.0),
        "pelve": (43.0, 62.0),
        "ombro_e": (31.5, 30.0),
        "cotovelo_e": (25.0, 44.0),
        "pulso_e": (35.0, 52.5),
        "ombro_d": (52.5, 31.0),
        "cotovelo_d": (55.5, 46.5),
        "pulso_d": (57.0, 62.0),
        "quadril_e": (36.5, 65.0),
        "joelho_e": (33.0, 88.0),
        "tornozelo_e": (29.5, 108.0),
        "quadril_d": (47.5, 65.0),
        "joelho_d": (49.5, 88.0),
        "tornozelo_d": (50.5, 108.0),
    },
}


def _pt_in_poly(x: float, y: float, poly: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi):
            inside = not inside
        j = i
    return inside


def _staff_cx(y: int) -> float:
    """Linha central exata da haste do cajado nos conceitos Com Graça M/F."""
    return 71.0 - (y - 10) * 0.115


def _classify_pixel(x: int, y: int, set_name: str, sex: str, rgba: tuple[int, int, int, int] = (0, 0, 0, 255)) -> str:
    """Classifica cada pixel (x, y) de um sprite-conceito 88×128 em sua subparte articulada.

    Subpartes retornadas:
      cabeca | torso | coat_l | coat_r | arm_l | arm_r | leg_l_up | leg_l_lo |
      leg_r_up | leg_r_lo | boot_l | boot_r | weapon
    """
    is_cg = (set_name == "academia")
    is_base = (set_name == "base")
    is_f = (sex == "f")
    r_c, g_c, b_c, _ = rgba

    # 1) Arma isolada (antes de tudo para nunca misturar com perna/capote/bota!)
    if set_name == "trincheira":
        # Mão direita fica em arm_r (y <= 67 em M, y <= 68 em F); haste/cabeça do porrete vai 100% para weapon
        if not is_f:
            if y >= 68 and x >= 57 + max(0.0, (y - 72) * 0.85):
                return "weapon"
            if x >= 63 and y >= 76:
                return "weapon"
        else:
            if y >= 69 and x >= 58.5 + max(0.0, (y - 70) * 0.65):
                return "weapon"
            if x >= 65 and y >= 78:
                return "weapon"
    elif is_cg:
        sx = _staff_cx(y)
        if 41 <= y <= 48 and 58 <= x <= 70:
            if x > sx + 2.5 and y <= 43:
                return "weapon"
            return "arm_r"
        if y <= 32 and x >= 58:
            return "weapon"
        if x >= sx - 2.3:
            return "weapon"

    # 2) Cabeça (acima de pescoco_y = 26)
    if y <= 25:
        return "cabeca"
    if is_f and not is_cg and y <= 27 and (33 <= x <= 49):
        return "cabeca"

    # 3) Sapatos / Botas (linha uniforme y >= 106 em TODOS os sets para mix-and-match perfeito!)
    if y >= 106:
        if x < 41:
            return "boot_l"
        return "boot_r"

    # 4) Braço esquerdo na tela (ombro/ombreira + braço dobrado até a cintura)
    if is_cg and is_f:
        # Borda direita em x=37 na região da mão (y=55..69) evita vazar pixels de pele em coat_l/torso (Pins #19/#23)
        arm_l_poly = [(22, 26), (36, 26), (35, 48), (37, 56), (37, 69), (26, 69), (24, 52), (20, 42)]
    elif is_cg:
        arm_l_poly = [(14, 24), (35, 24), (35, 37), (32, 45), (41, 47), (41, 57), (26, 56), (17, 48), (15, 37)]
    else:
        arm_l_poly = [(14, 24), (34, 24), (34, 37), (31, 45), (39, 48), (39, 57), (26, 56), (17, 48), (15, 37)]
    if _pt_in_poly(x, y, arm_l_poly):
        return "arm_l"

    # 5) Braço direito na tela (viewer-right)
    if is_cg:
        if x >= 50 and 27 <= y <= 49:
            return "arm_r"
    else:
        if x >= 51 and 27 <= y <= 69:
            if y >= 55 and x <= 54:
                pass
            else:
                return "arm_r"

    # 6) Torso superior (peito, gola, acumulador, cinto: y=26..62)
    if y <= 62:
        if not is_base and y >= 54 and x <= 31:
            return "coat_l"
        return "torso"

    # 7) Abas esvoaçantes do capote / sobrecasaca (y=63..105)
    if not is_base:
        if is_cg and is_f:
            coat_l_poly = [(0, 62), (43, 62), (39, 76), (35, 86), (29, 106), (0, 106)]
            coat_r_poly = [(52, 62), (62, 62), (60, 106), (52, 106)]
        elif is_cg:
            coat_l_poly = [(0, 62), (40, 62), (37, 74), (32, 86), (28, 106), (0, 106)]
            coat_r_poly = [(52, 62), (62, 62), (58, 106), (52, 106)]
        else:
            coat_l_poly = [(0, 62), (34, 62), (27, 82), (23, 106), (0, 106)]
            coat_r_poly = [(53, 62), (65, 62), (62, 106), (53, 106)]
        if _pt_in_poly(x, y, coat_l_poly):
            return "coat_l"
        if _pt_in_poly(x, y, coat_r_poly):
            return "coat_r"
        # Em Academia, pixels azul-ardósia/dourado do sobretudo fora do miolo das pernas vão para coat_l/coat_r
        # (limitado a y<=92 e fora das botas/canelas para nunca arrancar pedaços soltos da perna — Pin #19!)
        if is_cg and y <= 92 and (x <= 36 or x >= 50) and ((b_c - r_c >= 10) or (r_c > 130 and g_c > 100 and b_c < 100)):
            return "coat_l" if x < 44 else "coat_r"

    # 8) Calças / Pernas (divididas em coxa y=63..86 e canela y=87..105)
    split_x = 41 if (sex == "m" and set_name in ("base", "trincheira")) else 43
    if x < split_x:
        return "leg_l_up" if y <= 86 else "leg_l_lo"
    return "leg_r_up" if y <= 86 else "leg_r_lo"


# Cache das subpartes recortadas dos 6 PNGs aprovados (0 custo de disco repetido)
_PARTS_CACHE: dict[str, dict[str, Image.Image]] = {}
_SRC_MAP = {
    ("base", "m"): "vagante_base_m.png",
    ("base", "f"): "vagante_base_f.png",
    ("trincheira", "m"): "vagante_sem_graca_m.png",
    ("trincheira", "f"): "vagante_sem_graca_f.png",
    ("academia", "m"): "vagante_com_graca_m.png",
    ("academia", "f"): "vagante_com_graca_f.png",
}

SUBPARTS = (
    "cabeca", "torso", "coat_l", "coat_r",
    "arm_l", "arm_r",
    "leg_l_up", "leg_l_lo", "leg_r_up", "leg_r_lo",
    "boot_l", "boot_r", "weapon",
)

SUBPART_TO_SLOT = {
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
    "weapon": "arma",
}


def _fill_behind_arm(part: Image.Image, occ: Image.Image, dx: int, dy: int, x0: int, y0: int, x1: int, y1: int) -> None:
    """Preenche costura sob outra peça que a cobre na pose de repouso (0 mudança na pose neutra!)."""
    px = part.load()
    opx = occ.load()
    for y in range(max(1, y0), min(H - 1, y1)):
        for x in range(max(1, x0), min(W - 1, x1)):
            if px[x, y][3] == 0 and opx[x, y][3] > 0:
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and px[nx, ny][3] > 0:
                    px[x, y] = px[nx, ny]


def _inpaint_torso_behind_arm_l(torso: Image.Image, arm_l: Image.Image) -> None:
    """Preenche a faixa do tronco/cinto escondida atrás de `arm_l` copiando da direita da mesma linha.

    Como só escreve onde `arm_l` é opaco, na pose de repouso fica 100% oculto (0 px diff!),
    e quando `arm_l` gira para trás na corrida/ataque o tronco continua íntegro sem buraco!
    """
    tpx = torso.load()
    apx = arm_l.load()
    for y in range(28, 60):
        # acha borda esquerda do torso visível nessa linha
        vis = [x for x in range(28, 52) if tpx[x, y][3] > 0]
        if not vis:
            continue
        first_x = vis[0]
        # preenche até 8 px à esquerda enquanto estiver atrás de arm_l
        for x in range(first_x - 1, max(26, first_x - 9), -1):
            if apx[x, y][3] > 0 and tpx[x, y][3] == 0:
                src_x = min(50, first_x + (first_x - x) % 3)
                if tpx[src_x, y][3] > 0:
                    tpx[x, y] = tpx[src_x, y]


def _paint_capsule_behind(
    part: Image.Image,
    p0: tuple[float, float],
    p1: tuple[float, float],
    r0: float,
    r1: float,
    c_hi: tuple[int, int, int, int],
    c_mid: tuple[int, int, int, int],
    c_sh: tuple[int, int, int, int],
    c_out: tuple[int, int, int, int],
    only_if_empty: bool = True,
    mask_im: Image.Image | None = None,
) -> None:
    """Desenha cápsula pixel-art sombreada (com contorno seletivo) preenchendo regiões ocultas de um membro."""
    px = part.load()
    mpx = mask_im.load() if mask_im is not None else None
    vx, vy = p1[0] - p0[0], p1[1] - p0[1]
    seg2 = max(1e-6, vx * vx + vy * vy)
    rmax = max(r0, r1) + 1.5
    x0 = max(1, int(min(p0[0], p1[0]) - rmax))
    x1 = min(W - 2, int(max(p0[0], p1[0]) + rmax))
    y0 = max(1, int(min(p0[1], p1[1]) - rmax))
    y1 = min(H - 2, int(max(p0[1], p1[1]) + rmax))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if only_if_empty and px[x, y][3] > 0:
                continue
            if mpx is not None and mpx[x, y][3] == 0:
                continue
            t = max(0.0, min(1.0, ((x - p0[0]) * vx + (y - p0[1]) * vy) / seg2))
            cx = p0[0] + vx * t
            cy = p0[1] + vy * t
            d = math.hypot(x - cx, y - cy)
            rad = r0 + (r1 - r0) * t
            if d <= rad + 0.65:
                if d > rad - 0.65:
                    px[x, y] = c_out
                elif (x - cx) + (y - cy) * 0.4 < -rad * 0.15:
                    px[x, y] = c_hi
                elif (x - cx) + (y - cy) * 0.4 > rad * 0.35:
                    px[x, y] = c_sh
                else:
                    px[x, y] = c_mid


def _complete_occluded_arms_and_weapon(
    parts: dict[str, Image.Image],
    set_name: str,
    sex: str,
) -> None:
    """Completa ombros/braços ocultos atrás do tronco e empunhadura da arma usando as proporções do T-Pose/Perfil!

    - Em repouso (`PuppetPose()`), a região preenchida atrás do tronco fica 100% oculta (0 px diff vs conceito!).
    - Ao rotacionar em `ataque`, `defesa`, `corrida`, `interacao_coleta` e `esquiva`, o braço direito
      e o cabo do porrete/cajado permanecem 100% íntegros, sólidos e conectados ao punho (Pins 5–8)!
    """
    r = REST_JOINTS[sex]
    c_out = (*_pal_rgb("#17100f"), 255)
    if set_name == "academia":
        c_hi = (*_pal_rgb("#6f8aa6"), 255)
        c_mid = (*_pal_rgb("#526478"), 255)
        c_sh = (*_pal_rgb("#354252"), 255)
    elif set_name == "base":
        c_hi = (*_pal_rgb("#d6cbb8"), 255)
        c_mid = (*_pal_rgb("#b0a48e"), 255)
        c_sh = (*_pal_rgb("#7a705e"), 255)
    else:  # trincheira
        c_hi = (*_pal_rgb("#696d54"), 255)
        c_mid = (*_pal_rgb("#4e5240"), 255)
        c_sh = (*_pal_rgb("#36382b"), 255)
    c_skin_hi = (*_pal_rgb("#c48e6a"), 255)
    c_skin_mid = (*_pal_rgb("#996649"), 255)
    c_skin_sh = (*_pal_rgb("#6e4430"), 255)

    # 1) Reforço interno do ombro esquerdo (`arm_l`) atrás do peito/gola (somente sobre pixels opacos do torso!)
    sh_e = r["ombro_e"]
    _paint_capsule_behind(
        parts["arm_l"], (sh_e[0] + 3.5, sh_e[1] + 1.5), (sh_e[0] - 1.0, sh_e[1] + 5.0),
        3.2, 3.0, c_hi, c_mid, c_sh, c_out, only_if_empty=True, mask_im=parts["torso"],
    )

    # 2) Braço direito completo (`arm_r`): em 3/4 estava parcialmente oculto atrás do tronco!
    #    Completa manga superior + antebraço + punho/mão fechada exatamente no eixo ombro_d -> cotovelo_d -> pulso_d!
    sh_d = r["ombro_d"]
    if set_name == "academia":
        el_d = (58.0, 44.0)
        wr_d = (65.0, 44.5)
        # Reforça ombro/manga atrás do torso + conexão do cotovelo
        _paint_capsule_behind(
            parts["arm_r"], (sh_d[0] - 3.0, sh_d[1] + 1.0), el_d,
            3.0, 2.5, c_hi, c_mid, c_sh, c_out, only_if_empty=True, mask_im=parts["torso"],
        )
    else:
        el_d = r["cotovelo_d"]
        wr_d = r["pulso_d"]
        # Máscara estritamente coberta pelo torso ou pelo próprio braço (0 px fora da silhueta em repouso!)
        allow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        apx = allow.load()
        tpx = parts["torso"].load()
        armpx = parts["arm_r"].load()
        for y in range(26, 68):
            vis_r = [x for x in range(44, 64) if tpx[x, y][3] > 0 or armpx[x, y][3] > 0]
            if not vis_r:
                continue
            r_edge = max(vis_r)
            l_edge = min(vis_r)
            for x in range(max(45, l_edge), r_edge + 1):
                if tpx[x, y][3] > 0 or armpx[x, y][3] > 0 or (x <= r_edge - 1 and y >= 55):
                    apx[x, y] = (255, 255, 255, 255)
        # Manga completa (ombro -> cotovelo -> punho, ~6 px de largura)
        _paint_capsule_behind(
            parts["arm_r"], (sh_d[0] - 2.5, sh_d[1] + 0.5), (el_d[0] - 0.8, el_d[1]),
            3.1, 2.6, c_hi, c_mid, c_sh, c_out, only_if_empty=True, mask_im=allow,
        )
        _paint_capsule_behind(
            parts["arm_r"], (el_d[0] - 0.8, el_d[1]), (wr_d[0] - 0.5, wr_d[1] - 2.0),
            2.6, 2.3, c_hi, c_mid, c_sh, c_out, only_if_empty=True, mask_im=allow,
        )
        # Punho fechado de pele segurando o cabo em `pulso_d`
        _paint_capsule_behind(
            parts["arm_r"], (wr_d[0] - 1.0, wr_d[1] - 1.0), (wr_d[0] + 0.5, wr_d[1] + 2.5),
            2.3, 2.1, c_skin_hi, c_skin_mid, c_skin_sh, c_out, only_if_empty=True, mask_im=allow,
        )

    # 3) Empunhadura contínua do porrete (`trincheira`): prolonga o cabo de madeira para DENTRO da mão (`pulso_d`)!
    #    Como `weapon` é desenhado ATRÁS de `arm_r` em repouso, os pixels dentro da mão ficam 100% invisíveis
    #    em repouso (0 px diff!), mas garantem conexão sólida e contínua em QUALQUER rotação de ataque/defesa!
    if set_name == "trincheira":
        wr_d = r["pulso_d"]
        c_whi = (*_pal_rgb("#8c6239"), 255)
        c_wmid = (*_pal_rgb("#734f35"), 255)
        c_wsh = (*_pal_rgb("#4c3322"), 255)
        _paint_capsule_behind(
            parts["weapon"], (wr_d[0] - 1.5, wr_d[1] - 1.5), (wr_d[0] + 5.5, wr_d[1] + 8.5),
            1.7, 1.8, c_whi, c_wmid, c_wsh, c_out, only_if_empty=True, mask_im=parts["arm_r"],
        )


def _inpaint_leg_behind_coat(leg_up: Image.Image, leg_lo: Image.Image, coat_l: Image.Image, sex: str, is_cg: bool) -> None:
    """Preenche pixels da coxa/canela esquerda ocultos sob `coat_l` (100% invisível em repouso!)."""
    upx = leg_up.load()
    lpx = leg_lo.load()
    cpx = coat_l.load()
    fill_col = (*_pal_rgb("#262930" if is_cg else "#3d3328"), 255)
    mid_col = (*_pal_rgb("#353942" if is_cg else "#4f4335"), 255)
    edge_col = (*_pal_rgb("#17100f"), 255)
    cx_top = 34.5 if sex == "m" else 35.5
    cx_bot = 31.5 if sex == "m" else 32.0
    for y in range(63, 106):
        t = (y - 63) / 43.0
        cx = cx_top + (cx_bot - cx_top) * t
        half_w = 5.5 - 1.8 * t
        target = upx if y <= 86 else lpx
        for x in range(int(cx - half_w) - 1, int(cx + half_w) + 2):
            if 0 <= x < W and target[x, y][3] == 0 and cpx[x, y][3] > 0:
                dist = abs(x - cx)
                if dist <= half_w:
                    target[x, y] = edge_col if dist > half_w - 1.1 else (mid_col if x < cx else fill_col)
    # Também preenche eventual faixa fina da coxa direita sob coat_r em Academia (sem vazar fora!)
    if is_cg:
        cx_r_top = 47.0
        cx_r_bot = 48.0
        for y in range(63, 106):
            t = (y - 63) / 43.0
            cx = cx_r_top + (cx_r_bot - cx_r_top) * t
            half_w = 4.8 - 1.4 * t
            target = upx if y <= 86 else lpx
            for x in range(int(cx - half_w), int(cx + half_w) + 1):
                if 0 <= x < W and target[x, y][3] == 0 and cpx[x, y][3] > 0:
                    target[x, y] = fill_col


def _inpaint_staff_behind_hand(weapon: Image.Image, arm_r: Image.Image) -> None:
    """Garante haste contínua do cajado atrás da mão em y=38..52 (sem vão mesmo sem `arm_r` por cima)."""
    wpx = weapon.load()
    wood_o = (*_pal_rgb("#17100f"), 255)
    wood_d = (*_pal_rgb("#4c3322"), 255)
    wood_m = (*_pal_rgb("#734f35"), 255)
    for y in range(38, 53):
        cx = int(round(_staff_cx(y)))
        for ox, col in [(-1, wood_d), (0, wood_m), (1, wood_o)]:
            x = cx + ox
            if 0 <= x < W and wpx[x, y][3] == 0:
                wpx[x, y] = col


def _prune_small_components(im: Image.Image, min_pixels: int = 10) -> None:
    """Remove ilhas desconectadas pequenas (< min_pixels) de uma subparte para evitar fragmentos soltos ao girar."""
    bb = im.getbbox()
    if not bb:
        return
    px = im.load()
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


def _inpaint_coat_behind_arm_l(coat_l: Image.Image, arm_l: Image.Image, torso: Image.Image) -> None:
    """Fecha a costura da aba esquerda do capote atrás de `arm_l` e sob o cinto (elimina fenda ao balançar — Pins #19/#23)."""
    cpx = coat_l.load()
    apx = arm_l.load()
    tpx = torso.load()
    # 1) Preenche atrás da mão/antebraço esquerdo usando tecido limpo da direita na mesma altura
    for y in range(52, 74):
        vis = [x for x in range(24, 46) if cpx[x, y][3] > 0]
        if not vis:
            continue
        first_x = vis[0]
        for x in range(first_x - 1, max(20, first_x - 10), -1):
            if apx[x, y][3] > 0 and cpx[x, y][3] == 0:
                cpx[x, y] = cpx[min(45, first_x + (first_x - x) % 2), y]
    # 2) Sobrepõe 5 px acima da linha da cintura (escondido atrás de `torso` na pose neutra!) para nunca abrir fenda triangular
    for y in range(62, 56, -1):
        for x in range(20, 44):
            if cpx[x, y][3] == 0 and (tpx[x, y][3] > 0 or apx[x, y][3] > 0) and cpx[x, y + 1][3] > 0:
                cpx[x, y] = cpx[x, y + 1]


def get_concept_parts(set_name: str, sex: str) -> dict[str, Image.Image]:
    """Recorta e cacheia as 13 subpartes pixel-art diretamente do PNG de conceito aprovado."""
    key = f"{set_name}_{sex}"
    if key in _PARTS_CACHE:
        return _PARTS_CACHE[key]
    src = Image.open(VAG_DIR / _SRC_MAP[(set_name, sex)]).convert("RGBA")
    spx = src.load()
    parts: dict[str, Image.Image] = {k: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for k in SUBPARTS}
    ppx = {k: im.load() for k, im in parts.items()}

    for y in range(H):
        for x in range(W):
            rgba = spx[x, y]
            if rgba[3] == 0:
                continue
            sp = _classify_pixel(x, y, set_name, sex, rgba)
            ppx[sp][x, y] = rgba

    # Costuras internas SOMENTE atrás de peças sobrepostas (0 alteração na pose de repouso!)
    _fill_behind_arm(parts["torso"], parts["cabeca"], 0, 1, 34, 22, 51, 28)
    for _ in range(4):
        _fill_behind_arm(parts["coat_l"], parts["torso"], 0, 1, 20, 56, 44, 65)
        _fill_behind_arm(parts["coat_r"], parts["torso"], 0, 1, 48, 56, 64, 65)
    _inpaint_coat_behind_arm_l(parts["coat_l"], parts["arm_l"], parts["torso"])
    _fill_behind_arm(parts["leg_l_up"], parts["torso"], 0, 1, 26, 58, 43, 64)
    _fill_behind_arm(parts["leg_r_up"], parts["torso"], 0, 1, 41, 58, 56, 64)
    _fill_behind_arm(parts["leg_l_up"], parts["leg_l_lo"], 0, -1, 22, 86, 43, 91)
    _fill_behind_arm(parts["leg_r_up"], parts["leg_r_lo"], 0, -1, 41, 86, 57, 91)
    _fill_behind_arm(parts["leg_l_lo"], parts["boot_l"], 0, -1, 20, 105, 41, 110)
    _fill_behind_arm(parts["leg_r_lo"], parts["boot_r"], 0, -1, 41, 105, 58, 110)
    _inpaint_torso_behind_arm_l(parts["torso"], parts["arm_l"])
    _complete_occluded_arms_and_weapon(parts, set_name, sex)
    if set_name != "base":
        _inpaint_leg_behind_coat(parts["leg_l_up"], parts["leg_l_lo"], parts["coat_l"], sex, set_name == "academia")
        _inpaint_leg_behind_coat(parts["leg_r_up"], parts["leg_r_lo"], parts["coat_r"], sex, set_name == "academia")
    if set_name == "academia":
        _inpaint_staff_behind_hand(parts["weapon"], parts["arm_r"])
    for k in ("coat_l", "coat_r", "arm_l", "arm_r", "weapon"):
        _prune_small_components(parts[k], min_pixels=10)

    _PARTS_CACHE[key] = parts
    return parts


_SCALE3X_CACHE: dict[int, tuple[tuple[int, int, int, int], Image.Image]] = {}


def _get_scale3x_crop(im: Image.Image) -> tuple[tuple[int, int, int, int], Image.Image]:
    """Upscale 3× estilo Scale3x/RotSprite (preserva diagonais nítidas com ZERO mistura de cores!)."""
    key = id(im)
    if key in _SCALE3X_CACHE:
        return _SCALE3X_CACHE[key]
    bb = im.getbbox()
    if not bb:
        empty = Image.new("RGBA", (3, 3), (0, 0, 0, 0))
        _SCALE3X_CACHE[key] = ((0, 0, 1, 1), empty)
        return _SCALE3X_CACHE[key]
    x0, y0, x1, y1 = max(0, bb[0] - 1), max(0, bb[1] - 1), min(W, bb[2] + 1), min(H, bb[3] + 1)
    cw, ch = x1 - x0, y1 - y0
    spx = im.load()
    up = Image.new("RGBA", (cw * 3, ch * 3), (0, 0, 0, 0))
    upx = up.load()
    for y in range(ch):
        sy = y0 + y
        for x in range(cw):
            sx = x0 + x
            E = spx[sx, sy]
            B = spx[sx, sy - 1] if sy > 0 else (0, 0, 0, 0)
            H_n = spx[sx, sy + 1] if sy + 1 < H else (0, 0, 0, 0)
            D = spx[sx - 1, sy] if sx > 0 else (0, 0, 0, 0)
            F = spx[sx + 1, sy] if sx + 1 < W else (0, 0, 0, 0)
            # Regra Scale3x canônica (preserva quinas diagonais 100% da paleta original!)
            e0 = D if (B == D and B != F and D != H_n) else E
            e2 = F if (B == F and B != D and F != H_n) else E
            e6 = D if (H_n == D and H_n != F and D != B) else E
            e8 = F if (H_n == F and H_n != D and F != B) else E
            ox, oy = x * 3, y * 3
            upx[ox, oy] = e0
            upx[ox + 1, oy] = E
            upx[ox + 2, oy] = e2
            upx[ox, oy + 1] = E
            upx[ox + 1, oy + 1] = E
            upx[ox + 2, oy + 1] = E
            upx[ox, oy + 2] = e6
            upx[ox + 1, oy + 2] = E
            upx[ox + 2, oy + 2] = e8
    _SCALE3X_CACHE[key] = ((x0, y0, x1, y1), up)
    return _SCALE3X_CACHE[key]


def _xform_part(
    im: Image.Image,
    pivot: tuple[float, float],
    dx: float = 0.0,
    dy: float = 0.0,
    angle_deg: float = 0.0,
    shear_x: float = 0.0,
    scale_x: float = 1.0,
    scale_y: float = 1.0,
) -> Image.Image:
    """Transformação RotSprite real (Scale3x -> rotação inversa -> votação majoritária 3×3 -> limpeza de órfãos).

    - Em pose neutra: cópia inteira sem distorção (0 px diff vs conceito!).
    - Em rotação: elimina falhas de pixelagem, quebras de contorno e pixels órfãos (Pins 3 e 4)!
    """
    if (
        abs(angle_deg) < 0.4
        and abs(shear_x) < 0.01
        and abs(scale_x - 1.0) < 0.008
        and abs(scale_y - 1.0) < 0.008
    ):
        ix, iy = int(round(dx)), int(round(dy))
        if ix == 0 and iy == 0:
            return im.copy()
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        out.alpha_composite(im, (ix, iy))
        return out

    bb = im.getbbox()
    if not bb:
        return Image.new("RGBA", (W, H), (0, 0, 0, 0))

    (sx0, sy0, sx1, sy1), up = _get_scale3x_crop(im)
    upx = up.load()
    uw, uh = up.size

    px_c, py_c = pivot
    rad = math.radians(-angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    inv_sx = 1.0 / max(0.25, scale_x)
    inv_sy = 1.0 / max(0.25, scale_y)

    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    opx = out.load()

    pad = 24
    x0 = max(0, int(bb[0] + dx - pad))
    x1 = min(W - 1, int(bb[2] + dx + pad))
    y0 = max(0, int(bb[1] + dy - pad))
    y1 = min(H - 1, int(bb[3] + dy + pad))

    # Amostra 5 subpixels (centro com peso 2 + 4 cantos ±0.32 px) no espaço Scale3x:
    # rápido e preserva linhas finas contínuas sem estilhaçar contornos!
    sub_offs = ((0.0, 0.0, 2), (-0.30, -0.30, 1), (0.30, -0.30, 1), (-0.30, 0.30, 1), (0.30, 0.30, 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            votes: dict[tuple[int, int, int, int], int] = {}
            opaque_w = 0
            for ox, oy, wt in sub_offs:
                ry = (y + oy - (py_c + dy)) * inv_sy
                rx = (x + ox - (px_c + dx)) * inv_sx - shear_x * ry
                ux = rx * ca - ry * sa + px_c
                uy = rx * sa + ry * ca + py_c
                u3x = int(math.floor((ux - sx0) * 3.0))
                u3y = int(math.floor((uy - sy0) * 3.0))
                if 0 <= u3x < uw and 0 <= u3y < uh:
                    rgba = upx[u3x, u3y]
                    if rgba[3] > 0:
                        opaque_w += wt
                        votes[rgba] = votes.get(rgba, 0) + wt
            if opaque_w >= 3:
                best_col = max(votes.items(), key=lambda kv: kv[1])[0]
                opx[x, y] = best_col

    # Limpa pixels órfãos isolados (0 vizinhos 4-conexos) e fecha furos de 1 px na peça rotacionada
    kill: list[tuple[int, int]] = []
    fill: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(max(1, y0), min(H - 1, y1 + 1)):
        for x in range(max(1, x0), min(W - 1, x1 + 1)):
            if opx[x, y][3] > 0:
                n4 = (opx[x - 1, y][3] > 0) + (opx[x + 1, y][3] > 0) + (opx[x, y - 1][3] > 0) + (opx[x, y + 1][3] > 0)
                if n4 == 0:
                    kill.append((x, y))
            else:
                if (opx[x - 1, y][3] > 0 and opx[x + 1, y][3] > 0 and opx[x, y - 1][3] > 0 and opx[x, y + 1][3] > 0):
                    fill.append((x, y, opx[x, y - 1]))
    for x, y in kill:
        opx[x, y] = (0, 0, 0, 0)
    for x, y, col in fill:
        opx[x, y] = col
    return out


def _draw_fx_overlay(sk: dict[str, tuple[float, float]], fx: str, is_grace: bool) -> Image.Image:
    """Desenha efeitos pixel art puros da paleta mestre (smear, pulso ciano, poeira, faísca)."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if not fx:
        return im
    d = ImageDraw.Draw(im)

    def disc(cx: float, cy: float, r: float, hex_c: str) -> None:
        rgb = L.hex_to_rgb(hex_c)
        x0, x1 = int(cx - r - 1), int(cx + r + 1)
        y0, y1 = int(cy - r - 1), int(cy + r + 1)
        for y in range(max(0, y0), min(H, y1 + 1)):
            for x in range(max(0, x0), min(W, x1 + 1)):
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                    im.putpixel((x, y), (*rgb, 255))

    if fx == "core_glow":
        cx, cy = sk["peito"]
        disc(cx + 2, cy + 4, 4.5, "#2fb8b4")
        disc(cx + 2, cy + 4, 3.0, "#7ef0e0")
        disc(cx + 2, cy + 4, 1.5, "#e6fff8")
    elif fx == "staff_glow":
        tx, ty = sk["arma_ponta"]
        disc(tx, ty, 4.2, "#2fb8b4")
        disc(tx, ty, 2.8, "#7ef0e0")
        disc(tx, ty, 1.5, "#e6fff8")
    elif fx == "club_arc":
        # Arco crescente contínuo de golpe de porrete (tons papel/lona da paleta)
        wx, wy = sk["pulso_d"]
        cx, cy = wx - 11.0, wy - 4.0
        for i in range(18):
            t = i / 17.0
            ang = -1.75 + t * 2.45
            r = 17.5
            px = min(W - 3.0, cx + math.cos(ang) * r)
            py = max(3.0, min(H - 3.0, cy + math.sin(ang) * r))
            rad = 0.8 + 1.6 * math.sin(t * math.pi)
            disc(px, py, rad, "#f4f0e6" if t > 0.45 else "#cbbd9a")
    elif fx == "staff_pulse":
        tx, ty = sk["arma_ponta"]
        tx = min(W - 8, max(8, tx + 2))
        ty = min(H - 8, max(8, ty))
        disc(tx, ty, 5.2, "#2fb8b4")
        disc(tx, ty, 3.4, "#7ef0e0")
        disc(tx, ty, 1.8, "#e6fff8")
        for ang in (0, 60, 120, 180, 240, 300):
            rad = math.radians(ang)
            disc(tx + math.cos(rad) * 7.2, ty + math.sin(rad) * 7.2, 1.3, "#b2f7ec")
    elif fx == "dodge_dust":
        ax, ay = sk["tornozelo_e"]
        for ox, oy, r, hc in [(-7, 4, 3.4, "#877960"), (-7, 3, 2.2, "#ab9b7e"), (-11, 2, 2.4, "#625746"), (-14, 1, 1.5, "#877960")]:
            disc(max(3.5, ax + ox), min(H - 5.0, ay + oy), r, hc)
    elif fx == "block_spark":
        wx, wy = sk["pulso_e"]
        bx, by = wx + 8, wy - 4
        disc(bx, by, 2.6, "#f8e890")
        for dx, dy in [(5, 0), (-5, 0), (0, 5), (0, -5), (4, 4), (-4, -4), (4, -4), (-4, 4)]:
            d.line([(int(bx), int(by)), (int(bx + dx), int(by + dy))], fill=(*L.hex_to_rgb("#f0d060"), 255), width=1)
    elif fx == "pick_spark":
        wx, wy = sk["pulso_d"]
        disc(wx + 2, wy + 5, 3.0, "#7ef0e0")
        disc(wx + 2, wy + 5, 1.5, "#e6fff8")
    elif fx == "talk_dots":
        hx, hy = sk["topo_cabeca"]
        for i, hc in enumerate(["#e9dfc6", "#d8bc7c", "#e9dfc6"]):
            disc(hx + 12 + i * 3.5, hy + 2 - (i % 2), 1.2, hc)
    return im


def _subpart_normal(im: Image.Image, kind: str) -> Image.Image:
    """Gera normal map volumétrico independente por subparte na convenção OpenGL (Godot).

    - R (+X direita), G (+Y PARA CIMA — sol iluminando de cima), B (+Z câmera).
    - Cada membro (cabeça, tronco, braços, pernas, botas, abas do capote, arma) tem seu
      próprio volume arredondado, evitando o cilindro global chapado (CONTRATO_DE_SPRITES.md).
    """
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bb = im.getbbox()
    if not bb:
        return out
    spx = im.load()
    opx = out.load()
    x0, y0, x1, y1 = bb
    bh = max(2.0, float(y1 - y0))
    bw = max(2.0, float(x1 - x0))
    bcx = (x0 + x1) * 0.5
    bcy = (y0 + y1) * 0.5

    if kind == "fx":
        for y in range(y0, y1):
            for x in range(x0, x1):
                if spx[x, y][3] > 0:
                    opx[x, y] = (128, 128, 255, 255)
        return out

    for y in range(y0, y1):
        xs = [x for x in range(x0, x1) if spx[x, y][3] > 0]
        if not xs:
            continue
        xmin, xmax = xs[0], xs[-1]
        span = max(2.0, float(xmax - xmin))
        rcx = (xmin + xmax) * 0.5
        # v in [-1 (topo), +1 (base)] -> OpenGL +Y é PARA CIMA, então topo tem ny positivo!
        v_norm = ((y - bcy) / (bh * 0.5))

        for x in xs:
            if kind == "cabeca":
                # Domo esférico/elipsoidal: testa/topo recebem luz de cima (+ny), bochechas curvam em X
                u = max(-1.0, min(1.0, (x - bcx) / (bw * 0.5)))
                nx = u * 0.62
                ny = max(-0.55, min(0.62, -v_norm * 0.52 + 0.14))
            elif kind == "torso":
                # Cilindro anatômico de peito/cintura com leve inclinação superior nos ombros
                u = max(-1.0, min(1.0, (x - rcx) / (span * 0.5)))
                nx = u * 0.60
                ny = max(-0.32, min(0.45, -v_norm * 0.30 + 0.12))
            elif kind in ("boot_l", "boot_r"):
                # Peito do pé arredondado voltado para cima
                u = max(-1.0, min(1.0, (x - rcx) / (span * 0.5)))
                nx = u * 0.58
                ny = max(-0.25, min(0.55, -v_norm * 0.38 + 0.20))
            elif kind in ("coat_l", "coat_r"):
                # Tecido com cilindro próprio + modulação suave de dobras verticais
                u = max(-1.0, min(1.0, (x - rcx) / (span * 0.5)))
                fold = 0.14 * math.sin((x - xmin) * 0.75)
                nx = max(-0.68, min(0.68, u * 0.52 + fold))
                ny = max(-0.25, min(0.32, -v_norm * 0.22 + 0.08))
            elif kind == "weapon":
                # Haste/cabeça cilíndrica firme desacoplada do corpo
                u = max(-1.0, min(1.0, (x - rcx) / (span * 0.5)))
                nx = u * 0.68
                ny = max(-0.25, min(0.35, -v_norm * 0.18 + 0.10))
            else:
                # Braços e pernas: cilindro independente por segmento
                u = max(-1.0, min(1.0, (x - rcx) / (span * 0.5)))
                nx = u * 0.66
                ny = max(-0.28, min(0.35, -v_norm * 0.20 + 0.10))

            nz = math.sqrt(max(0.20, 1.0 - nx * nx - ny * ny))
            r = int(round((nx * 0.5 + 0.5) * 255))
            g = int(round((ny * 0.5 + 0.5) * 255))
            b = int(round((nz * 0.5 + 0.5) * 255))
            opx[x, y] = (r, g, b, 255)
    return out


def _post_clean(
    comp: Image.Image,
    slot_map: list[str],
    layers: dict[str, Image.Image],
    comp_n: Image.Image | None = None,
    layers_n: dict[str, Image.Image] | None = None,
) -> None:
    """Fecha furos isolados de 1 px pós-transformação sem alterar nenhuma cor da paleta."""
    cpx = comp.load()
    lpx = {s: im.load() for s, im in layers.items()}
    cnpx = comp_n.load() if comp_n is not None else None
    lnpx = {s: im.load() for s, im in layers_n.items()} if layers_n is not None else None
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if cpx[x, y][3] > 0:
                continue
            nbs = [(x, y - 1), (x, y + 1), (x - 1, y), (x + 1, y)]
            if all(cpx[nx, ny][3] > 0 for nx, ny in nbs):
                col = cpx[x, y - 1]
                sl = slot_map[(y - 1) * W + x]
                cpx[x, y] = col
                slot_map[y * W + x] = sl
                lpx[sl][x, y] = col
                if cnpx is not None and lnpx is not None:
                    ncol = cnpx[x, y - 1]
                    cnpx[x, y] = ncol
                    lnpx[sl][x, y] = ncol


    # 2) Remove ilhas de ruído desconectadas da silhueta principal (< 12 px, exceto pixels de FX intencionais!)
    vis = bytearray(W * H)
    comps: list[list[tuple[int, int]]] = []
    for y in range(H):
        for x in range(W):
            if cpx[x, y][3] > 0 and not vis[y * W + x]:
                stack = [(x, y)]
                vis[y * W + x] = 1
                pts: list[tuple[int, int]] = []
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < W and 0 <= ny < H and not vis[ny * W + nx] and cpx[nx, ny][3] > 0:
                                vis[ny * W + nx] = 1
                                stack.append((nx, ny))
                comps.append(pts)
    if len(comps) > 1:
        main_size = max(len(c) for c in comps)
        for c in comps:
            if len(c) < 12 and len(c) < main_size:
                if all(slot_map[y * W + x] != "fx" for x, y in c):
                    for x, y in c:
                        sl = slot_map[y * W + x]
                        cpx[x, y] = (0, 0, 0, 0)
                        slot_map[y * W + x] = ""
                        if sl:
                            lpx[sl][x, y] = (0, 0, 0, 0)
                        if cnpx is not None:
                            cnpx[x, y] = (0, 0, 0, 0)
                        if lnpx is not None and sl:
                            lnpx[sl][x, y] = (0, 0, 0, 0)


@dataclass
class PuppetPose:
    """Pose articulada por Cinemática Direta (FK) sobre as 15 juntas do conceito aprovado.

    Todos os valores em zero produzem o sprite 100% pixel-for-pixel idêntico ao conceito!
    """
    # Raiz (pelve/corpo inteiro)
    root_dx: float = 0.0
    root_dy: float = 0.0
    # Tronco (inclinação, respiração, leve squash)
    torso_ang: float = 0.0     # graus (+ inclina à direita)
    torso_dy: float = 0.0
    torso_sy: float = 1.0
    # Cabeça (rígida acima de pescoco_y!)
    head_dx: float = 0.0
    head_dy: float = 0.0
    head_ang: float = 0.0      # muito sutil (0..±8°)
    # Braços (rotação ao redor de ombro_e / ombro_d + deslocamento fino)
    arm_l_ang: float = 0.0
    arm_l_dx: float = 0.0
    arm_l_dy: float = 0.0
    arm_r_ang: float = 0.0
    arm_r_dx: float = 0.0
    arm_r_dy: float = 0.0
    # Arma (rotação extra ao redor do pulso_d + z-order opcional à frente)
    wpn_ang: float = 0.0
    wpn_dx: float = 0.0
    wpn_dy: float = 0.0
    wpn_in_front: bool = False
    # Pernas (coxa + canela + bota por lado)
    leg_l_ang: float = 0.0     # + balança p/ frente (direita)
    leg_l_knee: float = 0.0    # dobra joelho (graus)
    leg_l_dy: float = 0.0
    leg_r_ang: float = 0.0
    leg_r_knee: float = 0.0
    leg_r_dy: float = 0.0
    # Abas do capote (follow-through de vento/corrida!)
    coat_l_ang: float = 0.0
    coat_l_shear: float = 0.0
    coat_r_ang: float = 0.0
    coat_r_shear: float = 0.0
    # FX pixel art opcional
    fx: str = ""


def _rot_pt(pt: tuple[float, float], piv: tuple[float, float], ang_deg: float) -> tuple[float, float]:
    rad = math.radians(ang_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    dx, dy = pt[0] - piv[0], pt[1] - piv[1]
    return (piv[0] + dx * ca - dy * sa, piv[1] + dx * sa + dy * ca)


def solve_puppet_skeleton(sex: str, pose: PuppetPose, is_grace: bool) -> dict[str, tuple[float, float]]:
    """Resolve as 15 juntas + arma via Cinemática Direta (FK) para desenhar a camada `bones`."""
    r = REST_JOINTS[sex]
    pelve = (r["pelve"][0] + pose.root_dx, r["pelve"][1] + pose.root_dy)

    def upper(k: str) -> tuple[float, float]:
        p0 = (r[k][0] + pose.root_dx, r[k][1] + pose.root_dy + pose.torso_dy)
        return _rot_pt(p0, pelve, pose.torso_ang)

    cintura = upper("cintura")
    peito = upper("peito")
    pescoco = upper("pescoco")
    cabeca = _rot_pt((upper("cabeca")[0] + pose.head_dx, upper("cabeca")[1] + pose.head_dy), pescoco, pose.head_ang)
    topo_cabeca = _rot_pt((upper("topo_cabeca")[0] + pose.head_dx, upper("topo_cabeca")[1] + pose.head_dy), pescoco, pose.head_ang)

    ombro_e = upper("ombro_e")
    cotovelo_e = _rot_pt((upper("cotovelo_e")[0] + pose.arm_l_dx, upper("cotovelo_e")[1] + pose.arm_l_dy), ombro_e, pose.arm_l_ang)
    pulso_e = _rot_pt((upper("pulso_e")[0] + pose.arm_l_dx, upper("pulso_e")[1] + pose.arm_l_dy), ombro_e, pose.arm_l_ang)

    ombro_d = upper("ombro_d")
    if is_grace:
        r_el = (58.0, 44.0)
        r_wr = (65.0, 44.5)
    else:
        r_el = r["cotovelo_d"]
        r_wr = r["pulso_d"]
    el_d0 = _rot_pt((r_el[0] + pose.root_dx + pose.arm_r_dx, r_el[1] + pose.root_dy + pose.torso_dy + pose.arm_r_dy), pelve, pose.torso_ang)
    wr_d0 = _rot_pt((r_wr[0] + pose.root_dx + pose.arm_r_dx, r_wr[1] + pose.root_dy + pose.torso_dy + pose.arm_r_dy), pelve, pose.torso_ang)
    cotovelo_d = _rot_pt(el_d0, ombro_d, pose.arm_r_ang)
    pulso_d = _rot_pt(wr_d0, ombro_d, pose.arm_r_ang)

    quadril_e = (r["quadril_e"][0] + pose.root_dx, r["quadril_e"][1] + pose.root_dy + pose.leg_l_dy)
    joelho_e = _rot_pt((r["joelho_e"][0] + pose.root_dx, r["joelho_e"][1] + pose.root_dy + pose.leg_l_dy), quadril_e, pose.leg_l_ang)
    tornozelo_e = _rot_pt((r["tornozelo_e"][0] + pose.root_dx, r["tornozelo_e"][1] + pose.root_dy + pose.leg_l_dy), quadril_e, pose.leg_l_ang)
    tornozelo_e = _rot_pt(tornozelo_e, joelho_e, pose.leg_l_knee)

    quadril_d = (r["quadril_d"][0] + pose.root_dx, r["quadril_d"][1] + pose.root_dy + pose.leg_r_dy)
    joelho_d = _rot_pt((r["joelho_d"][0] + pose.root_dx, r["joelho_d"][1] + pose.root_dy + pose.leg_r_dy), quadril_d, pose.leg_r_ang)
    tornozelo_d = _rot_pt((r["tornozelo_d"][0] + pose.root_dx, r["tornozelo_d"][1] + pose.root_dy + pose.leg_r_dy), quadril_d, pose.leg_r_ang)
    tornozelo_d = _rot_pt(tornozelo_d, joelho_d, pose.leg_r_knee)

    if is_grace:
        wp_base0 = (pulso_d[0] - 4.0 + pose.wpn_dx, pulso_d[1] + 68.0 + pose.wpn_dy)
        wp_tip0 = (pulso_d[0] + 2.0 + pose.wpn_dx, pulso_d[1] - 32.0 + pose.wpn_dy)
    else:
        wp_base0 = (pulso_d[0] - 2.0 + pose.wpn_dx, pulso_d[1] - 2.0 + pose.wpn_dy)
        wp_tip0 = (pulso_d[0] + 23.0 + pose.wpn_dx, pulso_d[1] + 33.0 + pose.wpn_dy)
    wp_base = _rot_pt(wp_base0, pulso_d, pose.arm_r_ang + pose.wpn_ang)
    wp_tip = _rot_pt(wp_tip0, pulso_d, pose.arm_r_ang + pose.wpn_ang)

    return {
        "topo_cabeca": topo_cabeca, "cabeca": cabeca, "pescoco": pescoco,
        "peito": peito, "cintura": cintura, "pelve": pelve,
        "ombro_e": ombro_e, "cotovelo_e": cotovelo_e, "pulso_e": pulso_e,
        "ombro_d": ombro_d, "cotovelo_d": cotovelo_d, "pulso_d": pulso_d,
        "quadril_e": quadril_e, "joelho_e": joelho_e, "tornozelo_e": tornozelo_e,
        "quadril_d": quadril_d, "joelho_d": joelho_d, "tornozelo_d": tornozelo_d,
        "arma_base": wp_base, "arma_ponta": wp_tip,
    }


def draw_bones_layer(sk: dict[str, tuple[float, float]]) -> Image.Image:
    """Camada-guia `bones` (15 juntas + eixo da arma + linha pescoco_y rígida)."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    py_neck = int(round(sk["pescoco"][1]))
    d.line([(4, py_neck), (W - 5, py_neck)], fill=(126, 240, 224, 160), width=1)
    edges = [
        ("topo_cabeca", "cabeca", (244, 236, 220, 255)),
        ("cabeca", "pescoco", (244, 236, 220, 255)),
        ("pescoco", "peito", (126, 240, 224, 255)),
        ("peito", "cintura", (126, 240, 224, 255)),
        ("cintura", "pelve", (126, 240, 224, 255)),
        ("peito", "ombro_e", (216, 188, 124, 255)),
        ("ombro_e", "cotovelo_e", (216, 188, 124, 255)),
        ("cotovelo_e", "pulso_e", (216, 188, 124, 255)),
        ("peito", "ombro_d", (168, 90, 68, 255)),
        ("ombro_d", "cotovelo_d", (168, 90, 68, 255)),
        ("cotovelo_d", "pulso_d", (168, 90, 68, 255)),
        ("pelve", "quadril_e", (142, 160, 90, 255)),
        ("quadril_e", "joelho_e", (142, 160, 90, 255)),
        ("joelho_e", "tornozelo_e", (142, 160, 90, 255)),
        ("pelve", "quadril_d", (111, 138, 166, 255)),
        ("quadril_d", "joelho_d", (111, 138, 166, 255)),
        ("joelho_d", "tornozelo_d", (111, 138, 166, 255)),
        ("arma_base", "arma_ponta", (248, 232, 144, 230)),
    ]
    for a, b, col in edges:
        d.line([(int(round(sk[a][0])), int(round(sk[a][1]))),
                (int(round(sk[b][0])), int(round(sk[b][1])))], fill=col, width=1)
    for k, (x, y) in sk.items():
        if k.startswith("arma_"):
            continue
        ix, iy = int(round(x)), int(round(y))
        d.rectangle([ix - 1, iy - 1, ix + 1, iy + 1], fill=(244, 236, 220, 255))
    return im


def default_loadout(variant: str) -> dict[str, str]:
    """Loadout modular padrão (cada slot aponta para o set de conceito correspondente)."""
    if variant == "vagante_sem_graca_m":
        return {"sex": "m", "cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira",
                "calcas": "trincheira", "sapatos": "trincheira", "arma": "trincheira"}
    if variant == "vagante_sem_graca_f":
        return {"sex": "f", "cabeca": "trincheira", "torso": "trincheira", "bracos": "trincheira",
                "calcas": "trincheira", "sapatos": "trincheira", "arma": "trincheira"}
    if variant == "vagante_com_graca_m":
        return {"sex": "m", "cabeca": "academia", "torso": "academia", "bracos": "academia",
                "calcas": "academia", "sapatos": "academia", "arma": "academia"}
    return {"sex": "f", "cabeca": "academia", "torso": "academia", "bracos": "academia",
            "calcas": "academia", "sapatos": "academia", "arma": "academia"}


def render_pose_full(
    loadout: dict[str, str],
    pose: PuppetPose,
) -> tuple[
    Image.Image,
    Image.Image,
    dict[str, Image.Image],
    dict[str, Image.Image],
    Image.Image,
    Image.Image,
    Image.Image,
    dict[str, tuple[float, float]],
]:
    """Compõe um quadro articulado usando os PIXELS EXATOS dos conceitos aprovados + normal maps por membro!

    Retorna:
      (composto, composto_normal, camadas_por_slot, camadas_normal_por_slot,
       arma_intacta, arma_intacta_normal, camada_bones, skeleton_joints).
    Verifica por código que a soma das camadas recompõe 100% do sprite composto!
    """
    sex = loadout["sex"]
    r = REST_JOINTS[sex]
    is_grace_arm = (loadout["bracos"] == "academia")
    is_grace_wpn = (loadout["arma"] == "academia")
    sk = solve_puppet_skeleton(sex, pose, is_grace_arm)

    # Busca cada subparte do seu respectivo set modular (permite mix-and-match real!)
    p_cab = get_concept_parts(loadout["cabeca"], sex)
    p_tor = get_concept_parts(loadout["torso"], sex)
    p_bra = get_concept_parts(loadout["bracos"], sex)
    p_cal = get_concept_parts(loadout["calcas"], sex)
    p_sap = get_concept_parts(loadout["sapatos"], sex)
    p_arm = get_concept_parts(loadout["arma"], sex) if loadout["arma"] != "nenhuma" else None

    pelve = r["pelve"]
    # Deslocamento do torso + cabeça
    t_dx = pose.root_dx
    t_dy = pose.root_dy + pose.torso_dy

    # Helper para transformar subparte de perna (coxa + canela + bota encadeadas no joelho!)
    def xform_leg(side: str) -> tuple[Image.Image, Image.Image, Image.Image]:
        ang = pose.leg_l_ang if side == "e" else pose.leg_r_ang
        knee_a = pose.leg_l_knee if side == "e" else pose.leg_r_knee
        ldy = pose.leg_l_dy if side == "e" else pose.leg_r_dy
        q = r[f"quadril_{side}"]
        kn = r[f"joelho_{side}"]
        up_key = "leg_l_up" if side == "e" else "leg_r_up"
        lo_key = "leg_l_lo" if side == "e" else "leg_r_lo"
        bt_key = "boot_l" if side == "e" else "boot_r"

        im_up = _xform_part(p_cal[up_key], q, pose.root_dx, pose.root_dy + ldy, ang)
        # Canela e bota giram primeiro pelo quadril e depois dobram pelo joelho!
        kn_moved = _rot_pt((kn[0] + pose.root_dx, kn[1] + pose.root_dy + ldy),
                           (q[0] + pose.root_dx, q[1] + pose.root_dy + ldy), ang)
        # deslocamento acumulado do pivô do joelho
        lo_dx = kn_moved[0] - kn[0]
        lo_dy = kn_moved[1] - kn[1]
        im_lo = _xform_part(p_cal[lo_key], kn, lo_dx, lo_dy, ang + knee_a)
        bt_align_x = 0.0
        if side == "e" and sex == "m" and loadout["calcas"] != loadout["sapatos"]:
            if loadout["sapatos"] == "academia" and loadout["calcas"] in ("trincheira", "base"):
                bt_align_x = -4.0
            elif loadout["calcas"] == "academia" and loadout["sapatos"] in ("trincheira", "base"):
                bt_align_x = 4.0
        im_bt = _xform_part(p_sap[bt_key], kn, lo_dx + bt_align_x, lo_dy, ang + knee_a)
        return im_up, im_lo, im_bt

    leg_r_up, leg_r_lo, boot_r = xform_leg("d")
    leg_l_up, leg_l_lo, boot_l = xform_leg("e")

    # Abas do capote ancoradas exatamente na linha do cinto/quadril (sem fenda ao balançar!)
    cint = r["cintura"]
    coat_l = _xform_part(p_tor["coat_l"], (cint[0] - 6, cint[1] + 9), t_dx, t_dy, pose.torso_ang + pose.coat_l_ang, shear_x=pose.coat_l_shear)
    coat_r = _xform_part(p_tor["coat_r"], (cint[0] + 9, cint[1] + 9), t_dx, t_dy, pose.torso_ang + pose.coat_r_ang, shear_x=pose.coat_r_shear)

    # Torso superior + leve respiração/squash
    torso = _xform_part(p_tor["torso"], pelve, t_dx, t_dy, pose.torso_ang, scale_y=pose.torso_sy)

    # Cabeça (rígida acima de pescoco_y!)
    pesc = r["pescoco"]
    pesc_moved = sk["pescoco"]
    head_im = _xform_part(p_cab["cabeca"], pesc,
                          pesc_moved[0] - pesc[0] + pose.head_dx,
                          pesc_moved[1] - pesc[1] + pose.head_dy,
                          pose.head_ang)

    # Braços ancorados nos ombros movidos pelo tronco
    sh_e = r["ombro_e"]
    sh_e_m = sk["ombro_e"]
    arm_l = _xform_part(p_bra["arm_l"], sh_e,
                        sh_e_m[0] - sh_e[0] + pose.arm_l_dx,
                        sh_e_m[1] - sh_e[1] + pose.arm_l_dy,
                        pose.torso_ang + pose.arm_l_ang)

    sh_d = r["ombro_d"]
    sh_d_m = sk["ombro_d"]
    arm_r = _xform_part(p_bra["arm_r"], sh_d,
                        sh_d_m[0] - sh_d[0] + pose.arm_r_dx,
                        sh_d_m[1] - sh_d[1] + pose.arm_r_dy,
                        pose.torso_ang + pose.arm_r_ang)

    # Arma ancorada no centro real do punho direito movido pelo braço direito (corrige Pins #20 e #21!)
    wpn_extra_dx = 0.0
    wpn_extra_dy = 0.0
    wpn_extra_ang = 0.0
    if is_grace_wpn:
        if is_grace_arm:
            wr_wpn_src = (65.0, 44.5)
        else:
            # Empunhadura baixa (cajado na mão trincheira/base): centra a haste no meio exato da mão!
            wr_wpn_src = (_staff_cx(60), 60.0)
            wpn_extra_dx = -2.0 if sex == "m" else 1.5
            wpn_extra_dy = 2.5 if sex == "m" else 3.5
    else:
        if is_grace_arm:
            # Empunhadura alta (porrete na mão academia): cabo atravessa firmemente o punho fechado (Pin #20)
            # e ângulo +18° mantém a cabeça do porrete dentro da margem 88×128 sem corte na borda direita.
            wr_wpn_src = (60.5, 67.5)
            wpn_extra_dx = 0.5 if sex == "m" else -0.5
            wpn_extra_dy = 0.0
            wpn_extra_ang = 18.0
        else:
            wr_wpn_src = r["pulso_d"]
    wr_d_m = sk["pulso_d"]
    if p_arm is not None:
        base_wpn_dx = wr_d_m[0] - wr_wpn_src[0] + pose.wpn_dx + wpn_extra_dx
        base_wpn_dy = wr_d_m[1] - wr_wpn_src[1] + pose.wpn_dy + wpn_extra_dy
        base_wpn_ang = pose.torso_ang + pose.arm_r_ang + pose.wpn_ang + wpn_extra_ang
        wpn = _xform_part(p_arm["weapon"], wr_wpn_src, base_wpn_dx, base_wpn_dy, base_wpn_ang)
        # Em empunhaduras cruzadas (porrete alto / cajado baixo), ajusta levemente o giro no pivô da mão
        # caso algum quadro extremo encoste na borda 88×128 (mantém a empunhadura travada no punho).
        if is_grace_wpn != is_grace_arm:
            bb = wpn.getbbox()
            if bb and (bb[0] <= 0 or bb[1] <= 0 or bb[2] >= W or bb[3] >= H):
                fitted = False
                for mag in range(6, 126, 6):
                    for sign in (1.0, -1.0):
                        cand = _xform_part(p_arm["weapon"], wr_wpn_src, base_wpn_dx, base_wpn_dy, base_wpn_ang + sign * mag)
                        cbb = cand.getbbox()
                        if cbb and cbb[0] >= 1 and cbb[1] >= 1 and cbb[2] <= W - 1 and cbb[3] <= H - 1:
                            wpn = cand
                            fitted = True
                            break
                    if fitted:
                        break
                if not fitted:
                    # Fallback suave para armas longas (ex.: cajado 109 px em windup extremo):
                    # aproxima levemente a haste para dentro do quadro 88×128 preservando o gesto vertical.
                    for dx_s in (0.0, -6.0, -12.0, -18.0, 6.0):
                        for dy_s in (0.0, 12.0, 24.0, 36.0, -12.0):
                            for ang_t in (0.0, -20.0, 20.0, -35.0, 35.0):
                                cand = _xform_part(p_arm["weapon"], wr_wpn_src, base_wpn_dx + dx_s, base_wpn_dy + dy_s, ang_t)
                                cbb = cand.getbbox()
                                if cbb and cbb[0] >= 1 and cbb[1] >= 1 and cbb[2] <= W - 1 and cbb[3] <= H - 1:
                                    wpn = cand
                                    fitted = True
                                    break
                            if fitted:
                                break
                        if fitted:
                            break
    else:
        wpn = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wpn_n = _subpart_normal(wpn, "weapon")

    # Nunca vaza `corpo_base` por trás de armadura completa (corrige Pins 1 e 2: zero roupas sobrepostas!).
    under_base = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    fx_im = _draw_fx_overlay(sk, pose.fx, is_grace_wpn)

    # Ordem de empilhamento 2.5D correta (trás -> frente) com normal map volumétrico por subparte!
    if pose.wpn_in_front:
        stack: list[tuple[str, str, Image.Image]] = [
            ("torso", "coat_r", coat_r),
            ("calcas", "leg_r_up", leg_r_up),
            ("calcas", "leg_r_lo", leg_r_lo),
            ("sapatos", "boot_r", boot_r),
            ("calcas", "leg_l_up", leg_l_up),
            ("calcas", "leg_l_lo", leg_l_lo),
            ("sapatos", "boot_l", boot_l),
            ("corpo_base", "torso", under_base),
            ("torso", "coat_l", coat_l),
            ("torso", "torso", torso),
            ("cabeca", "cabeca", head_im),
            ("arma", "weapon", wpn),
            ("bracos", "arm_r", arm_r),
            ("bracos", "arm_l", arm_l),
            ("fx", "fx", fx_im),
        ]
    else:
        stack = [
            ("torso", "coat_r", coat_r),
            ("calcas", "leg_r_up", leg_r_up),
            ("calcas", "leg_r_lo", leg_r_lo),
            ("sapatos", "boot_r", boot_r),
            ("calcas", "leg_l_up", leg_l_up),
            ("calcas", "leg_l_lo", leg_l_lo),
            ("sapatos", "boot_l", boot_l),
            ("corpo_base", "torso", under_base),
            ("arma", "weapon", wpn),
            ("bracos", "arm_r", arm_r),
            ("torso", "coat_l", coat_l),
            ("torso", "torso", torso),
            ("cabeca", "cabeca", head_im),
            ("bracos", "arm_l", arm_l),
            ("fx", "fx", fx_im),
        ]

    comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    comp_n = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cpx = comp.load()
    cnpx = comp_n.load()
    slot_map = [""] * (W * H)
    for sl, kind, im_layer in stack:
        bb = im_layer.getbbox()
        if not bb:
            continue
        im_norm = wpn_n if kind == "weapon" else _subpart_normal(im_layer, kind)
        lpx = im_layer.load()
        npx = im_norm.load()
        for y in range(bb[1], bb[3]):
            for x in range(bb[0], bb[2]):
                rgba = lpx[x, y]
                if rgba[3] > 0:
                    cpx[x, y] = (rgba[0], rgba[1], rgba[2], 255)
                    cnpx[x, y] = npx[x, y]
                    slot_map[y * W + x] = sl

    # Separa camadas finais por slot (exatamente os pixels visíveis de cada slot -> soma == composto!)
    layers: dict[str, Image.Image] = {s: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for s in SLOTS}
    layers_n: dict[str, Image.Image] = {s: Image.new("RGBA", (W, H), (0, 0, 0, 0)) for s in SLOTS}
    lpx_out = {s: im.load() for s, im in layers.items()}
    lnpx_out = {s: im.load() for s, im in layers_n.items()}
    for y in range(H):
        for x in range(W):
            rgba = cpx[x, y]
            if rgba[3] > 0:
                sl = slot_map[y * W + x]
                lpx_out[sl][x, y] = rgba
                lnpx_out[sl][x, y] = cnpx[x, y]

    _post_clean(comp, slot_map, layers, comp_n, layers_n)

    # Verificação obrigatória pixel-artist §5: soma das camadas == sprite composto (0 px diff)
    recomposed = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for sl in SLOTS:
        recomposed.alpha_composite(layers[sl])
    if recomposed.tobytes() != comp.tobytes():
        raise AssertionError("Recomposicao das camadas modulares divergiu do sprite composto!")

    bones = draw_bones_layer(sk)
    return comp, comp_n, layers, layers_n, wpn, wpn_n, bones, sk


def render_pose(
    loadout: dict[str, str],
    pose: PuppetPose,
) -> tuple[Image.Image, dict[str, Image.Image], Image.Image, dict[str, tuple[float, float]]]:
    """Compatibilidade: retorna (composto, camadas_por_slot, camada_bones, skeleton_joints)."""
    comp, _comp_n, layers, _layers_n, _wpn, _wpn_n, bones, sk = render_pose_full(loadout, pose)
    return comp, layers, bones, sk
