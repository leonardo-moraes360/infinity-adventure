#!/usr/bin/env python3
"""Gerador Síntese 5 (72 ppu) — Seção 1 do Cenário (Itens de Cena Interativos).

Produz em pixel art pictórica por camadas (alfa binário, paleta mestre estrita
`docs/arte/itens_v2/paleta_itens.gpl`, normal maps OpenGL `_n.png` e JSON canônico
`pixelsPerUnit: 72` alinhado aos Vagantes, NPCs e Fauna DEF):

  1. Flora coletável + estados esgotados (COL-01 · FLO-01..03, FLO-08..09):
     - assets/art/props/arvore_carvalho.{png,_n.png,.json}
     - assets/art/props/arvore_carvalho_esgotado.{png,_n.png,.json}
     - assets/art/props/arvore_pinheiro.{png,_n.png,.json}
     - assets/art/props/arvore_pinheiro_esgotado.{png,_n.png,.json}
     - assets/art/props/arvore_frutifera.{png,_n.png,.json}
     - assets/art/props/arvore_frutifera_esgotado.{png,_n.png,.json}
     - assets/art/props/arbusto.{png,_n.png,.json}
     - assets/art/props/arbusto_esgotado.{png,_n.png,.json}
     - assets/art/props/arbusto_frutifero.{png,_n.png,.json}
     - assets/art/props/arbusto_frutifero_esgotado.{png,_n.png,.json}

  2. Pesca e Armadilha (COL-05 · VFX-12):
     - assets/art/fx/pesca_boia.{png,_n.png,.json}   (tags: boia 4q, fisgada 3q)
     - assets/art/fx/armadilha.{png,_n.png,.json}    (tags: armada 1q, disparada 1q)

Uso:
    python3 tools/art/cenario_sec1.py
"""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PROPS_DIR = ROOT / "assets" / "art" / "props"
FX_DIR = ROOT / "assets" / "art" / "fx"
PREVIEW_DIR = ROOT / "docs" / "arte" / "cenario" / "sec1"
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"

PPU = 72

# Direção única de luz (alto-esquerda, frente) — convenção OpenGL (+X dir, +Y cima, +Z câmera)
_LN = math.sqrt(0.58**2 + 0.68**2 + 0.45**2)
LX, LY, LZ = -0.58 / _LN, 0.68 / _LN, 0.45 / _LN


