"""Biblioteca de criação, revisão e sincronização de ícones de item 40×40 (Magicless).

Alinhada ao conceito aprovado em Paprika ("Magicless: After Effect · Art Board",
Prancha 5 · Síntese: Front, Graça e Motor), a docs/arte/GUIA_DE_ESTILO.md,
design/ux/interface-e-componentes.md (slot 52 px, ícone 40 px, V17) e à skill
pixel-artist.

Uso:
    python3 tools/art/itens_lib.py listar [--categoria armas] [--estado PILOTO]
    python3 tools/art/itens_lib.py gerar [id ...]       # gera PNG 40×40 + JSON + prancha em docs/arte/itens_v2/
    python3 tools/art/itens_lib.py auditar [id ...]     # roda pixely checar + pixely revisar + paleta
    python3 tools/art/itens_lib.py paprika-init         # cria/atualiza Biblioteca "Magicless · Biblioteca de Itens"
    python3 tools/art/itens_lib.py paprika-push [id...] # envia sprites 40×40 para a Biblioteca no Paprika
    python3 tools/art/itens_lib.py paprika-pull [id...] [--deploy]  # baixa sprites editados do Paprika
"""
from __future__ import annotations

import base64
import json
import math
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path
from typing import Callable

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
CATALOG_PATH = TOOLS_ART / "itens_catalogo.json"
ASSETS_OLD = ROOT / "assets" / "art" / "itens"
OUT_DIR = ROOT / "docs" / "arte" / "itens_v2"
PALETTE_GPL = OUT_DIR / "paleta_itens.gpl"

if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))
import paleta  # noqa: E402

SIZE = 40
SLOT_SIZE = 52
CONTORNO_SOMBRA = "#17100f"
PAPRIKA_URL = "http://localhost:4777/mcp"

# Direção única de luz (alto-esquerda, levemente frontal), normalizada
_LX, _LY, _LZ = -0.62, -0.68, 0.39
_LN = math.sqrt(_LX * _LX + _LY * _LY + _LZ * _LZ)
LIGHT = (_LX / _LN, _LY / _LN, _LZ / _LN)

# Tokens UX de interface-e-componentes.md §3.1 (ofício de guerra + V17)
UX_TOKENS: dict[str, str] = {
    "couro_900": "#281d17",
    "couro_700": "#3e2c21",
    "couro_500": "#5a402e",
    "latao_300": "#d8bc7c",
    "latao_500": "#a98a4c",
    "latao_700": "#76602f",
    "ferro_500": "#6d706c",
    "papel_100": "#e9dfc6",
    "papel_300": "#cbbd9a",
    "tinta_900": "#2a1e16",
    "texto_claro": "#f4ecdc",
    "texto_mudo": "#a89a84",
    "corrente": "#7ef0e0",
    "corrente_base": "#2fb8b4",
    "carimbo": "#a85a44",
    "rar_notavel": "#4f5a2e",
    "rar_notavel_aro": "#7d8a52",
    "rar_raro": "#3d5670",
    "rar_raro_aro": "#6f8aa6",
    "rar_reliquia": "#7e1f2a",
    "rar_reliquia_aro": "#a8323e",
    "contorno_sombra": CONTORNO_SOMBRA,
}

# Rampas extras aprovadas pelo UX V17 (lacre de cera da Relíquia, derivado de #a8323e / #7e1f2a)
EXTRA_RAMPAS: dict[str, list[str]] = {
    "lacre_reliquia": ["#d46068", "#a8323e", "#7e1f2a", "#4e141c"],
}


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_to_hex(rgb: tuple[int, int, int]) -> str:
    return f"#{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x}"


