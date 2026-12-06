#!/usr/bin/env python3
"""Gerador das 11 peças e props interativos 2.5D da Via A (72 ppu · Síntese 5).

Cada prop é construído em buffer Z volumétrico (albedo + profundidade + normal OpenGL
+ rampa de material) com projeção frontal a 35°, luz única do alto-esquerda, oclusão
de contato, contorno seletivo (#17100f na sombra/base, tom escuro da rampa na luz),
alfa binário (0/255) e 100% cores verificadas em `docs/arte/itens_v2/paleta_itens.gpl`.

Saída: `docs/arte/arquitetura/via_a/props/<nome>.{png,_n.png,.json}`.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"
OUT_DIR = ROOT / "docs" / "arte" / "arquitetura" / "via_a" / "props"

PPU = 72
OUTLINE = (23, 16, 15)  # #17100f

# Luz única alto-esquerda (OpenGL: +X direita, +Y cima, +Z câmera)
_LN = math.sqrt(0.58**2 + 0.68**2 + 0.45**2)
LX, LY, LZ = -0.58 / _LN, 0.68 / _LN, 0.45 / _LN


def _hex(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# Rampas 100% verificadas em docs/arte/itens_v2/paleta_itens.gpl (índice 0 = luz -> fim = sombra)
RAMPS: dict[str, list[tuple[int, int, int]]] = {
    "pedra_lavrada": [_hex(c) for c in ["#d0ccc0", "#b8b4a8", "#a09c90", "#8a867b", "#747066", "#615b4f", "#4e4b46", "#373a37"]],
    "pedra_seca":    [_hex(c) for c in ["#aaa498", "#968f7c", "#857e6c", "#6c675e", "#58534f", "#4b4643", "#3c302f", "#2a2725"]],
    "madeira":       [_hex(c) for c in ["#b07a44", "#8a5a30", "#744a28", "#5e3a20", "#4f2e1c", "#40261a", "#36201a", "#221910"]],
    "casca":         [_hex(c) for c in ["#8a6a3c", "#7a4a2a", "#643c23", "#4f2e1c", "#42271b", "#36201a", "#281d17", "#1f1917"]],
    "tabua_clara":   [_hex(c) for c in ["#e0d0a4", "#c8b48a", "#a8844a", "#8a6a3c", "#7a5c33", "#584021", "#463218", "#36201a"]],
    "telha":         [_hex(c) for c in ["#c45a41", "#b04a36", "#973d2f", "#7e3028", "#692824", "#542020", "#42201c", "#2a1e13"]],
    "ardosia":       [_hex(c) for c in ["#5e6a7e", "#4f536a", "#444e60", "#394253", "#2f3746", "#272d3a", "#1f242f", "#1c1c24"]],
    "ferro":         [_hex(c) for c in ["#c2cdd4", "#9a9c98", "#838682", "#6d706c", "#5b5e5a", "#4a4c49", "#373a37", "#221f1e"]],
    "ferro_escuro":  [_hex(c) for c in ["#838682", "#6d706c", "#5b5e5a", "#4a4c49", "#373a37", "#2e302e", "#221f1e", "#1a1a1e"]],
    "pinho_ind":     [_hex(c) for c in ["#424e2f", "#363f2a", "#345a2a", "#2c4c25", "#243e20", "#1f242f", "#1a1a1e"]],
    "lona":          [_hex(c) for c in ["#bfb69e", "#ada38a", "#a8977b", "#857e6c", "#736c5d", "#615b4f", "#514c43", "#423e37"]],
    "latao":         [_hex(c) for c in ["#f0d890", "#d8bc7c", "#c0a364", "#a98a4c", "#8f753d", "#76602f", "#614e27", "#4c3d20"]],
    "cobre":         [_hex(c) for c in ["#e8a88a", "#c46c30", "#a85a44", "#874232", "#74382c", "#5a2e18", "#42201c", "#2a1e16"]],
    "vidro":         [_hex(c) for c in ["#edf2f5", "#c8d1d6", "#9ac8e8", "#72a1c8", "#4a7aa8", "#3c628e", "#2e4a74", "#1e2e4a"]],
    "brasa":         [_hex(c) for c in ["#f4ecd0", "#f0d060", "#ec9426", "#c46c30", "#a83634", "#7e1f2a", "#4e141c", "#2a1e13"]],
    "cristal":       [_hex(c) for c in ["#e6fff8", "#b2f7ec", "#7ef0e0", "#56d4ca", "#2fb8b4", "#249396", "#1a6e78", "#263c5f"]],
    "tinta_verm":    [_hex(c) for c in ["#bc785c", "#a85a44", "#874232", "#74382c", "#622f26", "#522721", "#42201c", "#2a1e16"]],
    "papel":         [_hex(c) for c in ["#f4ecdc", "#e9dfc6", "#d8caa4", "#c0b18f", "#a8987a", "#918060", "#73624a", "#52493b"]],
    "folha":         [_hex(c) for c in ["#8ea05a", "#7d904f", "#6c8044", "#5d6f3c", "#4e5e34", "#424e2f", "#363f2a", "#243e20"]],
    "couro":         [_hex(c) for c in ["#7a5a40", "#643c23", "#5a402e", "#4f2e1c", "#3e2c21", "#36201a", "#281d17", "#1f1917"]],
}


def verify_ramps() -> None:
    pal: set[tuple[int, int, int]] = set()
    for line in PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        p = line.strip().split()
        if len(p) >= 3 and p[0].isdigit():
            pal.add((int(p[0]), int(p[1]), int(p[2])))
    bad = [(k, c) for k, cols in RAMPS.items() for c in cols if c not in pal]
    if OUTLINE not in pal:
        bad.append(("outline", OUTLINE))
    if bad:
        raise ValueError(f"Cores fora de paleta_itens.gpl: {bad}")


def _hash2(x: int, y: int, seed: int = 0) -> float:
    h = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


class PropCanvas:
    """Buffer 2.5D com Z-buffer, normal OpenGL e controle por rampa de material."""

    def __init__(self, w: int, h: int, pivot: tuple[int, int]) -> None:
        self.w = w
        self.h = h
        self.pivot = pivot
        n = w * h
        self.rgb: list[tuple[int, int, int]] = [(0, 0, 0)] * n
        self.alpha = bytearray(n)
        self.zbuf = [-1e9] * n
        self.nrm: list[tuple[float, float, float]] = [(0.0, 0.0, 1.0)] * n
        self.ramp: list[str] = [""] * n
        self.tone = [0] * n

    def put(
        self,
        x: int,
        y: int,
        z: float,
        ramp: str,
        tone_val: float,
        nx: float,
        ny: float,
        nz: float,
        force: bool = False,
    ) -> None:
        """tone_val em [0, 1] (1 = highlight, 0 = sombra profunda)."""
        if x < 1 or x >= self.w - 1 or y < 1 or y >= self.h - 1:
            return
        k = y * self.w + x
        if not force and z < self.zbuf[k]:
            return
        cols = RAMPS[ramp]
        v = max(0.0, min(1.0, tone_val))
        idx = int(round((1.0 - v) * (len(cols) - 1)))
        idx = max(0, min(len(cols) - 1, idx))
        ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
        self.rgb[k] = cols[idx]
        self.alpha[k] = 1
        self.zbuf[k] = z
        self.nrm[k] = (nx / ln, ny / ln, nz / ln)
        self.ramp[k] = ramp
        self.tone[k] = idx

    def put_idx(
        self,
        x: int,
        y: int,
        z: float,
        ramp: str,
        idx: int,
        nx: float,
        ny: float,
        nz: float,
        force: bool = False,
    ) -> None:
        if x < 1 or x >= self.w - 1 or y < 1 or y >= self.h - 1:
            return
        k = y * self.w + x
        if not force and z < self.zbuf[k]:
            return
        cols = RAMPS[ramp]
        idx = max(0, min(len(cols) - 1, idx))
        ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
        self.rgb[k] = cols[idx]
        self.alpha[k] = 1
        self.zbuf[k] = z
        self.nrm[k] = (nx / ln, ny / ln, nz / ln)
        self.ramp[k] = ramp
        self.tone[k] = idx

    @staticmethod
    def lit(nx: float, ny: float, nz: float, bias: float = 0.0, contrast: float = 0.52) -> float:
        ln = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
        dot = (nx * LX + ny * LY + nz * LZ) / ln
        return max(0.0, min(1.0, 0.48 + dot * contrast + bias))

    def box(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        z: float,
        ramp: str,
        top_h: int = 0,
        side_w: int = 0,
        tex: str = "flat",
        bias: float = 0.0,
        bevel: bool = True,
    ) -> None:
        """Caixa 2.5D com face frontal, topo visível (câmera 35°) e lateral direita em sombra."""
        # Topo (inclinado para cima -> recebe luz cheia)
        if top_h > 0:
            for ty in range(y0 - top_h, y0):
                frac = (ty - (y0 - top_h)) / max(1.0, float(top_h))
                for tx in range(x0, x1 + 1):
                    nx, ny, nz = -0.10, 0.86, 0.50
                    v = self.lit(nx, ny, nz, bias=bias + 0.14 - frac * 0.06)
                    if bevel and ty == y0 - 1:
                        v += 0.10  # crista frontal clara
                    elif bevel and ty == y0 - top_h:
                        v -= 0.08
                    v += (_hash2(tx // 2, ty // 2, 11) - 0.5) * 0.08
                    self.put(tx, ty, z + 0.2 - frac * 0.1, ramp, v, nx, ny, nz)

        # Face frontal (+Z)
        for y in range(y0, y1 + 1):
            fy = (y - y0) / max(1.0, float(y1 - y0))
            for x in range(x0, x1 + 1):
                fx = (x - x0) / max(1.0, float(x1 - x0))
                nx = -0.18 + fx * 0.36
                ny = 0.10 - fy * 0.22
                nz = 0.94
                v = self.lit(nx, ny, nz, bias=bias)
                # Oclusão de contato na base e borda direita
                if fy > 0.86:
                    v -= (fy - 0.86) * 1.15
                if bevel and (x == x0 or y == y0):
                    v += 0.10
                elif bevel and (x == x1 or y == y1):
                    v -= 0.12
                v = self._apply_tex(x, y, x0, y0, v, tex)
                self.put(x, y, z, ramp, v, nx, ny, nz)

        # Lateral direita em sombra (+X)
        if side_w > 0:
            for y in range(y0 - top_h, y1 + 1):
                for s in range(1, side_w + 1):
                    sx = x1 + s
                    # Corte diagonal no topo (35°)
                    if y < y0 - top_h + int(s * 0.55):
                        continue
                    if y > y1 - int(s * 0.45):
                        continue
                    nx, ny, nz = 0.86, -0.05, 0.50
                    v = self.lit(nx, ny, nz, bias=bias - 0.16)
                    v = self._apply_tex(sx, y, x1, y0, v, tex)
                    self.put(sx, y, z - s * 0.15, ramp, v, nx, ny, nz)

    def _apply_tex(self, x: int, y: int, x0: int, y0: int, v: float, tex: str) -> float:
        lx, ly = x - x0, y - y0
        if tex == "wood_v":
            if lx % 6 == 0:
                return v - 0.24
            if lx % 6 == 1:
                return v + 0.08
            return v + math.sin(ly * 0.35 + lx * 0.7) * 0.05
        if tex == "wood_h":
            if ly % 5 == 0:
                return v - 0.24
            if ly % 5 == 1:
                return v + 0.08
            return v + math.sin(lx * 0.32 + ly * 0.6) * 0.05
        if tex == "stone":
            row = ly // 7
            shift = (row % 2) * 6
            if ly % 7 == 0 or (lx + shift) % 12 == 0:
                return v - 0.26
            if ly % 7 == 1:
                return v + 0.08
            bid = row * 13 + (lx + shift) // 12
            return v + (_hash2(bid, row, 7) - 0.5) * 0.14
        if tex == "ashlar":
            row = ly // 8
            shift = (row % 2) * 8
            if ly % 8 == 0 or (lx + shift) % 16 == 0:
                return v - 0.22
            if ly % 8 == 1 or (lx + shift) % 16 == 1:
                return v + 0.09
            bid = row * 19 + (lx + shift) // 16
            return v + (_hash2(bid, row, 3) - 0.5) * 0.10
        if tex == "shingle":
            row = ly // 6
            shift = (row % 2) * 4
            if ly % 6 == 5 or (lx + shift) % 8 == 0:
                return v - 0.24
            if ly % 6 == 0:
                return v + 0.10
            return v + (_hash2((lx + shift) // 8, row, 5) - 0.5) * 0.12
        if tex == "iron":
            n = (_hash2(x // 2, y // 2, 19) - 0.5) * 0.12
            return v + n
        if tex == "canvas":
            return v + math.sin(ly * 0.55) * 0.06 + (_hash2(x // 3, y // 2, 23) - 0.5) * 0.08
        return v

    def cyl_v(
        self,
        cx: float,
        y0: int,
        y1: int,
        rx: float,
        ry_cap: float,
        z: float,
        ramp: str,
        tex: str = "flat",
        bias: float = 0.0,
        hollow_top: bool = False,
        top_ramp: str | None = None,
    ) -> None:
        """Cilindro vertical visto a 35° (com curvatura de cilindro no X e tampa elíptica)."""
        for y in range(y0, y1 + 1):
            fy = (y - y0) / max(1.0, float(y1 - y0))
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x - cx) / max(rx, 0.5)
                if abs(dx) > 1.0:
                    continue
                cz = math.sqrt(max(0.0, 1.0 - dx * dx))
                # Base arredondada pela perspectiva 35°
                bot_drop = int(round(cz * ry_cap))
                if y > y1 + bot_drop:
                    continue
                nx = dx * 0.92
                ny = 0.06 - fy * 0.14
                nz = max(0.25, cz)
                v = self.lit(nx, ny, nz, bias=bias)
                if fy > 0.85:
                    v -= (fy - 0.85) * 1.1
                v = self._apply_tex(x, y, int(cx - rx), y0, v, tex)
                self.put(x, y, z + cz * rx * 0.25, ramp, v, nx, ny, nz)

        # Curva inferior extra
        for dy in range(1, int(ry_cap) + 2):
            y = y1 + dy
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x - cx) / max(rx, 0.5)
                if abs(dx) > 1.0:
                    continue
                cz = math.sqrt(max(0.0, 1.0 - dx * dx))
                if dy <= cz * ry_cap:
                    nx, ny, nz = dx * 0.90, -0.18, max(0.25, cz)
                    v = self.lit(nx, ny, nz, bias=bias - 0.16)
                    v = self._apply_tex(x, y, int(cx - rx), y0, v, tex)
                    self.put(x, y, z + cz * rx * 0.25, ramp, v, nx, ny, nz)

        # Tampa elíptica superior
        if ry_cap > 0.5:
            for dy in range(-int(ry_cap) - 1, int(ry_cap) + 2):
                y = y0 + dy
                for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                    dx = (x - cx) / max(rx, 0.5)
                    ey = dy / max(ry_cap, 0.5)
                    r2 = dx * dx + ey * ey
                    if r2 <= 1.0:
                        if hollow_top and r2 < 0.58:
                            # Interior escuro (poço/balde)
                            v = 0.06 + (0.08 if dy < 0 else 0.0)
                            self.put(x, y, z + 0.4, top_ramp or ramp, v, 0.0, 0.2, 0.98)
                        else:
                            nx, ny, nz = dx * 0.25, 0.84, 0.48
                            v = self.lit(nx, ny, nz, bias=bias + 0.16)
                            if r2 > 0.78:
                                v += 0.08 if dx < 0 else -0.08
                            self.put(x, y, z + 0.6 + (1.0 - ey) * 0.1, top_ramp or ramp, v, nx, ny, nz)

    def cyl_h(
        self,
        x0: int,
        x1: int,
        cy: float,
        ry: float,
        z: float,
        ramp: str,
        tex: str = "flat",
        bias: float = 0.0,
        cap_right: bool = True,
        cap_ramp: str | None = None,
    ) -> None:
        """Cilindro horizontal (toras, rolo de corda, tubos)."""
        for x in range(x0, x1 + 1):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                dy = (y - cy) / max(ry, 0.5)
                if abs(dy) > 1.0:
                    continue
                cz = math.sqrt(max(0.0, 1.0 - dy * dy))
                nx = -0.08
                ny = -dy * 0.92
                nz = max(0.25, cz)
                v = self.lit(nx, ny, nz, bias=bias)
                v = self._apply_tex(x, y, x0, int(cy - ry), v, tex)
                self.put(x, y, z + cz * ry * 0.25, ramp, v, nx, ny, nz)
        if cap_right:
            rx_c = max(2.0, ry * 0.48)
            for dx in range(-int(rx_c) - 1, int(rx_c) + 2):
                for dy in range(-int(ry) - 1, int(ry) + 2):
                    if (dx / rx_c) ** 2 + (dy / max(ry, 0.5)) ** 2 <= 1.0:
                        r = math.hypot(dx / rx_c, dy / max(ry, 0.5))
                        ring = 0.12 if (int(r * 5) % 2 == 0) else -0.06
                        v = self.lit(0.70, -dy / max(ry, 1.0) * 0.2, 0.65, bias=bias + 0.10 + ring)
                        self.put(x1 + dx, int(cy) + dy, z + ry * 0.35, cap_ramp or ramp, v, 0.72, 0.0, 0.68)

    def disc(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        z: float,
        ramp: str,
        bias: float = 0.0,
        emissive: bool = False,
        ring_only: float = 0.0,
    ) -> None:
        """Esfera / disco abobadado ou anel (acumulador ciano, roda de ferro, capacete)."""
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x - cx) / max(rx, 0.5)
                dy = (y - cy) / max(ry, 0.5)
                r2 = dx * dx + dy * dy
                if r2 > 1.0 or r2 < ring_only * ring_only:
                    continue
                cz = math.sqrt(max(0.0, 1.0 - r2))
                nx, ny, nz = dx * 0.85, -dy * 0.85, max(0.25, cz)
                if emissive:
                    # Núcleo brilhante com centro quase branco e borda saturada
                    v = max(0.08, min(1.0, 1.0 - math.sqrt(r2) * 0.82 + (-dx - dy) * 0.14))
                else:
                    v = self.lit(nx, ny, nz, bias=bias)
                self.put(x, y, z + cz * 0.8, ramp, v, nx, ny, nz)

    def line(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        z: float,
        ramp: str,
        thickness: float = 1.4,
        bias: float = 0.0,
    ) -> None:
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 2.5))
        tx, ty = x1 - x0, y1 - y0
        tl = math.hypot(tx, ty) + 1e-8
        px_n, py_n = -ty / tl, tx / tl
        r = int(math.ceil(thickness))
        for i in range(steps + 1):
            t = i / float(steps)
            cx = x0 + tx * t
            cy = y0 + ty * t
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    d = math.hypot(dx, dy)
                    if d <= thickness:
                        nx = (dx / max(thickness, 0.5)) * 0.5 + px_n * 0.3
                        ny = -(dy / max(thickness, 0.5)) * 0.5 - py_n * 0.3
                        v = self.lit(nx, ny, 0.8, bias=bias)
                        self.put(int(round(cx + dx)), int(round(cy + dy)), z, ramp, v, nx, ny, 0.8)

    def rivet(self, x: int, y: int, z: float, ramp: str = "latao") -> None:
        self.put_idx(x, y, z + 0.5, ramp, 1, -0.4, 0.5, 0.76)
        self.put_idx(x + 1, y, z + 0.4, ramp, 5, 0.4, 0.1, 0.90)
        self.put_idx(x, y + 1, z + 0.4, ramp, 6, 0.0, -0.5, 0.86)

    def finalize_outline(self) -> None:
        """Contorno seletivo 1 px sem doubles nem furos internos (SKILL.md §6)."""
        w, h = self.w, self.h
        # 1. Fecha micro-furos internos de 1 px (4-vizinhos opacos)
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                k = y * w + x
                if not self.alpha[k]:
                    if (
                        self.alpha[k - 1]
                        and self.alpha[k + 1]
                        and self.alpha[k - w]
                        and self.alpha[k + w]
                    ):
                        # Copia do vizinho superior
                        nk = k - w
                        self.alpha[k] = 1
                        self.rgb[k] = self.rgb[nk]
                        self.nrm[k] = self.nrm[nk]
                        self.ramp[k] = self.ramp[nk]
                        self.tone[k] = min(len(RAMPS[self.ramp[nk]]) - 1, self.tone[nk] + 1)

        # 2. Aplica contorno seletivo na borda externa (4-conectado -> evita doubles em L!)
        orig = bytes(self.alpha)
        to_draw: list[tuple[int, int, tuple[int, int, int], tuple[float, float, float]]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                k = y * w + x
                if orig[k]:
                    continue
                # Checa 4 vizinhos ortogonais (garante 0 doubles de contorno)
                nb = None
                side_lit = False
                if orig[k + 1]:  # pixel à direita -> esta borda está à esquerda (lado da luz!)
                    nb = k + 1
                    side_lit = True
                elif orig[k + w]:  # pixel abaixo -> esta borda está no topo (lado da luz!)
                    nb = k + w
                    side_lit = True
                elif orig[k - 1]:  # pixel à esquerda -> borda direita (sombra)
                    nb = k - 1
                    side_lit = False
                elif orig[k - w]:  # pixel acima -> borda inferior (base/sombra)
                    nb = k - w
                    side_lit = False
                if nb is not None:
                    rn = self.ramp[nb]
                    if side_lit and rn:
                        col = RAMPS[rn][-1]  # tom mais escuro da rampa na luz
                    else:
                        col = OUTLINE  # #17100f na sombra e base
                    to_draw.append((x, y, col, self.nrm[nb]))
        for x, y, col, nrm in to_draw:
            k = y * w + x
            self.alpha[k] = 1
            self.rgb[k] = col
            self.nrm[k] = nrm

        # 3. Oclusão de contato 1 px na base inferior da silhueta
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                k = y * w + x
                if self.alpha[k] and not self.alpha[k + w] and self.ramp[k]:
                    cols = RAMPS[self.ramp[k]]
                    nt = min(len(cols) - 1, self.tone[k] + 2)
                    self.rgb[k] = cols[nt]

    def save(self, name: str) -> None:
        self.finalize_outline()
        w, h = self.w, self.h
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        nrm = Image.new("RGBA", (w, h), (128, 128, 255, 0))
        px = im.load()
        npx = nrm.load()
        for y in range(h):
            for x in range(w):
                k = y * w + x
                if self.alpha[k]:
                    r, g, b = self.rgb[k]
                    px[x, y] = (r, g, b, 255)
                    nx, ny, nz = self.nrm[k]
                    npx[x, y] = (
                        int(max(0, min(255, round((nx * 0.5 + 0.5) * 255)))),
                        int(max(0, min(255, round((ny * 0.5 + 0.5) * 255)))),
                        int(max(0, min(255, round((nz * 0.5 + 0.5) * 255)))),
                        255,
                    )
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        im.save(OUT_DIR / f"{name}.png")
        nrm.save(OUT_DIR / f"{name}_n.png")
        meta = {
            "format": "paprika",
            "image": f"{name}.png",
            "scale": 1,
            "size": {"w": w, "h": h},
            "frameSize": {"w": w, "h": h},
            "pivot": {"x": self.pivot[0], "y": self.pivot[1]},
            "pixelsPerUnit": PPU,
            "frames": [{"frame": 0, "x": 0, "y": 0, "w": w, "h": h, "duration": 100}],
            "tags": [{"name": "idle", "from": 0, "to": 0}],
        }
        (OUT_DIR / f"{name}.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------
# 11 Peças & Props Interativos 2.5D da Via A (72 ppu)
# ---------------------------------------------------------------------------

def build_forja_fornalha() -> PropCanvas:
    """1. Fornalha da Forja do Bruno (pedra seca + arco com brasas + coifa rebitada + fole)."""
    c = PropCanvas(96, 112, (48, 105))
    # Chaminé / duto superior em ferro rebitado
    c.box(34, 8, 56, 34, 2.0, "ferro_escuro", top_h=5, side_w=6, tex="iron", bias=-0.05)
    c.box(32, 16, 58, 19, 2.6, "ferro", top_h=1, side_w=6, bias=0.05)  # cinta de ferro
    # Coifa trapezoidal de ferro rebitada
    for y in range(34, 58):
        t = (y - 34) / 24.0
        lx = int(round(34 - t * 18))
        rx = int(round(56 + t * 16))
        for x in range(lx, rx + 1):
            fx = (x - lx) / max(1.0, float(rx - lx))
            nx = -0.35 + fx * 0.70
            ny = 0.35
            nz = 0.82
            v = c.lit(nx, ny, nz, bias=-0.04)
            if y == 57:
                v -= 0.16
            elif y == 55:
                v += 0.12
            v += (_hash2(x // 2, y // 2, 31) - 0.5) * 0.10
            c.put(x, y, 3.0 + t * 0.4, "ferro_escuro", v, nx, ny, nz)
    for rx in (20, 32, 44, 56, 68):
        c.rivet(rx, 54, 3.8, "ferro")
    # Corpo principal de pedra seca (lareira da forja)
    c.box(14, 58, 74, 104, 2.5, "pedra_seca", top_h=4, side_w=8, tex="stone", bias=-0.02)
    # Arco interno escuro + leito de brasa viva (acento quente)
    for y in range(66, 92):
        for x in range(26, 62):
            dx = (x - 44) / 18.0
            dy = (y - 76) / 11.0
            if y >= 76 or dx * dx + dy * dy <= 1.0:
                if y >= 81:
                    # Leito de brasas/carvão aceso
                    heat = 1.0 - abs(dx) * 0.55 - abs(y - 86) / 9.0 * 0.45 + (_hash2(x, y, 4) - 0.5) * 0.25
                    c.put(x, y, 3.2, "brasa", max(0.12, min(0.98, heat)), 0.0, 0.2, 0.98)
                else:
                    # Interior esfumaçado iluminado por baixo
                    glow = max(0.0, 1.0 - (81 - y) / 15.0) * (1.0 - abs(dx) * 0.6)
                    if glow > 0.35:
                        c.put(x, y, 2.9, "brasa", glow * 0.45, 0.0, -0.3, 0.95)
                    else:
                        c.put_idx(x, y, 2.8, "ferro_escuro", 7, 0.0, 0.0, 1.0)
    # Moldura de pedra no arco da boca
    for a in range(181):
        rad = math.radians(a)
        ax = int(round(44 + math.cos(rad) * 19))
        ay = int(round(76 - math.sin(rad) * 12))
        c.box(ax - 1, ay - 1, ax + 1, ay + 1, 3.4, "pedra_lavrada", bevel=False, bias=0.05)
    # Pilha de carvão na base inferior
    c.box(24, 94, 64, 104, 3.0, "ferro_escuro", top_h=2, tex="iron", bias=-0.18)
    # Fole de couro/madeira encostado à direita
    c.box(74, 72, 88, 98, 4.0, "couro", top_h=3, side_w=3, tex="canvas", bias=-0.05)
    c.box(75, 70, 87, 74, 4.5, "madeira", top_h=2, side_w=3, bias=0.04)
    c.line(74, 84, 65, 84, 4.6, "latao", thickness=1.8, bias=0.10)  # bico de latão
    # Tenaz de ferro pendurada à esquerda
    c.line(18, 62, 18, 86, 4.2, "ferro", thickness=1.2, bias=0.05)
    c.line(21, 62, 21, 86, 4.2, "ferro", thickness=1.2, bias=-0.05)
    return c


def build_forja_bigorna() -> PropCanvas:
    """2. Bigorna no cepo + tina de têmpera + capacete amassado p/ conserto (CON-05)."""
    c = PropCanvas(84, 72, (42, 65))
    # Cepo de carvalho com cintas de ferro
    c.cyl_v(36, 38, 61, 16, 4, 2.0, "casca", tex="wood_v", bias=-0.05, top_ramp="tabua_clara")
    c.cyl_v(36, 44, 47, 16.6, 3.8, 2.6, "ferro_escuro", tex="iron", bias=0.02)
    c.cyl_v(36, 54, 57, 16.6, 3.8, 2.6, "ferro_escuro", tex="iron", bias=-0.04)
    # Bigorna de aço (base, cintura, mesa polida e chifre à esquerda)
    c.box(24, 33, 48, 38, 4.2, "ferro_escuro", top_h=2, side_w=3, tex="iron", bias=-0.06)
    c.box(28, 25, 44, 34, 4.5, "ferro_escuro", side_w=2, tex="iron", bias=-0.08)
    c.box(23, 18, 52, 26, 5.0, "ferro", top_h=4, side_w=3, tex="iron", bias=0.12)
    # Chifre pontiagudo da bigorna à esquerda
    for x in range(11, 24):
        t = (x - 11) / 13.0
        h_half = max(1, int(round(1 + t * 3.5)))
        for y in range(21 - h_half, 21 + h_half + 1):
            ny = -(y - 21) / max(1.0, float(h_half)) * 0.85
            v = c.lit(-0.35, ny, 0.82, bias=0.14)
            c.put(x, y, 5.1, "ferro", v, -0.35, ny, 0.82)
    # Martelo pousado na mesa da bigorna
    c.line(33, 17, 48, 12, 6.0, "madeira", thickness=1.5, bias=0.08)
    c.box(29, 13, 36, 19, 6.4, "ferro", top_h=2, side_w=2, bias=0.06)
    # Tina de madeira com água de têmpera à direita
    c.cyl_v(64, 44, 62, 11, 3.5, 3.2, "madeira", tex="wood_v", bias=-0.04, hollow_top=True, top_ramp="ardosia")
    c.cyl_v(64, 49, 51, 11.4, 3.2, 3.8, "ferro_escuro", bias=0.04)
    c.cyl_v(64, 57, 59, 11.4, 3.2, 3.8, "ferro_escuro", bias=-0.04)
    # Capacete de trincheira amassado no chão à esquerda (para conserto)
    c.disc(14, 58, 9, 6, 4.8, "ferro_escuro", bias=0.06)
    c.cyl_v(14, 61, 63, 11, 2.2, 4.9, "ferro_escuro", bias=-0.02)
    c.box(10, 56, 15, 59, 5.8, "tinta_verm", bevel=False, bias=0.04)  # lasca vermelha
    return c


def build_oficina_maquina_corrente() -> PropCanvas:
    """3. Máquina da Corrente (PRO-12): corpo verde-pinho/ferro, prensa, cobre e núcleo ciano."""
    c = PropCanvas(116, 128, (58, 121))
    # Base pesada de pedra lavrada + chapa de ferro
    c.box(14, 108, 102, 120, 1.0, "pedra_lavrada", top_h=6, side_w=6, tex="ashlar", bias=-0.06)
    # Caldeira/torre verde-pinho à direita (referência direta da Estação-Capela!)
    c.cyl_v(84, 42, 108, 17, 5, 2.2, "pinho_ind", tex="iron", bias=0.02, top_ramp="ferro_escuro")
    # Cintas de latão na caldeira verde-pinho
    c.cyl_v(84, 56, 59, 17.6, 4.8, 3.2, "latao", bias=0.06)
    c.cyl_v(84, 86, 89, 17.6, 4.8, 3.2, "latao", bias=-0.02)
    # Chaminé estreita de ferro saindo do topo da caldeira
    c.cyl_v(84, 10, 42, 6, 2.2, 2.4, "ferro_escuro", tex="iron", bias=0.04)
    c.cyl_v(84, 10, 13, 8, 2.5, 3.0, "ferro", bias=0.08)
    # Bloco principal de ferro fosco rebitado (chassi do acumulador)
    c.box(34, 44, 76, 110, 3.5, "ferro_escuro", top_h=8, side_w=6, tex="iron", bias=-0.04)
    for rx in (38, 55, 72):
        c.rivet(rx, 48, 4.4, "latao")
        c.rivet(rx, 104, 4.4, "latao")
    # Tubulação de cobre/latão ligando caldeira -> topo -> núcleo ciano (com flanges de encaixe)
    c.cyl_v(84, 39, 43, 8.5, 2.5, 4.9, "latao", bias=0.08)
    c.line(84, 42, 84, 28, 4.8, "latao", thickness=2.6, bias=0.10)
    c.line(84, 28, 56, 28, 4.8, "latao", thickness=2.6, bias=0.14)
    c.line(56, 28, 56, 56, 5.2, "latao", thickness=2.6, bias=0.08)
    c.box(52, 54, 60, 58, 5.6, "latao", top_h=1, bias=0.12)
    c.line(36, 72, 24, 72, 5.0, "cobre", thickness=2.2, bias=0.08)
    # Acumulador circular de cristal ciano (ÚNICO acento saturado forte!)
    c.disc(56, 74, 17, 17, 5.5, "latao", bias=0.08)  # aro externo de latão
    c.disc(56, 74, 14, 14, 6.0, "ferro_escuro", bias=-0.06)
    c.disc(56, 74, 12, 12, 6.5, "cristal", emissive=True)  # núcleo brilhante ciano
    c.disc(56, 74, 7, 7, 7.0, "cristal", bias=0.22, ring_only=0.62)  # anel interno de lente
    for a in range(0, 360, 45):
        rx = int(round(56 + math.cos(math.radians(a)) * 15.2))
        ry = int(round(74 + math.sin(math.radians(a)) * 15.2))
        c.rivet(rx, ry, 7.2, "latao")
    # Prensa de manivela / volante acoplado à esquerda
    c.box(16, 62, 34, 108, 3.2, "ferro_escuro", top_h=5, side_w=3, tex="iron", bias=-0.06)
    c.box(18, 76, 32, 82, 4.6, "cobre", top_h=2, bias=0.06)  # pistão/bigorna da prensa
    c.disc(20, 62, 11, 11, 5.6, "ferro", bias=0.08, ring_only=0.72)  # volante
    for a in range(0, 360, 60):
        ex = 20 + math.cos(math.radians(a)) * 9.5
        ey = 62 + math.sin(math.radians(a)) * 9.5
        c.line(20, 62, ex, ey, 5.5, "ferro_escuro", thickness=1.1, bias=0.04)
    c.disc(20, 62, 3, 3, 5.9, "latao", bias=0.14)
    return c


def build_estufa_bancada_ervas() -> PropCanvas:
    """4. Bancada de Alquimia/Ervas da Estufa (vasos, raiz-de-bruxa, alambique e frascos)."""
    c = PropCanvas(100, 80, (50, 73))
    # Pernas de madeira + prateleira inferior
    c.box(12, 44, 18, 72, 2.0, "madeira", side_w=2, tex="wood_v", bias=-0.06)
    c.box(80, 44, 86, 72, 2.0, "madeira", side_w=2, tex="wood_v", bias=-0.08)
    c.box(16, 58, 82, 63, 2.2, "madeira", top_h=3, tex="wood_h", bias=-0.10)
    # Saco de terra e vasos extras na prateleira de baixo
    c.disc(32, 54, 9, 6, 3.0, "lona", bias=-0.04)
    c.cyl_v(58, 49, 58, 6, 2, 3.0, "telha", bias=-0.04, top_ramp="casca")
    c.cyl_v(72, 50, 58, 5, 2, 3.0, "telha", bias=-0.06, top_ramp="casca")
    # Tampo largo de tábuas da bancada
    c.box(8, 36, 90, 44, 3.6, "madeira", top_h=8, side_w=4, tex="wood_h", bias=0.04)
    # 3 vasos de barro com ervas frondosas no lado esquerdo
    for vx, vy, vr in ((20, 26, 6), (34, 24, 7), (46, 27, 5)):
        c.cyl_v(vx, vy, vy + 10, vr, 2.2, 4.6, "telha", bias=0.02, top_ramp="casca")
        c.cyl_v(vx, vy - 1, vy + 2, vr + 1.2, 2.0, 4.9, "telha", bias=0.08)
        # Moita de folhas saindo do vaso
        for dx, dy, fr in ((-4, -5, 4), (0, -8, 5), (4, -5, 4), (-2, -3, 4), (3, -3, 3.5)):
            c.disc(vx + dx, vy + dy, fr, fr * 0.85, 5.2, "folha", bias=0.06 - dy * 0.01)
    # Almofariz de pedra no centro
    c.cyl_v(58, 29, 36, 5.5, 2.0, 4.8, "pedra_lavrada", bias=0.04, hollow_top=True)
    c.line(58, 30, 63, 22, 5.2, "pedra_lavrada", thickness=1.5, bias=0.10)
    # Alambique de cobre + balão de vidro + frascos verdes à direita
    c.cyl_v(73, 23, 35, 7, 2.6, 5.0, "cobre", bias=0.10)
    c.disc(73, 22, 6.5, 5.5, 5.3, "cobre", bias=0.14)
    c.line(73, 16, 83, 14, 5.5, "latao", thickness=1.4, bias=0.12)
    c.line(83, 14, 83, 26, 5.5, "latao", thickness=1.3, bias=0.08)
    # Frasco de vidro recebendo o destilado
    c.disc(83, 31, 4.5, 4.5, 5.6, "vidro", bias=0.12)
    c.box(81, 25, 85, 28, 5.7, "vidro", bias=0.10)
    c.disc(83, 32, 3.0, 2.5, 5.9, "folha", bias=0.16)  # líquido herbal
    return c


def build_serraria_serra_toras() -> PropCanvas:
    """5. Cavalete/banca de serra com roda dentada, tora em corte e pilhas de tábua (CON-09)."""
    c = PropCanvas(120, 88, (60, 81))
    # Pilha de tábuas serradas no chão à esquerda/baixo
    for row in range(3):
        for col in range(3):
            bx = 16 + col * 14 + (row % 2) * 3
            by = 75 - row * 5
            c.box(bx, by, bx + 12, by + 4, 1.5 + row * 0.2, "tabua_clara", top_h=2, side_w=3, bias=0.04 - row * 0.02)
    # Cavalete principal de vigas pesadas
    c.box(20, 48, 27, 79, 2.6, "madeira", side_w=3, tex="wood_v", bias=-0.04)
    c.box(92, 48, 99, 79, 2.6, "madeira", side_w=3, tex="wood_v", bias=-0.08)
    c.box(16, 44, 102, 51, 3.2, "madeira", top_h=6, side_w=4, tex="wood_h", bias=0.02)
    # Tora grande de carvalho apoiada no cavalete (sendo serrada!)
    c.cyl_h(12, 98, 36, 10, 4.2, "casca", tex="wood_h", bias=-0.04, cap_right=True, cap_ramp="tabua_clara")
    # Fenda do corte + lâmina mordendo a tora + serragem clara na base
    c.box(64, 26, 68, 46, 5.8, "madeira", bevel=False, bias=-0.38)
    c.box(65, 22, 67, 45, 6.0, "ferro", bevel=False, bias=0.18)
    for sx, sy in ((62, 50), (65, 51), (68, 50), (64, 52), (67, 52)):
        c.put_idx(sx, sy, 6.1, "tabua_clara", 1, 0.0, 0.6, 0.8)
    # Grande roda/serra circular de ferro + arco de suporte
    c.box(58, 12, 74, 17, 3.6, "ferro_escuro", top_h=2, side_w=2, bias=0.04)
    c.box(58, 14, 62, 46, 3.6, "ferro_escuro", side_w=2, bias=-0.04)
    c.box(70, 14, 74, 46, 3.6, "ferro_escuro", side_w=2, bias=-0.06)
    c.disc(66, 34, 17, 17, 5.2, "ferro", bias=0.14)
    c.disc(66, 34, 11, 11, 5.5, "ferro_escuro", bias=-0.04, ring_only=0.65)
    c.disc(66, 34, 4, 4, 5.9, "latao", bias=0.16)
    # Dentes da serra ao redor do disco
    for a in range(0, 360, 20):
        rad = math.radians(a)
        tx = int(round(66 + math.cos(rad) * 18.0))
        ty = int(round(34 + math.sin(rad) * 18.0))
        c.put_idx(tx, ty, 5.4, "ferro", 1 if math.cos(rad) < 0 else 4, math.cos(rad), -math.sin(rad), 0.5)
    # Manivela lateral de giro
    c.line(74, 34, 86, 26, 6.2, "ferro_escuro", thickness=1.8, bias=0.05)
    c.line(86, 26, 94, 26, 6.4, "madeira", thickness=2.0, bias=0.10)
    return c


def build_serraria_guarda_volumes() -> PropCanvas:
    """6. Guarda-volumes do Carpinteiro (baú reforçado + estante com etiquetas de papel)."""
    c = PropCanvas(76, 84, (38, 77))
    # Estrado de madeira na base
    c.box(10, 70, 64, 76, 1.5, "madeira", top_h=4, side_w=4, tex="wood_h", bias=-0.06)
    # Baú grande reforçado com cintas de ferro e cantoneiras de latão
    c.box(12, 42, 60, 70, 2.5, "couro", top_h=7, side_w=6, tex="wood_h", bias=0.0)
    # Cintas verticais de ferro
    for bx in (18, 35, 52):
        c.box(bx, 37, bx + 4, 70, 3.6, "ferro_escuro", top_h=2, tex="iron", bias=0.04)
        c.rivet(bx + 1, 46, 4.2, "latao")
        c.rivet(bx + 1, 64, 4.2, "latao")
    # Fechadura pesada de latão no centro
    c.box(32, 47, 41, 56, 4.4, "latao", top_h=1, side_w=1, bias=0.12)
    c.box(35, 50, 38, 54, 4.8, "ferro_escuro", bevel=False, bias=-0.20)
    # Caixote empilhado e livro/etiquetas de retirada no topo
    c.box(16, 18, 42, 37, 3.8, "tabua_clara", top_h=5, side_w=4, tex="wood_v", bias=0.04)
    c.box(20, 22, 34, 31, 4.5, "papel", bevel=False, bias=0.08)  # etiqueta colada
    c.box(22, 24, 31, 25, 4.8, "couro", bevel=False, bias=-0.10)
    c.box(22, 27, 29, 28, 4.8, "couro", bevel=False, bias=-0.10)
    # Pacote amarrado em lona ao lado
    c.box(44, 24, 58, 37, 3.9, "lona", top_h=4, side_w=3, tex="canvas", bias=0.04)
    c.line(51, 22, 51, 37, 4.6, "couro", thickness=1.2)
    return c


def build_quadro_avisos() -> PropCanvas:
    """7. Quadro de Avisos da Praça (PRO-15 · interativo G -> BoardWindow)."""
    c = PropCanvas(92, 120, (46, 113))
    # Sapatas de pedra na base dos 2 postes
    c.box(14, 102, 27, 112, 2.0, "pedra_seca", top_h=3, side_w=3, tex="stone", bias=-0.04)
    c.box(63, 102, 76, 112, 2.0, "pedra_seca", top_h=3, side_w=3, tex="stone", bias=-0.06)
    # Dois postes de carvalho
    c.box(17, 34, 24, 104, 2.6, "madeira", side_w=3, tex="wood_v", bias=0.0)
    c.box(66, 34, 73, 104, 2.6, "madeira", side_w=3, tex="wood_v", bias=-0.05)
    # Painel de avisos (moldura madeira + fundo couro escuro + cantoneiras de latão)
    c.box(19, 40, 71, 84, 3.2, "madeira", top_h=3, side_w=3, tex="wood_h", bias=0.02)
    c.box(23, 44, 67, 80, 3.8, "couro", bevel=False, tex="wood_v", bias=-0.10)
    for cx, cy in ((20, 41), (67, 41), (20, 80), (67, 80)):
        c.box(cx, cy, cx + 4, cy + 4, 4.4, "latao", bias=0.14)
    # 3 cartazes de contratos em papel de ofício (com selo de cera vermelho no principal!)
    # Cartaz 1 (esq)
    c.box(26, 48, 39, 66, 4.5, "papel", bevel=False, bias=0.08)
    for ly in (52, 55, 58, 61):
        c.line(28, ly, 37, ly, 4.8, "couro", thickness=0.6)
    c.rivet(32, 48, 5.0, "latao")
    # Cartaz 2 (centro — contrato com selo de cera vermelho)
    c.box(42, 47, 56, 69, 4.6, "papel", bevel=False, bias=0.12)
    for ly in (51, 54, 57, 60):
        c.line(44, ly, 54, ly, 4.9, "couro", thickness=0.6)
    c.disc(52, 65, 2.4, 2.4, 5.1, "tinta_verm", bias=0.14)  # selo de cera
    c.rivet(49, 47, 5.0, "latao")
    # Cartaz 3 (dir baixo)
    c.box(52, 63, 64, 77, 4.4, "papel", bevel=False, bias=0.02)
    for ly in (67, 70, 73):
        c.line(54, ly, 62, ly, 4.7, "couro", thickness=0.6)
    # Telhadinho de 2 águas em telha terracota cobrindo o quadro
    for y in range(16, 40):
        t = (y - 16) / 24.0
        lx = int(round(14 - t * 6))
        rx = int(round(76 + t * 6))
        for x in range(lx, rx + 1):
            nx = -0.15 + ((x - lx) / max(1.0, float(rx - lx))) * 0.30
            ny = 0.62
            nz = 0.76
            v = c.lit(nx, ny, nz, bias=0.04)
            v = c._apply_tex(x, y, 8, 16, v, "shingle")
            if y == 39:
                v -= 0.18
            elif y == 16:
                v += 0.14
            c.put(x, y, 5.2 + t * 0.4, "telha", v, nx, ny, nz)
    # Viga de cumeeira em madeira
    c.box(12, 13, 78, 17, 5.8, "madeira", top_h=2, side_w=2, bias=0.08)
    # Suporte e lanterna quente pendurada no poste esquerdo
    c.line(17, 46, 8, 46, 4.8, "ferro_escuro", thickness=1.3)
    c.line(17, 52, 11, 46, 4.8, "ferro_escuro", thickness=1.0)
    c.box(6, 48, 11, 51, 5.0, "ferro_escuro", bias=0.06)
    c.box(7, 51, 10, 57, 5.2, "brasa", bevel=False, bias=0.22)  # chama quente
    c.box(6, 57, 11, 59, 5.0, "ferro_escuro", bias=-0.04)
    return c


def build_poco_praca() -> PropCanvas:
    """8. Poço da Praça (CON-12): cantaria imperial + runa ciano morta + manivela + telhado."""
    c = PropCanvas(108, 140, (54, 132))
    # Degrau circular de pedra lavrada na base
    c.cyl_v(54, 122, 128, 36, 8, 1.0, "pedra_lavrada", tex="ashlar", bias=-0.06)
    # Corpo cilíndrico do poço em pedra lavrada imperial
    c.cyl_v(54, 82, 122, 28, 7, 2.0, "pedra_lavrada", tex="ashlar", bias=0.02, hollow_top=True, top_ramp="ardosia")
    # Borda chanfrada superior do poço
    c.cyl_v(54, 79, 84, 30, 7.5, 2.8, "pedra_lavrada", tex="ashlar", bias=0.10, hollow_top=True, top_ramp="ardosia")
    # Pedra-chave frontal com RUNA IMPERIAL GRAVADA (cristal ciano apagado/fraco!)
    c.box(46, 94, 62, 112, 9.6, "pedra_lavrada", top_h=2, side_w=2, bias=0.06)
    # Glifo rúnico sutil gravado em ciano apagado (tom 5-6 da rampa cristal, acento sutil!)
    rune_pts = [
        (54, 97), (54, 109), (50, 101), (58, 101), (51, 105), (57, 105),
        (52, 99), (56, 99), (52, 107), (56, 107),
    ]
    for rx, ry in rune_pts:
        c.put_idx(rx, ry, 10.2, "cristal", 4 if ry < 103 else 6, 0.0, 0.0, 1.0)
    # Dois postes de carvalho erguidos nas laterais do poço
    c.box(24, 38, 31, 86, 4.0, "madeira", side_w=3, tex="wood_v", bias=0.02)
    c.box(77, 38, 84, 86, 4.0, "madeira", side_w=3, tex="wood_v", bias=-0.06)
    # Rolo de madeira (sarilho) com corda enrolada e balde pendurado
    c.cyl_h(31, 77, 62, 4.5, 5.2, "madeira", tex="wood_v", bias=0.04, cap_right=False)
    for rx in range(44, 65, 3):
        c.cyl_h(rx, rx + 1, 62, 5.3, 5.8, "lona", bias=0.04, cap_right=False)
    c.line(54, 67, 54, 84, 6.2, "lona", thickness=1.1, bias=0.06)
    # Balde de madeira com aros de ferro pousado na borda
    c.cyl_v(42, 71, 82, 6, 2, 10.2, "madeira", tex="wood_v", bias=0.04, hollow_top=True, top_ramp="vidro")
    c.cyl_v(42, 75, 76, 6.4, 2, 10.6, "ferro_escuro", bias=0.06)
    # Manivela de ferro rebitada (adaptação do Povo!) à direita do sarilho
    c.line(84, 62, 94, 62, 6.2, "ferro", thickness=1.8, bias=0.08)
    c.line(94, 62, 94, 74, 6.4, "ferro", thickness=1.8, bias=0.06)
    c.line(94, 74, 101, 74, 6.6, "madeira", thickness=2.0, bias=0.10)
    # Telhado de duas águas em telha envelhecida + empena de madeira
    for y in range(14, 46):
        t = (y - 14) / 32.0
        lx = int(round(54 - 6 - t * 38))
        rx = int(round(54 + 6 + t * 38))
        for x in range(lx, rx + 1):
            fx = (x - lx) / max(1.0, float(rx - lx))
            if y >= 22 and 28 <= x <= 80 and abs(x - 54) < (y - 20) * 1.15:
                # Empena frontal de madeira sob o beiral
                nx, ny, nz = 0.0, 0.05, 0.99
                v = c.lit(nx, ny, nz, bias=-0.06)
                v = c._apply_tex(x, y, 28, 22, v, "wood_v")
                c.put(x, y, 6.8, "madeira", v, nx, ny, nz)
            else:
                nx = -0.55 if fx < 0.5 else 0.55
                ny = 0.62
                nz = 0.56
                v = c.lit(nx, ny, nz, bias=0.02)
                v = c._apply_tex(x, y, 10, 14, v, "shingle")
                c.put(x, y, 7.2 + t * 0.4, "telha", v, nx, ny, nz)
    # Cumeeira e acabamento
    c.box(48, 11, 60, 16, 7.8, "madeira", top_h=2, side_w=2, bias=0.10)
    return c


def build_portao_manivela() -> PropCanvas:
    """9. Manivela e Contrapeso do Portão Leste (PRO-16 · missão manivela_portao)."""
    c = PropCanvas(72, 100, (36, 93))
    # Pedestal de pedra argamassada/lavrada
    c.box(12, 66, 56, 92, 2.0, "pedra_lavrada", top_h=6, side_w=6, tex="ashlar", bias=-0.02)
    # Armação de ferro parafusada no pedestal
    c.box(18, 32, 24, 68, 3.4, "ferro_escuro", top_h=2, side_w=3, tex="iron", bias=0.0)
    c.box(44, 32, 50, 68, 3.4, "ferro_escuro", top_h=2, side_w=3, tex="iron", bias=-0.06)
    c.box(16, 26, 52, 33, 3.8, "ferro_escuro", top_h=3, side_w=3, tex="iron", bias=0.04)
    # Roldana superior e tambor de corrente
    c.cyl_h(24, 44, 48, 6, 4.4, "ferro", tex="iron", bias=0.04, cap_right=False)
    # Volante raiado de ferro + cabo de madeira da manivela à esquerda
    c.disc(14, 48, 11, 11, 5.4, "ferro", bias=0.10, ring_only=0.72)
    for a in range(0, 360, 60):
        c.line(14, 48, 14 + math.cos(math.radians(a)) * 9.5, 48 + math.sin(math.radians(a)) * 9.5, 5.2, "ferro_escuro", 1.2)
    c.disc(14, 48, 3, 3, 5.8, "latao", bias=0.16)
    c.line(10, 40, 4, 40, 6.0, "madeira", thickness=1.8, bias=0.12)
    # Corrente de ferro saindo do topo até o contrapeso à direita
    for cy in range(14, 64, 5):
        c.disc(56, cy, 2.4, 3.0, 5.0, "ferro", bias=0.06, ring_only=0.42)
    c.line(34, 24, 56, 16, 4.8, "ferro", thickness=1.8, bias=0.08)
    c.disc(34, 22, 6, 6, 5.0, "ferro", bias=0.08)
    c.disc(34, 22, 2.2, 2.2, 5.4, "latao", bias=0.14)
    # Contrapeso de pedra cinzelada suspenso na corrente
    c.box(48, 64, 64, 84, 5.6, "pedra_seca", top_h=4, side_w=3, tex="stone", bias=0.02)
    c.box(48, 70, 64, 73, 6.2, "ferro_escuro", side_w=3, bias=0.04)  # cinta do contrapeso
    return c


def build_portao_sino() -> PropCanvas:
    """10. Sino de Alerta do Portão Leste (PRO-16 · armação + sino latão + placa + lanterna)."""
    c = PropCanvas(68, 132, (34, 125))
    # Sapata de pedra
    c.box(18, 114, 34, 125, 2.0, "pedra_seca", top_h=4, side_w=4, tex="stone", bias=-0.04)
    # Poste alto principal + mão francesa diagonal + braço do sino
    c.box(22, 24, 30, 116, 3.0, "madeira", side_w=4, tex="wood_v", bias=0.02)
    c.box(20, 22, 56, 29, 3.6, "madeira", top_h=3, side_w=3, tex="wood_h", bias=0.06)
    c.line(30, 52, 46, 29, 3.4, "madeira", thickness=2.5, bias=0.02)
    # Cintas de ferro rebitado no encontro
    c.box(21, 28, 31, 33, 4.2, "ferro_escuro", side_w=4, bias=0.06)
    c.box(21, 72, 31, 76, 4.2, "ferro_escuro", side_w=4, bias=0.02)
    # Capuz pequeno de ardósia protegendo o sino
    for y in range(10, 23):
        t = (y - 10) / 13.0
        lx = int(round(36 - t * 20))
        rx = int(round(44 + t * 18))
        for x in range(lx, rx + 1):
            v = c.lit(-0.2 + ((x - lx) / max(1.0, float(rx - lx))) * 0.4, 0.72, 0.65, bias=0.06)
            v = c._apply_tex(x, y, 16, 10, v, "shingle")
            c.put(x, y, 4.8, "ardosia", v, 0.0, 0.72, 0.68)
    # Sino de latão envelhecido (silhueta de sino real + badalo + corda)
    for y in range(32, 56):
        t = (y - 32) / 24.0
        rad = 4.0 + (t**1.65) * 9.5
        for x in range(int(44 - rad - 1), int(44 + rad + 2)):
            dx = (x - 44) / max(rad, 0.5)
            if abs(dx) > 1.0:
                continue
            cz = math.sqrt(max(0.0, 1.0 - dx * dx))
            nx, ny, nz = dx * 0.88, 0.18 - t * 0.25, max(0.25, cz)
            v = c.lit(nx, ny, nz, bias=0.10, contrast=0.60)
            if abs(t - 0.85) < 0.06:
                v += 0.14  # friso brilhante do sino
            c.put(x, y, 5.2 + cz * 2.0, "latao", v, nx, ny, nz)
    c.disc(44, 57, 3.0, 3.0, 5.0, "ferro_escuro", bias=-0.04)  # badalo
    c.line(44, 58, 42, 102, 4.6, "lona", thickness=1.2, bias=0.04)  # corda de toque
    # Placa militar pintada em tinta vermelha lascada no poste (numeral "04" / "IV")
    c.box(16, 56, 35, 70, 5.0, "tinta_verm", top_h=1, side_w=2, bias=0.06)
    c.line(21, 60, 21, 66, 5.4, "papel", thickness=0.7)  # I
    c.line(25, 60, 28, 66, 5.4, "papel", thickness=0.7)  # V esq
    c.line(31, 60, 28, 66, 5.4, "papel", thickness=0.7)  # V dir
    # Lanterna quente no lado esquerdo
    c.line(22, 42, 10, 42, 4.4, "ferro_escuro", thickness=1.4)
    c.box(7, 44, 13, 47, 4.8, "ferro_escuro", bias=0.06)
    c.box(8, 47, 12, 54, 5.0, "brasa", bevel=False, bias=0.22)
    c.box(7, 54, 13, 56, 4.8, "ferro_escuro", bias=-0.04)
    return c


def build_guarita_sacos_areia() -> PropCanvas:
    """11. Barricada de Sacos de Areia + Placa Militar de Posto (CON-04 / Sotaque Militar)."""
    c = PropCanvas(92, 60, (46, 53))
    # Estacas de madeira atrás da barricada
    for sx in (14, 46, 78):
        c.box(sx - 3, 14, sx + 2, 52, 1.6, "madeira", top_h=2, side_w=2, tex="wood_v", bias=-0.04)
    # 3 fiadas desencontradas de sacos de areia cheios e pesados
    rows = [
        [(20, 46, 15, 7), (46, 46, 15, 7), (72, 46, 15, 7)],
        [(30, 36, 15, 7), (58, 36, 15, 7)],
        [(44, 27, 14, 6.5)],
    ]
    for ri, bags in enumerate(rows):
        for bx, by, rx, ry in bags:
            z = 2.6 + ri * 0.4 + (0.1 if bx < 50 else 0.0)
            c.disc(bx, by, rx, ry, z, "lona", bias=0.02 - ri * 0.02)
            # Costura central do saco e amarração nas pontas
            c.line(bx - rx + 3, by, bx + rx - 3, by, z + 0.9, "lona", thickness=0.7, bias=-0.22)
            c.box(int(bx - rx), int(by - 2), int(bx - rx + 2), int(by + 2), z + 0.6, "lona", bevel=False, bias=-0.16)
            c.box(int(bx + rx - 2), int(by - 2), int(bx + rx), int(by + 2), z + 0.6, "lona", bevel=False, bias=-0.22)
    # Escudo/placa militar vermelha lascada fincada à direita (posto "III")
    c.box(64, 20, 82, 36, 4.4, "tinta_verm", top_h=2, side_w=2, bias=0.06)
    c.rivet(66, 22, 4.8, "ferro")
    c.rivet(79, 22, 4.8, "ferro")
    for nx in (69, 73, 77):
        c.line(nx, 25, nx, 32, 4.8, "papel", thickness=0.7)
    return c


PROPS = [
    ("forja_fornalha", build_forja_fornalha),
    ("forja_bigorna", build_forja_bigorna),
    ("oficina_maquina_corrente", build_oficina_maquina_corrente),
    ("estufa_bancada_ervas", build_estufa_bancada_ervas),
    ("serraria_serra_toras", build_serraria_serra_toras),
    ("serraria_guarda_volumes", build_serraria_guarda_volumes),
    ("quadro_avisos", build_quadro_avisos),
    ("poco_praca", build_poco_praca),
    ("portao_manivela", build_portao_manivela),
    ("portao_sino", build_portao_sino),
    ("guarita_sacos_areia", build_guarita_sacos_areia),
]


def main() -> None:
    verify_ramps()
    for name, fn in PROPS:
        c = fn()
        c.save(name)
        print(f"OK props/{name}.png ({c.w}×{c.h} @ {PPU} ppu)")


if __name__ == "__main__":
    main()