def _hex(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


OUTLINE = _hex("#17100f")

# Todas as cores verificadas 100% em docs/arte/itens_v2/paleta_itens.gpl
RAMPS: dict[str, list[tuple[int, int, int]]] = {
    # Carvalho: atmosfera de floresta sombria Síntese 5 (destaque oliva quente -> fenda verde-noite)
    "oak": [
        _hex("#8ea05a"),  # 0 destaque sol
        _hex("#7d904f"),  # 1 luz
        _hex("#6c8044"),  # 2 base clara
        _hex("#5d6f3c"),  # 3 base
        _hex("#4e5e34"),  # 4 meia-sombra
        _hex("#424e2f"),  # 5 sombra
        _hex("#363f2a"),  # 6 sombra funda
        _hex("#243e20"),  # 7 fenda escura
    ],
    # Pinheiro nórdico: agulhas frias e escuras com grande contraste sob cada saia
    "pine": [
        _hex("#6a9a4a"),
        _hex("#5a8a40"),
        _hex("#4a7a36"),
        _hex("#3f6a30"),
        _hex("#345a2a"),
        _hex("#2c4c25"),
        _hex("#243e20"),
        _hex("#1f242f"),
    ],
    # Macieira de pomar: ligeiramente mais viva que o carvalho silvestre, mantendo tons contidos
    "orchard": [
        _hex("#9ccf62"),
        _hex("#8ea05a"),
        _hex("#74a84a"),
        _hex("#5d6f3c"),
        _hex("#4e5e34"),
        _hex("#3f6a30"),
        _hex("#345a2a"),
        _hex("#243e20"),
    ],
    # Folha de arbusto de bagas (densa e escura para as bagas saltarem)
    "berry_leaf": [
        _hex("#6c8044"),
        _hex("#5d6f3c"),
        _hex("#4e5e34"),
        _hex("#3f6a30"),
        _hex("#345a2a"),
        _hex("#2c4c25"),
        _hex("#243e20"),
        _hex("#1f242f"),
    ],
    # Casca envelhecida de carvalho (marrom-acinzentado profundo, sem laranja artificial)
    "bark": [
        _hex("#8a6a3c"),  # 0 crista seca iluminada
        _hex("#7a4a2a"),  # 1 luz
        _hex("#643c23"),  # 2 base
        _hex("#4f2e1c"),  # 3 meia-sombra
        _hex("#42271b"),  # 4 sombra
        _hex("#36201a"),  # 5 sulco escuro
        _hex("#281d17"),  # 6 fissura
        _hex("#1f1917"),  # 7 fenda profunda
    ],
    # Casca avermelhada de pinheiro
    "pine_bark": [
        _hex("#8d5930"),
        _hex("#7a4a26"),
        _hex("#663c1f"),
        _hex("#522f18"),
        _hex("#462716"),
        _hex("#3a2014"),
        _hex("#2a1e16"),
        _hex("#1f1917"),
    ],
    # Cerne / madeira recém-cortada
    "heartwood": [
        _hex("#efe4c8"),
        _hex("#e0d0a4"),
        _hex("#d4c297"),
        _hex("#c8b48a"),
        _hex("#b19c75"),
        _hex("#9a8460"),
        _hex("#847052"),
        _hex("#6e5c44"),
    ],
    # Frutos carmesim (maçãs e bagas)
    "fruit": [
        _hex("#f4ecdc"),
        _hex("#d0504a"),
        _hex("#bc433f"),
        _hex("#a83634"),
        _hex("#912d32"),
        _hex("#7a2430"),
        _hex("#661f2d"),
        _hex("#521a2a"),
    ],
    # Ferro forjado escuro de trincheira
    "iron": [
        _hex("#c2cdd4"),  # 0 fio especular
        _hex("#89949e"),  # 1 aresta iluminada
        _hex("#6a7480"),  # 2 base clara
        _hex("#58606d"),  # 3 base ferro
        _hex("#464c5a"),  # 4 meia-sombra
        _hex("#2d364e"),  # 5 sombra fria
        _hex("#262832"),  # 6 ferro escuro
        _hex("#1f242f"),  # 7 oclusão
    ],
    # Latão envelhecido
    "brass": [
        _hex("#f0d890"),
        _hex("#e0c478"),
        _hex("#d0b060"),
        _hex("#b89850"),
        _hex("#a08040"),
        _hex("#876a38"),
        _hex("#6e5430"),
        _hex("#463218"),
    ],
    # Cortiça / madeira da boia
    "cork": [
        _hex("#e0d0a4"),
        _hex("#c8b48a"),
        _hex("#a8844a"),
        _hex("#8a6a3c"),
        _hex("#7a5c33"),
        _hex("#584021"),
        _hex("#463218"),
        _hex("#36201a"),
    ],
    # Água / espuma / anéis de pesca
    "water": [
        _hex("#edf2f5"),  # 0 espuma branca
        _hex("#d8fff6"),  # 1 espuma ciano
        _hex("#a1efe7"),  # 2 crista clara
        _hex("#6ae0d8"),  # 3 anel claro
        _hex("#4cc0c0"),  # 4 anel médio
        _hex("#2ea0a8"),  # 5 água iluminada
        _hex("#4a5a7a"),  # 6 água ardósia
        _hex("#2d364e"),  # 7 sombra d'água
    ],
}


def _verify_ramps_in_gpl() -> set[tuple[int, int, int]]:
    pal: set[tuple[int, int, int]] = set()
    for line in PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        p = line.strip().split()
        if len(p) >= 3 and p[0].isdigit():
            pal.add((int(p[0]), int(p[1]), int(p[2])))
    missing = []
    for name, cols in RAMPS.items():
        for c in cols:
            if c not in pal:
                missing.append((name, c))
    if OUTLINE not in pal:
        missing.append(("outline", OUTLINE))
    if missing:
        raise ValueError(f"Cores fora de paleta_itens.gpl: {missing}")
    return pal


# ---------------------------------------------------------------------------
# Buffer pictórico puro Python (Albedo + Normal OpenGL + Máscara + Material)
# ---------------------------------------------------------------------------

class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        n = w * h
        self.rgb: list[tuple[int, int, int]] = [(0, 0, 0)] * n
        self.alpha: bytearray = bytearray(n)
        self.nrm: list[tuple[float, float, float]] = [(0.0, 0.0, 1.0)] * n
        self.ramp_id: list[str] = [""] * n
        self.tone: list[int] = [0] * n

    def put(self, x: int, y: int, ramp: str, idx: int, nx: float, ny: float, nz: float) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            cols = RAMPS[ramp]
            idx = 0 if idx < 0 else (len(cols) - 1 if idx >= len(cols) else idx)
            k = y * self.w + x
            self.rgb[k] = cols[idx]
            self.alpha[k] = 1
            ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
            self.nrm[k] = (nx / ln, ny / ln, nz / ln)
            self.ramp_id[k] = ramp
            self.tone[k] = idx

    def put_raw(self, x: int, y: int, rgb: tuple[int, int, int], nx: float, ny: float, nz: float, ramp: str = "bark", tone: int = 7) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            k = y * self.w + x
            self.rgb[k] = rgb
            self.alpha[k] = 1
            ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
            self.nrm[k] = (nx / ln, ny / ln, nz / ln)
            self.ramp_id[k] = ramp
            self.tone[k] = tone

    def darken_coords(self, coords: list[tuple[int, int]], steps: int = 1) -> None:
        w, h = self.w, self.h
        alpha = self.alpha
        ramp_id = self.ramp_id
        tone = self.tone
        rgb = self.rgb
        for x, y in coords:
            if 0 <= x < w and 0 <= y < h:
                k = y * w + x
                if alpha[k]:
                    rn = ramp_id[k]
                    if rn:
                        cols = RAMPS[rn]
                        nt = min(len(cols) - 1, tone[k] + steps)
                        tone[k] = nt
                        rgb[k] = cols[nt]

    @staticmethod
    def shade_to_idx(ndotl: float, ramp_len: int = 8, bias: float = 0.0) -> int:
        v = ndotl * 0.56 + 0.44 + bias
        if v < 0.0:
            v = 0.0
        elif v > 1.0:
            v = 1.0
        idx = int(round((1.0 - v) * (ramp_len - 1)))
        return 0 if idx < 0 else (ramp_len - 1 if idx >= ramp_len else idx)

    def paint_branch(
        self,
        pts: list[tuple[float, float]],
        r0: float,
        r1: float,
        ramp: str = "bark",
        ridge_freq: float = 0.85,
        ridge_phase: float = 0.0,
        moss_near_ground: float | None = None,
        bias: float = 0.0,
        steps: int = 64,
        clip_y_min: float | None = None,
        clip_y_max: float | None = None,
        canopy_shadow_y: float | None = None,
    ) -> None:
        if len(pts) < 2:
            return
        samples: list[tuple[float, float, float, float]] = []
        for i in range(steps + 1):
            t = i / float(steps)
            if len(pts) == 2:
                x = pts[0][0] * (1.0 - t) + pts[1][0] * t
                y = pts[0][1] * (1.0 - t) + pts[1][1] * t
            elif len(pts) == 3:
                u = 1.0 - t
                x = u * u * pts[0][0] + 2.0 * u * t * pts[1][0] + t * t * pts[2][0]
                y = u * u * pts[0][1] + 2.0 * u * t * pts[1][1] + t * t * pts[2][1]
            else:
                u = 1.0 - t
                x = u**3 * pts[0][0] + 3 * u * u * t * pts[1][0] + 3 * u * t * t * pts[2][0] + t**3 * pts[3][0]
                y = u**3 * pts[0][1] + 3 * u * u * t * pts[1][1] + 3 * u * t * t * pts[2][1] + t**3 * pts[3][1]
            rad = max(0.45, r0 * (1.0 - t) + r1 * t)
            samples.append((x, y, rad, t))

        n_s = len(samples)
        tang: list[tuple[float, float]] = []
        for i in range(n_s):
            if i == 0:
                tx, ty = samples[1][0] - samples[0][0], samples[1][1] - samples[0][1]
            elif i == n_s - 1:
                tx, ty = samples[-1][0] - samples[-2][0], samples[-1][1] - samples[-2][1]
            else:
                tx, ty = samples[i + 1][0] - samples[i - 1][0], samples[i + 1][1] - samples[i - 1][1]
            tl = math.hypot(tx, ty) + 1e-8
            tang.append((tx / tl, ty / tl))

        rmax = max(r0, r1) + 2.0
        x0 = max(1, int(math.floor(min(s[0] for s in samples) - rmax)))
        x1 = min(self.w - 2, int(math.ceil(max(s[0] for s in samples) + rmax)))
        y0 = max(1, int(math.floor(min(s[1] for s in samples) - rmax)))
        y1 = min(self.h - 2, int(math.ceil(max(s[1] for s in samples) + rmax)))

        for py in range(y0, y1 + 1):
            pyf = py + 0.5
            if clip_y_min is not None and pyf < clip_y_min:
                continue
            if clip_y_max is not None and pyf > clip_y_max:
                continue
            for px in range(x0, x1 + 1):
                pxf = px + 0.5
                best_ratio = 99.0
                bi = -1
                bdx = bdy = 0.0
                for i, (sx, sy, srad, _st) in enumerate(samples):
                    dx = pxf - sx
                    dy = pyf - sy
                    if abs(dx) > srad + 1.0 or abs(dy) > srad + 1.0:
                        continue
                    ratio = math.hypot(dx, dy) / srad
                    if ratio < best_ratio:
                        best_ratio = ratio
                        bi = i
                        bdx, bdy = dx, dy
                if bi < 0 or best_ratio > 1.0:
                    continue
                sx, sy, srad, t_val = samples[bi]
                tx, ty = tang[bi]
                perpx, perpy = -ty, tx
                if perpx < 0.0:
                    perpx, perpy = -perpx, -perpy
                signed = max(-1.0, min(1.0, (bdx * perpx + bdy * perpy) / srad))
                nx = signed * 0.86
                ny = -ty * 0.14 + (1.0 - abs(signed)) * 0.10
                nz = math.sqrt(max(0.08, 1.0 - min(0.92, nx * nx + ny * ny)))
                # Sulcos verticais profundos de casca (estilo front_clareira_da_lua)
                groove = math.sin(signed * srad * ridge_freq + math.sin(t_val * 5.0 + ridge_phase) * 0.85 + ridge_phase)
                bark_mod = 0.16 if groove > 0.45 else (-0.26 if groove < -0.42 else 0.0)
                ndotl = nx * LX + ny * LY + nz * LZ + bark_mod
                # Sombra forte da copa sobre a parte alta do tronco
                if canopy_shadow_y is not None and pyf < canopy_shadow_y:
                    depth = min(1.0, (canopy_shadow_y - pyf) / 26.0)
                    ndotl -= 0.42 * depth
                use_ramp = ramp
                # Musgo sutil apenas no encontro das raízes com o chão (lado esquerdo)
                if moss_near_ground is not None and pyf > moss_near_ground - 9.0 and signed < 0.10:
                    m_val = math.sin(pxf * 0.55 + pyf * 0.35 + ridge_phase) + (pyf - (moss_near_ground - 9.0)) * 0.08
                    if m_val > 0.72:
                        use_ramp = "oak"
                        ndotl -= 0.18
                rlen = len(RAMPS[use_ramp])
                idx = self.shade_to_idx(ndotl, rlen, bias=bias)
                if signed > 0.80 and ndotl < 0.05:
                    idx = rlen - 1
                self.put(px, py, use_ramp, idx, nx, ny, nz)

    def paint_leaf_clump(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp: str,
        seed: int,
        global_light: float = 0.0,
        cast_shadow: bool = True,
        lobes: int = 11,
        under_rim: bool = True,
        droop: float = 0.0,
    ) -> None:
        rng = random.Random(seed)
        sub_blobs: list[tuple[float, float, float, float]] = [(cx, cy, rx * 0.84, ry * 0.82)]
        for i in range(lobes):
            ang = (2.0 * math.pi * i / lobes) + rng.uniform(-0.24, 0.24)
            dist = rng.uniform(0.46, 0.80)
            bx = cx + math.cos(ang) * rx * dist
            by = cy + math.sin(ang) * ry * dist + (droop * max(0.0, math.sin(ang)))
            brx = rng.uniform(0.30, 0.46) * rx
            bry = rng.uniform(0.28, 0.44) * ry
            sub_blobs.append((bx, by, brx, bry))

        for _ in range(max(4, lobes // 2)):
            ang = rng.uniform(0.0, 2.0 * math.pi)
            bx = cx + math.cos(ang) * rx * rng.uniform(0.72, 0.95)
            by = cy + math.sin(ang) * ry * rng.uniform(0.66, 0.90) + (droop * max(0.0, math.sin(ang)))
            br = rng.uniform(2.5, max(3.1, min(rx, ry) * 0.26))
            sub_blobs.append((bx, by, br, br * 0.86))

        x0 = max(2, int(math.floor(cx - rx * 1.48)))
        x1 = min(self.w - 3, int(math.ceil(cx + rx * 1.48)))
        y0 = max(2, int(math.floor(cy - ry * 1.48)))
        y1 = min(self.h - 3, int(math.ceil(cy + ry * 1.48 + droop)))

        inside_set: set[tuple[int, int]] = set()
        pixel_data: list[tuple[int, int, float, float, float, float, float]] = []
        inv_rx = 1.0 / max(rx, 1.0)
        inv_ry = 1.0 / max(ry, 1.0)

        for py in range(y0, y1 + 1):
            pyf = py + 0.5
            gy = max(-1.0, min(1.0, (pyf - cy) * inv_ry))
            for px in range(x0, x1 + 1):
                pxf = px + 0.5
                best_d = 99.0
                blx = bly = 0.0
                for bx, by, brx, bry in sub_blobs:
                    dx = pxf - bx
                    if abs(dx) > brx:
                        continue
                    dy = pyf - by
                    if abs(dy) > bry:
                        continue
                    ux = dx / brx
                    uy = dy / bry
                    d = math.hypot(ux, uy)
                    if d < best_d:
                        best_d = d
                        blx, bly = ux, uy
                if best_d <= 1.0:
                    inside_set.add((px, py))
                    gx = max(-1.0, min(1.0, (pxf - cx) * inv_rx))
                    nx = max(-0.92, min(0.92, gx * 0.58 + blx * 0.38))
                    ny = max(-0.88, min(0.92, (-gy) * 0.62 + (-bly) * 0.36 + 0.08))
                    nz = math.sqrt(max(0.12, 1.0 - min(0.88, nx * nx + ny * ny)))
                    # Facetas orgânicas de grupos de folhas (maior contraste luz/sombra)
                    wave = (
                        math.sin(pxf * 0.38 + pyf * 0.22 + seed * 1.7) * 0.11
                        + math.cos(pxf * 0.23 - pyf * 0.35 + seed * 0.9) * 0.08
                    )
                    ndotl = nx * LX + ny * LY + nz * LZ + wave + global_light
                    pixel_data.append((px, py, ndotl, nx, ny, nz, gy))

        if cast_shadow:
            sh_coords = [(px + 2, py + 3) for px, py in inside_set if (px + 2, py + 3) not in inside_set]
            self.darken_coords(sh_coords, steps=2)

        rlen = len(RAMPS[ramp])
        for px, py, ndotl, nx, ny, nz, gy in pixel_data:
            idx = self.shade_to_idx(ndotl, rlen, bias=-0.04)
            if under_rim:
                if (px, py + 1) not in inside_set or ((px + 1, py) not in inside_set and gy > 0.10):
                    idx = min(rlen - 1, max(idx + 2, rlen - 2))
                elif (px, py + 2) not in inside_set and gy > 0.20:
                    idx = min(rlen - 1, idx + 1)
            self.put(px, py, ramp, idx, nx, ny, nz)

    def paint_pine_tier(
        self,
        cx: float,
        cy: float,
        half_w: float,
        tier_h: float,
        ramp: str,
        seed: int,
        global_light: float = 0.0,
    ) -> None:
        """Camada de galhos de pinheiro em leque largo com pontas de agulhas serrilhadas."""
        rng = random.Random(seed)
        # Cada saia é formada por 5 a 9 ramos irradiando para fora-baixo (em vez de gotas verticais!)
        n_boughs = max(5, int(round(half_w / 5.4)) | 1)  # ímpar para ramo central
        inside_set: set[tuple[int, int]] = set()
        pixel_data: list[tuple[int, int, float, float, float, float]] = []

        # Descreve polígonos orgânicos / triângulos irregulares de agulhas por ramo
        boughs: list[tuple[float, float, float, float, float, float]] = []
        for i in range(n_boughs):
            u = (i / float(max(1, n_boughs - 1))) * 2.0 - 1.0  # -1..1
            # Origem perto do eixo central, ponta projetada para fora e para baixo
            sx = cx + u * half_w * 0.28
            sy = cy + (1.0 - abs(u)) * 3.0
            ex = cx + u * half_w * rng.uniform(0.92, 1.08)
            # Ramos centrais caem um pouco mais baixo (perspectiva 35°), pontas laterais arqueiam para fora
            ey = cy + tier_h * (0.68 + 0.34 * (1.0 - u * u)) + rng.uniform(-1.8, 2.2)
            bw = max(4.2, (half_w / float(n_boughs)) * rng.uniform(1.35, 1.65))
            boughs.append((sx, sy, ex, ey, bw, u))

        x0 = max(2, int(math.floor(cx - half_w * 1.25)))
        x1 = min(self.w - 3, int(math.ceil(cx + half_w * 1.25)))
        y0 = max(2, int(math.floor(cy - tier_h * 0.38)))
        y1 = min(self.h - 3, int(math.ceil(cy + tier_h * 1.28)))

        inv_hw = 1.0 / max(half_w, 1.0)
        inv_th = 1.0 / max(tier_h, 1.0)

        for py in range(y0, y1 + 1):
            pyf = py + 0.5
            gy = max(-1.0, min(1.0, (pyf - cy) * inv_th))
            for px in range(x0, x1 + 1):
                pxf = px + 0.5
                best_d = 99.0
                best_u = 0.0
                best_t = 0.5
                for sx, sy, ex, ey, bw, u_pos in boughs:
                    vx, vy = ex - sx, ey - sy
                    vlen2 = vx * vx + vy * vy + 1e-6
                    t = ((pxf - sx) * vx + (pyf - sy) * vy) / vlen2
                    if t < -0.15 or t > 1.08:
                        continue
                    tc = max(0.0, min(1.0, t))
                    qx = sx + vx * tc
                    qy = sy + vy * tc
                    # Largura afunila suavemente até a ponta serrilhada de agulha
                    serr = 1.0 + 0.22 * math.sin(tc * 11.0 + u_pos * 4.0 + seed)
                    rad = max(1.3, bw * (1.08 - 0.80 * tc) * serr)
                    dx = pxf - qx
                    dy = pyf - qy
                    d = math.hypot(dx, dy) / rad
                    if d < best_d:
                        best_d = d
                        best_u = u_pos
                        best_t = tc
                if best_d <= 1.0:
                    inside_set.add((px, py))
                    gx = max(-1.0, min(1.0, (pxf - cx) * inv_hw))
                    nx = max(-0.92, min(0.92, gx * 0.68 + best_u * 0.24))
                    # Topo do ramo aponta para cima, ponta caída inclina para baixo
                    ny = max(-0.78, min(0.92, (0.58 - best_t * 0.72) + (-gy) * 0.25))
                    nz = math.sqrt(max(0.14, 1.0 - min(0.86, nx * nx + ny * ny)))
                    # Textura de agulhas em tufos diagonais
                    needle = math.sin((pxf - cx) * 0.48 - (pyf - cy) * 0.36 + seed) * 0.10
                    ndotl = nx * LX + ny * LY + nz * LZ + needle + global_light
                    pixel_data.append((px, py, ndotl, nx, ny, nz))

        # Sombra profunda projetada sobre a camada de baixo
        sh_coords = [(px + 1, py + 3) for px, py in inside_set if (px + 1, py + 3) not in inside_set]
        sh_coords += [(px + 2, py + 4) for px, py in inside_set if (px + 2, py + 4) not in inside_set]
        self.darken_coords(sh_coords, steps=2)

        rlen = len(RAMPS[ramp])
        for px, py, ndotl, nx, ny, nz in pixel_data:
            idx = self.shade_to_idx(ndotl, rlen, bias=-0.04)
            if (px, py + 1) not in inside_set:
                idx = min(rlen - 1, max(idx + 2, rlen - 2))
            self.put(px, py, ramp, idx, nx, ny, nz)

    def paint_sphere_detail(self, cx: float, cy: float, r: float, ramp: str = "fruit", pocket_ao: bool = True) -> None:
        x0 = max(1, int(math.floor(cx - r - 2)))
        x1 = min(self.w - 2, int(math.ceil(cx + r + 2)))
        y0 = max(1, int(math.floor(cy - r - 2)))
        y1 = min(self.h - 2, int(math.ceil(cy + r + 2)))

        if pocket_ao:
            ao_coords = []
            for py in range(y0, y1 + 1):
                for px in range(x0, x1 + 1):
                    d = math.hypot(px + 0.5 - (cx + 0.6), py + 0.5 - (cy + 0.9))
                    if r < d <= r + 1.55:
                        ao_coords.append((px, py))
            self.darken_coords(ao_coords, steps=2)

        rlen = len(RAMPS[ramp])
        for py in range(y0, y1 + 1):
            for px in range(x0, x1 + 1):
                ux = (px + 0.5 - cx) / max(r, 0.5)
                uy = (py + 0.5 - cy) / max(r, 0.5)
                if ux * ux + uy * uy > 1.0:
                    continue
                nx = ux * 0.86
                ny = -uy * 0.86
                nz = math.sqrt(max(0.08, 1.0 - min(0.92, nx * nx + ny * ny)))
                ndotl = nx * LX + ny * LY + nz * LZ
                if ndotl > 0.82 and r >= 2.2:
                    idx = 0
                else:
                    idx = 1 + self.shade_to_idx(ndotl, rlen - 1, bias=0.08)
                self.put(px, py, ramp, idx, nx, ny, nz)

    def paint_cut_ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp: str = "heartwood",
        bark_ramp: str = "bark",
        tilt: float = 0.0,
    ) -> None:
        x0 = max(1, int(math.floor(cx - rx - 2)))
        x1 = min(self.w - 2, int(math.ceil(cx + rx + 2)))
        y0 = max(1, int(math.floor(cy - ry - 3)))
        y1 = min(self.h - 2, int(math.ceil(cy + ry + 3)))
        ct, st = math.cos(tilt), math.sin(tilt)
        for py in range(y0, y1 + 1):
            for px in range(x0, x1 + 1):
                dx = px + 0.5 - cx
                dy = py + 0.5 - cy
                rxp = dx * ct + dy * st
                ryp = -dx * st + dy * ct
                u = rxp / max(rx, 1.0)
                v = ryp / max(ry, 1.0)
                ang = math.atan2(v, u)
                wob = 1.0 + 0.05 * math.sin(ang * 3.0 + 0.5) + 0.04 * math.cos(ang * 5.0)
                d = math.hypot(u, v) / wob
                if d > 1.0:
                    continue
                if d > 0.84:
                    bidx = 1 if (u - v) < 0.0 else 5
                    self.put(px, py, bark_ramp, bidx, u * 0.5, 0.65, 0.55)
                else:
                    ring = math.sin(d * 18.0)
                    crack = abs(ang - 0.85) < 0.09 and d < 0.60
                    base = 1 if (u * 0.4 + v * 0.3) < -0.1 else (2 if (u * 0.4 + v * 0.3) < 0.25 else 4)
                    if ring < -0.35:
                        base += 1
                    if d < 0.24:
                        base += 2
                    if crack:
                        base = 6
                    self.put(px, py, ramp, min(7, base), -math.sin(tilt) * 0.35, 0.82, 0.45)

    def finish(self, outline_dark: tuple[int, int, int] = OUTLINE, fill_small_holes: int = 24) -> tuple[Image.Image, Image.Image]:
        w, h = self.w, self.h
        a = self.alpha
        kill = []
        for y in range(1, h - 1):
            row = y * w
            for x in range(1, w - 1):
                k = row + x
                if a[k] and not (a[k - 1] or a[k + 1] or a[k - w] or a[k + w]):
                    kill.append(k)
        for k in kill:
            a[k] = 0
            self.rgb[k] = (0, 0, 0)

        if fill_small_holes > 0:
            self._fill_holes(fill_small_holes)

        sil = bytearray(a)
        out_rgb = list(self.rgb)
        out_a = bytearray(a)
        out_nrm = list(self.nrm)

        for y in range(1, h - 1):
            row = y * w
            for x in range(1, w - 1):
                k = row + x
                if sil[k]:
                    continue
                viz = []
                if sil[k + 1]:
                    viz.append((y, x + 1))
                if sil[k - 1]:
                    viz.append((y, x - 1))
                if sil[k + w]:
                    viz.append((y + 1, x))
                if sil[k - w]:
                    viz.append((y - 1, x))
                if not viz:
                    continue
                lit_side = any(vy > y or vx > x for vy, vx in viz) and not any(vy < y for vy, vx in viz)
                vy, vx = viz[0]
                rn = self.ramp_id[vy * w + vx]
                col = RAMPS[rn][-1] if (lit_side and rn in RAMPS) else outline_dark
                out_rgb[k] = col
                out_a[k] = 1
                ox = sum(x - vx2 for _, vx2 in viz)
                oy = sum(vy2 - y for vy2, _ in viz)
                nx, ny, nz = ox * 0.55, oy * 0.55, 0.62
                ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
                out_nrm[k] = (nx / ln, ny / ln, nz / ln)

        # Fecha eventuais bolsas minúsculas criadas pelo encontro de contornos de galhos próximos
        if fill_small_holes > 0:
            self.alpha = out_a
            self.rgb = out_rgb
            self.nrm = out_nrm
            self._fill_holes(fill_small_holes)
            out_a, out_rgb, out_nrm = self.alpha, self.rgb, self.nrm

        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        nm = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ipx = im.load()
        npx = nm.load()
        for y in range(h):
            row = y * w
            for x in range(w):
                k = row + x
                if out_a[k]:
                    r, g, b = out_rgb[k]
                    ipx[x, y] = (r, g, b, 255)
                    nx, ny, nz = out_nrm[k]
                    npx[x, y] = (
                        max(0, min(255, int(round((nx * 0.5 + 0.5) * 255.0)))),
                        max(0, min(255, int(round((ny * 0.5 + 0.5) * 255.0)))),
                        max(0, min(255, int(round((nz * 0.5 + 0.5) * 255.0)))),
                        255,
                    )
        return im, nm

    def _fill_holes(self, max_size: int) -> None:
        w, h = self.w, self.h
        a = self.alpha
        outside = bytearray(w * h)
        stack: list[tuple[int, int]] = []
        for x in range(w):
            if not a[x]:
                outside[x] = 1
                stack.append((0, x))
            b = (h - 1) * w + x
            if not a[b]:
                outside[b] = 1
                stack.append((h - 1, x))
        for y in range(h):
            l = y * w
            if not a[l] and not outside[l]:
                outside[l] = 1
                stack.append((y, 0))
            r = y * w + (w - 1)
            if not a[r] and not outside[r]:
                outside[r] = 1
                stack.append((y, w - 1))
        while stack:
            cy, cx = stack.pop()
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w:
                    nk = ny * w + nx
                    if not a[nk] and not outside[nk]:
                        outside[nk] = 1
                        stack.append((ny, nx))
        vis = bytearray(w * h)
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                k = y * w + x
                if a[k] or outside[k] or vis[k]:
                    continue
                comp: list[tuple[int, int]] = []
                st = [(y, x)]
                vis[k] = 1
                while st:
                    cy, cx = st.pop()
                    comp.append((cy, cx))
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w:
                            nk = ny * w + nx
                            if not a[nk] and not outside[nk] and not vis[nk]:
                                vis[nk] = 1
                                st.append((ny, nx))
                if len(comp) <= max_size:
                    fill_col = OUTLINE
                    fill_ramp = "oak"
                    for cy, cx in comp:
                        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and a[ny * w + nx]:
                                rn = self.ramp_id[ny * w + nx]
                                if rn in RAMPS:
                                    fill_ramp = rn
                                    fill_col = RAMPS[rn][-1]
                                break
                    for cy, cx in comp:
                        self.put_raw(cx, cy, fill_col, 0.0, 0.0, 1.0, ramp=fill_ramp, tone=7)


# ---------------------------------------------------------------------------
# 1. CARVALHO (Full + Esgotado)
# ---------------------------------------------------------------------------

def _oak_base_trunk(c: Canvas, cx: float, base_y: float, full: bool) -> None:
    ground_clip = base_y + 2.5
    top_clip = None if full else (base_y - 23.0)
    # Raízes traseiras abertas no chão
    c.paint_branch([(cx - 6, base_y - 14), (cx - 17, base_y - 5), (cx - 27, base_y - 1)], 5.6, 2.0, "bark", ridge_phase=0.4, moss_near_ground=base_y, bias=-0.16, clip_y_max=ground_clip)
    c.paint_branch([(cx + 6, base_y - 14), (cx + 18, base_y - 5), (cx + 28, base_y - 1)], 5.4, 2.0, "bark", ridge_phase=2.1, bias=-0.22, clip_y_max=ground_clip)
    if full:
        c.paint_branch(
            [(cx - 1, base_y), (cx - 3, base_y - 26), (cx + 2, base_y - 52), (cx - 1, base_y - 78)],
            13.8, 9.0, "bark", ridge_freq=0.82, ridge_phase=0.2, moss_near_ground=base_y, bias=-0.04,
            clip_y_max=ground_clip, canopy_shadow_y=base_y - 54,
        )
        c.paint_branch([(cx - 4, base_y - 64), (cx - 18, base_y - 82), (cx - 34, base_y - 94)], 6.6, 2.8, "bark", ridge_phase=1.2, bias=-0.10, canopy_shadow_y=base_y - 56)
        c.paint_branch([(cx + 3, base_y - 66), (cx + 20, base_y - 84), (cx + 36, base_y - 94)], 6.2, 2.6, "bark", ridge_phase=2.4, bias=-0.18, canopy_shadow_y=base_y - 56)
        c.paint_branch([(cx - 1, base_y - 70), (cx - 4, base_y - 90), (cx + 3, base_y - 108)], 5.2, 2.4, "bark", ridge_phase=0.7, bias=-0.12, canopy_shadow_y=base_y - 56)
    else:
        c.paint_branch(
            [(cx - 1, base_y + 1), (cx - 2, base_y - 11), (cx - 1, base_y - 25)],
            14.2, 11.4, "bark", ridge_freq=0.84, ridge_phase=0.2, moss_near_ground=base_y, bias=-0.04,
            clip_y_min=top_clip, clip_y_max=ground_clip,
        )
    # Raízes frontais assentadas no solo (sem salsicha pendurada abaixo da linha do chão!)
    c.paint_branch([(cx - 7, base_y - 13), (cx - 14, base_y - 4), (cx - 21, base_y + 1)], 5.6, 2.1, "bark", ridge_phase=0.9, moss_near_ground=base_y, bias=0.02, clip_y_max=ground_clip)
    c.paint_branch([(cx + 1, base_y - 11), (cx + 2, base_y - 3), (cx + 4, base_y + 2)], 4.8, 2.0, "bark", ridge_phase=1.6, moss_near_ground=base_y, bias=0.0, clip_y_max=ground_clip)
    c.paint_branch([(cx + 8, base_y - 13), (cx + 16, base_y - 4), (cx + 23, base_y + 1)], 5.4, 2.1, "bark", ridge_phase=2.8, bias=-0.14, clip_y_max=ground_clip)


def build_oak() -> tuple[Image.Image, Image.Image]:
    c = Canvas(160, 200)
    cx, by = 80.0, 184.0
    # Camada traseira profunda
    back_clumps = [
        (cx - 44, by - 96, 23, 18, -0.36, 101),
        (cx + 43, by - 94, 24, 19, -0.50, 102),
        (cx - 25, by - 128, 26, 20, -0.26, 103),
        (cx + 29, by - 126, 25, 20, -0.44, 104),
        (cx + 3, by - 146, 28, 20, -0.24, 105),
    ]
    for x, y, rx, ry, gl, sd in back_clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    _oak_base_trunk(c, cx, by, full=True)

    # Camada intermediária com forte contraste e assimetria de copa antiga
    mid_clumps = [
        (cx - 48, by - 110, 24, 19, -0.02, 201),
        (cx + 45, by - 107, 23, 18, -0.34, 202),
        (cx - 19, by - 93, 22, 16, -0.14, 203),
        (cx + 21, by - 95, 22, 16, -0.34, 204),
        (cx - 35, by - 136, 24, 19, 0.08, 205),
        (cx + 33, by - 133, 24, 19, -0.22, 206),
        (cx - 2, by - 115, 25, 19, -0.12, 207),
        (cx - 12, by - 152, 26, 19, 0.16, 208),
        (cx + 18, by - 147, 22, 17, -0.06, 209),
    ]
    for x, y, rx, ry, gl, sd in mid_clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=11, under_rim=True)

    # Tufos frontais esculpidos pela luz do alto-esquerda
    front_clumps = [
        (cx - 39, by - 124, 19, 15, 0.22, 301),
        (cx - 15, by - 140, 21, 16, 0.24, 302),
        (cx + 15, by - 131, 18, 14, -0.08, 303),
        (cx - 24, by - 107, 17, 13, 0.06, 304),
        (cx + 27, by - 112, 17, 13, -0.26, 305),
        (cx + 1, by - 119, 17, 13, 0.06, 306),
        (cx - 27, by - 154, 17, 13, 0.28, 307),
        (cx + 4, by - 159, 19, 14, 0.18, 308),
    ]
    for x, y, rx, ry, gl, sd in front_clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)

    return c.finish()