def _meio(a: str, b: str) -> str:
    ra, ga, ba = hex_to_rgb(a)
    rb, gb, bb = hex_to_rgb(b)
    return rgb_to_hex(((ra + rb) // 2, (ga + gb) // 2, (ba + bb) // 2))


def rampas_hd() -> dict[str, list[str]]:
    """Rampas de 7 tons (claro -> sombra profunda) derivadas de paleta.py + lacre V17."""
    base = paleta.rampas_hd()
    for nome, r in EXTRA_RAMPAS.items():
        hd = [r[0]]
        for a, b in zip(r, r[1:]):
            hd += [_meio(a, b), b]
        base[nome] = hd
    return base


RAMPAS_HD = rampas_hd()


def paleta_mestre_hex() -> list[str]:
    """Lista ordenada e sem duplicatas de todas as cores válidas da paleta mestre."""
    cores: list[str] = [CONTORNO_SOMBRA, paleta.CONTORNO]
    for r in RAMPAS_HD.values():
        for c in r:
            cl = c.lower()
            if cl not in cores:
                cores.append(cl)
    for c in UX_TOKENS.values():
        cl = c.lower()
        if cl not in cores:
            cores.append(cl)
    return cores


def salvar_paleta_gpl(path: Path = PALETTE_GPL) -> Path:
    """Grava paleta mestre em formato GIMP (.gpl) para auditoria no pixely."""
    path.parent.mkdir(parents=True, exist_ok=True)
    lines = ["GIMP Palette", "Name: Magicless Itens Master", "Columns: 7", "#"]
    for c in paleta_mestre_hex():
        r, g, b = hex_to_rgb(c)
        lines.append(f"{r:3d} {g:3d} {b:3d}\t{c}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return path


def carregar_catalogo() -> dict:
    return json.loads(CATALOG_PATH.read_text(encoding="utf-8"))


def salvar_catalogo(data: dict) -> None:
    CATALOG_PATH.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


# --- Motor volumétrico 40×40 (construção por sólidos + Z + oclusão + contorno seletivo) ---


class Canvas40:
    """Superfície 40×40 orientada a sólidos com profundidade, luz alto-esquerda e paleta estrita."""

    def __init__(self, size: int = SIZE) -> None:
        self.n = size
        self.z: list[list[float]] = [[-1e9] * size for _ in range(size)]
        self.mat: list[list[str]] = [[""] * size for _ in range(size)]
        self.normal: list[list[tuple[float, float, float]]] = [[(0.0, 0.0, 1.0)] * size for _ in range(size)]
        self.part: list[list[int]] = [[0] * size for _ in range(size)]
        self.metal_mode: list[list[str]] = [[""] * size for _ in range(size)]
        self.tone_bias: list[list[float]] = [[0.0] * size for _ in range(size)]
        self.override_tone: list[list[int | None]] = [[None] * size for _ in range(size)]
        self._next_part = 1

    def new_part(self) -> int:
        p = self._next_part
        self._next_part += 1
        return p

    def _put(
        self,
        x: int,
        y: int,
        z: float,
        mat: str,
        nx: float,
        ny: float,
        nz: float,
        part: int,
        metal: str = "",
        bias: float = 0.0,
        override: int | None = None,
    ) -> None:
        if not (0 <= x < self.n and 0 <= y < self.n):
            return
        if z >= self.z[y][x]:
            ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
            self.z[y][x] = z
            self.mat[y][x] = mat
            self.normal[y][x] = (nx / ln, ny / ln, nz / ln)
            self.part[y][x] = part
            self.metal_mode[y][x] = metal
            self.tone_bias[y][x] = bias
            self.override_tone[y][x] = override

    def esfera(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float | None = None,
        mat: str = "ferro",
        z0: float = 0.0,
        rz: float | None = None,
        metal: str = "",
        bias: float = 0.0,
        part: int | None = None,
    ) -> int:
        """Esfera ou elipsoide 3D com normal real por seção transversal."""
        ry = ry if ry is not None else rx
        rz = rz if rz is not None else min(rx, ry)
        part = part or self.new_part()
        x0, x1 = max(0, int(math.floor(cx - rx - 1))), min(self.n - 1, int(math.ceil(cx + rx + 1)))
        y0, y1 = max(0, int(math.floor(cy - ry - 1))), min(self.n - 1, int(math.ceil(cy + ry + 1)))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                r2 = dx * dx + dy * dy
                if r2 <= 1.0:
                    nz = math.sqrt(max(0.0, 1.0 - r2))
                    z = z0 + nz * rz
                    self._put(x, y, z, mat, dx, dy, nz, part, metal=metal, bias=bias)
        return part

    def cilindro(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        r0: float,
        r1: float | None = None,
        mat: str = "madeira",
        z0: float = 0.0,
        z1: float | None = None,
        metal: str = "",
        bias: float = 0.0,
        part: int | None = None,
        caps: bool = True,
    ) -> int:
        """Cilindro afunilado entre (x0, y0, z0) e (x1, y1, z1) com seção cilíndrica."""
        r1 = r1 if r1 is not None else r0
        z1 = z1 if z1 is not None else z0
        part = part or self.new_part()
        vx, vy = x1 - x0, y1 - y0
        length2 = vx * vx + vy * vy
        length = math.sqrt(length2) or 1.0
        ux, uy = vx / length, vy / length
        px, py = -uy, ux  # perpendicular ao eixo
        rmax = max(r0, r1) + 1.5
        bx0 = max(0, int(math.floor(min(x0, x1) - rmax)))
        bx1 = min(self.n - 1, int(math.ceil(max(x0, x1) + rmax)))
        by0 = max(0, int(math.floor(min(y0, y1) - rmax)))
        by1 = min(self.n - 1, int(math.ceil(max(y0, y1) + rmax)))
        for y in range(by0, by1 + 1):
            for x in range(bx0, bx1 + 1):
                dx, dy = (x + 0.5) - x0, (y + 0.5) - y0
                t = (dx * vx + dy * vy) / (length2 or 1.0)
                if not caps and (t < 0.0 or t > 1.0):
                    continue
                tc = max(0.0, min(1.0, t))
                cx, cy = x0 + vx * tc, y0 + vy * tc
                r = r0 + (r1 - r0) * tc
                ox, oy = (x + 0.5) - cx, (y + 0.5) - cy
                dist = math.sqrt(ox * ox + oy * oy)
                if dist <= r:
                    nz = math.sqrt(max(0.0, 1.0 - (dist / max(r, 0.01)) ** 2))
                    # normal transversal ao eixo (garante faixa de luz paralela ao eixo!)
                    perp = (ox * px + oy * py) / max(r, 0.01)
                    nx = px * perp + (ox / max(r, 0.01)) * 0.25 * (0.0 if 0.0 <= t <= 1.0 else 1.0)
                    ny = py * perp + (oy / max(r, 0.01)) * 0.25 * (0.0 if 0.0 <= t <= 1.0 else 1.0)
                    zb = z0 + (z1 - z0) * tc + nz * r
                    self._put(x, y, zb, mat, nx, ny, nz, part, metal=metal, bias=bias)
        return part

    def poligono(
        self,
        pts: list[tuple[float, float]],
        mat: str,
        z0: float = 0.0,
        normal_fn: Callable[[float, float], tuple[float, float, float, float]] | None = None,
        metal: str = "",
        bias: float = 0.0,
        part: int | None = None,
    ) -> int:
        """Polígono com normal e profundidade por pixel (ex.: lâmina facetada, placa curva)."""
        part = part or self.new_part()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        bx0, bx1 = max(0, int(math.floor(min(xs)))), min(self.n - 1, int(math.ceil(max(xs))))
        by0, by1 = max(0, int(math.floor(min(ys)))), min(self.n - 1, int(math.ceil(max(ys))))
        cx = sum(xs) / len(xs)
        cy = sum(ys) / len(ys)
        rx = max(1.0, (max(xs) - min(xs)) * 0.5)
        ry = max(1.0, (max(ys) - min(ys)) * 0.5)
        for y in range(by0, by1 + 1):
            for x in range(bx0, bx1 + 1):
                px, py = x + 0.5, y + 0.5
                if _point_in_poly(px, py, pts):
                    if normal_fn is not None:
                        nx, ny, nz, dz = normal_fn(px, py)
                    else:
                        # leve curvatura direcional em vez de plano chapado (pixel-artist §6)
                        nx = (px - cx) / rx * 0.42
                        ny = (py - cy) / ry * 0.42
                        nz = math.sqrt(max(0.1, 1.0 - min(0.85, nx * nx + ny * ny)))
                        dz = nz * 1.5
                    self._put(x, y, z0 + dz, mat, nx, ny, nz, part, metal=metal, bias=bias)
        return part

    def lamina(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        w0: float,
        w1: float,
        ponta: float = 4.5,
        mat: str = "ferro",
        gume_mat: str = "aco_claro",
        z0: float = 1.0,
        part: int | None = None,
        gume_superior: bool = True,
    ) -> int:
        """Lâmina facetada em dois planos com crista central dura e fio polido."""
        part = part or self.new_part()
        vx, vy = x1 - x0, y1 - y0
        length = math.sqrt(vx * vx + vy * vy) or 1.0
        ux, uy = vx / length, vy / length
        px, py = -uy, ux  # vetor perpendicular (para cima-esquerda se diagonal 45° topo-dir)
        # Se (ux, uy) aponta para (+, -), então (-uy, ux) = (+, +) = baixo-direita; inverta para cima-esquerda:
        if px + py > 0:
            px, py = -px, -py
        bx0 = max(0, int(math.floor(min(x0, x1) - max(w0, w1) - 2)))
        bx1 = min(self.n - 1, int(math.ceil(max(x0, x1) + max(w0, w1) + 2)))
        by0 = max(0, int(math.floor(min(y0, y1) - max(w0, w1) - 2)))
        by1 = min(self.n - 1, int(math.ceil(max(y0, y1) + max(w0, w1) + 2)))
        for y in range(by0, by1 + 1):
            for x in range(bx0, bx1 + 1):
                dx, dy = (x + 0.5) - x0, (y + 0.5) - y0
                s = dx * ux + dy * uy
                if s < 0.0 or s > length:
                    continue
                t = s / length
                half_w = w0 + (w1 - w0) * t
                if length - s < ponta:
                    half_w *= max(0.0, (length - s) / max(ponta, 0.1))
                d = dx * px + dy * py  # > 0 lado alto-esquerda, < 0 lado baixo-direita
                if abs(d) <= half_w:
                    side = 1.0 if d >= 0 else -1.0
                    ridge = 1.0 - abs(d) / max(half_w, 0.1)
                    # Dois planos facetados com aresta dura na crista central
                    nx = px * side * 0.62 - ux * 0.14 * t
                    ny = py * side * 0.62 - uy * 0.14 * t
                    nz = 0.72
                    use_mat = gume_mat if ((d > half_w * 0.42 and gume_superior) or (d < -half_w * 0.55 and not gume_superior)) else mat
                    bias = -0.16 if (d >= 0 and abs(d) < 0.8) else (0.06 if d < 0 else -0.05)
                    self._put(x, y, z0 + ridge * 2.4, use_mat, nx, ny, nz, part, metal="polido", bias=bias)
        return part

    def detalhe_pixel(
        self,
        x: int,
        y: int,
        mat: str,
        tone_idx: int,
        so_sobre_peca: bool = True,
        z_bump: float = 0.05,
        part: int | None = None,
    ) -> None:
        """Pinta um pixel de detalhe recortado à peça (rebite, runa, costura, brilho)."""
        if not (0 <= x < self.n and 0 <= y < self.n):
            return
        if so_sobre_peca and not self.mat[y][x]:
            return
        if part is not None and self.part[y][x] != part:
            return
        ramp = RAMPAS_HD[mat]
        idx = max(0, min(len(ramp) - 1, tone_idx))
        self.z[y][x] = max(self.z[y][x] + z_bump, 0.0)
        self.mat[y][x] = mat
        self.override_tone[y][x] = idx

    def rebite(self, x: int, y: int, mat: str = "latao", part: int | None = None) -> None:
        """Rebite metálico de 2 px (topo claro + sombra abaixo-direita), recortado à peça."""
        self.detalhe_pixel(x, y, mat, 1, so_sobre_peca=True, part=part)
        self.detalhe_pixel(x + 1, y + 1, mat, 5, so_sobre_peca=True, part=part)

    def render(self, contorno: bool = True, limpar_doubles: bool = True) -> Image.Image:
        """Executa oclusão de contato, sombra projetada, quantização na paleta e contorno seletivo."""
        n = self.n
        # 1. Calcula índice de tom em cada pixel opaco
        tone_map: list[list[int]] = [[-1] * n for _ in range(n)]
        for y in range(n):
            for x in range(n):
                mat = self.mat[y][x]
                if not mat:
                    continue
                ramp = RAMPAS_HD[mat]
                if self.override_tone[y][x] is not None:
                    tone_map[y][x] = self.override_tone[y][x]  # type: ignore[assignment]
                    continue
                nx, ny, nz = self.normal[y][x]
                ndotl = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
                # Curva de valor pela forma (planos fortes, sem flat)
                v = 0.52 + 0.55 * ndotl
                if self.metal_mode[y][x] == "polido":
                    # Reflexo de ambiente em metal: topo claro (céu), faixa de horizonte, brilho especular
                    if ny < -0.25:
                        v += 0.14
                    elif -0.10 <= ny <= 0.18:
                        v -= 0.16
                    else:
                        v += 0.05
                    # Especular
                    hx, hy, hz = LIGHT[0], LIGHT[1], LIGHT[2] + 1.0
                    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
                    spec = max(0.0, (nx * hx + ny * hy + nz * hz) / hl)
                    if spec > 0.90:
                        v += 0.28
                elif self.metal_mode[y][x] == "fosco":
                    # Ferro fosco de trincheira: contraste contido, especular discreto
                    hx, hy, hz = LIGHT[0], LIGHT[1], LIGHT[2] + 1.0
                    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
                    spec = max(0.0, (nx * hx + ny * hy + nz * hz) / hl)
                    if spec > 0.94:
                        v += 0.16

                # Oclusão em cavidades e sombra projetada por peças mais próximas (pixel-artist §6)
                z_here = self.z[y][x]
                p_here = self.part[y][x]
                cast_shadow = 0.0
                contact_ao = 0.0
                # Sombra projetada: se há outra peça mais alta a alto-esquerda (1..3 px)
                for dist in (1, 2):
                    sx, sy = x - dist, y - dist
                    if 0 <= sx < n and 0 <= sy < n and self.mat[sy][sx]:
                        if self.part[sy][sx] != p_here and self.z[sy][sx] > z_here + 0.35:
                            cast_shadow = max(cast_shadow, 0.26 if dist == 1 else 0.14)
                # Oclusão de junção: vizinho imediato de outra peça mais alta
                for dy, dx in ((-1, 0), (0, -1), (1, 0), (0, 1)):
                    ax, ay = x + dx, y + dy
                    if 0 <= ax < n and 0 <= ay < n and self.mat[ay][ax]:
                        if self.part[ay][ax] != p_here and self.z[ay][ax] > z_here + 0.2:
                            contact_ao = max(contact_ao, 0.18)

                v = v - cast_shadow - contact_ao - self.tone_bias[y][x]
                v = max(0.0, min(1.0, v))
                # Índice 0 = luz, len-1 = sombra profunda
                idx = int(round((1.0 - v) * (len(ramp) - 1)))
                tone_map[y][x] = max(0, min(len(ramp) - 1, idx))

        # 2. Suavização leve de speckles isolados na quantização (mantém detalhes explícitos intactos)
        for _ in range(2):
            updates: list[tuple[int, int, int]] = []
            for y in range(n):
                for x in range(n):
                    mat = self.mat[y][x]
                    if not mat or self.override_tone[y][x] is not None:
                        continue
                    t0 = tone_map[y][x]
                    same = 0
                    neigh_tones: list[int] = []
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            ax, ay = x + dx, y + dy
                            if 0 <= ax < n and 0 <= ay < n and self.mat[ay][ax] == mat:
                                nt = tone_map[ay][ax]
                                neigh_tones.append(nt)
                                if nt == t0:
                                    same += 1
                    if same == 0 and neigh_tones:
                        # escolhe o tom vizinho mais próximo do valor original (elimina pixel solto em área plana)
                        best = min(neigh_tones, key=lambda nt: (abs(nt - t0), -neigh_tones.count(nt)))
                        updates.append((x, y, best))
            for x, y, nt in updates:
                tone_map[y][x] = nt

        # 2b. Fecha furos internos acidentais de 1-2 px cercados pela silhueta
        # (BFS a partir da borda do quadro para identificar o fundo externo real)
        ext = [[False] * n for _ in range(n)]
        queue: list[tuple[int, int]] = []
        for i in range(n):
            for x, y in ((i, 0), (i, n - 1), (0, i), (n - 1, i)):
                if not self.mat[y][x] and not ext[y][x]:
                    ext[y][x] = True
                    queue.append((x, y))
        qi = 0
        while qi < len(queue):
            cx, cy = queue[qi]
            qi += 1
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ax, ay = cx + dx, cy + dy
                if 0 <= ax < n and 0 <= ay < n and not self.mat[ay][ax] and not ext[ay][ax]:
                    ext[ay][ax] = True
                    queue.append((ax, ay))

        # Componentes internos transparentes pequenos (<= 6 px) são preenchidos com sombra profunda
        seen_hole = [[False] * n for _ in range(n)]
        sombra_rgb = hex_to_rgb(CONTORNO_SOMBRA)
        hole_fill: set[tuple[int, int]] = set()
        for y in range(n):
            for x in range(n):
                if not self.mat[y][x] and not ext[y][x] and not seen_hole[y][x]:
                    comp: list[tuple[int, int]] = []
                    stk = [(x, y)]
                    seen_hole[y][x] = True
                    while stk:
                        hx, hy = stk.pop()
                        comp.append((hx, hy))
                        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                            ax, ay = hx + dx, hy + dy
                            if 0 <= ax < n and 0 <= ay < n and not self.mat[ay][ax] and not ext[ay][ax] and not seen_hole[ay][ax]:
                                seen_hole[ay][ax] = True
                                stk.append((ax, ay))
                    if len(comp) <= 6:
                        hole_fill.update(comp)

        # 3. Pinta pixels internos
        img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        px = img.load()
        assert px is not None
        for y in range(n):
            for x in range(n):
                mat = self.mat[y][x]
                if not mat:
                    if (x, y) in hole_fill:
                        px[x, y] = (*sombra_rgb, 255)
                    continue
                r, g, b = hex_to_rgb(RAMPAS_HD[mat][tone_map[y][x]])
                px[x, y] = (r, g, b, 255)

        if not contorno:
            return img

        # 4. Contorno seletivo (1 px ao redor da silhueta):
        #    borda voltada para alto-esquerda -> tom mais escuro da rampa do material vizinho
        #    borda de sombra / base -> #17100f
        border_pixels: dict[tuple[int, int], tuple[int, int, int]] = {}
        for y in range(n):
            for x in range(n):
                if self.mat[y][x] or (x, y) in hole_fill:
                    continue
                lit_mats: list[str] = []
                shadow_hit = False
                for dy, dx in ((1, 0), (0, 1), (-1, 0), (0, -1)):
                    ax, ay = x + dx, y + dy
                    if 0 <= ax < n and 0 <= ay < n and self.mat[ay][ax]:
                        if dx > 0 or dy > 0:
                            lit_mats.append(self.mat[ay][ax])
                        else:
                            shadow_hit = True
                if not lit_mats and not shadow_hit:
                    continue
                if shadow_hit:
                    border_pixels[(x, y)] = sombra_rgb
                else:
                    ramp = RAMPAS_HD[lit_mats[0]]
                    border_pixels[(x, y)] = hex_to_rgb(ramp[-1])

        if limpar_doubles:
            # Remove qualquer bico externo em L da borda (doubles) iterativamente
            for _ in range(3):
                to_drop: set[tuple[int, int]] = set()
                for (x, y) in border_pixels:
                    for dx, dy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
                        if (x + dx, y) in border_pixels and (x, y + dy) in border_pixels:
                            ox, oy = x + dx, y + dy
                            if 0 <= ox < n and 0 <= oy < n and (self.mat[oy][ox] or (ox, oy) in hole_fill):
                                to_drop.add((x, y))
                                break
                if not to_drop:
                    break
                for k in to_drop:
                    border_pixels.pop(k, None)

        for (x, y), rgb in border_pixels.items():
            px[x, y] = (rgb[0], rgb[1], rgb[2], 255)

        # 5. Fecha qualquer furo interno de 1-4 px criado pela ponte do contorno
        ext2 = [[False] * n for _ in range(n)]
        q2: list[tuple[int, int]] = []
        for i in range(n):
            for x, y in ((i, 0), (i, n - 1), (0, i), (n - 1, i)):
                if px[x, y][3] == 0 and not ext2[y][x]:
                    ext2[y][x] = True
                    q2.append((x, y))
        qi2 = 0
        while qi2 < len(q2):
            cx, cy = q2[qi2]
            qi2 += 1
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ax, ay = cx + dx, cy + dy
                if 0 <= ax < n and 0 <= ay < n and px[ax, ay][3] == 0 and not ext2[ay][ax]:
                    ext2[ay][ax] = True
                    q2.append((ax, ay))
        for y in range(n):
            for x in range(n):
                if px[x, y][3] == 0 and not ext2[y][x]:
                    px[x, y] = (*sombra_rgb, 255)

        if limpar_doubles:
            # Remove eventual canto em L residual na borda externa (mantendo o contorno fechado)
            for _ in range(2):
                drop2: list[tuple[int, int]] = []
                for y in range(n):
                    for x in range(n):
                        if (x, y) not in border_pixels or px[x, y][3] == 0:
                            continue
                        # verifica se é pixel de borda externa (tem vizinho transparente)
                        has_tr = any(
                            not (0 <= x + dx < n and 0 <= y + dy < n) or px[x + dx, y + dy][3] == 0
                            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                        )
                        if not has_tr:
                            continue
                        for dx, dy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
                            x1, y1 = x + dx, y
                            x2, y2 = x, y + dy
                            ox, oy = x + dx, y + dy
                            if (
                                0 <= ox < n and 0 <= oy < n
                                and px[x1, y1][3] > 0 and px[x2, y2][3] > 0 and px[ox, oy][3] > 0
                                and (x1, y1) in border_pixels and (x2, y2) in border_pixels
                            ):
                                drop2.append((x, y))
                                break
                if not drop2:
                    break
                for x, y in drop2:
                    px[x, y] = (0, 0, 0, 0)
                    border_pixels.pop((x, y), None)

        return img


def _point_in_poly(px: float, py: float, pts: list[tuple[float, float]]) -> bool:
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


# --- Metadados Paprika / Godot e Auditoria pixely ---


def paprika_json_meta(item_id: str, size: int = SIZE) -> dict:
    return {
        "frameSize": {"w": size, "h": size},
        "frames": [{"frame": 0, "x": 0, "y": 0, "w": size, "h": size, "duration": 140}],
        "image": f"{item_id}.png",
        "scale": 1,
        "size": {"w": size, "h": size},
        "tags": [],
    }


def _find_pixely() -> str | None:
    p = shutil.which("pixely")
    if p:
        return p
    local = Path.home() / ".local" / "bin" / "pixely"
    return str(local) if local.exists() else None


def auditar_png(png_path: Path) -> dict:
    """Roda validação de paleta mestre + pixely checar + pixely revisar."""
    img = Image.open(png_path).convert("RGBA")
    w, h = img.size
    valid = set(paleta_mestre_hex())
    cores_usadas: set[str] = set()
    fora_paleta: list[str] = []
    semitransp = 0
    opacos = 0
    pixels = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()
    for r, g, b, a in pixels:
        if a == 0:
            continue
        if a != 255:
            semitransp += 1
        opacos += 1
        hx = rgb_to_hex((r, g, b))
        cores_usadas.add(hx)
        if hx not in valid and hx not in fora_paleta:
            fora_paleta.append(hx)

    report: dict = {
        "arquivo": str(png_path.relative_to(ROOT)) if png_path.is_relative_to(ROOT) else str(png_path),
        "tamanho": f"{w}x{h}",
        "ocupacao_pct": round(100.0 * opacos / max(1, w * h), 1),
        "cores_unicas": len(cores_usadas),
        "fora_paleta": fora_paleta,
        "semitransparentes": semitransp,
        "pixely_checar": None,
        "pixely_revisar": None,
    }

    pixely = _find_pixely()
    if pixely:
        salvar_paleta_gpl()
        r1 = subprocess.run(
            [pixely, "checar", str(png_path), "--paleta", str(PALETTE_GPL)],
            capture_output=True, text=True, check=False,
        )
        try:
            report["pixely_checar"] = json.loads(r1.stdout)
        except Exception:
            report["pixely_checar"] = {"raw": r1.stdout.strip(), "err": r1.stderr.strip(), "rc": r1.returncode}

        r2 = subprocess.run(
            [pixely, "revisar", str(png_path), "--realismo", "realista", "--paleta", str(PALETTE_GPL)],
            capture_output=True, text=True, check=False,
        )
        try:
            report["pixely_revisar"] = json.loads(r2.stdout)
        except Exception:
            report["pixely_revisar"] = {"raw": r2.stdout.strip(), "err": r2.stderr.strip(), "rc": r2.returncode}

    return report


def gerar_painel_revisao(item_id: str, png_path: Path, out_path: Path, raridade: str = "simples") -> Path:
    """Painel comparativo (pixel-artist §8.4): v1 16×16 | Slot 52×52 (1×) | 4× zoom | silhueta | cinza."""
    v2 = Image.open(png_path).convert("RGBA")
    bg = hex_to_rgb("#221d1a")
    panel = Image.new("RGBA", (620, 196), (*bg, 255))
    draw = ImageDraw.Draw(panel)

    # 1. v1 antigo (16×16 ampliado ×4 = 64×64)
    old_path = ASSETS_OLD / f"{item_id}.png"
    draw.rectangle((14, 16, 86, 88), fill=(*hex_to_rgb(UX_TOKENS["couro_700"]), 255), outline=(*hex_to_rgb(UX_TOKENS["couro_500"]), 255))
    if old_path.exists():
        old = Image.open(old_path).convert("RGBA").resize((64, 64), Image.Resampling.NEAREST)
        panel.alpha_composite(old, (18, 20))
    else:
        draw.text((28, 44), "NOVO", fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    draw.text((16, 94), "v1 (16px)", fill=(*hex_to_rgb(UX_TOKENS["texto_mudo"]), 255))

    # 2. v2 no slot UX 52×52 (1× nativo = 40×40)
    aro_map = {
        "simples": UX_TOKENS["latao_700"],
        "notavel": UX_TOKENS["rar_notavel_aro"],
        "raro": UX_TOKENS["rar_raro_aro"],
        "reliquia": UX_TOKENS["rar_reliquia_aro"],
    }
    aro = hex_to_rgb(aro_map.get(raridade, UX_TOKENS["latao_700"]))
    sx, sy = 24, 120
    draw.rectangle((sx, sy, sx + SLOT_SIZE - 1, sy + SLOT_SIZE - 1), fill=(*hex_to_rgb(UX_TOKENS["couro_700"]), 255), outline=(*aro, 255), width=2)
    panel.alpha_composite(v2, (sx + 6, sy + 6))
    if raridade == "reliquia":
        draw.ellipse((sx + SLOT_SIZE - 12, sy + 2, sx + SLOT_SIZE - 3, sy + 11), fill=(*hex_to_rgb(UX_TOKENS["rar_reliquia"]), 255), outline=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    draw.text((16, 176), "Slot 52px", fill=(*hex_to_rgb(UX_TOKENS["texto_mudo"]), 255))

    # 3. v2 ampliado ×4 (160×160)
    v2_4x = v2.resize((160, 160), Image.Resampling.NEAREST)
    draw.rectangle((106, 14, 270, 178), fill=(*hex_to_rgb(UX_TOKENS["couro_900"]), 255), outline=(*hex_to_rgb(UX_TOKENS["couro_500"]), 255))
    panel.alpha_composite(v2_4x, (108, 16))
    draw.text((146, 180), "v2 40x40 (4x)", fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))

    # 4. Silhueta preta sobre papel (×4)
    sil = Image.new("RGBA", v2.size, (0, 0, 0, 0))
    sp = sil.load()
    vp = v2.load()
    assert sp is not None and vp is not None
    for y in range(v2.height):
        for x in range(v2.width):
            if vp[x, y][3] > 0:
                sp[x, y] = (23, 16, 15, 255)
    sil_4x = sil.resize((160, 160), Image.Resampling.NEAREST)
    draw.rectangle((280, 14, 444, 178), fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))
    panel.alpha_composite(sil_4x, (282, 16))
    draw.text((332, 180), "Silhueta", fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))

    # 5. Escala de cinza (×4)
    gray = Image.new("RGBA", v2.size, (0, 0, 0, 0))
    gp = gray.load()
    assert gp is not None
    for y in range(v2.height):
        for x in range(v2.width):
            r, g, b, a = vp[x, y]
            if a > 0:
                lum = int(round(0.2126 * r + 0.7152 * g + 0.0722 * b))
                gp[x, y] = (lum, lum, lum, 255)
    gray_4x = gray.resize((160, 160), Image.Resampling.NEAREST)
    draw.rectangle((454, 14, 616, 178), fill=(*hex_to_rgb(UX_TOKENS["couro_900"]), 255), outline=(*hex_to_rgb(UX_TOKENS["couro_500"]), 255))
    panel.alpha_composite(gray_4x, (455, 16))
    draw.text((496, 180), "Luminancia", fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    panel.save(out_path)
    return out_path


# --- Cliente Paprika MCP para Biblioteca de Itens ---


class PaprikaClient:
    def __init__(self, url: str = PAPRIKA_URL) -> None:
        self.url = url
        self.sid: str | None = None
        self.next_id = 1
        self._post({
            "jsonrpc": "2.0", "id": 0, "method": "initialize",
            "params": {
                "protocolVersion": "2025-06-18", "capabilities": {},
                "clientInfo": {"name": "magicless-items-lib", "version": "1.0"},
            },
        })
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def _post(self, body: dict) -> dict:
        headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
        if self.sid:
            headers["Mcp-Session-Id"] = self.sid
        req = urllib.request.Request(self.url, json.dumps(body).encode("utf-8"), headers)
        with urllib.request.urlopen(req, timeout=120) as resp:
            self.sid = resp.headers.get("Mcp-Session-Id") or self.sid
            raw = resp.read().decode("utf-8")
        if not raw.strip():
            return {}
        if raw.lstrip().startswith("event:") or raw.lstrip().startswith("data:"):
            for line in raw.splitlines():
                if line.startswith("data:"):
                    return json.loads(line[5:].strip())
        return json.loads(raw)

    def call(self, name: str, args: dict) -> dict:
        self.next_id += 1
        res = self._post({
            "jsonrpc": "2.0", "id": self.next_id, "method": "tools/call",
            "params": {"name": name, "arguments": args},
        })
        if "error" in res:
            raise RuntimeError(f"Paprika {name}: {res['error']}")
        result = res["result"]
        if result.get("isError"):
            txt = result.get("content", [{}])[0].get("text", str(result))
            raise RuntimeError(f"Paprika {name}: {txt}")
        return result


def _png_data_url(path: Path, scale: int = 1) -> str:
    if scale == 1:
        return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")
    import io
    img = Image.open(path).convert("RGBA")
    img = img.resize((img.width * scale, img.height * scale), Image.Resampling.NEAREST)
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def _ensure_library(p: PaprikaClient, cat: dict) -> tuple[str, str]:
    """Garante que a biblioteca de componentes existe no Paprika; retorna (libraryId, defaultPageId)."""
    lib_name = cat["paprika"]["library_name"]
    libs = p.call("list_libraries", {}).get("structuredContent", {}).get("libraries", [])
    for lib in libs:
        if lib.get("name") == lib_name:
            lib_id = lib["id"]
            cat["paprika"]["library_id"] = lib_id
            # descobrir primeira página
            outline = p.call("get_document_outline", {"workspaceId": lib_id})
            txt = outline.get("content", [{}])[0].get("text", "")
            first_page = ""
            for line in txt.splitlines():
                if line.startswith("page#"):
                    first_page = line.split()[0].split("#")[1]
                    break
            return lib_id, first_page

    created = p.call("create_library", {"name": lib_name}).get("structuredContent", {})
    lib_id = created.get("id") or created.get("library", {}).get("id") or created.get("workspaceId")
    page_id = created.get("pageId", "")
    cat["paprika"]["library_id"] = lib_id
    return lib_id, page_id


def _set_library_tokens_and_rules(p: PaprikaClient, lib_id: str) -> None:
    """Grava tokens da paleta mestre + UX V17 e regras de design da biblioteca."""
    # Tokens de cor UX (ofício de guerra + raridades)
    p.call("set_tokens", {
        "workspaceId": lib_id,
        "collection": "ux_oficio",
        "type": "color",
        "tokens": {k: v for k, v in UX_TOKENS.items()},
    })
    # Tokens-chave das rampas mestre de paleta.py (tons base e destaque)
    chaves_mestre = [
        "oliva", "caqui", "lona", "ferro", "latao", "couro_escuro", "capote",
        "azul_oficial", "creme", "roxo_escuro", "preto_feltro", "malha",
        "tinta_vermelha", "cristal", "cristal_verde", "cristal_roxo", "madeira", "casca",
    ]
    mestre_tokens: dict[str, str] = {}
    for nome in chaves_mestre:
        r = RAMPAS_HD[nome]
        mestre_tokens[f"{nome}_luz"] = r[0]
        mestre_tokens[f"{nome}_base"] = r[2]
        mestre_tokens[f"{nome}_sombra"] = r[4]
        mestre_tokens[f"{nome}_funda"] = r[6]
    p.call("set_tokens", {
        "workspaceId": lib_id,
        "collection": "paleta_mestre",
        "type": "color",
        "tokens": mestre_tokens,
    })

    # Regras do sistema de arte dos itens
    regras = [
        {"id": "res-40", "text": "Ícones de item são 40×40 px nativos (1:1 dentro do slot de 52×52 px), margem de 2–3 px, silhueta ocupando 65–85% do quadro."},
        {"id": "luz-alto-esq", "text": "Luz única do alto-esquerda; oclusão de contato e sombra projetada entre peças sobrepostas; proibido pillow shading."},
        {"id": "contorno-seletivo", "text": "Contorno seletivo de 1 px sem doubles: tom mais escuro do material nas bordas de luz, #17100f nas bordas de sombra e base."},
        {"id": "paleta-e-alfa", "text": "Paleta mestre estrita (tools/art/paleta.py rampas_hd 7 tons + lacre_reliquia), alfa binário (0 ou 255), sem dithering e sem AA borrado."},
        {"id": "acento-unico", "text": "Máximo um acento saturado por item: Corrente (cristal ciano) para circuitos/tecnologia ou tinta vermelha lascada / lacre de Relíquia."},
        {"id": "portao-pixely", "text": "Todo item promovido a DEF precisa passar em pixely checar --paleta e pixely revisar --realismo realista com 0 defeitos confirmados."},
    ]
    p.call("set_design_rules", {"workspaceId": lib_id, "rules": regras})


def paleta_item_hex(item: dict, png_path: Path | None = None) -> list[str]:
    """Paleta indexada focada para um item no Paprika (<= 96 cores: cores usadas + rampas completas do item)."""
    cores: list[str] = [CONTORNO_SOMBRA]
    if png_path and png_path.exists():
        img = Image.open(png_path).convert("RGBA")
        pixels = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()
        for r, g, b, a in pixels:
            if a == 255:
                hx = rgb_to_hex((r, g, b))
                if hx not in cores:
                    cores.append(hx)
    mats = list(item.get("materiais", [])) + ["ferro", "latao", "aco_claro"]
    if item.get("raridade_padrao") == "reliquia":
        mats.append("lacre_reliquia")
    for m in mats:
        for c in RAMPAS_HD.get(m, []):
            cl = c.lower()
            if cl not in cores and len(cores) < 120:
                cores.append(cl)
    return cores


def _criar_componentes_base(p: PaprikaClient, lib_id: str, page_id: str) -> dict[str, str]:
    """Cria componentes reutilizáveis na página guia: Slot 52×52 (4 raridades) e referência V17."""
    found = p.call("find_nodes", {"workspaceId": lib_id, "name": "Slot de Item · 52px", "exact": True})
    existing = found.get("structuredContent", {}).get("nodes", [])
    if existing:
        return {"slot": existing[0]["id"]}

    # Verifica se já há cabeçalho
    found_hdr = p.call("find_nodes", {"workspaceId": lib_id, "name": "Título", "exact": True, "within": page_id})
    if not found_hdr.get("structuredContent", {}).get("nodes"):
        p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": page_id,
            "batch": "magicless-items-lib-setup",
            "nodes": [
                {
                    "type": "text", "name": "Título", "x": 0, "y": -140,
                    "text": "Magicless · Biblioteca de Itens (40×40 px · Síntese 5)",
                    "fontSize": 36, "fontWeight": 700, "color": "$papel_100",
                },
                {
                    "type": "text", "name": "Parâmetros", "x": 0, "y": -86, "width": 1440,
                    "text": "realismo=realista (pseudo pixel art detalhada) · 40×40 px nativo (1:1 no slot de 52 px) · luz alto-esquerda · contorno seletivo (#17100f na sombra) · paleta mestre paleta.py (rampas_hd 7 tons) · alfa binário · sem dithering · portão pixely (0 defeitos confirmados). 100 itens da BOM §14 organizados em 5 páginas de produção.",
                    "fontSize": 15, "fontWeight": 400, "color": "$papel_300", "lineHeight": 1.4,
                },
            ],
        })

    # Componente: Slot de Item 52×52 com variante real de raridade (UX V17)
    res_slot = p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": "magicless-items-lib-setup",
        "nodes": [
            {
                "type": "frame", "name": "Slot de Item · 52px", "x": 0, "y": 0,
                "width": 52, "height": 52, "fill": "$couro_700", "radius": 4,
                "stroke": {"color": "$latao_700", "width": 2},
                "children": [
                    {"type": "rect", "name": "aro_notavel", "x": 0, "y": 0, "width": 52, "height": 52, "radius": 4, "fill": "rgba(0,0,0,0)", "stroke": {"color": "$rar_notavel_aro", "width": 2}},
                    {"type": "rect", "name": "aro_raro", "x": 0, "y": 0, "width": 52, "height": 52, "radius": 4, "fill": "rgba(0,0,0,0)", "stroke": {"color": "$rar_raro_aro", "width": 2}},
                    {"type": "rect", "name": "aro_reliquia", "x": 0, "y": 0, "width": 52, "height": 52, "radius": 4, "fill": "rgba(0,0,0,0)", "stroke": {"color": "$rar_reliquia_aro", "width": 2}},
                    {"type": "ellipse", "name": "selo_reliquia", "x": 38, "y": 4, "width": 10, "height": 10, "fill": "$rar_reliquia", "stroke": {"color": "$latao_300", "width": 1}},
                    {"type": "frame", "name": "conteudo", "x": 6, "y": 6, "width": 40, "height": 40, "fill": "rgba(0,0,0,0)", "slot": "icone"},
                ],
            }
        ],
    })
    slot_id = res_slot["structuredContent"]["roots"][0]["id"]
    created_map = {n["name"]: n["id"] for n in res_slot["structuredContent"].get("created", [])}
    p.call("create_component", {
        "workspaceId": lib_id,
        "id": slot_id,
        "props": [
            {"name": "raridade", "type": "variant", "options": ["simples", "notavel", "raro", "reliquia"], "default": "simples"},
        ],
    })
    p.call("update_nodes", {
        "workspaceId": lib_id,
        "batch": "magicless-items-lib-setup",
        "updates": [
            {"id": created_map["aro_notavel"], "props": {"bind": {"variant": {"raridade": "notavel"}}}},
            {"id": created_map["aro_raro"], "props": {"bind": {"variant": {"raridade": "raro"}}}},
            {"id": created_map["aro_reliquia"], "props": {"bind": {"variant": {"raridade": "reliquia"}}}},
            {"id": created_map["selo_reliquia"], "props": {"bind": {"variant": {"raridade": "reliquia"}}}},
        ],
    })

    # Mostra os 4 estados do slot lado a lado para referência de raridade V17
    p.call("create_nodes", {
        "workspaceId": lib_id,
        "parentId": page_id,
        "batch": "magicless-items-lib-setup",
        "nodes": [
            {
                "type": "frame", "name": "Referência · Slots e Raridade (UX V17)",
                "x": 100, "y": 0, "width": 520, "height": 96,
                "fill": "$couro_900", "radius": 8, "stroke": {"color": "$couro_500", "width": 1},
                "layout": {"mode": "row", "gap": 18, "padding": [12, 16], "align": "center"},
                "children": [
                    {
                        "type": "frame", "name": f"ref_{r}", "width": "hug", "height": "hug",
                        "layout": {"mode": "column", "gap": 6, "align": "center"},
                        "children": [
                            {
                                "type": "frame", "name": f"slot_{r}", "width": 52, "height": 52,
                                "fill": "$couro_700", "radius": 4,
                                "stroke": {"color": cor_aro, "width": 2},
                                "children": (
                                    [{"type": "ellipse", "name": "selo", "x": 38, "y": 4, "width": 10, "height": 10, "fill": "$rar_reliquia", "stroke": {"color": "$latao_300", "width": 1}}]
                                    if r == "reliquia" else []
                                ),
                            },
                            {"type": "text", "name": "lbl", "text": lbl, "fontSize": 12, "color": "$papel_300"},
                        ],
                    }
                    for r, cor_aro, lbl in [
                        ("simples", "$latao_700", "Simples"),
                        ("notavel", "$rar_notavel_aro", "Notável (+1)"),
                        ("raro", "$rar_raro_aro", "Raro (+2)"),
                        ("reliquia", "$rar_reliquia_aro", "Relíquia (selo)"),
                    ]
                ],
            }
        ],
    })
    return {"slot": slot_id}


