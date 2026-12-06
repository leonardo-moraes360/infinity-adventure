#!/usr/bin/env python3
"""Renderizador de validação híbrida (3D Low-Poly + Peças 2.5D @ 35° · 72 ppu · Síntese 5).

Usa as 10 texturas triplanar reais (`144×144 @ 72 ppu` + `_n.png`) aplicadas a geometria
3D low-poly em projeção frontal inclinada a 35° (`Iso.CAMERA_PITCH_DEG = 35`), compõe os
11 props 2.5D reais (`72 ppu`) em profundidade correta e coloca o Vagante (`88×128 @ 72 ppu`)
na frente de cada prédio para validar proporção, silhueta e coesão 3D↔2.5D.

Saída: `docs/arte/arquitetura/via_a/montagens/*.png` + `prancha_via_a_hibrida.png`.
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
VIA_A = ROOT / "docs" / "arte" / "arquitetura" / "via_a"
TEX_DIR = VIA_A / "texturas"
PROP_DIR = VIA_A / "props"
OUT_DIR = VIA_A / "montagens"
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"

PPU = 72.0
PITCH = math.radians(35.0)
COS_P = math.cos(PITCH)
SIN_P = math.sin(PITCH)

# Sol do jogo: alto-esquerda, quente + ambiente frio nas sombras
_LN = math.sqrt(0.55**2 + 0.72**2 + 0.42**2)
SUN = (-0.55 / _LN, 0.72 / _LN, 0.42 / _LN)


class TexSampler:
    def __init__(self, name: str) -> None:
        im = Image.open(TEX_DIR / f"{name}.png").convert("RGB")
        nrm = Image.open(TEX_DIR / f"{name}_n.png").convert("RGB")
        self.w, self.h = im.size
        self.px = im.load()
        self.npx = nrm.load()

    def sample(self, u: float, v: float) -> tuple[tuple[int, int, int], tuple[float, float, float]]:
        ix = int(math.floor(u * PPU)) % self.w
        iy = int(math.floor(v * PPU)) % self.h
        r, g, b = self.px[ix, iy]
        nr, ng, nb = self.npx[ix, iy]
        nx = (nr / 255.0) * 2.0 - 1.0
        ny = (ng / 255.0) * 2.0 - 1.0
        nz = (nb / 255.0) * 2.0 - 1.0
        return (r, g, b), (nx, ny, nz)


_TEX_CACHE: dict[str, TexSampler] = {}


def get_tex(name: str) -> TexSampler:
    if name not in _TEX_CACHE:
        _TEX_CACHE[name] = TexSampler(name)
    return _TEX_CACHE[name]


class Scene35:
    """Mini rasterizador 3D ortográfico a 35° (padrão câmera Iso.gd) + compositor 2.5D."""

    def __init__(self, w: int, h: int, ox: float, oy: float, bg: tuple[int, int, int] = (34, 29, 26)) -> None:
        self.w = w
        self.h = h
        self.ox = ox
        self.oy = oy
        n = w * h
        self.rgb = [bg] * n
        self.zbuf = [-1e9] * n
        self.lights: list[tuple[float, float, float, float, tuple[float, float, float]]] = []

    def add_light(self, x: float, y: float, z: float, radius: float, color: tuple[float, float, float]) -> None:
        self.lights.append((x, y, z, radius, color))

    def proj(self, x: float, y: float, z: float) -> tuple[float, float, float]:
        sx = self.ox + x * PPU
        sy = self.oy - y * PPU * COS_P + z * PPU * SIN_P
        depth = z * COS_P + y * SIN_P
        return sx, sy, depth

    def tri(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        p2: tuple[float, float, float],
        tex_name: str,
        uv_mode: str = "front",
        tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
        shade_bias: float = 0.0,
    ) -> None:
        # Normal da face
        ux, uy, uz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        vx, vy, vz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
        fnx = uy * vz - uz * vy
        fny = uz * vx - ux * vz
        fnz = ux * vy - uy * vx
        fl = math.sqrt(fnx * fnx + fny * fny + fnz * fnz) + 1e-8
        fnx, fny, fnz = fnx / fl, fny / fl, fnz / fl
        # Backface cull (câmera olha de (0, sin35, cos35))
        if fny * SIN_P + fnz * COS_P <= -0.02:
            return

        s0 = self.proj(*p0)
        s1 = self.proj(*p1)
        s2 = self.proj(*p2)
        min_x = max(0, int(math.floor(min(s0[0], s1[0], s2[0]))))
        max_x = min(self.w - 1, int(math.ceil(max(s0[0], s1[0], s2[0]))))
        min_y = max(0, int(math.floor(min(s0[1], s1[1], s2[1]))))
        max_y = min(self.h - 1, int(math.ceil(max(s0[1], s1[1], s2[1]))))
        denom = (s1[1] - s2[1]) * (s0[0] - s2[0]) + (s2[0] - s1[0]) * (s0[1] - s2[1])
        if abs(denom) < 1e-6:
            return
        inv_d = 1.0 / denom
        tex = get_tex(tex_name)
        tr, tg, tb = tint

        for py in range(min_y, max_y + 1):
            fy = py + 0.5
            for px in range(min_x, max_x + 1):
                fx = px + 0.5
                w0 = ((s1[1] - s2[1]) * (fx - s2[0]) + (s2[0] - s1[0]) * (fy - s2[1])) * inv_d
                w1 = ((s2[1] - s0[1]) * (fx - s2[0]) + (s0[0] - s2[0]) * (fy - s2[1])) * inv_d
                w2 = 1.0 - w0 - w1
                if w0 < -1e-4 or w1 < -1e-4 or w2 < -1e-4:
                    continue
                depth = w0 * s0[2] + w1 * s1[2] + w2 * s2[2]
                k = py * self.w + px
                if depth <= self.zbuf[k]:
                    continue
                wx = w0 * p0[0] + w1 * p1[0] + w2 * p2[0]
                wy = w0 * p0[1] + w1 * p1[1] + w2 * p2[1]
                wz = w0 * p0[2] + w1 * p1[2] + w2 * p2[2]

                if uv_mode == "top":
                    u, v = wx, wz
                elif uv_mode == "side":
                    u, v = wz, -wy
                elif uv_mode == "roof_x":
                    u, v = wx, wz * 1.15 - wy * 0.55
                elif uv_mode == "roof_z":
                    u, v = wz, wx * 1.15 - wy * 0.55
                else:
                    u, v = wx, -wy

                (cr, cg, cb), (tnx, tny, _tnz) = tex.sample(u, v)
                # Perturbação sutil da normal da face pela normal map OpenGL
                if uv_mode == "top":
                    nx, ny, nz = fnx + tnx * 0.35, fny, fnz - tny * 0.35
                elif uv_mode == "side":
                    nx, ny, nz = fnx, fny + tny * 0.35, fnz + tnx * 0.35
                else:
                    nx, ny, nz = fnx + tnx * 0.35, fny + tny * 0.35, fnz
                nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
                ndotl = max(0.0, (nx * SUN[0] + ny * SUN[1] + nz * SUN[2]) / nl)

                # Luz quente do sol + ambiente frio azulado na sombra (identidade Síntese 5)
                ao_ground = 0.80 + 0.20 * min(1.0, max(0.0, wy / 0.32))
                lr = (0.34 + ndotl * 0.78 + shade_bias) * ao_ground * tr
                lg = (0.35 + ndotl * 0.73 + shade_bias) * ao_ground * tg
                lb = (0.40 + ndotl * 0.64 + shade_bias) * ao_ground * tb

                # Luzes pontuais quentes/ciano (forja, lanterna, cristal da Corrente)
                for lx, ly, lz, rad, (lcr, lcg, lcb) in self.lights:
                    dist = math.sqrt((wx - lx) ** 2 + (wy - ly) ** 2 + (wz - lz) ** 2)
                    if dist < rad:
                        att = (1.0 - dist / rad) ** 1.8
                        lr += lcr * att
                        lg += lcg * att
                        lb += lcb * att

                self.rgb[k] = (
                    int(max(0, min(255, cr * lr))),
                    int(max(0, min(255, cg * lg))),
                    int(max(0, min(255, cb * lb))),
                )
                self.zbuf[k] = depth

    def quad(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        p2: tuple[float, float, float],
        p3: tuple[float, float, float],
        tex_name: str,
        uv_mode: str = "front",
        tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
        shade_bias: float = 0.0,
    ) -> None:
        self.tri(p0, p1, p2, tex_name, uv_mode, tint, shade_bias)
        self.tri(p0, p2, p3, tex_name, uv_mode, tint, shade_bias)

    def box(
        self,
        x0: float,
        y0: float,
        z0: float,
        x1: float,
        y1: float,
        z1: float,
        tex_front: str,
        tex_top: str | None = None,
        tex_side: str | None = None,
        tint: tuple[float, float, float] = (1.0, 1.0, 1.0),
    ) -> None:
        tt = tex_top or tex_front
        ts = tex_side or tex_front
        # Frente (+Z)
        self.quad((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), tex_front, "front", tint)
        # Topo (+Y)
        self.quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), tt, "top", tint)
        # Esquerda (-X) & Direita (+X)
        self.quad((x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), ts, "side", tint)
        self.quad((x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), ts, "side", tint)

    def gable_roof_x(
        self,
        x0: float,
        x1: float,
        y_eave: float,
        y_ridge: float,
        z0: float,
        z1: float,
        tex_roof: str,
        tex_gable: str = "reboco_s5",
        overhang: float = 0.14,
    ) -> None:
        """Telhado de 2 águas com cumeeira ao longo de X (água da frente vira p/ câmera!)."""
        zm = (z0 + z1) * 0.5
        # Água frontal (+Z)
        self.quad(
            (x0 - overhang, y_eave - 0.08, z1 + overhang),
            (x1 + overhang, y_eave - 0.08, z1 + overhang),
            (x1 + overhang, y_ridge, zm),
            (x0 - overhang, y_ridge, zm),
            tex_roof,
            "roof_x",
        )
        # Água traseira (-Z)
        self.quad(
            (x1 + overhang, y_eave - 0.08, z0 - overhang),
            (x0 - overhang, y_eave - 0.08, z0 - overhang),
            (x0 - overhang, y_ridge, zm),
            (x1 + overhang, y_ridge, zm),
            tex_roof,
            "roof_x",
        )
        # Viga de cumeeira
        self.box(x0 - overhang, y_ridge - 0.04, zm - 0.06, x1 + overhang, y_ridge + 0.07, zm + 0.06, "madeira_s5")
        # Empenas laterais
        self.tri((x0, y_eave, z0), (x0, y_eave, z1), (x0, y_ridge, zm), tex_gable, "side")
        self.tri((x1, y_eave, z1), (x1, y_eave, z0), (x1, y_ridge, zm), tex_gable, "side")

    def shed_roof(
        self,
        x0: float,
        x1: float,
        y_front: float,
        y_back: float,
        z0: float,
        z1: float,
        tex_roof: str,
        overhang: float = 0.12,
    ) -> None:
        """Telhado de 1 água inclinado para a frente (alpendre / serraria / anexo)."""
        self.quad(
            (x0 - overhang, y_front, z1 + overhang),
            (x1 + overhang, y_front, z1 + overhang),
            (x1 + overhang, y_back, z0 - overhang),
            (x0 - overhang, y_back, z0 - overhang),
            tex_roof,
            "roof_x",
        )
        # Testeira de madeira na beirada frontal
        self.box(x0 - overhang, y_front - 0.08, z1 + overhang - 0.04, x1 + overhang, y_front + 0.02, z1 + overhang + 0.04, "madeira_s5")

    def ground_pad(self, x0: float, z0: float, x1: float, z1: float, tex: str = "pedra_lavrada", tint: tuple[float, float, float] = (0.76, 0.74, 0.70)) -> None:
        self.quad((x0, 0.0, z1), (x1, 0.0, z1), (x1, 0.0, z0), (x0, 0.0, z0), tex, "top", tint, shade_bias=-0.05)

    def ground_shadow(self, cx: float, cz: float, rx: float, rz: float, strength: float = 0.45) -> None:
        """Sombra de contato elíptica suave no chão (y=0)."""
        sx, sy, depth = self.proj(cx, 0.01, cz)
        prx = int(math.ceil(rx * PPU))
        pry = int(math.ceil(rz * PPU * SIN_P))
        for dy in range(-pry, pry + 1):
            py = int(round(sy + dy))
            if py < 0 or py >= self.h:
                continue
            for dx in range(-prx, prx + 1):
                px = int(round(sx + dx))
                if px < 0 or px >= self.w:
                    continue
                r2 = (dx / max(1.0, float(prx))) ** 2 + (dy / max(1.0, float(pry))) ** 2
                if r2 <= 1.0:
                    k = py * self.w + px
                    if depth >= self.zbuf[k] - 0.06:
                        f = 1.0 - strength * (1.0 - r2 * 0.65)
                        r, g, b = self.rgb[k]
                        self.rgb[k] = (int(r * f), int(g * f), int(b * f))

    def sprite_25d(
        self,
        png_path: Path,
        wx: float,
        wy: float,
        wz: float,
        pivot: tuple[int, int],
        crop: tuple[int, int, int, int] | None = None,
        shadow_rx: float = 0.45,
    ) -> None:
        """Compõe um sprite 2.5D (72 ppu) com teste de profundidade real no Z-buffer!"""
        if shadow_rx > 0:
            self.ground_shadow(wx, wz, shadow_rx, shadow_rx * 0.7, 0.42)
        im = Image.open(png_path).convert("RGBA")
        if crop:
            im = im.crop(crop)
        px_im = im.load()
        sx, sy, depth = self.proj(wx, wy, wz)
        x_start = int(round(sx - pivot[0]))
        y_start = int(round(sy - pivot[1]))
        # Profundidade ligeiramente adiantada na base para não entrar em Z-fighting com paredes atrás
        for j in range(im.height):
            py = y_start + j
            if py < 0 or py >= self.h:
                continue
            # A altura em tela sobe em Y no mundo -> profundidade aumenta levemente ao subir
            p_depth = depth + ((pivot[1] - j) / PPU) * SIN_P * 0.35 + 0.04
            for i in range(im.width):
                px = x_start + i
                if px < 0 or px >= self.w:
                    continue
                r, g, b, a = px_im[i, j]
                if a < 128:
                    continue
                k = py * self.w + px
                if p_depth >= self.zbuf[k]:
                    self.rgb[k] = (r, g, b)
                    self.zbuf[k] = p_depth

    def to_image(self) -> Image.Image:
        im = Image.new("RGBA", (self.w, self.h))
        im.putdata([(r, g, b, 255) for r, g, b in self.rgb])
        return im


VAGANTE_PATH = ROOT / "assets" / "art" / "personagens" / "corpo" / "vagante_m.png"


def add_vagante(sc: Scene35, wx: float, wz: float) -> None:
    sc.sprite_25d(VAGANTE_PATH, wx, 0.0, wz, (44, 119), crop=(0, 0, 88, 128), shadow_rx=0.34)


def render_forja() -> Image.Image:
    sc = Scene35(420, 340, 210, 248)
    sc.add_light(-0.65, 0.65, 0.65, 2.2, (0.95, 0.42, 0.12))  # brilho quente da fornalha
    sc.ground_pad(-2.3, -1.6, 2.3, 1.6, "pedra_seca", (0.72, 0.70, 0.66))
    # Corpo principal da forja (3×2 atrás) + plinto de pedra seca
    sc.box(-1.55, 0.0, -1.35, 1.55, 0.35, 0.10, "pedra_seca")
    sc.box(-1.50, 0.35, -1.30, 1.50, 1.75, 0.05, "reboco_s5", "madeira_s5", "reboco_s5")
    # Enxaimel vertical na parede da oficina
    for px in (-1.50, -0.50, 0.50, 1.42):
        sc.box(px, 0.35, 0.02, px + 0.10, 1.75, 0.10, "madeira_s5")
    sc.box(-1.52, 1.66, 0.02, 1.52, 1.78, 0.10, "madeira_s5")
    # Chaminé alta de marco (≥ 3,2u!) com topo em chapa de ferro rebitada
    sc.box(-1.30, 0.0, -1.15, -0.58, 3.10, -0.45, "pedra_seca")
    sc.box(-1.36, 2.95, -1.21, -0.52, 3.22, -0.39, "chapa_ferro")
    # Telhado de 2 águas + remendo de chapa de ferro rebitada (máx 1 na vila!)
    sc.gable_roof_x(-1.55, 1.55, 1.78, 2.62, -1.35, 0.15, "telha_s5")
    sc.quad((0.35, 1.98, 0.14), (1.28, 1.98, 0.14), (1.28, 2.48, -0.40), (0.35, 2.48, -0.40), "chapa_ferro", "roof_x")
    # Alpendre frontal aberto (pilares altos de carvalho + telhado 1 água)
    for px in (-1.45, 1.35):
        sc.box(px, 0.0, 0.95, px + 0.14, 1.66, 1.09, "madeira_s5")
    sc.box(-1.46, 1.62, 0.94, 1.50, 1.74, 1.10, "madeira_s5")
    sc.shed_roof(-1.52, 1.52, 1.72, 2.08, 0.08, 1.12, "telha_s5")
    # Props 2.5D reais sob o alpendre!
    sc.sprite_25d(PROP_DIR / "forja_fornalha.png", -0.62, 0.0, 0.62, (48, 105), shadow_rx=0.58)
    sc.sprite_25d(PROP_DIR / "forja_bigorna.png", 0.65, 0.0, 0.80, (42, 65), shadow_rx=0.46)
    add_vagante(sc, 1.72, 1.36)
    return sc.to_image()


def render_oficina() -> Image.Image:
    sc = Scene35(420, 340, 210, 248)
    sc.add_light(0.82, 0.78, 0.78, 2.1, (0.20, 0.85, 0.82))  # brilho ciano da Corrente!
    sc.ground_pad(-2.3, -1.5, 2.3, 1.5, "pedra_lavrada", (0.72, 0.72, 0.72))
    # Corpo principal (reboco + madeira, 2×2 à esquerda)
    sc.box(-1.70, 0.0, -1.10, 0.35, 0.32, 0.35, "pedra_seca")
    sc.box(-1.65, 0.32, -1.05, 0.30, 1.65, 0.30, "reboco_s5")
    for px in (-1.65, -0.70, 0.22):
        sc.box(px, 0.32, 0.26, px + 0.10, 1.65, 0.34, "madeira_s5")
    # Porta reforçada com chapa
    sc.box(-1.18, 0.32, 0.28, -0.58, 1.24, 0.36, "madeira_s5")
    sc.box(-1.18, 0.32, 0.34, -0.58, 0.62, 0.38, "chapa_ferro")
    sc.gable_roof_x(-1.70, 0.35, 1.68, 2.45, -1.10, 0.35, "ardosia_s5")
    # Módulo anexo industrial verde-pinho (Síntese 5) à direita
    sc.box(0.32, 0.0, -0.95, 1.65, 1.56, 0.25, "metal_pinho", "chapa_ferro", "metal_pinho")
    sc.shed_roof(0.30, 1.68, 1.58, 1.88, -0.98, 0.28, "chapa_ferro")
    # Prop 2.5D focal: Máquina da Corrente acoplada à frente do anexo!
    sc.sprite_25d(PROP_DIR / "oficina_maquina_corrente.png", 0.88, 0.0, 0.78, (58, 121), shadow_rx=0.66)
    add_vagante(sc, -0.32, 1.12)
    return sc.to_image()


def render_estufa() -> Image.Image:
    sc = Scene35(420, 340, 210, 248)
    sc.ground_pad(-2.3, -1.5, 2.3, 1.5, "pedra_seca", (0.70, 0.72, 0.65))
    # Mureta baixa de pedra seca + estrutura envidraçada da estufa (3×2)
    sc.box(-1.55, 0.0, -1.10, 1.55, 0.58, 0.35, "pedra_seca")
    sc.box(-1.50, 0.58, -1.05, 1.50, 1.62, 0.30, "vidro_estufa", "vidro_estufa", "vidro_estufa")
    # Pilares de madeira nos cantos e centro
    for px in (-1.53, -0.52, 0.44, 1.43):
        sc.box(px, 0.55, 0.25, px + 0.10, 1.65, 0.35, "madeira_s5")
    # Telhado de vidro com remendo grande de lona sobre o lado direito (CON-08!)
    sc.gable_roof_x(-1.55, 1.55, 1.64, 2.38, -1.10, 0.35, "vidro_estufa", "vidro_estufa")
    sc.quad((0.18, 1.64, 0.46), (1.62, 1.64, 0.46), (1.62, 2.38, -0.37), (0.18, 2.38, -0.37), "lona_s5", "roof_x")
    # Bancada de ervas 2.5D à frente da estufa
    sc.sprite_25d(PROP_DIR / "estufa_bancada_ervas.png", -0.55, 0.0, 0.88, (50, 73), shadow_rx=0.58)
    add_vagante(sc, 0.92, 1.08)
    return sc.to_image()


def render_serraria() -> Image.Image:
    sc = Scene35(420, 340, 210, 248)
    sc.ground_pad(-2.4, -1.5, 2.4, 1.5, "pedra_seca", (0.74, 0.70, 0.62))
    # Estrado raso de tábuas da serraria (4×3 aberto!)
    sc.ground_pad(-1.85, -1.15, 1.85, 0.95, "madeira_s5", (0.86, 0.82, 0.76))
    # Parede de fundo em madeira
    sc.box(-1.80, 0.0, -1.12, 1.80, 1.85, -0.95, "madeira_s5")
    # Pilares de sustentação abertos na frente
    for px in (-1.80, 1.68):
        sc.box(px, 0.0, 0.78, px + 0.14, 1.80, 0.92, "madeira_s5")
    sc.box(-1.82, 1.76, 0.76, 1.84, 1.88, 0.94, "madeira_s5")
    # Telhado amplo de telha + chapa remendada
    sc.shed_roof(-1.88, 1.88, 1.86, 2.42, -1.18, 0.98, "telha_s5")
    sc.quad((-1.65, 1.94, 0.75), (-0.45, 1.94, 0.75), (-0.45, 2.38, -0.85), (-1.65, 2.38, -0.85), "chapa_ferro", "roof_x")
    # Props 2.5D: serra com tora à esquerda + guarda-volumes à direita (100% visíveis sob o telheiro!)
    sc.sprite_25d(PROP_DIR / "serraria_serra_toras.png", -0.68, 0.0, 0.42, (60, 81), shadow_rx=0.68)
    sc.sprite_25d(PROP_DIR / "serraria_guarda_volumes.png", 1.05, 0.0, 0.36, (38, 77), shadow_rx=0.45)
    add_vagante(sc, 0.32, 1.30)
    return sc.to_image()


def render_quadro() -> Image.Image:
    sc = Scene35(320, 340, 160, 248)
    sc.add_light(-0.60, 0.95, 0.15, 1.6, (0.85, 0.52, 0.16))
    sc.ground_pad(-1.8, -1.4, 1.8, 1.4, "pedra_lavrada", (0.76, 0.74, 0.70))
    sc.box(-0.78, 0.0, -0.45, 0.78, 0.10, 0.45, "pedra_lavrada")
    sc.sprite_25d(PROP_DIR / "quadro_avisos.png", -0.15, 0.10, 0.05, (46, 113), shadow_rx=0.52)
    add_vagante(sc, 0.95, 0.55)
    return sc.to_image()


def render_poco() -> Image.Image:
    sc = Scene35(320, 340, 160, 248)
    sc.add_light(0.0, 0.42, 0.55, 1.1, (0.14, 0.52, 0.55))  # brilho fraco da runa morta
    sc.ground_pad(-1.8, -1.4, 1.8, 1.4, "pedra_lavrada", (0.76, 0.74, 0.70))
    sc.box(-0.92, 0.0, -0.68, 0.92, 0.12, 0.68, "pedra_lavrada")
    sc.sprite_25d(PROP_DIR / "poco_praca.png", -0.20, 0.12, 0.05, (54, 132), shadow_rx=0.62)
    add_vagante(sc, 0.98, 0.62)
    return sc.to_image()


def render_portao() -> Image.Image:
    sc = Scene35(480, 340, 232, 248)
    sc.add_light(-1.95, 1.25, 0.65, 1.8, (0.85, 0.50, 0.15))
    sc.ground_pad(-2.9, -1.5, 2.9, 1.5, "pedra_lavrada", (0.72, 0.70, 0.66))
    # Paliçada de troncos à esquerda
    for px in (-2.70, -2.42, -2.14, -1.86):
        sc.box(px, 0.0, -0.35, px + 0.24, 1.85, -0.05, "madeira_s5")
    # Arco do Portão Leste (pedra lavrada imperial, 3×1) + capitel + runa ciano morta
    sc.box(-1.55, 0.0, -0.45, -0.95, 2.25, 0.15, "pedra_lavrada")
    sc.box(0.55, 0.0, -0.45, 1.15, 2.25, 0.15, "pedra_lavrada")
    sc.box(-1.62, 2.15, -0.50, 1.22, 2.65, 0.22, "pedra_lavrada")
    sc.box(-1.68, 2.65, -0.54, 1.28, 2.78, 0.26, "ardosia_s5")  # cornija imperial
    # Pedra-chave com brilho ciano bem apagado (runa do portão que "pede Graça")
    sc.add_light(-0.20, 2.40, 0.28, 0.65, (0.12, 0.55, 0.58))
    sc.box(-0.36, 2.22, 0.20, -0.04, 2.58, 0.26, "pedra_lavrada")
    # Folhas abertas do portão (ferro rebitado + madeira)
    sc.box(-0.95, 0.0, -0.30, -0.62, 2.08, -0.18, "madeira_s5")
    sc.box(-0.95, 0.10, -0.17, -0.62, 0.65, -0.14, "chapa_ferro")
    sc.box(0.22, 0.0, -0.30, 0.55, 2.08, -0.18, "madeira_s5")
    sc.box(0.22, 0.10, -0.17, 0.55, 0.65, -0.14, "chapa_ferro")
    # Guarita Militar (2×2 à direita: pedra + chapa rebitada + ardósia)
    sc.box(1.18, 0.0, -0.75, 2.68, 0.85, 0.45, "chapa_ferro")
    sc.box(1.22, 0.85, -0.70, 2.64, 1.78, 0.40, "pedra_seca")
    sc.gable_roof_x(1.16, 2.70, 1.80, 2.48, -0.78, 0.48, "ardosia_s5")
    # Props 2.5D: Sino à esquerda, Manivela no pilar, Sacos de areia na guarita!
    sc.sprite_25d(PROP_DIR / "portao_sino.png", -2.05, 0.0, 0.55, (34, 125), shadow_rx=0.36)
    sc.sprite_25d(PROP_DIR / "portao_manivela.png", 0.86, 0.0, 0.62, (36, 93), shadow_rx=0.40)
    sc.sprite_25d(PROP_DIR / "guarita_sacos_areia.png", 1.98, 0.0, 0.85, (46, 53), shadow_rx=0.56)
    add_vagante(sc, -0.22, 0.85)
    return sc.to_image()


BUILDERS = [
    ("01_forja_bruno", "Forja do Bruno (CON-05 · 3×3)", render_forja),
    ("02_oficina_circuitos", "Oficina de Circuitos (CON-06 + PRO-12 · 3×2)", render_oficina),
    ("03_estufa_ervas", "Estufa de Ervas (CON-08 · 3×2)", render_estufa),
    ("04_serraria", "Serraria / Carpinteiro (CON-09 · 4×3)", render_serraria),
    ("05_quadro_avisos", "Quadro de Avisos (PRO-15 · 1×1)", render_quadro),
    ("06_poco_praca", "Poço da Praça (CON-12 · 1×1)", render_poco),
    ("07_portao_leste", "Portão Leste, Paliçada, Guarita & Sino (CON-04 + PRO-16)", render_portao),
]


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    imgs: dict[str, Image.Image] = {}
    for key, _title, fn in BUILDERS:
        im = fn()
        im.save(OUT_DIR / f"{key}.png")
        imgs[key] = im
        print(f"OK montagens/{key}.png ({im.width}×{im.height})")

    # Prancha consolidada (2 linhas: 4 estações em cima, 3 marcos embaixo)
    gap = 16
    row1_w = 420 * 4 + gap * 3
    row2_w = 320 + 320 + 480 + gap * 2
    pw = max(row1_w, row2_w) + 32
    ph = 340 * 2 + gap + 32
    board = Image.new("RGBA", (pw, ph), (26, 22, 20, 255))
    x = 16
    for k in ("01_forja_bruno", "02_oficina_circuitos", "03_estufa_ervas", "04_serraria"):
        board.paste(imgs[k], (x, 16))
        x += imgs[k].width + gap
    x = (pw - row2_w) // 2
    for k in ("05_quadro_avisos", "06_poco_praca", "07_portao_leste"):
        board.paste(imgs[k], (x, 16 + 340 + gap))
        x += imgs[k].width + gap
    board.save(VIA_A / "prancha_via_a_hibrida.png")
    print(f"OK prancha_via_a_hibrida.png ({board.width}×{board.height})")


if __name__ == "__main__":
    main()