def build_oak_v2() -> tuple[Image.Image, Image.Image]:
    """Carvalho _2: tronco retorcido inclinado à direita + galho baixo pendente à esquerda + copa espraiada."""
    c = Canvas(160, 200)
    cx, by = 80.0, 184.0
    ground_clip = by + 2.5
    # Fundo escuro da copa (mais larga e inclinada)
    back = [
        (cx - 50, by - 88, 22, 16, -0.34, 1101),
        (cx + 46, by - 102, 24, 19, -0.50, 1102),
        (cx - 22, by - 122, 26, 20, -0.24, 1103),
        (cx + 28, by - 134, 25, 20, -0.42, 1104),
        (cx + 4, by - 144, 26, 19, -0.22, 1105),
    ]
    for x, y, rx, ry, gl, sd in back:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    # Raízes largas assimétricas + tronco arqueado + galho lateral baixo à esquerda
    c.paint_branch([(cx - 4, by - 14), (cx - 18, by - 5), (cx - 31, by - 1)], 6.0, 2.0, "bark", ridge_phase=1.1, moss_near_ground=by, bias=-0.14, clip_y_max=ground_clip)
    c.paint_branch([(cx + 6, by - 13), (cx + 16, by - 5), (cx + 24, by - 1)], 5.2, 2.0, "bark", ridge_phase=2.4, bias=-0.22, clip_y_max=ground_clip)
    c.paint_branch(
        [(cx - 2, by), (cx + 6, by - 26), (cx + 10, by - 52), (cx + 5, by - 82)],
        14.2, 9.0, "bark", ridge_freq=0.80, ridge_phase=0.9, moss_near_ground=by, bias=-0.04,
        clip_y_max=ground_clip, canopy_shadow_y=by - 56,
    )
    # Galho baixo espraiado à esquerda (assinatura forte da silhueta _2)
    c.paint_branch([(cx + 5, by - 54), (cx - 16, by - 66), (cx - 42, by - 78)], 6.8, 2.6, "bark", ridge_phase=1.7, bias=-0.06, canopy_shadow_y=by - 58)
    c.paint_branch([(cx + 8, by - 68), (cx + 26, by - 86), (cx + 40, by - 98)], 6.4, 2.6, "bark", ridge_phase=2.8, bias=-0.18, canopy_shadow_y=by - 58)
    c.paint_branch([(cx + 5, by - 74), (cx - 4, by - 96), (cx - 12, by - 114)], 5.8, 2.5, "bark", ridge_phase=0.5, bias=-0.10, canopy_shadow_y=by - 58)
    # Raízes frontais
    c.paint_branch([(cx - 8, by - 12), (cx - 16, by - 3), (cx - 23, by + 2)], 5.6, 2.1, "bark", ridge_phase=0.6, moss_near_ground=by, bias=0.04, clip_y_max=ground_clip)
    c.paint_branch([(cx + 3, by - 12), (cx + 8, by - 3), (cx + 13, by + 2)], 5.0, 2.0, "bark", ridge_phase=1.9, bias=-0.04, clip_y_max=ground_clip)
    c.paint_branch([(cx + 10, by - 11), (cx + 19, by - 3), (cx + 27, by + 1)], 5.0, 2.0, "bark", ridge_phase=3.1, bias=-0.16, clip_y_max=ground_clip)

    # Copa em dois volumes assimétricos (braço esquerdo mais baixo + cúpula direita alta)
    mid = [
        (cx - 50, by - 94, 23, 17, 0.04, 1201),
        (cx - 28, by - 102, 22, 16, -0.04, 1202),
        (cx + 46, by - 114, 24, 19, -0.34, 1203),
        (cx + 22, by - 98, 22, 16, -0.32, 1204),
        (cx - 32, by - 128, 23, 18, 0.14, 1205),
        (cx + 32, by - 138, 24, 19, -0.20, 1206),
        (cx + 2, by - 118, 26, 19, -0.10, 1207),
        (cx - 6, by - 148, 24, 18, 0.18, 1208),
        (cx + 18, by - 152, 23, 17, -0.04, 1209),
    ]
    for x, y, rx, ry, gl, sd in mid:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=11, under_rim=True)

    front = [
        (cx - 48, by - 104, 17, 13, 0.22, 1301),
        (cx - 26, by - 118, 18, 14, 0.24, 1302),
        (cx - 12, by - 140, 20, 15, 0.28, 1303),
        (cx + 14, by - 136, 19, 15, -0.02, 1304),
        (cx + 32, by - 120, 18, 14, -0.24, 1305),
        (cx + 4, by - 114, 18, 13, 0.08, 1306),
        (cx + 10, by - 156, 18, 13, 0.16, 1307),
    ]
    for x, y, rx, ry, gl, sd in front:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)
    return c.finish()