def sync_paprika_init(pilot_ids: list[str]) -> str:
    """Cria/atualiza toda a Biblioteca no Paprika com os 100 itens, 60 v1 e 8 pilotos 40×40."""
    cat = carregar_catalogo()
    p = PaprikaClient()
    lib_id, first_page = _ensure_library(p, cat)
    print(f"Biblioteca Paprika: {cat['paprika']['library_name']} (id={lib_id})")

    # Renomeia página inicial para "00 · Guia, Componentes & Piloto"
    if first_page:
        p.call("update_nodes", {
            "workspaceId": lib_id,
            "updates": [{"id": first_page, "props": {"name": "00 · Guia, Componentes & Piloto", "fill": "#1e1a18"}}],
        })
    cat["paprika"]["pages"]["guia"] = first_page

    _set_library_tokens_and_rules(p, lib_id)
    _criar_componentes_base(p, lib_id, first_page)

    # 1. Lote piloto em destaque na página 00 (com v1 16×16, slot 52px 1× e sprite editável 40×40 ×4)
    pilot_items = [it for it in cat["itens"] if it["id"] in pilot_ids]
    found_sec = p.call("find_nodes", {"workspaceId": lib_id, "name": "Seção Piloto", "exact": True, "within": first_page})
    if not found_sec.get("structuredContent", {}).get("nodes"):
        p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": first_page,
            "batch": "magicless-items-pilot-board",
            "nodes": [
                {
                    "type": "text", "name": "Seção Piloto", "x": 0, "y": 130,
                    "text": f"Lote Piloto ({len(pilot_items)} itens-chave · 40×40 px · Síntese 5) — edite os sprites direto no canvas",
                    "fontSize": 22, "fontWeight": 700, "color": "$latao_300",
                }
            ],
        })

    cols_p = 4
    card_w, card_h, gap_x, gap_y = 370, 310, 24, 24
    for idx, it in enumerate(pilot_items):
        col, row = idx % cols_p, idx // cols_p
        cx, cy = col * (card_w + gap_x), 174 + row * (card_h + gap_y)
        aro_tok = {
            "simples": "$latao_700", "notavel": "$rar_notavel_aro",
            "raro": "$rar_raro_aro", "reliquia": "$rar_reliquia_aro",
        }.get(it["raridade_padrao"], "$latao_700")

        card_name = f"Piloto · {it['id']}"
        old_cards = p.call("find_nodes", {"workspaceId": lib_id, "name": card_name, "exact": True, "within": first_page}).get("structuredContent", {}).get("nodes", [])
        if old_cards:
            p.call("delete_nodes", {"workspaceId": lib_id, "ids": [n["id"] for n in old_cards], "batch": "magicless-items-pilot-board"})

        card_res = p.call("create_nodes", {
            "workspaceId": lib_id,
            "parentId": first_page,
            "batch": "magicless-items-pilot-board",
            "nodes": [{
                "type": "frame", "name": card_name,
                "x": cx, "y": cy, "width": card_w, "height": card_h,
                "fill": "$couro_900", "radius": 8,
                "stroke": {"color": aro_tok, "width": 2 if it["raridade_padrao"] == "reliquia" else 1},
                "children": [
                    {"type": "text", "name": "nome", "x": 16, "y": 12, "width": 338, "text": it["nome"], "fontSize": 15, "fontWeight": 700, "color": "$papel_100"},
                    {"type": "text", "name": "meta", "x": 16, "y": 34, "width": 338, "text": f"{it['id']} · {it['bom_id']} · {it['procedencia']} · T{it['tier']} · {it['raridade_padrao']}", "fontSize": 11, "color": "$latao_300"},
                    {"type": "text", "name": "lbl_v1", "x": 16, "y": 60, "text": "Antes (v1 16px)", "fontSize": 11, "color": "$texto_mudo"},
                    {"type": "rect", "name": "box_v1", "x": 16, "y": 78, "width": 72, "height": 72, "fill": "$couro_700", "radius": 4, "stroke": {"color": "$couro_500", "width": 1}},
                    {"type": "text", "name": "lbl_slot", "x": 16, "y": 164, "text": "No slot 52px (1×)", "fontSize": 11, "color": "$texto_mudo"},
                    {
                        "type": "frame", "name": "slot_preview", "x": 16, "y": 182, "width": 52, "height": 52,
                        "fill": "$couro_700", "radius": 4, "stroke": {"color": aro_tok, "width": 2},
                        "children": (
                            [{"type": "ellipse", "name": "selo", "x": 38, "y": 4, "width": 10, "height": 10, "fill": "$rar_reliquia", "stroke": {"color": "$latao_300", "width": 1}}]
                            if it["raridade_padrao"] == "reliquia" else []
                        ),
                    },
                    {"type": "text", "name": "lbl_v2", "x": 112, "y": 60, "text": "v2 Editável (40×40 · ×4)", "fontSize": 11, "color": "$corrente"},
                    {"type": "rect", "name": "box_v2", "x": 112, "y": 78, "width": 168, "height": 168, "fill": "#1a1614", "radius": 4, "stroke": {"color": "$couro_500", "width": 1}},
                    {"type": "text", "name": "desc", "x": 16, "y": 256, "width": 338, "text": it["desc"], "fontSize": 11, "color": "$papel_300", "lineHeight": 1.35},
                ],
            }],
        })
        card_id = card_res["structuredContent"]["roots"][0]["id"]

        old_png = ASSETS_OLD / f"{it['id']}.png"
        if old_png.exists():
            p.call("import_image", {
                "workspaceId": lib_id, "parentId": card_id, "place": "none",
                "x": 20, "y": 82, "width": 64,
                "src": _png_data_url(old_png, scale=4),
                "rendering": "pixelated",
                "batch": "magicless-items-pilot-board",
            })

        v2_png = OUT_DIR / f"{it['id']}.png"
        if v2_png.exists():
            p.call("import_image", {
                "workspaceId": lib_id, "parentId": card_id, "place": "none",
                "x": 22, "y": 188, "width": 40,
                "src": _png_data_url(v2_png, scale=1),
                "rendering": "pixelated",
                "batch": "magicless-items-pilot-board",
            })
            sp_res = p.call("import_sprite", {
                "workspaceId": lib_id, "parentId": card_id, "place": "none",
                "x": 116, "y": 82, "pixelScale": 4,
                "name": it["id"], "src": _png_data_url(v2_png),
                "palette": paleta_item_hex(it, v2_png),
                "batch": "magicless-items-pilot-board",
            })
            it["paprika_sprite_id"] = sp_res["structuredContent"]["spriteId"]

    # 2. Cria as 5 páginas de categoria com TODOS os 100 itens catalogados
    for cat_info in cat["categorias"]:
        pg_res = p.call("create_page", {
            "workspaceId": lib_id, "name": cat_info["pagina"], "ensure": True,
        })
        pg_id = pg_res["structuredContent"]["page"]
        p.call("update_nodes", {
            "workspaceId": lib_id,
            "updates": [{"id": pg_id, "props": {"fill": "#1e1a18"}}],
        })
        cat["paprika"]["pages"][cat_info["id"]] = pg_id

        itens_cat = [it for it in cat["itens"] if it["categoria"] == cat_info["id"]]
        found_cat_hdr = p.call("find_nodes", {"workspaceId": lib_id, "name": "Título", "exact": True, "within": pg_id})
        if not found_cat_hdr.get("structuredContent", {}).get("nodes"):
            p.call("create_nodes", {
                "workspaceId": lib_id, "parentId": pg_id,
                "batch": f"magicless-cat-{cat_info['id']}",
                "nodes": [
                    {"type": "text", "name": "Título", "x": 0, "y": -90, "text": cat_info["pagina"], "fontSize": 30, "fontWeight": 700, "color": "$papel_100"},
                    {"type": "text", "name": "Subtítulo", "x": 0, "y": -48, "width": 1400, "text": cat_info["descricao"], "fontSize": 14, "color": "$papel_300"},
                ],
            })

        cols = 5
        cw, ch, gx, gy = 296, 236, 18, 18
        for idx, it in enumerate(itens_cat):
            col, row = idx % cols, idx // cols
            x, y = col * (cw + gx), row * (ch + gy)
            v2_png = OUT_DIR / f"{it['id']}.png"
            if v2_png.exists() and it["estado"] in ("ANT", "PROV", "SEM"):
                it["estado"] = "PILOTO"
            status_color = {
                "DEF": "$corrente", "PILOTO": "$latao_300",
                "ANT": "$papel_300", "PROV": "$carimbo", "SEM": "$texto_mudo",
            }.get(it["estado"], "$texto_mudo")
            aro_tok = {
                "simples": "$latao_700", "notavel": "$rar_notavel_aro",
                "raro": "$rar_raro_aro", "reliquia": "$rar_reliquia_aro",
            }.get(it["raridade_padrao"], "$latao_700")

            c_name = f"{it['id']} · {it['nome']}"
            existing_c = p.call("find_nodes", {"workspaceId": lib_id, "name": c_name, "exact": True, "within": pg_id}).get("structuredContent", {}).get("nodes", [])
            if existing_c:
                # Atualiza sempre que o card ainda não tem miniatura de inventário (`box_mini`) ou está nos itens revisados
                existing_mini = p.call("find_nodes", {"workspaceId": lib_id, "name": "box_mini", "exact": True, "within": existing_c[0]["id"]}).get("structuredContent", {}).get("nodes", [])
                if existing_mini and it["id"] not in pilot_ids:
                    continue
                p.call("delete_nodes", {"workspaceId": lib_id, "ids": [n["id"] for n in existing_c], "batch": f"magicless-cat-{cat_info['id']}"})

            c_res = p.call("create_nodes", {
                "workspaceId": lib_id, "parentId": pg_id,
                "batch": f"magicless-cat-{cat_info['id']}",
                "nodes": [{
                    "type": "frame", "name": c_name,
                    "x": x, "y": y, "width": cw, "height": ch,
                    "fill": "$couro_900", "radius": 6,
                    "stroke": {"color": "$rar_reliquia_aro" if it["raridade_padrao"] == "reliquia" else "$couro_500", "width": 1},
                    "children": [
                        {"type": "text", "name": "nome", "x": 12, "y": 10, "width": 220, "text": it["nome"], "fontSize": 13, "fontWeight": 700, "color": "$papel_100"},
                        {"type": "text", "name": "estado", "x": 234, "y": 10, "width": 50, "text": it["estado"], "fontSize": 11, "fontWeight": 700, "color": status_color, "textAlign": "right"},
                        {"type": "text", "name": "id_meta", "x": 12, "y": 28, "width": 272, "text": f"{it['id']} · {it['bom_id']} · {it['procedencia']}", "fontSize": 10, "color": "$texto_mudo"},
                        {"type": "rect", "name": "box_v1", "x": 12, "y": 48, "width": 68, "height": 68, "fill": "$couro_700", "radius": 4, "stroke": {"color": "$couro_500", "width": 1}},
                        {"type": "text", "name": "tag_v1", "x": 12, "y": 118, "text": "v1 16px" if it["tem_antigo"] else "sem v1", "fontSize": 10, "color": "$texto_mudo"},
                        {"type": "rect", "name": "box_v2", "x": 90, "y": 48, "width": 128, "height": 128, "fill": "#1a1614", "radius": 4, "stroke": {"color": "$latao_700", "width": 1}},
                        {"type": "text", "name": "tag_mini", "x": 228, "y": 48, "text": "Slot 1×", "fontSize": 10, "color": "$latao_300"},
                        {"type": "rect", "name": "box_mini", "x": 228, "y": 66, "width": 52, "height": 52, "fill": "$couro_700", "radius": 4, "stroke": {"color": aro_tok, "width": 2}},
                        {"type": "text", "name": "tag_v2", "x": 228, "y": 124, "width": 54, "text": "40×40\n×3 edit.", "fontSize": 10, "color": "$texto_mudo"},
                        {"type": "text", "name": "desc", "x": 12, "y": 184, "width": 272, "text": it["desc"][:96] + ("…" if len(it["desc"]) > 96 else ""), "fontSize": 10, "color": "$papel_300", "lineHeight": 1.3},
                    ],
                }],
            })
            card_id = c_res["structuredContent"]["roots"][0]["id"]

            old_png = ASSETS_OLD / f"{it['id']}.png"
            if old_png.exists():
                p.call("import_image", {
                    "workspaceId": lib_id, "parentId": card_id, "place": "none",
                    "x": 14, "y": 50, "width": 64,
                    "src": _png_data_url(old_png, scale=4),
                    "rendering": "pixelated",
                    "batch": f"magicless-cat-{cat_info['id']}",
                })

            if v2_png.exists():
                mini_png = OUT_DIR / "miniaturas" / f"{it['id']}.png"
                if not mini_png.exists():
                    gerar_miniatura_slot(v2_png, it["raridade_padrao"], mini_png)
                p.call("import_image", {
                    "workspaceId": lib_id, "parentId": card_id, "place": "none",
                    "x": 228, "y": 66, "width": 52,
                    "src": _png_data_url(mini_png, scale=1),
                    "rendering": "pixelated",
                    "batch": f"magicless-cat-{cat_info['id']}",
                })
                sp_res = p.call("import_sprite", {
                    "workspaceId": lib_id, "parentId": card_id, "place": "none",
                    "x": 94, "y": 52, "pixelScale": 3,
                    "name": f"{it['id']}_cat", "src": _png_data_url(v2_png),
                    "palette": paleta_item_hex(it, v2_png),
                    "batch": f"magicless-cat-{cat_info['id']}",
                })
                if not it.get("paprika_sprite_id"):
                    it["paprika_sprite_id"] = sp_res["structuredContent"]["spriteId"]

    # 3. Página 06: Inventário 1:1 com todas as 100 miniaturas (slots 52×52) para conferência de leitura in-game
    inv_pg_res = p.call("create_page", {"workspaceId": lib_id, "name": "06 · Inventário · Miniaturas 1:1 (100)", "ensure": True})
    inv_pg_id = inv_pg_res["structuredContent"]["page"]
    p.call("update_nodes", {"workspaceId": lib_id, "updates": [{"id": inv_pg_id, "props": {"fill": "#1e1a18"}}]})
    cat["paprika"]["pages"]["inventario"] = inv_pg_id

    old_inv_board = p.call("find_nodes", {"workspaceId": lib_id, "name": "Prancha · Inventário 1:1", "exact": True, "within": inv_pg_id}).get("structuredContent", {}).get("nodes", [])
    if old_inv_board:
        p.call("delete_nodes", {"workspaceId": lib_id, "ids": [n["id"] for n in old_inv_board], "batch": "magicless-inv-grid"})

    prancha_inv = gerar_prancha_inventario(cat, OUT_DIR / "prancha_inventario.png")
    inv_w, inv_h = Image.open(prancha_inv).size if prancha_inv.exists() else (620, 960)
    board_res = p.call("create_nodes", {
        "workspaceId": lib_id, "parentId": inv_pg_id, "batch": "magicless-inv-grid",
        "nodes": [{
            "type": "frame", "name": "Prancha · Inventário 1:1",
            "x": 0, "y": 0, "width": inv_w + 48, "height": inv_h + 108,
            "fill": "$couro_900", "radius": 8, "stroke": {"color": "$latao_500", "width": 2},
            "children": [
                {"type": "text", "name": "t_inv", "x": 24, "y": 18, "text": "Inventário · Miniaturas 1:1 (100 itens · 40×40 px em slots 52×52 UX V17)", "fontSize": 20, "fontWeight": 700, "color": "$latao_300"},
                {"type": "text", "name": "s_inv", "x": 24, "y": 48, "width": inv_w, "text": "Escala nativa 1:1 (tamanho real no jogo a 720p) para leitura imediata de silhueta, contraste e aros de raridade.", "fontSize": 13, "color": "$papel_300"},
            ],
        }],
    })
    board_id = board_res["structuredContent"]["roots"][0]["id"]
    if prancha_inv.exists():
        p.call("import_image", {
            "workspaceId": lib_id, "parentId": board_id, "place": "none",
            "x": 24, "y": 82, "width": inv_w,
            "src": _png_data_url(prancha_inv, scale=1),
            "rendering": "pixelated", "batch": "magicless-inv-grid",
        })

    # Publica a versão inicial da biblioteca e define capa
    try:
        pub = p.call("publish_library", {"libraryId": lib_id, "notes": "v1: 100 itens catalogados (BOM §14), paleta mestre + UX V17, 60 referências v1 e 8 pilotos 40×40."})
        print("Biblioteca publicada:", json.dumps(pub.get("structuredContent", {}), ensure_ascii=False))
    except Exception as e:
        print(f"Aviso ao publicar biblioteca: {e}")

    try:
        p.call("set_workspace_cover", {"id": lib_id, "rootId": first_page})
    except Exception as e:
        print(f"Aviso ao gerar capa: {e}")

    p.call("release_nodes", {})
    salvar_catalogo(cat)
    return lib_id