def build_oak_v3() -> tuple[Image.Image, Image.Image]:
    """Carvalho _3: tronco esguio com dupla forquilha aberta em V e coroa alta escalonada."""
    c = Canvas(160, 200)
    cx, by = 80.0, 184.0
    ground_clip = by + 2.5
    back = [
        (cx - 38, by - 108, 22, 18, -0.34, 1401),
        (cx + 38, by - 104, 22, 18, -0.48, 1402),
        (cx - 22, by - 140, 24, 20, -0.22, 1403),
        (cx + 22, by - 136, 24, 20, -0.40, 1404),
        (cx - 4, by - 160, 24, 19, -0.20, 1405),
    ]
    for x, y, rx, ry, gl, sd in back:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    # Tronco mais esguio bifurcando cedo em V bem legível
    c.paint_branch([(cx - 5, by - 13), (cx - 15, by - 4), (cx - 24, by - 1)], 5.2, 1.9, "bark", ridge_phase=0.8, moss_near_ground=by, bias=-0.14, clip_y_max=ground_clip)
    c.paint_branch([(cx + 5, by - 13), (cx + 15, by - 4), (cx + 25, by - 1)], 5.0, 1.9, "bark", ridge_phase=2.0, bias=-0.22, clip_y_max=ground_clip)
    c.paint_branch(
        [(cx, by), (cx - 2, by - 22), (cx, by - 44), (cx - 1, by - 58)],
        12.4, 9.2, "bark", ridge_freq=0.86, ridge_phase=1.3, moss_near_ground=by, bias=-0.04,
        clip_y_max=ground_clip, canopy_shadow_y=by - 54,
    )
    # Bifurcação em V nítida (troncos gêmeos subindo para a copa alta)
    c.paint_branch([(cx - 2, by - 54), (cx - 16, by - 76), (cx - 26, by - 104)], 7.2, 3.2, "bark", ridge_phase=0.5, bias=-0.04, canopy_shadow_y=by - 68)
    c.paint_branch([(cx + 2, by - 54), (cx + 16, by - 78), (cx + 26, by - 102)], 6.8, 3.0, "bark", ridge_phase=2.2, bias=-0.16, canopy_shadow_y=by - 68)
    c.paint_branch([(cx - 12, by - 78), (cx - 4, by - 98), (cx - 2, by - 118)], 4.8, 2.4, "bark", ridge_phase=1.4, bias=-0.10, canopy_shadow_y=by - 72)
    # Raízes frontais
    c.paint_branch([(cx - 6, by - 12), (cx - 12, by - 3), (cx - 18, by + 2)], 5.0, 2.0, "bark", ridge_phase=0.3, moss_near_ground=by, bias=0.02, clip_y_max=ground_clip)
    c.paint_branch([(cx + 4, by - 11), (cx + 9, by - 3), (cx + 15, by + 2)], 4.8, 1.9, "bark", ridge_phase=2.5, bias=-0.10, clip_y_max=ground_clip)

    # Copa alta escalonada em dois andares
    mid = [
        (cx - 42, by - 116, 22, 18, 0.02, 1501),
        (cx + 40, by - 112, 22, 18, -0.32, 1502),
        (cx - 18, by - 106, 19, 15, -0.14, 1503),
        (cx + 20, by - 106, 19, 15, -0.30, 1504),
        (cx - 32, by - 144, 22, 18, 0.14, 1505),
        (cx + 30, by - 140, 22, 18, -0.20, 1506),
        (cx, by - 126, 24, 18, -0.06, 1507),
        (cx - 14, by - 164, 22, 17, 0.22, 1508),
        (cx + 14, by - 160, 21, 16, 0.00, 1509),
    ]
    for x, y, rx, ry, gl, sd in mid:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=10, under_rim=True)

    front = [
        (cx - 36, by - 130, 18, 14, 0.24, 1601),
        (cx - 12, by - 150, 19, 15, 0.26, 1602),
        (cx + 16, by - 144, 18, 14, -0.06, 1603),
        (cx - 24, by - 114, 16, 12, 0.06, 1604),
        (cx + 26, by - 118, 16, 12, -0.24, 1605),
        (cx - 2, by - 170, 18, 13, 0.28, 1606),
        (cx + 2, by - 130, 17, 13, 0.10, 1607),
    ]
    for x, y, rx, ry, gl, sd in front:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)
    return c.finish()


def build_oak_stump() -> tuple[Image.Image, Image.Image]:
    c = Canvas(96, 76)
    cx, by = 48.0, 62.0
    _oak_base_trunk(c, cx, by, full=False)
    # Face do corte alinhada exatamente ao topo do toco (sem domo marrom sobrando acima!)
    c.paint_cut_ellipse(cx - 1.0, by - 22.5, 11.8, 5.2, ramp="heartwood", bark_ramp="bark", tilt=-0.07)
    # Lasca de machado presa na borda direita
    c.paint_branch([(cx + 9.2, by - 22.0), (cx + 13.0, by - 25.5)], 1.9, 0.8, "heartwood", bias=0.06, steps=18)
    # Cavacos de madeira junto às raízes
    c.paint_branch([(cx - 24, by + 1), (cx - 18, by + 2)], 1.8, 1.2, "heartwood", bias=0.08, steps=14)
    c.paint_branch([(cx + 15, by + 2.5), (cx + 21, by + 1.5)], 1.7, 1.1, "heartwood", bias=0.02, steps=14)
    c.paint_branch([(cx - 7, by + 3.5), (cx - 2, by + 3.0)], 1.6, 1.0, "heartwood", bias=0.06, steps=14)
    return c.finish()


# ---------------------------------------------------------------------------
# 2. PINHEIRO (Full + Esgotado)
# ---------------------------------------------------------------------------

def _pine_base_trunk(c: Canvas, cx: float, base_y: float, full: bool) -> None:
    ground_clip = base_y + 2.2
    top_clip = None if full else (base_y - 21.0)
    c.paint_branch([(cx - 4, base_y - 10), (cx - 13, base_y - 3), (cx - 19, base_y + 1)], 4.0, 1.7, "pine_bark", ridge_phase=0.5, bias=-0.06, clip_y_max=ground_clip)
    c.paint_branch([(cx + 4, base_y - 10), (cx + 13, base_y - 3), (cx + 20, base_y + 1)], 3.8, 1.7, "pine_bark", ridge_phase=1.8, bias=-0.18, clip_y_max=ground_clip)
    top_y = base_y - 68 if full else base_y - 23
    c.paint_branch(
        [(cx, base_y), (cx + 0.6, (base_y + top_y) * 0.5), (cx, top_y)],
        9.4, 6.6 if full else 8.2, "pine_bark", ridge_freq=0.88, ridge_phase=0.3, bias=-0.04,
        clip_y_min=top_clip, clip_y_max=ground_clip, canopy_shadow_y=(base_y - 34) if full else None,
    )
    c.paint_branch([(cx - 1, base_y - 8), (cx - 1.5, base_y - 1), (cx - 1, base_y + 2)], 3.6, 1.6, "pine_bark", ridge_phase=2.4, bias=0.02, clip_y_max=ground_clip)


def build_pine() -> tuple[Image.Image, Image.Image]:
    c = Canvas(124, 208)
    cx, by = 62.0, 192.0
    _pine_base_trunk(c, cx, by, full=True)
    # 7 saias em leque largo com ramos de agulhas serrilhadas
    tiers = [
        (by - 58, 46.0, 26.0, -0.18, 401),
        (by - 79, 41.5, 24.5, -0.10, 402),
        (by - 100, 36.0, 23.0, -0.02, 403),
        (by - 120, 30.0, 21.5, 0.06, 404),
        (by - 139, 23.5, 19.5, 0.12, 405),
        (by - 156, 16.8, 17.5, 0.18, 406),
        (by - 171, 10.2, 15.0, 0.24, 407),
    ]
    for idx, (ty, hw, th, gl, sd) in enumerate(tiers):
        dx = (-1.6 if idx % 2 == 0 else 1.5) * (1.0 - idx / 10.0)
        c.paint_pine_tier(cx + dx, ty, hw, th, "pine", sd, global_light=gl)
    c.paint_branch([(cx - 0.5, by - 173), (cx - 0.5, by - 185)], 3.2, 1.0, "pine", bias=0.22, steps=20)
    return c.finish()


def build_pine_v2() -> tuple[Image.Image, Image.Image]:
    """Pinheiro _2: velho/alto com tronco mais exposto, galho seco quebrado e 6 saias irregulares pesadas."""
    c = Canvas(124, 208)
    cx, by = 62.0, 192.0
    ground_clip = by + 2.2
    c.paint_branch([(cx - 4, by - 11), (cx - 14, by - 3), (cx - 21, by + 1)], 4.2, 1.7, "pine_bark", ridge_phase=1.1, bias=-0.06, clip_y_max=ground_clip)
    c.paint_branch([(cx + 4, by - 11), (cx + 15, by - 3), (cx + 22, by + 1)], 4.0, 1.7, "pine_bark", ridge_phase=2.4, bias=-0.18, clip_y_max=ground_clip)
    c.paint_branch(
        [(cx - 1, by), (cx + 1.5, by - 40), (cx - 0.5, by - 82)],
        9.8, 6.2, "pine_bark", ridge_freq=0.88, ridge_phase=0.9, bias=-0.04,
        clip_y_max=ground_clip, canopy_shadow_y=by - 50,
    )
    # Galhinho seco quebrado à esquerda no trecho exposto do tronco (detalhe narrativo!)
    c.paint_branch([(cx - 5, by - 36), (cx - 14, by - 40), (cx - 21, by - 38)], 2.4, 1.1, "pine_bark", bias=-0.06, steps=18)
    c.paint_branch([(cx + 4, by - 44), (cx + 13, by - 47)], 2.0, 1.0, "pine_bark", bias=-0.18, steps=14)
    c.paint_branch([(cx, by - 9), (cx + 1, by - 1), (cx + 1, by + 2)], 3.8, 1.6, "pine_bark", ridge_phase=1.6, bias=0.02, clip_y_max=ground_clip)

    # 6 saias mais altas e pesadas com assimetria de pinheiro antigo
    tiers = [
        (by - 76, 44.0, 26.0, -0.18, 1701, -2.5),
        (by - 97, 40.0, 24.5, -0.10, 1702, 2.0),
        (by - 117, 34.0, 23.0, -0.02, 1703, -1.8),
        (by - 137, 27.0, 21.5, 0.06, 1704, 1.6),
        (by - 155, 19.5, 19.0, 0.14, 1705, -1.0),
        (by - 171, 11.5, 16.0, 0.22, 1706, 0.8),
    ]
    for ty, hw, th, gl, sd, dx in tiers:
        c.paint_pine_tier(cx + dx, ty, hw, th, "pine", sd, global_light=gl)
    c.paint_branch([(cx + 0.5, by - 173), (cx + 2.0, by - 187)], 3.2, 1.0, "pine", bias=0.22, steps=20)
    return c.finish()


def build_pine_v3() -> tuple[Image.Image, Image.Image]:
    """Pinheiro _3: jovem/denso, mais baixo e encorpado com saias quase até o chão e ponta curva."""
    c = Canvas(124, 208)
    cx, by = 62.0, 192.0
    ground_clip = by + 2.2
    c.paint_branch([(cx - 4, by - 8), (cx - 12, by - 2), (cx - 17, by + 1)], 3.8, 1.6, "pine_bark", ridge_phase=0.2, bias=-0.10, clip_y_max=ground_clip)
    c.paint_branch([(cx + 4, by - 8), (cx + 12, by - 2), (cx + 18, by + 1)], 3.6, 1.6, "pine_bark", ridge_phase=2.0, bias=-0.20, clip_y_max=ground_clip)
    c.paint_branch([(cx, by), (cx - 1, by - 24), (cx, by - 46)], 8.4, 6.2, "pine_bark", ridge_freq=0.90, ridge_phase=1.5, bias=-0.06, clip_y_max=ground_clip, canopy_shadow_y=by - 20)

    # 6 saias baixas e cheias (começa bem perto do chão -> silhueta bem distinta!)
    tiers = [
        (by - 38, 45.0, 24.5, -0.16, 1801, 1.4),
        (by - 59, 41.0, 24.0, -0.08, 1802, -1.6),
        (by - 80, 35.5, 22.5, 0.00, 1803, 1.2),
        (by - 100, 29.0, 21.0, 0.08, 1804, -1.2),
        (by - 119, 21.5, 19.0, 0.16, 1805, 0.8),
        (by - 137, 13.5, 16.5, 0.24, 1806, -0.8),
    ]
    for ty, hw, th, gl, sd, dx in tiers:
        c.paint_pine_tier(cx + dx, ty, hw, th, "pine", sd, global_light=gl)
    c.paint_branch([(cx - 0.8, by - 140), (cx - 2.6, by - 154)], 3.2, 1.0, "pine", bias=0.26, steps=18)
    return c.finish()


def build_pine_stump() -> tuple[Image.Image, Image.Image]:
    c = Canvas(96, 76)
    cx, by = 48.0, 62.0
    _pine_base_trunk(c, cx, by, full=False)
    c.paint_cut_ellipse(cx, by - 20.5, 8.6, 4.0, ramp="heartwood", bark_ramp="pine_bark", tilt=0.06)
    c.paint_branch([(cx - 7.2, by - 19.8), (cx - 10.2, by - 23.2)], 1.6, 0.7, "heartwood", bias=0.08, steps=14)
    # Galhinho de pinheiro caído junto às raízes
    c.paint_branch([(cx + 12, by + 1.5), (cx + 22, by + 0.5)], 1.5, 0.9, "pine_bark", bias=-0.06, steps=14)
    c.paint_pine_tier(cx + 21, by - 3.0, 6.8, 5.5, "pine", 451, global_light=0.04)
    c.paint_branch([(cx - 18, by + 2.0), (cx - 12, by + 1.2)], 1.7, 1.0, "heartwood", bias=0.08, steps=14)
    return c.finish()


# ---------------------------------------------------------------------------
# 3. ÁRVORE FRUTÍFERA (Macieira Full + Colhida)
# ---------------------------------------------------------------------------

def build_fruit_tree(with_fruits: bool) -> tuple[Image.Image, Image.Image]:
    c = Canvas(144, 168)
    cx, by = 72.0, 152.0
    ground_clip = by + 2.2
    back = [
        (cx - 35, by - 74, 21, 17, -0.32, 501),
        (cx + 35, by - 76, 21, 17, -0.44, 502),
        (cx - 15, by - 104, 24, 18, -0.20, 503),
        (cx + 22, by - 102, 23, 18, -0.36, 504),
    ]
    for x, y, rx, ry, gl, sd in back:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    base_y = by - 10
    c.paint_branch([(cx - 4, base_y), (cx - 14, by - 2), (cx - 20, by + 1)], 4.6, 1.8, "bark", ridge_phase=0.6, moss_near_ground=by, bias=-0.02, clip_y_max=ground_clip)
    c.paint_branch([(cx + 5, base_y), (cx + 15, by - 2), (cx + 21, by + 1)], 4.4, 1.8, "bark", ridge_phase=2.0, bias=-0.16, clip_y_max=ground_clip)
    c.paint_branch([(cx, by), (cx - 3, by - 22), (cx - 1, by - 44), (cx + 2, by - 64)], 10.4, 7.0, "bark", ridge_freq=0.84, ridge_phase=0.5, moss_near_ground=by, bias=-0.02, clip_y_max=ground_clip, canopy_shadow_y=by - 44)
    c.paint_branch([(cx - 2, by - 50), (cx - 16, by - 64), (cx - 28, by - 74)], 5.2, 2.3, "bark", ridge_phase=1.3, bias=-0.08, canopy_shadow_y=by - 44)
    c.paint_branch([(cx + 2, by - 52), (cx + 16, by - 66), (cx + 28, by - 76)], 5.0, 2.2, "bark", ridge_phase=2.2, bias=-0.16, canopy_shadow_y=by - 44)
    c.paint_branch([(cx, by - 58), (cx - 2, by - 74), (cx + 3, by - 88)], 4.4, 2.0, "bark", ridge_phase=0.9, bias=-0.10, canopy_shadow_y=by - 44)

    mid = [
        (cx - 37, by - 84, 22, 17, 0.02, 601),
        (cx + 36, by - 86, 21, 17, -0.28, 602),
        (cx - 14, by - 72, 20, 15, -0.08, 603),
        (cx + 16, by - 74, 20, 15, -0.26, 604),
        (cx - 26, by - 110, 22, 17, 0.14, 605),
        (cx + 24, by - 108, 22, 17, -0.16, 606),
        (cx - 2, by - 94, 23, 18, -0.02, 607),
        (cx - 4, by - 124, 24, 17, 0.20, 608),
    ]
    for x, y, rx, ry, gl, sd in mid:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=10, under_rim=True)

    front = [
        (cx - 28, by - 96, 17, 13, 0.22, 701),
        (cx - 8, by - 112, 18, 14, 0.24, 702),
        (cx + 16, by - 104, 17, 13, -0.02, 703),
        (cx - 18, by - 82, 15, 12, 0.08, 704),
        (cx + 22, by - 86, 16, 12, -0.18, 705),
        (cx + 3, by - 96, 16, 13, 0.10, 706),
        (cx - 12, by - 126, 16, 12, 0.26, 707),
    ]
    for x, y, rx, ry, gl, sd in front:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)

    if with_fruits:
        apples = [
            (cx - 32, by - 94, 3.2),
            (cx - 18, by - 114, 3.3),
            (cx - 22, by - 78, 3.0),
            (cx - 2, by - 122, 3.1),
            (cx + 4, by - 98, 3.3),
            (cx + 18, by - 110, 3.1),
            (cx + 28, by - 86, 3.0),
            (cx + 12, by - 76, 3.0),
            (cx - 8, by - 90, 3.1),
        ]
        for ax, ay, ar in apples:
            c.paint_sphere_detail(ax, ay, ar, ramp="fruit", pocket_ao=True)

    return c.finish()


def build_fruit_tree_v2(with_fruits: bool) -> tuple[Image.Image, Image.Image]:
    """Macieira _2: tronco inclinado à esquerda + galho lateral baixo carregado de maçãs."""
    c = Canvas(144, 168)
    cx, by = 72.0, 152.0
    ground_clip = by + 2.2
    back = [
        (cx - 42, by - 70, 21, 16, -0.28, 1901),
        (cx + 30, by - 82, 21, 17, -0.44, 1902),
        (cx - 18, by - 102, 24, 18, -0.16, 1903),
        (cx + 18, by - 108, 22, 18, -0.34, 1904),
    ]
    for x, y, rx, ry, gl, sd in back:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    base_y = by - 10
    c.paint_branch([(cx - 2, base_y), (cx - 13, by - 2), (cx - 20, by + 1)], 4.6, 1.8, "bark", ridge_phase=1.2, moss_near_ground=by, bias=0.0, clip_y_max=ground_clip)
    c.paint_branch([(cx + 6, base_y), (cx + 16, by - 2), (cx + 23, by + 1)], 4.6, 1.8, "bark", ridge_phase=2.6, bias=-0.16, clip_y_max=ground_clip)
    c.paint_branch([(cx + 4, by), (cx - 2, by - 22), (cx - 8, by - 44), (cx - 6, by - 64)], 10.6, 7.0, "bark", ridge_freq=0.84, ridge_phase=1.1, moss_near_ground=by, bias=-0.02, clip_y_max=ground_clip, canopy_shadow_y=by - 44)
    c.paint_branch([(cx - 6, by - 46), (cx - 24, by - 56), (cx - 38, by - 64)], 5.4, 2.3, "bark", ridge_phase=0.7, bias=-0.06, canopy_shadow_y=by - 46)
    c.paint_branch([(cx - 5, by - 54), (cx + 12, by - 68), (cx + 26, by - 80)], 5.2, 2.3, "bark", ridge_phase=2.1, bias=-0.16, canopy_shadow_y=by - 46)
    c.paint_branch([(cx - 7, by - 58), (cx - 12, by - 76), (cx - 6, by - 92)], 4.6, 2.1, "bark", ridge_phase=1.5, bias=-0.08, canopy_shadow_y=by - 46)

    mid = [
        (cx - 42, by - 78, 21, 16, 0.08, 2001),
        (cx + 32, by - 92, 21, 17, -0.28, 2002),
        (cx - 18, by - 72, 20, 15, -0.04, 2003),
        (cx + 12, by - 80, 20, 15, -0.24, 2004),
        (cx - 30, by - 104, 22, 17, 0.18, 2005),
        (cx + 20, by - 114, 21, 17, -0.14, 2006),
        (cx - 4, by - 96, 24, 18, 0.02, 2007),
        (cx - 8, by - 124, 23, 17, 0.22, 2008),
    ]
    for x, y, rx, ry, gl, sd in mid:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=10, under_rim=True)

    front = [
        (cx - 38, by - 88, 16, 12, 0.24, 2101),
        (cx - 16, by - 110, 18, 14, 0.26, 2102),
        (cx + 14, by - 108, 17, 13, -0.02, 2103),
        (cx - 22, by - 78, 15, 12, 0.12, 2104),
        (cx + 22, by - 90, 15, 12, -0.18, 2105),
        (cx + 0, by - 96, 16, 12, 0.12, 2106),
        (cx - 2, by - 128, 16, 12, 0.26, 2107),
    ]
    for x, y, rx, ry, gl, sd in front:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)

    if with_fruits:
        apples = [
            (cx - 42, by - 84, 3.1),
            (cx - 35, by - 78, 2.9),
            (cx - 24, by - 104, 3.2),
            (cx - 10, by - 122, 3.1),
            (cx - 12, by - 84, 3.2),
            (cx + 4, by - 100, 3.2),
            (cx + 16, by - 114, 3.0),
            (cx + 24, by - 90, 3.0),
        ]
        for ax, ay, ar in apples:
            c.paint_sphere_detail(ax, ay, ar, ramp="fruit", pocket_ao=True)
    return c.finish()


def build_fruit_tree_v3(with_fruits: bool) -> tuple[Image.Image, Image.Image]:
    """Macieira _3: tronco curto bifurcado em Y + copa baixa e larga em dois domos generosos."""
    c = Canvas(144, 168)
    cx, by = 72.0, 152.0
    ground_clip = by + 2.2
    back = [
        (cx - 42, by - 76, 22, 16, -0.30, 2201),
        (cx + 42, by - 76, 22, 16, -0.44, 2202),
        (cx - 20, by - 102, 23, 17, -0.18, 2203),
        (cx + 22, by - 100, 23, 17, -0.34, 2204),
    ]
    for x, y, rx, ry, gl, sd in back:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=False, lobes=10, under_rim=False)

    base_y = by - 9
    c.paint_branch([(cx - 4, base_y), (cx - 15, by - 2), (cx - 22, by + 1)], 4.6, 1.8, "bark", ridge_phase=0.4, moss_near_ground=by, bias=-0.02, clip_y_max=ground_clip)
    c.paint_branch([(cx + 5, base_y), (cx + 15, by - 2), (cx + 22, by + 1)], 4.4, 1.8, "bark", ridge_phase=1.9, bias=-0.16, clip_y_max=ground_clip)
    # Tronco curto bifurcando cedo em Y bem visível
    c.paint_branch([(cx, by), (cx, by - 18), (cx, by - 36)], 11.2, 8.8, "bark", ridge_freq=0.86, ridge_phase=0.3, moss_near_ground=by, bias=-0.02, clip_y_max=ground_clip, canopy_shadow_y=by - 38)
    c.paint_branch([(cx - 2, by - 32), (cx - 16, by - 50), (cx - 32, by - 66)], 6.4, 2.5, "bark", ridge_phase=0.9, bias=-0.04, canopy_shadow_y=by - 40)
    c.paint_branch([(cx + 2, by - 32), (cx + 18, by - 50), (cx + 34, by - 66)], 6.2, 2.4, "bark", ridge_phase=2.5, bias=-0.16, canopy_shadow_y=by - 40)

    mid = [
        (cx - 44, by - 82, 21, 16, 0.04, 2301),
        (cx + 44, by - 82, 21, 16, -0.28, 2302),
        (cx - 20, by - 72, 20, 15, -0.06, 2303),
        (cx + 22, by - 72, 20, 15, -0.24, 2304),
        (cx - 30, by - 104, 22, 16, 0.18, 2305),
        (cx + 30, by - 102, 22, 16, -0.14, 2306),
        (cx, by - 88, 22, 16, -0.02, 2307),
        (cx - 12, by - 114, 20, 15, 0.22, 2308),
        (cx + 14, by - 112, 20, 15, 0.00, 2309),
    ]
    for x, y, rx, ry, gl, sd in mid:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=10, under_rim=True)

    front = [
        (cx - 36, by - 92, 17, 13, 0.24, 2401),
        (cx - 16, by - 108, 17, 13, 0.26, 2402),
        (cx + 20, by - 104, 17, 13, 0.00, 2403),
        (cx - 24, by - 76, 15, 11, 0.08, 2404),
        (cx + 30, by - 80, 16, 12, -0.18, 2405),
        (cx + 2, by - 90, 16, 12, 0.12, 2406),
    ]
    for x, y, rx, ry, gl, sd in front:
        c.paint_leaf_clump(x, y, rx, ry, "orchard", sd, global_light=gl, cast_shadow=True, lobes=9, under_rim=True)

    if with_fruits:
        apples = [
            (cx - 42, by - 86, 3.0),
            (cx - 28, by - 104, 3.2),
            (cx - 26, by - 74, 3.0),
            (cx - 12, by - 112, 3.1),
            (cx - 6, by - 88, 3.1),
            (cx + 8, by - 96, 3.2),
            (cx + 18, by - 110, 3.1),
            (cx + 32, by - 96, 3.0),
            (cx + 36, by - 78, 2.9),
            (cx + 18, by - 72, 3.0),
        ]
        for ax, ay, ar in apples:
            c.paint_sphere_detail(ax, ay, ar, ramp="fruit", pocket_ao=True)
    return c.finish()