def sync_paprika_components() -> None:
    """Cria 100 componentes reutilizáveis (40×40 px) — um por item — na Biblioteca do Paprika e publica nova versão."""
    cat = carregar_catalogo()
    lib_id = cat["paprika"].get("library_id")
    if not lib_id:
        sys.exit("Biblioteca ainda não inicializada. Rode `paprika-init` primeiro.")
    p = PaprikaClient()

    pg_res = p.call("create_page", {"workspaceId": lib_id, "name": "07 · Componentes · Itens 40×40 (100)", "ensure": True})
    pg_id = pg_res["structuredContent"]["page"]
    p.call("update_nodes", {"workspaceId": lib_id, "updates": [{"id": pg_id, "props": {"fill": "#1e1a18"}}]})
    cat["paprika"]["pages"]["componentes"] = pg_id

    # Cabeçalho da página de componentes
    found_hdr = p.call("find_nodes", {"workspaceId": lib_id, "name": "Título Componentes", "exact": True, "within": pg_id})
    if not found_hdr.get("structuredContent", {}).get("nodes"):
        p.call("create_nodes", {
            "workspaceId": lib_id, "parentId": pg_id, "batch": "magicless-item-components",
            "nodes": [
                {"type": "text", "name": "Título Componentes", "x": 0, "y": -90, "text": "Componentes Reutilizáveis · Itens 40×40 px (100)", "fontSize": 28, "fontWeight": 700, "color": "$papel_100"},
                {"type": "text", "name": "Subtítulo Componentes", "x": 0, "y": -48, "width": 1200, "text": "Cada item abaixo é um componente publicado (40×40 px, pixelado 1:1) pronto para encaixar no slot `icone` de `Slot de Item · 52px` em qualquer workspace.", "fontSize": 13, "color": "$papel_300"},
            ],
        })

    cat_labels = {
        "armas": "Armas",
        "armaduras_reliquias": "Armaduras e Relíquias",
        "consumiveis_circuitos_ferramentas": "Consumíveis e Circuitos",
        "materiais_moeda": "Materiais e Moeda",
        "automatos_missao_p4": "Autômatos, Missão e P4",
    }

    y_cursor = 0
    cols = 10
    step_x, step_y = 84, 84
    created_count = 0

    for cinfo in cat["categorias"]:
        cid = cinfo["id"]
        label = cat_labels.get(cid, cid)
        its = [it for it in cat["itens"] if it["categoria"] == cid]

        sec_name = f"Seção · {label}"
        found_sec = p.call("find_nodes", {"workspaceId": lib_id, "name": sec_name, "exact": True, "within": pg_id}).get("structuredContent", {}).get("nodes", [])
        if not found_sec:
            p.call("create_nodes", {
                "workspaceId": lib_id, "parentId": pg_id, "batch": "magicless-item-components",
                "nodes": [{"type": "text", "name": sec_name, "x": 0, "y": y_cursor, "text": f"{label} ({len(its)})", "fontSize": 16, "fontWeight": 700, "color": "$latao_300"}],
            })
        y_cursor += 32

        for idx, it in enumerate(its):
            r, col = divmod(idx, cols)
            x, y = col * step_x, y_cursor + r * step_y
            comp_name = f"Item / {label} / {it['nome']}"
            v2_png = OUT_DIR / f"{it['id']}.png"
            if not v2_png.exists():
                continue

            # Se já existe componente antigo para este item, substitui para manter a arte atualizada
            existing = p.call("find_nodes", {"workspaceId": lib_id, "name": comp_name, "exact": True, "within": pg_id}).get("structuredContent", {}).get("nodes", [])
            if existing:
                p.call("delete_nodes", {"workspaceId": lib_id, "ids": [n["id"] for n in existing], "batch": "magicless-item-components"})

            fr_res = p.call("create_nodes", {
                "workspaceId": lib_id, "parentId": pg_id, "batch": "magicless-item-components",
                "nodes": [{
                    "type": "frame",
                    "name": comp_name,
                    "x": x, "y": y,
                    "width": SIZE, "height": SIZE,
                    "fill": "rgba(0,0,0,0)",
                    "clip": True,
                    "notes": f"id={it['id']} · {it['bom_id']} · {it['procedencia']} · T{it['tier']} · {it['raridade_padrao']} · {it['desc']}",
                }],
            })
            comp_id = fr_res["structuredContent"]["roots"][0]["id"]

            p.call("import_image", {
                "workspaceId": lib_id, "parentId": comp_id, "place": "none",
                "x": 0, "y": 0, "width": SIZE,
                "src": _png_data_url(v2_png, scale=1),
                "rendering": "pixelated",
                "batch": "magicless-item-components",
            })

            p.call("create_component", {"workspaceId": lib_id, "id": comp_id})
            it["paprika_component_id"] = comp_id
            it["estado"] = "DEF"
            created_count += 1

        rows = (len(its) + cols - 1) // cols
        y_cursor += rows * step_y + 28

    # Publica a versão com todos os 100 itens como componentes + Slot de Item · 52px
    pub = p.call("publish_library", {
        "libraryId": lib_id,
        "notes": f"v2: {created_count} componentes reutilizáveis de itens (40×40 px, pixelado 1:1) + Slot de Item · 52px + 100 sprites editáveis e miniaturas de inventário.",
    })
    print("Componentes criados:", created_count)
    print("Biblioteca publicada:", json.dumps(pub.get("structuredContent", {}), ensure_ascii=False))
    p.call("release_nodes", {})
    salvar_catalogo(cat)