# ---------------------------------------------------------------------------
# 4. ARBUSTOS (Assentados rente ao solo — sem "pernas de mesa"!)
# ---------------------------------------------------------------------------

def build_bush() -> tuple[Image.Image, Image.Image]:
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    # Raiz/tronquinho rente ao chão, semi-coberto pela folhagem baixa
    c.paint_branch([(cx - 11, by), (cx - 16, by - 4)], 2.4, 1.4, "bark", bias=-0.20, steps=14, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 1, by + 1), (cx, by - 5)], 2.8, 1.8, "bark", bias=-0.18, steps=14, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 11, by), (cx + 16, by - 4)], 2.4, 1.4, "bark", bias=-0.26, steps=14, clip_y_max=by + 1.5)

    # Tufos baixos assentando direto no solo (by - 10 .. by - 26)
    clumps = [
        (cx - 20, by - 11, 13.5, 10.5, -0.22, 801, False),
        (cx + 20, by - 10, 13.5, 10.5, -0.36, 802, False),
        (cx - 6, by - 21, 15.5, 12.0, -0.02, 803, False),
        (cx + 12, by - 19, 14.5, 11.0, -0.22, 804, False),
        (cx - 15, by - 15, 12.5, 9.5, 0.14, 805, True),
        (cx + 13, by - 12, 12.5, 9.5, -0.18, 806, True),
        (cx - 1, by - 10, 14.0, 9.5, 0.02, 807, True),
        (cx - 9, by - 24, 12.0, 9.5, 0.24, 808, True),
        (cx + 5, by - 21, 11.5, 9.0, 0.04, 809, True),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=sh, lobes=8, under_rim=True)
    return c.finish()


def build_bush_v2() -> tuple[Image.Image, Image.Image]:
    """Arbusto _2: moita larga rasteira em dois volumes geminados com reentrância central."""
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    c.paint_branch([(cx - 16, by), (cx - 20, by - 3)], 2.2, 1.3, "bark", bias=-0.22, steps=12, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 16, by), (cx + 21, by - 3)], 2.2, 1.3, "bark", bias=-0.28, steps=12, clip_y_max=by + 1.5)
    clumps = [
        (cx - 24, by - 9, 13.0, 9.0, -0.22, 2501, False),
        (cx + 24, by - 9, 13.0, 9.0, -0.36, 2502, False),
        (cx - 12, by - 16, 13.5, 10.0, 0.04, 2503, False),
        (cx + 14, by - 17, 14.0, 10.5, -0.22, 2504, False),
        (cx - 20, by - 13, 11.5, 8.5, 0.18, 2505, True),
        (cx + 16, by - 12, 12.0, 8.8, -0.16, 2506, True),
        (cx, by - 8, 12.5, 8.2, -0.02, 2507, True),
        (cx - 11, by - 19, 10.5, 8.0, 0.24, 2508, True),
        (cx + 12, by - 20, 11.0, 8.2, 0.04, 2509, True),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=sh, lobes=8, under_rim=True)
    return c.finish()


def build_bush_v3() -> tuple[Image.Image, Image.Image]:
    """Arbusto _3: moita alta irregular à esquerda com galhinhos silvestres saindo à direita."""
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    c.paint_branch([(cx - 10, by + 1), (cx - 13, by - 5)], 2.6, 1.5, "bark", bias=-0.18, steps=14, clip_y_max=by + 1.5)
    # Galhinho silvestre saindo na lateral direita
    c.paint_branch([(cx + 10, by - 6), (cx + 21, by - 13), (cx + 28, by - 17)], 2.1, 1.0, "bark", bias=-0.06, steps=18)
    c.paint_branch([(cx + 17, by - 10), (cx + 24, by - 8)], 1.6, 0.9, "bark", bias=-0.14, steps=14)
    clumps = [
        (cx - 18, by - 12, 13.0, 10.5, -0.20, 2601, False),
        (cx + 14, by - 10, 12.5, 9.5, -0.34, 2602, False),
        (cx - 10, by - 25, 14.5, 12.0, 0.04, 2603, False),
        (cx + 6, by - 21, 13.0, 10.5, -0.20, 2604, False),
        (cx - 15, by - 18, 12.0, 10.0, 0.16, 2605, True),
        (cx + 8, by - 13, 12.0, 9.0, -0.14, 2606, True),
        (cx - 3, by - 11, 13.0, 9.0, 0.02, 2607, True),
        (cx - 12, by - 30, 11.5, 9.5, 0.26, 2608, True),
        (cx + 2, by - 24, 10.5, 8.5, 0.08, 2609, True),
        # Pequeno tufo na ponta do galhinho direito
        (cx + 26, by - 17, 5.5, 4.2, 0.02, 2610, False),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "oak", sd, global_light=gl, cast_shadow=sh, lobes=8, under_rim=True)
    return c.finish()


def build_bush_cut() -> tuple[Image.Image, Image.Image]:
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    ground_clip = by + 1.8
    # Montinho orgânico de tocos assimétricos de galhos podados (alturas e ângulos variados)
    stubs = [
        ([(cx - 12, by), (cx - 19, by - 4), (cx - 24, by - 8)], 2.7, 1.5, -0.04),
        ([(cx - 5, by + 1), (cx - 8, by - 7), (cx - 12, by - 16)], 3.2, 1.8, 0.04),
        ([(cx + 1, by + 1), (cx + 3, by - 6), (cx + 6, by - 13)], 3.0, 1.7, -0.04),
        ([(cx + 8, by + 1), (cx + 14, by - 4), (cx + 21, by - 9)], 2.8, 1.5, -0.16),
    ]
    for pts, r0, r1, b in stubs:
        c.paint_branch(pts, r0, r1, "bark", ridge_phase=b * 10, moss_near_ground=by, bias=b, steps=22, clip_y_max=ground_clip)
        ex, ey = pts[-1]
        c.paint_cut_ellipse(ex, ey, r1 * 1.10, r1 * 0.65, ramp="heartwood", bark_ramp="bark")
    # Pequenos tufos residuais assimétricos rente ao chão
    c.paint_leaf_clump(cx - 14, by - 3.5, 6.2, 4.4, "oak", 851, global_light=0.14, cast_shadow=False, lobes=6, under_rim=True)
    c.paint_leaf_clump(cx + 10, by - 2.5, 5.8, 4.0, "oak", 852, global_light=-0.10, cast_shadow=False, lobes=6, under_rim=True)
    c.paint_leaf_clump(cx - 1, by - 2.5, 5.2, 3.6, "oak", 853, global_light=0.04, cast_shadow=False, lobes=6, under_rim=True)
    # Galhinho cortado no chão ao lado
    c.paint_branch([(cx + 18, by + 1.2), (cx + 26, by + 0.5)], 1.3, 0.9, "bark", bias=-0.05, steps=12)
    return c.finish()


def build_berry_bush(with_berries: bool) -> tuple[Image.Image, Image.Image]:
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    c.paint_branch([(cx - 10, by), (cx - 15, by - 4)], 2.4, 1.4, "bark", bias=-0.20, steps=14, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 1, by + 1), (cx + 1, by - 5)], 2.8, 1.7, "bark", bias=-0.18, steps=14, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 11, by), (cx + 16, by - 4)], 2.4, 1.4, "bark", bias=-0.26, steps=14, clip_y_max=by + 1.5)

    clumps = [
        (cx - 21, by - 11, 14.0, 11.0, -0.22, 901, False),
        (cx + 21, by - 11, 14.0, 11.0, -0.34, 902, False),
        (cx - 7, by - 22, 16.0, 12.0, -0.02, 903, False),
        (cx + 11, by - 21, 15.0, 11.5, -0.22, 904, False),
        (cx - 16, by - 16, 13.0, 10.0, 0.14, 905, True),
        (cx + 14, by - 14, 13.0, 10.0, -0.18, 906, True),
        (cx - 1, by - 11, 14.5, 10.0, 0.02, 907, True),
        (cx - 9, by - 25, 12.5, 9.5, 0.22, 908, True),
        (cx + 6, by - 23, 12.0, 9.0, 0.04, 909, True),
        (cx + 1, by - 17, 11.5, 8.8, 0.10, 910, True),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "berry_leaf", sd, global_light=gl, cast_shadow=sh, lobes=9, under_rim=True)

    if with_berries:
        # 6 cachos orgânicos variados (pares e trios assimétricos de bagas)
        berries = [
            # Cacho 1 (esq)
            (cx - 20, by - 14, 2.0), (cx - 17.2, by - 12.4, 1.8), (cx - 21.6, by - 11.4, 1.7),
            # Cacho 2 (topo-esq)
            (cx - 10, by - 25, 2.0), (cx - 7.5, by - 23.4, 1.8),
            # Cacho 3 (centro-baixo)
            (cx - 4, by - 12, 2.0), (cx - 1.2, by - 10.6, 1.9), (cx - 3.6, by - 9.4, 1.7),
            # Cacho 4 (topo-dir)
            (cx + 5, by - 22, 2.0), (cx + 8.0, by - 20.6, 1.8), (cx + 5.6, by - 19.3, 1.7),
            # Cacho 5 (dir)
            (cx + 16, by - 15, 2.0), (cx + 13.4, by - 13.2, 1.8),
            # Cacho 6 (baixo-dir)
            (cx + 11, by - 8, 1.9), (cx + 13.6, by - 7.0, 1.7),
        ]
        for bx, by_c, br in berries:
            c.paint_sphere_detail(bx, by_c, br, ramp="fruit", pocket_ao=True)
    return c.finish()


def build_berry_bush_v2(with_berries: bool) -> tuple[Image.Image, Image.Image]:
    """Arbusto frutífero _2: moita larga espraiada em 2 lobos com 5 cachos nas bordas."""
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    c.paint_branch([(cx - 14, by), (cx - 18, by - 4)], 2.3, 1.3, "bark", bias=-0.22, steps=12, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 15, by), (cx + 19, by - 4)], 2.3, 1.3, "bark", bias=-0.28, steps=12, clip_y_max=by + 1.5)
    clumps = [
        (cx - 24, by - 10, 13.5, 9.5, -0.22, 2701, False),
        (cx + 24, by - 10, 13.5, 9.5, -0.34, 2702, False),
        (cx - 12, by - 18, 14.0, 10.5, 0.02, 2703, False),
        (cx + 14, by - 18, 14.0, 10.5, -0.22, 2704, False),
        (cx - 19, by - 14, 12.0, 9.0, 0.16, 2705, True),
        (cx + 16, by - 13, 12.0, 9.0, -0.16, 2706, True),
        (cx, by - 9, 13.5, 8.8, 0.02, 2707, True),
        (cx - 13, by - 21, 11.0, 8.5, 0.22, 2708, True),
        (cx + 11, by - 21, 11.0, 8.5, 0.04, 2709, True),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "berry_leaf", sd, global_light=gl, cast_shadow=sh, lobes=9, under_rim=True)

    if with_berries:
        berries = [
            (cx - 24, by - 12, 2.0), (cx - 21.2, by - 10.4, 1.8), (cx - 25.4, by - 9.4, 1.7),
            (cx - 12, by - 21, 2.0), (cx - 9.2, by - 19.6, 1.8),
            (cx - 1, by - 11, 2.0), (cx + 1.8, by - 9.5, 1.8), (cx - 0.6, by - 8.2, 1.7),
            (cx + 12, by - 21, 2.0), (cx + 14.6, by - 19.4, 1.8), (cx + 12.4, by - 18.0, 1.7),
            (cx + 22, by - 12, 1.9), (cx + 19.6, by - 10.4, 1.8),
        ]
        for bx, by_c, br in berries:
            c.paint_sphere_detail(bx, by_c, br, ramp="fruit", pocket_ao=True)
    return c.finish()


def build_berry_bush_v3(with_berries: bool) -> tuple[Image.Image, Image.Image]:
    """Arbusto frutífero _3: moita alta assimétrica à direita com 7 cachos em diagonal."""
    c = Canvas(80, 64)
    cx, by = 40.0, 53.0
    c.paint_branch([(cx - 8, by), (cx - 12, by - 4)], 2.3, 1.3, "bark", bias=-0.20, steps=12, clip_y_max=by + 1.5)
    c.paint_branch([(cx + 8, by + 1), (cx + 11, by - 5)], 2.6, 1.5, "bark", bias=-0.24, steps=12, clip_y_max=by + 1.5)
    clumps = [
        (cx - 18, by - 10, 13.0, 9.5, -0.20, 2801, False),
        (cx + 19, by - 13, 14.0, 11.0, -0.34, 2802, False),
        (cx - 4, by - 20, 14.5, 11.0, 0.00, 2803, False),
        (cx + 11, by - 26, 14.5, 12.0, -0.18, 2804, False),
        (cx - 13, by - 14, 11.5, 9.0, 0.16, 2805, True),
        (cx + 15, by - 18, 12.5, 10.0, -0.14, 2806, True),
        (cx + 1, by - 11, 13.5, 9.5, 0.02, 2807, True),
        (cx - 4, by - 23, 11.5, 9.0, 0.22, 2808, True),
        (cx + 10, by - 30, 11.5, 9.5, 0.08, 2809, True),
        (cx + 4, by - 18, 11.0, 8.8, 0.12, 2810, True),
    ]
    for x, y, rx, ry, gl, sd, sh in clumps:
        c.paint_leaf_clump(x, y, rx, ry, "berry_leaf", sd, global_light=gl, cast_shadow=sh, lobes=9, under_rim=True)

    if with_berries:
        berries = [
            (cx - 17, by - 12, 2.0), (cx - 14.4, by - 10.6, 1.8),
            (cx - 6, by - 23, 2.0), (cx - 3.4, by - 21.4, 1.8), (cx - 5.6, by - 20.0, 1.7),
            (cx - 2, by - 12, 1.9), (cx + 0.8, by - 10.4, 1.8),
            (cx + 4, by - 19, 2.0), (cx + 6.6, by - 17.6, 1.8),
            (cx + 10, by - 30, 2.0), (cx + 12.6, by - 28.4, 1.8), (cx + 10.4, by - 27.0, 1.7),
            (cx + 17, by - 19, 2.0), (cx + 14.6, by - 17.2, 1.8),
            (cx + 15, by - 10, 1.9), (cx + 17.6, by - 8.8, 1.7),
        ]
        for bx, by_c, br in berries:
            c.paint_sphere_detail(bx, by_c, br, ramp="fruit", pocket_ao=True)
    return c.finish()


# ---------------------------------------------------------------------------
# 5. COL-05: PESCA — Boia flutuando (4q) + Fisgada com respingo (3q)
# ---------------------------------------------------------------------------

def _paint_water_ring(c: Canvas, cx: float, cy: float, rx: float, ry: float, thick: float, bright: bool, broken_phase: float = 0.0) -> None:
    x0 = max(1, int(math.floor(cx - rx - thick - 1)))
    x1 = min(c.w - 2, int(math.ceil(cx + rx + thick + 1)))
    y0 = max(1, int(math.floor(cy - ry - thick - 1)))
    y1 = min(c.h - 2, int(math.ceil(cy + ry + thick + 1)))
    for py in range(y0, y1 + 1):
        for px in range(x0, x1 + 1):
            u = (px + 0.5 - cx) / max(rx, 1.0)
            v = (py + 0.5 - cy) / max(ry, 1.0)
            d = math.hypot(u, v)
            band = abs(d - 1.0) * min(rx, ry)
            if band <= thick:
                ang = math.atan2(v, u)
                # Leve quebra orgânica na onda externa para não parecer anel de plástico
                if broken_phase > 0.0 and math.sin(ang * 3.0 + broken_phase) < -0.68:
                    continue
                if bright:
                    idx = 1 if (u + v) < -0.15 else (3 if (u + v) < 0.35 else 5)
                else:
                    idx = 4 if (u + v) < -0.15 else (6 if (u + v) < 0.35 else 7)
                c.put(px, py, "water", idx, 0.0, 0.86, 0.50)


def _paint_bobber_body(c: Canvas, cx: float, cy: float, waterline: float = 38.0) -> None:
    for y_off in range(-15, -6):
        py = int(round(cy + y_off))
        if py < waterline:
            c.put(int(round(cx)), py, "heartwood", 0 if y_off < -11 else 2, -0.3, 0.4, 0.86)
            c.put(int(round(cx)) + 1, py, "heartwood", 4, 0.4, 0.3, 0.86)

    rx, ry = 5.4, 8.0
    for py in range(int(cy - ry - 1), int(cy + ry + 1)):
        if py > waterline + 1:
            continue
        for px in range(int(cx - rx - 1), int(cx + rx + 1)):
            ux = (px + 0.5 - cx) / rx
            uy = (py + 0.5 - cy) / ry
            w_mod = 1.0 - 0.16 * uy * uy
            if (ux / w_mod) ** 2 + uy * uy > 1.0:
                continue
            nx = ux * 0.84
            ny = -uy * 0.52
            nz = math.sqrt(max(0.14, 1.0 - min(0.86, nx * nx + ny * ny)))
            ndotl = nx * LX + ny * LY + nz * LZ
            if uy < -0.18:
                ramp = "fruit"
                idx = 0 if ndotl > 0.78 else (1 + c.shade_to_idx(ndotl, 7, bias=0.10))
            elif uy < 0.08:
                ramp = "heartwood"
                idx = c.shade_to_idx(ndotl, 6, bias=0.18)
            else:
                ramp = "cork"
                idx = c.shade_to_idx(ndotl, 8, bias=0.05)
            c.put(px, py, ramp, idx, nx, ny, nz)


def build_fishing_sheet() -> tuple[Image.Image, Image.Image, list[dict], list[dict]]:
    fw, fh = 56, 56
    frames_rgba: list[Image.Image] = []
    frames_nrm: list[Image.Image] = []

    idle_specs = [
        (0.0, 11.0, 4.8, 0.4),
        (1.0, 13.5, 5.8, 1.2),
        (2.0, 16.0, 6.8, 2.0),
        (1.0, 12.2, 5.2, 2.8),
    ]
    for bob_y, rrx, rry, ph in idle_specs:
        c = Canvas(fw, fh)
        _paint_water_ring(c, 28.0, 38.5, rrx, rry, 0.90, bright=False, broken_phase=ph)
        _paint_water_ring(c, 28.0, 38.5, rrx * 0.55, rry * 0.55, 0.85, bright=True)
        _paint_bobber_body(c, 28.0, 33.0 + bob_y)
        for dx in range(-4, 5):
            c.put(28 + dx, 39, "water", 1 if abs(dx) < 3 else 4, 0.0, 0.9, 0.44)
        im, nm = c.finish(outline_dark=RAMPS["water"][7], fill_small_holes=2)
        frames_rgba.append(im)
        frames_nrm.append(nm)

    # 3 quadros `fisgada`: q4 boia mergulhando + início do jato; q5 coroa aberta de gotas; q6 anel amplo dissipando
    bite_specs = [
        (5.5, (11.0, 4.8), (17.0, 7.4), 9.0),
        (9.0, (14.5, 6.2), (21.0, 9.0), 14.5),
        (11.0, (17.5, 7.6), (23.5, 10.2), 7.5),
    ]
    for idx_b, (drop, (r1x, r1y), (r2x, r2y), sh) in enumerate(bite_specs):
        c = Canvas(fw, fh)
        _paint_water_ring(c, 28.0, 38.5, r2x, r2y, 1.05, bright=False, broken_phase=0.8 + idx_b)
        _paint_water_ring(c, 28.0, 38.5, r1x, r1y, 1.15, bright=True)
        if idx_b == 0:
            _paint_bobber_body(c, 28.0, 33.0 + drop)
        # Jatos de respingo abertos em coroa (deixando espaço negativo entre plumas)
        plumes = [(-1.05, 0.92), (-0.48, 1.08), (0.48, 1.05), (1.05, 0.90)]
        for pu, pscale in plumes:
            ang_x = pu * (7.0 + idx_b * 3.0)
            h_cur = sh * pscale
            pts = [
                (28.0 + pu * 3.2, 38.5),
                (28.0 + ang_x * 0.65, 38.5 - h_cur * 0.72),
                (28.0 + ang_x, 38.5 - h_cur),
            ]
            c.paint_branch(pts, 1.9, 0.95, "water", bias=0.22, steps=18)
            if idx_b >= 1:
                gx = int(round(28.0 + ang_x * 1.16))
                gy = int(round(38.5 - h_cur - 2.5))
                c.put(gx, gy, "water", 0, 0.0, 0.7, 0.7)
                c.put(gx + 1, gy, "water", 2, 0.0, 0.7, 0.7)
                c.put(gx, gy + 1, "water", 3, 0.0, 0.7, 0.7)
        if idx_b == 0:
            # Pequeno jato central
            c.paint_branch([(28.0, 38.5), (28.0, 31.5)], 1.6, 0.9, "water", bias=0.28, steps=12)
        im, nm = c.finish(outline_dark=RAMPS["water"][7], fill_small_holes=2)
        frames_rgba.append(im)
        frames_nrm.append(nm)

    sheet = Image.new("RGBA", (fw * len(frames_rgba), fh), (0, 0, 0, 0))
    sheet_n = Image.new("RGBA", (fw * len(frames_rgba), fh), (0, 0, 0, 0))
    durs = [220, 200, 240, 200, 110, 130, 150]
    frames_meta = []
    for i, (im, nm) in enumerate(zip(frames_rgba, frames_nrm)):
        sheet.paste(im, (i * fw, 0))
        sheet_n.paste(nm, (i * fw, 0))
        frames_meta.append({"frame": i, "x": i * fw, "y": 0, "w": fw, "h": fh, "duration": durs[i]})
    tags = [
        {"name": "boia", "from": 0, "to": 3, "direction": "forward", "loop": True},
        {"name": "fisgada", "from": 4, "to": 6, "direction": "forward", "loop": False},
    ]
    return sheet, sheet_n, frames_meta, tags


# ---------------------------------------------------------------------------
# 6. VFX-12: ARMADILHA DO ARQUEIRO (armada 1q + disparada 1q)
# ---------------------------------------------------------------------------

def _paint_iron_tooth(c: Canvas, bx: float, by: float, tx: float, ty: float, half_w: float = 1.9) -> None:
    c.paint_branch([(bx, by), (tx, ty)], half_w, 0.80, "iron", bias=0.14, steps=14)


def build_trap_sheet() -> tuple[Image.Image, Image.Image, list[dict], list[dict]]:
    fw, fh = 80, 56
    cx, cy = 40.0, 34.0

    # Quadro 0: ARMADA
    c0 = Canvas(fw, fh)
    c0.paint_branch([(cx - 31, cy + 4), (cx - 24, cy + 2)], 2.2, 2.0, "iron", bias=-0.08, steps=16)
    c0.paint_branch([(cx - 32, cy - 2), (cx - 32, cy + 7)], 2.3, 1.8, "bark", bias=0.0, steps=16)
    c0.paint_branch([(cx + 18, cy + 1), (cx + 28, cy + 1), (cx + 31, cy + 5), (cx + 23, cy + 7)], 2.6, 2.2, "iron", bias=-0.04, steps=28)
    c0.paint_branch([(cx - 22, cy + 1), (cx + 22, cy + 1)], 2.4, 2.4, "iron", bias=-0.12, steps=26)

    rx, ry = 23.0, 12.2
    back_pts = [(cx + math.cos(math.pi + math.pi * i / 16.0) * rx, cy + math.sin(math.pi + math.pi * i / 16.0) * ry) for i in range(17)]
    for i in range(len(back_pts) - 1):
        c0.paint_branch([back_pts[i], back_pts[i + 1]], 2.6, 2.6, "iron", bias=0.04, steps=10)
    for ang_deg in (205, 228, 252, 270, 288, 312, 335):
        a = math.radians(ang_deg)
        bx = cx + math.cos(a) * (rx - 1.2)
        by = cy + math.sin(a) * (ry - 1.0)
        _paint_iron_tooth(c0, bx, by, bx - math.cos(a) * 3.0, by - 4.2, half_w=1.8)

    # Prato gatilho em latão envelhecido com aro e 4 rebites
    for py in range(int(cy - 8), int(cy + 9)):
        for px in range(int(cx - 12), int(cx + 13)):
            ux = (px + 0.5 - cx) / 10.5
            uy = (py + 0.5 - cy) / 5.8
            d2 = ux * ux + uy * uy
            if d2 > 1.0:
                continue
            d = math.sqrt(d2)
            nx = ux * 0.45
            ny = 0.80 - uy * 0.20
            nz = 0.45
            ndotl = nx * LX + ny * LY + nz * LZ
            idx = c0.shade_to_idx(ndotl, 8, bias=0.10)
            if d > 0.82:
                idx = min(7, idx + 2)
            elif d < 0.22:
                idx = max(0, idx - 2)
            c0.put(px, py, "brass", idx, nx, ny, nz)
    for rdx, rdy in ((-6, 0), (6, 0), (0, -3), (0, 3)):
        c0.put(int(cx + rdx), int(cy + rdy), "brass", 6, 0.0, 0.8, 0.6)

    front_pts = [(cx + math.cos(math.pi * i / 16.0) * rx, cy + math.sin(math.pi * i / 16.0) * ry) for i in range(17)]
    for i in range(len(front_pts) - 1):
        c0.paint_branch([front_pts[i], front_pts[i + 1]], 2.9, 2.9, "iron", bias=0.0, steps=10)
    for ang_deg in (28, 52, 76, 104, 128, 152):
        a = math.radians(ang_deg)
        bx = cx + math.cos(a) * (rx - 1.0)
        by = cy + math.sin(a) * (ry - 0.8)
        _paint_iron_tooth(c0, bx, by, bx - math.cos(a) * 2.6, by - 4.6, half_w=1.9)

    c0.paint_sphere_detail(cx - rx, cy, 3.0, ramp="brass", pocket_ao=False)
    c0.paint_sphere_detail(cx + rx, cy, 3.0, ramp="brass", pocket_ao=False)
    im0, nm0 = c0.finish(outline_dark=OUTLINE, fill_small_holes=2)

    # Quadro 1: DISPARADA (mandíbulas travadas na vertical com dentes entrelaçados)
    c1 = Canvas(fw, fh)
    c1.paint_branch([(cx - 29, cy + 5), (cx - 21, cy + 3)], 2.1, 2.0, "iron", bias=-0.08, steps=16)
    c1.paint_branch([(cx - 30, cy - 1), (cx - 30, cy + 8)], 2.2, 1.8, "bark", bias=0.0, steps=16)
    c1.paint_branch([(cx + 17, cy + 3), (cx + 26, cy - 2), (cx + 29, cy + 4), (cx + 20, cy + 6)], 2.5, 2.1, "iron", bias=0.02, steps=26)
    c1.paint_branch([(cx - 20, cy + 4), (cx + 20, cy + 4)], 3.0, 3.0, "iron", bias=-0.14, steps=26)
    c1.paint_branch([(cx - 8, cy + 3), (cx + 8, cy + 3)], 3.1, 3.1, "brass", bias=-0.10, steps=18)

    jaw_h, jaw_w = 19.0, 19.5
    arch_back = [(cx + math.cos(math.pi + math.pi * i / 18.0) * jaw_w, cy + 3.8 + math.sin(math.pi + math.pi * i / 18.0) * jaw_h) for i in range(19)]
    for i in range(len(arch_back) - 1):
        c1.paint_branch([arch_back[i], arch_back[i + 1]], 3.1, 3.1, "iron", bias=-0.12, steps=10)

    arch_front = [(cx + math.cos(math.pi + math.pi * i / 18.0) * jaw_w, cy + 6.4 + math.sin(math.pi + math.pi * i / 18.0) * (jaw_h - 1.5)) for i in range(19)]
    for i in range(len(arch_front) - 1):
        c1.paint_branch([arch_front[i], arch_front[i + 1]], 3.2, 3.2, "iron", bias=0.06, steps=10)

    # Dentes entrelaçados ao longo da fenda fechada
    for i, ang_deg in enumerate((205, 224, 243, 262, 280, 299, 318, 336)):
        a = math.radians(ang_deg)
        bx = cx + math.cos(a) * (jaw_w - 0.8)
        by = cy + 5.2 + math.sin(a) * (jaw_h - 0.6)
        tip_off = -3.4 if i % 2 == 0 else 2.2
        _paint_iron_tooth(c1, bx, by, bx + math.cos(a) * 1.1, by + tip_off, half_w=1.8)

    c1.paint_sphere_detail(cx - jaw_w, cy + 4.5, 3.1, ramp="brass", pocket_ao=False)
    c1.paint_sphere_detail(cx + jaw_w, cy + 4.5, 3.1, ramp="brass", pocket_ao=False)
    im1, nm1 = c1.finish(outline_dark=OUTLINE, fill_small_holes=2)

    sheet = Image.new("RGBA", (fw * 2, fh), (0, 0, 0, 0))
    sheet_n = Image.new("RGBA", (fw * 2, fh), (0, 0, 0, 0))
    sheet.paste(im0, (0, 0))
    sheet.paste(im1, (fw, 0))
    sheet_n.paste(nm0, (0, 0))
    sheet_n.paste(nm1, (fw, 0))
    frames_meta = [
        {"frame": 0, "x": 0, "y": 0, "w": fw, "h": fh, "duration": 200},
        {"frame": 1, "x": fw, "y": 0, "w": fw, "h": fh, "duration": 200},
    ]
    tags = [
        {"name": "armada", "from": 0, "to": 0, "direction": "forward", "loop": True},
        {"name": "disparada", "from": 1, "to": 1, "direction": "forward", "loop": True},
    ]
    return sheet, sheet_n, frames_meta, tags