def sync_paprika_pull(ids: list[str] | None, deploy: bool = False) -> None:
    """Exporta sprites editados da Biblioteca no Paprika para PNG 40×40 + JSON e audita no pixely."""
    cat = carregar_catalogo()
    lib_id = cat["paprika"].get("library_id")
    if not lib_id:
        sys.exit("Biblioteca ainda não inicializada. Rode `paprika-init` primeiro.")
    p = PaprikaClient()
    dest = ASSETS_OLD if deploy else OUT_DIR
    dest.mkdir(parents=True, exist_ok=True)
    for it in cat["itens"]:
        if ids and it["id"] not in ids:
            continue
        sp_id = it.get("paprika_sprite_id")
        if not sp_id:
            found = p.call("find_nodes", {"workspaceId": lib_id, "name": it["id"], "exact": True})
            nodes = [n for n in found.get("structuredContent", {}).get("nodes", []) if n.get("type") == "sprite"]
            if not nodes:
                continue
            sp_id = nodes[0]["id"]
            it["paprika_sprite_id"] = sp_id
        res = p.call("export_sprite", {
            "workspaceId": lib_id, "id": sp_id, "format": "sheet",
            "layout": "rows", "json": "paprika", "name": it["id"],
        })
        out_png = dest / f"{it['id']}.png"
        for blk in res.get("content", []):
            if blk.get("type") == "image":
                out_png.write_bytes(base64.b64decode(blk["data"]))
            elif blk.get("type") == "text" and blk["text"].lstrip().startswith("{"):
                out_png.with_suffix(".json").write_text(blk["text"] + "\n", encoding="utf-8")
        rep = auditar_png(out_png)
        print(f"pull {it['id']} -> {out_png.relative_to(ROOT)} | cores={rep['cores_unicas']} fora={len(rep['fora_paleta'])}")
    salvar_catalogo(cat)