# ---------------------------------------------------------------------------
# Exportação canônica + Pranchas de validação
# ---------------------------------------------------------------------------

def save_static(out_dir: Path, name: str, im: Image.Image, nm: Image.Image, pivot: tuple[int, int]) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    w, h = im.size
    png = out_dir / f"{name}.png"
    im.save(png)
    nm.save(out_dir / f"{name}_n.png")
    meta = {
        "frameSize": {"w": w, "h": h},
        "frames": [{"frame": 0, "x": 0, "y": 0, "w": w, "h": h, "duration": 140}],
        "image": f"{name}.png",
        "scale": 1,
        "size": {"w": w, "h": h},
        "tags": [],
        "pivot": {"x": pivot[0], "y": pivot[1]},
        "pixelsPerUnit": PPU,
    }
    (out_dir / f"{name}.json").write_text(json.dumps(meta, indent="\t") + "\n", encoding="utf-8")
    return png


def save_sheet(
    out_dir: Path,
    name: str,
    sheet: Image.Image,
    sheet_n: Image.Image,
    fw: int,
    fh: int,
    pivot: tuple[int, int],
    frames_meta: list[dict],
    tags: list[dict],
) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    png = out_dir / f"{name}.png"
    sheet.save(png)
    sheet_n.save(out_dir / f"{name}_n.png")
    meta = {
        "frameSize": {"w": fw, "h": fh},
        "frames": frames_meta,
        "image": f"{name}.png",
        "scale": 1,
        "size": {"w": sheet.width, "h": sheet.height},
        "tags": tags,
        "pivot": {"x": pivot[0], "y": pivot[1]},
        "pixelsPerUnit": PPU,
    }
    (out_dir / f"{name}.json").write_text(json.dumps(meta, indent="\t") + "\n", encoding="utf-8")
    return png


def build_validation_sheet(sprites: dict[str, tuple[Image.Image, tuple[int, int]]]) -> Path:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 1360, 620
    board = Image.new("RGBA", (W, H), (36, 33, 29, 255))
    draw = ImageDraw.Draw(board)
    g1, g2 = 420, 590
    draw.line([(20, g1), (W - 20, g1)], fill=(90, 82, 68, 255), width=2)
    draw.line([(20, g2), (W - 20, g2)], fill=(90, 82, 68, 255), width=2)

    ref_path = ROOT / "assets" / "art" / "personagens" / "mestre_de_classes.png"
    if ref_path.exists():
        ref = Image.open(ref_path).convert("RGBA")
        ref2 = ref.resize((ref.width * 2, ref.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(ref2, (20, g1 - 119 * 2))

    for name, x_pos in (
        ("arvore_carvalho", 220),
        ("arvore_pinheiro", 550),
        ("arvore_frutifera", 815),
        ("arvore_frutifera_esgotado", 1090),
    ):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(im2, (x_pos, g1 - py * 2))

    for name, x_pos in (
        ("arvore_carvalho_esgotado", 20),
        ("arvore_pinheiro_esgotado", 215),
        ("arbusto", 415),
        ("arbusto_esgotado", 580),
        ("arbusto_frutifero", 745),
        ("arbusto_frutifero_esgotado", 910),
    ):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        board.alpha_composite(im2, (x_pos, g2 - py * 2))

    trap_im, _ = sprites["armadilha"]
    for i in range(2):
        fr = trap_im.crop((i * 80, 0, (i + 1) * 80, 56))
        fr2 = fr.resize((160, 112), Image.Resampling.NEAREST)
        board.alpha_composite(fr2, (1075 + i * 140, g2 - 42 * 2))

    out_path = PREVIEW_DIR / "prancha_sec1_escala.png"
    board.save(out_path)

    fx_board = Image.new("RGBA", (1280, 420), (30, 36, 44, 255))
    boia_im, _ = sprites["pesca_boia"]
    for i in range(7):
        fr = boia_im.crop((i * 56, 0, (i + 1) * 56, 56))
        fr3 = fr.resize((168, 168), Image.Resampling.NEAREST)
        fx_board.alpha_composite(fr3, (28 + i * 176, 28))
    for i in range(2):
        fr = trap_im.crop((i * 80, 0, (i + 1) * 80, 56))
        fr3 = fr.resize((240, 168), Image.Resampling.NEAREST)
        fx_board.alpha_composite(fr3, (60 + i * 280, 224))
    fx_board.save(PREVIEW_DIR / "prancha_sec1_fx.png")

    # Terceira prancha: Comparativo de variações V1 · V2 · V3 de todas as 5 espécies (2× na linha do chão)
    VW, VH = 1580, 920
    vb = Image.new("RGBA", (VW, VH), (36, 33, 29, 255))
    vdraw = ImageDraw.Draw(vb)
    vg1, vg2, vg3 = 420, 740, 895
    for gy in (vg1, vg2, vg3):
        vdraw.line([(20, gy), (VW - 20, gy)], fill=(90, 82, 68, 255), width=2)

    # Fila 1: Carvalho V1, V2, V3 + Pinheiro V1, V2, V3
    x_cur = 20
    for name in ("arvore_carvalho", "arvore_carvalho_2", "arvore_carvalho_3"):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        vb.alpha_composite(im2, (x_cur, vg1 - py * 2))
        x_cur += im2.width - 56
    x_cur += 56
    for name in ("arvore_pinheiro", "arvore_pinheiro_2", "arvore_pinheiro_3"):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        vb.alpha_composite(im2, (x_cur, vg1 - py * 2))
        x_cur += im2.width - 42

    # Fila 2: Frutífera V1, V2, V3 + Mestre 72 ppu + Frutífera colhidas V2/V3
    if ref_path.exists():
        ref = Image.open(ref_path).convert("RGBA")
        ref2 = ref.resize((ref.width * 2, ref.height * 2), Image.Resampling.NEAREST)
        vb.alpha_composite(ref2, (20, vg2 - 119 * 2))
    x_cur = 185
    for name in ("arvore_frutifera", "arvore_frutifera_2", "arvore_frutifera_3", "arvore_frutifera_2_esgotado", "arvore_frutifera_3_esgotado"):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        vb.alpha_composite(im2, (x_cur, vg2 - py * 2))
        x_cur += im2.width - 36

    # Fila 3: Arbusto V1, V2, V3 + Arbusto Frutífero V1, V2, V3 + colhidos V2/V3
    x_cur = 20
    for name in (
        "arbusto", "arbusto_2", "arbusto_3",
        "arbusto_frutifero", "arbusto_frutifero_2", "arbusto_frutifero_3",
        "arbusto_frutifero_2_esgotado", "arbusto_frutifero_3_esgotado",
    ):
        im, (_px, py) = sprites[name]
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        vb.alpha_composite(im2, (x_cur, vg3 - py * 2))
        x_cur += im2.width + 18

    vb.save(PREVIEW_DIR / "prancha_sec1_variacoes.png")
    return out_path


def main() -> None:
    pal = _verify_ramps_in_gpl()
    sprites: dict[str, tuple[Image.Image, tuple[int, int]]] = {}
    generated: list[Path] = []

    jobs = [
        ("arvore_carvalho", build_oak, (80, 186)),
        ("arvore_carvalho_2", build_oak_v2, (80, 186)),
        ("arvore_carvalho_3", build_oak_v3, (80, 186)),
        ("arvore_carvalho_esgotado", build_oak_stump, (48, 64)),
        ("arvore_pinheiro", build_pine, (62, 194)),
        ("arvore_pinheiro_2", build_pine_v2, (62, 194)),
        ("arvore_pinheiro_3", build_pine_v3, (62, 194)),
        ("arvore_pinheiro_esgotado", build_pine_stump, (48, 64)),
        ("arvore_frutifera", lambda: build_fruit_tree(True), (72, 154)),
        ("arvore_frutifera_2", lambda: build_fruit_tree_v2(True), (72, 154)),
        ("arvore_frutifera_3", lambda: build_fruit_tree_v3(True), (72, 154)),
        ("arvore_frutifera_esgotado", lambda: build_fruit_tree(False), (72, 154)),
        ("arvore_frutifera_2_esgotado", lambda: build_fruit_tree_v2(False), (72, 154)),
        ("arvore_frutifera_3_esgotado", lambda: build_fruit_tree_v3(False), (72, 154)),
        ("arbusto", build_bush, (40, 54)),
        ("arbusto_2", build_bush_v2, (40, 54)),
        ("arbusto_3", build_bush_v3, (40, 54)),
        ("arbusto_esgotado", build_bush_cut, (40, 54)),
        ("arbusto_frutifero", lambda: build_berry_bush(True), (40, 54)),
        ("arbusto_frutifero_2", lambda: build_berry_bush_v2(True), (40, 54)),
        ("arbusto_frutifero_3", lambda: build_berry_bush_v3(True), (40, 54)),
        ("arbusto_frutifero_esgotado", lambda: build_berry_bush(False), (40, 54)),
        ("arbusto_frutifero_2_esgotado", lambda: build_berry_bush_v2(False), (40, 54)),
        ("arbusto_frutifero_3_esgotado", lambda: build_berry_bush_v3(False), (40, 54)),
    ]

    for name, fn, pivot in jobs:
        im, nm = fn()
        p = save_static(PROPS_DIR, name, im, nm, pivot)
        sprites[name] = (im, pivot)
        generated.append(p)
        print(f"OK {p.relative_to(ROOT)}  {im.size[0]}x{im.size[1]}  pivô={pivot}")

    boia_sh, boia_n, boia_fm, boia_tags = build_fishing_sheet()
    p_boia = save_sheet(FX_DIR, "pesca_boia", boia_sh, boia_n, 56, 56, (28, 38), boia_fm, boia_tags)
    sprites["pesca_boia"] = (boia_sh, (28, 38))
    generated.append(p_boia)
    print(f"OK {p_boia.relative_to(ROOT)}  {boia_sh.size[0]}x{boia_sh.size[1]}  7q")

    trap_sh, trap_n, trap_fm, trap_tags = build_trap_sheet()
    p_trap = save_sheet(FX_DIR, "armadilha", trap_sh, trap_n, 80, 56, (40, 42), trap_fm, trap_tags)
    sprites["armadilha"] = (trap_sh, (40, 42))
    generated.append(p_trap)
    print(f"OK {p_trap.relative_to(ROOT)}  {trap_sh.size[0]}x{trap_sh.size[1]}  2q")

    for p in generated:
        im = Image.open(p).convert("RGBA")
        nrm = Image.open(p.with_name(p.stem + "_n.png")).convert("RGBA")
        px = im.load()
        npx = nrm.load()
        fora = set()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                na = npx[x, y][3]
                if a not in (0, 255):
                    raise AssertionError(f"Alfa parcial {a} em {p} ({x},{y})")
                if (na > 0) != (a > 0):
                    raise AssertionError(f"Normal alfa diverge em {p} ({x},{y})")
                if a == 255 and (r, g, b) not in pal:
                    fora.add((r, g, b))
        if fora:
            raise AssertionError(f"Cores fora da paleta em {p}: {fora}")

    prev = build_validation_sheet(sprites)
    print(f"Prancha de validação: {prev.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