# --- Registro de receitas e CLI ---


def carregar_receitas() -> dict[str, Callable[[], Image.Image]]:
    """Carrega dicionário de geradores de ícones 40×40 (piloto + 5 módulos de categoria)."""
    receitas: dict[str, Callable[[], Image.Image]] = {}
    for mod_name in (
        "itens_piloto",
        "itens_armas",
        "itens_armaduras",
        "itens_consumiveis",
        "itens_materiais",
        "itens_mundo",
    ):
        mod_file = TOOLS_ART / f"{mod_name}.py"
        if mod_file.exists():
            mod = __import__(mod_name)
            receitas.update(getattr(mod, "RECEITAS", {}))
    return receitas


def gerar_miniatura_slot(png_path: Path, raridade: str = "simples", out_path: Path | None = None) -> Image.Image:
    """Renderiza a miniatura 1:1 para inventário: ícone 40×40 dentro do slot 52×52 (UX V17)."""
    v2 = Image.open(png_path).convert("RGBA")
    aro_map = {
        "simples": UX_TOKENS["latao_700"],
        "notavel": UX_TOKENS["rar_notavel_aro"],
        "raro": UX_TOKENS["rar_raro_aro"],
        "reliquia": UX_TOKENS["rar_reliquia_aro"],
    }
    slot = Image.new("RGBA", (SLOT_SIZE, SLOT_SIZE), (*hex_to_rgb(UX_TOKENS["couro_700"]), 255))
    d = ImageDraw.Draw(slot)
    # Borda interna escura + aro de raridade 2 px (ofício de guerra)
    aro = hex_to_rgb(aro_map.get(raridade, UX_TOKENS["latao_700"]))
    d.rectangle((0, 0, SLOT_SIZE - 1, SLOT_SIZE - 1), outline=(*aro, 255), width=2)
    d.rectangle((2, 2, SLOT_SIZE - 3, SLOT_SIZE - 3), outline=(*hex_to_rgb(UX_TOKENS["couro_900"]), 255), width=1)
    slot.alpha_composite(v2, (6, 6))
    # Rebites / selo de cera de raridade (V17: nunca só cor)
    if raridade == "notavel":
        d.rectangle((43, 4, 46, 7), fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    elif raridade == "raro":
        d.rectangle((43, 4, 46, 7), fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
        d.rectangle((43, 10, 46, 13), fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    elif raridade == "reliquia":
        d.ellipse((39, 3, 48, 12), fill=(*hex_to_rgb(UX_TOKENS["rar_reliquia"]), 255), outline=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    if out_path is not None:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        slot.save(out_path)
    return slot


def gerar_prancha_categoria(cat_id: str, itens: list[dict], out_path: Path) -> Path:
    """Prancha compacta de revisão de uma categoria (v2 40×40 ×3 + silhueta ×2 + slot 1×)."""
    disponiveis = [it for it in itens if (OUT_DIR / f"{it['id']}.png").exists()]
    if not disponiveis:
        return out_path
    cols = 5
    rows = (len(disponiveis) + cols - 1) // cols
    cw, ch, gap = 236, 168, 12
    w = cols * cw + (cols + 1) * gap
    h = 40 + rows * ch + (rows + 1) * gap
    sheet = Image.new("RGBA", (w, h), (*hex_to_rgb("#181412"), 255))
    d = ImageDraw.Draw(sheet)
    d.text((16, 12), f"Magicless - Categoria: {cat_id} ({len(disponiveis)} itens 40x40 px)", fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    for k, it in enumerate(disponiveis):
        r, c = divmod(k, cols)
        x0, y0 = gap + c * (cw + gap), 40 + gap + r * (ch + gap)
        d.rectangle((x0, y0, x0 + cw - 1, y0 + ch - 1), fill=(*hex_to_rgb(UX_TOKENS["couro_900"]), 255), outline=(*hex_to_rgb(UX_TOKENS["couro_500"]), 255))
        d.text((x0 + 8, y0 + 6), it["id"][:26], fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))
        png_p = OUT_DIR / f"{it['id']}.png"
        v2 = Image.open(png_p).convert("RGBA")
        # 40×40 ×3 = 120×120
        d.rectangle((x0 + 8, y0 + 24, x0 + 131, y0 + 147), fill=(26, 22, 20, 255))
        sheet.alpha_composite(v2.resize((120, 120), Image.Resampling.NEAREST), (x0 + 10, y0 + 26))
        # Miniatura de slot 52×52 (1×)
        mini = gerar_miniatura_slot(png_p, it["raridade_padrao"])
        sheet.alpha_composite(mini, (x0 + 142, y0 + 24))
        # Silhueta 1× (40×40) sobre papel
        sil = Image.new("RGBA", v2.size, (0, 0, 0, 0))
        sp, vp = sil.load(), v2.load()
        assert sp is not None and vp is not None
        for yy in range(v2.height):
            for xx in range(v2.width):
                if vp[xx, yy][3] > 0:
                    sp[xx, yy] = (23, 16, 15, 255)
        d.rectangle((x0 + 142, y0 + 84, x0 + 185, y0 + 127), fill=(*hex_to_rgb(UX_TOKENS["papel_100"]), 255))
        sheet.alpha_composite(sil, (x0 + 144, y0 + 86))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    return out_path


def gerar_prancha_inventario(cat: dict, out_path: Path) -> Path:
    """Prancha de inventário 1:1 (todos os 100 itens em slots 52×52 agrupados por categoria)."""
    cols = 10
    pad, gap = 20, 6
    cell = SLOT_SIZE + gap
    # Calcula altura total
    total_h = 54
    groups: list[tuple[str, list[dict]]] = []
    for cinfo in cat["categorias"]:
        its = [it for it in cat["itens"] if it["categoria"] == cinfo["id"] and (OUT_DIR / f"{it['id']}.png").exists()]
        if its:
            groups.append((cinfo["id"], its))
            rows = (len(its) + cols - 1) // cols
            total_h += 24 + rows * cell + 14
    w = pad * 2 + cols * cell
    sheet = Image.new("RGBA", (w, max(120, total_h)), (*hex_to_rgb(UX_TOKENS["couro_900"]), 255))
    d = ImageDraw.Draw(sheet)
    d.rectangle((2, 2, w - 3, sheet.height - 3), outline=(*hex_to_rgb(UX_TOKENS["latao_500"]), 255), width=2)
    d.text((pad, 14), "Magicless - Inventario 1:1 (100 miniaturas 40x40 em slots 52x52 UX V17)", fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    y = 44
    for gname, its in groups:
        d.text((pad, y), f"{gname} ({len(its)})", fill=(*hex_to_rgb(UX_TOKENS["papel_300"]), 255))
        y += 20
        for idx, it in enumerate(its):
            r, c = divmod(idx, cols)
            mini = gerar_miniatura_slot(OUT_DIR / f"{it['id']}.png", it["raridade_padrao"], OUT_DIR / "miniaturas" / f"{it['id']}.png")
            sheet.alpha_composite(mini, (pad + c * cell, y + r * cell))
        rows = (len(its) + cols - 1) // cols
        y += rows * cell + 14
    sheet.save(out_path)
    return out_path


def gerar_prancha_resumo(ids: list[str], out_path: Path) -> Path:
    """Gera prancha consolidada empilhando os painéis de revisão do lote."""
    strips = [Image.open(OUT_DIR / f"painel_{i}.png").convert("RGBA") for i in ids if (OUT_DIR / f"painel_{i}.png").exists()]
    if not strips:
        return out_path
    cols = 2
    rows = (len(strips) + cols - 1) // cols
    sw, sh = strips[0].size
    sheet = Image.new("RGBA", (cols * sw + (cols + 1) * 16, rows * sh + (rows + 1) * 16 + 40), (*hex_to_rgb("#181412"), 255))
    draw = ImageDraw.Draw(sheet)
    draw.text((20, 12), "Magicless - Itens 40x40 px - Lote Piloto (v1 | Slot 52px | v2 4x | Silhueta | Luminancia)", fill=(*hex_to_rgb(UX_TOKENS["latao_300"]), 255))
    for k, st in enumerate(strips):
        r, c = divmod(k, cols)
        sheet.alpha_composite(st, (16 + c * (sw + 16), 44 + r * (sh + 16)))
    sheet.save(out_path)
    return out_path


def main(argv: list[str]) -> None:
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return
    cmd = argv[0]
    args = argv[1:]

    if cmd == "listar":
        cat = carregar_catalogo()
        filtro_cat = args[args.index("--categoria") + 1] if "--categoria" in args else None
        filtro_est = args[args.index("--estado") + 1] if "--estado" in args else None
        itens = [
            it for it in cat["itens"]
            if (not filtro_cat or it["categoria"] == filtro_cat)
            and (not filtro_est or it["estado"] == filtro_est)
        ]
        for it in itens:
            print(f"{it['id']:22s} | {it['estado']:6s} | {it['bom_id']:6s} | {it['procedencia']:10s} | {it['nome']}")
        print(f"Total listado: {len(itens)} / {len(cat['itens'])}")
        return

    if cmd == "gerar":
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        salvar_paleta_gpl()
        cat = carregar_catalogo()
        by_id = {it["id"]: it for it in cat["itens"]}
        receitas = carregar_receitas()
        ids = args or list(receitas.keys())
        for item_id in ids:
            if item_id not in receitas:
                print(f"! Sem receita para {item_id}")
                continue
            img = receitas[item_id]()
            out_png = OUT_DIR / f"{item_id}.png"
            img.save(out_png)
            out_png.with_suffix(".json").write_text(json.dumps(paprika_json_meta(item_id), indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
            rar = by_id.get(item_id, {}).get("raridade_padrao", "simples")
            gerar_miniatura_slot(out_png, rar, OUT_DIR / "miniaturas" / f"{item_id}.png")
            gerar_painel_revisao(item_id, out_png, OUT_DIR / f"painel_{item_id}.png", raridade=rar)
            print(f"gerado: {out_png.relative_to(ROOT)}")
        for cinfo in cat["categorias"]:
            its = [it for it in cat["itens"] if it["categoria"] == cinfo["id"]]
            if any(it["id"] in ids for it in its):
                gerar_prancha_categoria(cinfo["id"], its, OUT_DIR / f"prancha_{cinfo['id']}.png")
        gerar_prancha_inventario(cat, OUT_DIR / "prancha_inventario.png")
        if set(ids) <= {"espada_ferro", "machado_ferro", "cajado_carvalho", "elmo_ferro", "baioneta_3o_batalhao", "circuito_lamina", "pocao_vida", "cristal_corrente"}:
            gerar_prancha_resumo(ids, OUT_DIR / "prancha_piloto.png")
        return

    if cmd == "auditar":
        receitas = carregar_receitas()
        ids = args or list(receitas.keys())
        resultados = []
        for item_id in ids:
            png = OUT_DIR / f"{item_id}.png"
            if not png.exists():
                print(f"! {png} não encontrado")
                continue
            rep = auditar_png(png)
            resultados.append(rep)
            rev = rep.get("pixely_revisar") or {}
            chk = rep.get("pixely_checar") or {}
            confirmados = [d for d in rev.get("defeitos", []) if d.get("estado") == "confirmada"] if isinstance(rev, dict) else []
            passa_chk = all(chk.get("passa", {}).values()) if isinstance(chk, dict) and chk.get("passa") else False
            isol = chk.get("isolados_frac", 0.0) * 100 if isinstance(chk, dict) else 0.0
            furos = chk.get("buracos", 0) if isinstance(chk, dict) else 0
            cantos_l = chk.get("cantos_l", 0) if isinstance(chk, dict) else 0
            print(
                f"{item_id:22s} | {rep['tamanho']} | ocup={rep['ocupacao_pct']:4.1f}% | "
                f"cores={rep['cores_unicas']:2d} | fora={len(rep['fora_paleta'])} | "
                f"furos={furos} L={cantos_l} isol={isol:4.1f}% | checar={'OK' if passa_chk else 'FAIL'} | confirmados={len(confirmados)}"
            )
            if confirmados:
                for d in confirmados:
                    print(f"    ! confirmado: {d}")
            if isinstance(chk, dict) and chk.get("erros"):
                print(f"    ! checar erros: {chk['erros']}")
        (OUT_DIR / "auditoria_piloto.json").write_text(json.dumps(resultados, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        return

    if cmd == "paprika-init":
        import itens_piloto  # noqa: E402
        sync_paprika_init(list(itens_piloto.RECEITAS.keys()))
        return

    if cmd == "paprika-components":
        sync_paprika_components()
        return

    if cmd == "deploy":
        cat = carregar_catalogo()
        ASSETS_OLD.mkdir(parents=True, exist_ok=True)
        count = 0
        for it in cat["itens"]:
            src_png = OUT_DIR / f"{it['id']}.png"
            src_json = OUT_DIR / f"{it['id']}.json"
            if not src_png.exists():
                sys.exit(f"Falta PNG gerado: {src_png}")
            shutil.copy2(src_png, ASSETS_OLD / f"{it['id']}.png")
            if src_json.exists():
                shutil.copy2(src_json, ASSETS_OLD / f"{it['id']}.json")
            it["estado"] = "DEF"
            count += 1
        salvar_catalogo(cat)
        print(f"Deploy concluído: {count} ícones 40×40 (+ JSON) gravados em {ASSETS_OLD.relative_to(ROOT)}")
        return

    if cmd == "paprika-pull":
        deploy = "--deploy" in args
        ids = [a for a in args if not a.startswith("--")]
        sync_paprika_pull(ids or None, deploy=deploy)
        return

    sys.exit(f"Comando desconhecido: {cmd}")


if __name__ == "__main__":
    main(sys.argv[1:])
