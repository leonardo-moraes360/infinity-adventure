#!/usr/bin/env python3
"""Pipeline Síntese 5 (72 ppu) — Seção 4 do Cenário (Relevo 2.5D: `paredao` e `beirada`).

Converte as texturas pintadas pelo `image-generator` em materiais triplanares `144×144` px
(2×2 m @ 72 ppu — mesma especificação dos materiais da Arquitetura PR #197) matematicamente
sem emenda via **Image Quilting por Corte de Mínimo Erro (Programação Dinâmica)**:

  1) Recorte de margem (e topo de 14% em `paredao` para remover lábio superior do gerador)
  2) Downscale core-median para grade 164×164 quantizada na `paleta_itens.gpl` (0 fora)
  3) Costura toroidal sem emenda (DP min-error seam cut em X e Y, OV=20) -> 144×144
  4) Limpeza toroidal de pixels órfãos 1-px
  5) Normal map volumétrico OpenGL (`_n.png`, +X dir, +Y cima, +Z câmera)
  6) Prancha de validação e diorama 2.5D (`docs/arte/cenario/sec4/prancha_sec4_relevo_25d.png`)
     mostrando mosaico 2×2 sem emenda, `_n.png`, talude `beirada` -> `paredao` -> chão Seção 3
     com sombra de projeção da beirada + sombra 2.5D de pé de paredão + Mestre de Classes (72 ppu).
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

from cenario_sec3_img2tile import (
    PALETTE_GPL,
    build_normal_map,
    cleanup_orphans_toroidal,
    load_palette,
    make_toroidal_tile,
    snap_factory,
)

ROOT = Path(__file__).resolve().parents[2]
CENARIO_DIR = ROOT / "assets" / "art" / "cenario"
TILES_DIR = ROOT / "assets" / "art" / "tiles"
PREVIEW_DIR = ROOT / "docs" / "arte" / "cenario" / "sec4"

ARTIFACTS_DIR = Path("/home/leonardo/.gemini/antigravity/brain/4334fecb-6a42-4e1c-a9d7-257059462542")
RAW_SPECS = {
    "paredao": {
        "src": ARTIFACTS_DIR / "paredao_cliff_wall_texture_v3_1796560963701.jpg",
        "crop_frac": (0.02, 0.22, 0.98, 0.96),  # topo e base no mesmo estrato escuro -> wrap vertical invisível
        "normal_strength": 4.4,
    },
    "beirada": {
        "src": ARTIFACTS_DIR / "beirada_turf_lip_texture_v2_1796560942154.jpg",
        "crop_frac": (0.02, 0.02, 0.98, 0.98),
        "normal_strength": 4.0,
    },
}

N = 144      # 144×144 px = 2×2 m @ 72 ppu (triplanar Arquitetura/Cenário)
OV = 20      # sobreposição do corte DP de mínimo erro (px)


def downsample_cropped_median(
    im: Image.Image,
    target_w: int,
    target_h: int,
    crop_frac: tuple[float, float, float, float],
    snap,
) -> list[list[tuple[int, int, int]]]:
    rgb = im.convert("RGB")
    sw, sh = rgb.size
    l, t, r, b = crop_frac
    rgb = rgb.crop((int(sw * l), int(sh * t), int(sw * r), int(sh * b)))
    sw, sh = rgb.size
    spx = rgb.load()
    cw = sw / float(target_w)
    ch = sh / float(target_h)
    grid: list[list[tuple[int, int, int]]] = [[(0, 0, 0)] * target_w for _ in range(target_h)]
    for y in range(target_h):
        y0 = max(0, int(y * ch + ch * 0.20))
        y1 = min(sh, max(y0 + 1, int((y + 1) * ch - ch * 0.20)))
        for x in range(target_w):
            x0 = max(0, int(x * cw + cw * 0.20))
            x1 = min(sw, max(x0 + 1, int((x + 1) * cw - cw * 0.20)))
            rs, gs, bs = [], [], []
            for sy in range(y0, y1):
                for sx in range(x0, x1):
                    rr, gg, bb = spx[sx, sy]
                    rs.append(rr)
                    gs.append(gg)
                    bs.append(bb)
            rs.sort()
            gs.sort()
            bs.sort()
            m = len(rs) // 2
            grid[y][x] = snap((rs[m], gs[m], bs[m]))
    return grid


def grid_to_image(grid: list[list[tuple[int, int, int]]], pal_set: set[tuple[int, int, int]]) -> Image.Image:
    h, w = len(grid), len(grid[0])
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            assert c in pal_set, f"Cor fora da paleta: {c}"
            px[x, y] = (c[0], c[1], c[2], 255)
    return im


def tile_surface(src: Image.Image, w: int, h: int, ox: int = 0, oy: int = 0) -> Image.Image:
    out = Image.new("RGBA", (w, h))
    sw, sh = src.size
    for y in range(-sh, h + sh, sh):
        for x in range(-sw, w + sw, sw):
            out.paste(src, (x + (ox % sw), y + (oy % sh)))
    return out


def shade_rgb(col: tuple[int, int, int, int], mul: tuple[float, float, float]) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(round(col[0] * mul[0])))),
        max(0, min(255, int(round(col[1] * mul[1])))),
        max(0, min(255, int(round(col[2] * mul[2])))),
        col[3],
    )


def build_diorama_25d(paredao_im: Image.Image, beirada_im: Image.Image) -> Image.Image:
    """Compõe um diorama 2.5D em 72 ppu autêntico mostrando platô -> beirada -> paredão -> chão."""
    dw, dh = 432, 340
    canvas = Image.new("RGBA", (dw, dh), (22, 24, 28, 255))

    grama = Image.open(TILES_DIR / "grama.png").convert("RGBA")
    grama2 = Image.open(TILES_DIR / "grama_2.png").convert("RGBA")
    trilha = Image.open(TILES_DIR / "trilha.png").convert("RGBA")
    agua = Image.open(TILES_DIR / "agua.png").convert("RGBA")
    margem = Image.open(TILES_DIR / "trans_margem_agua.png").convert("RGBA")

    # 1) Platô superior (y = 0..84): grama + grama_2
    top_h = 84
    for tx in range(0, dw, 72):
        tile = grama if (tx // 72) % 2 == 0 else grama2
        for ty in range(0, top_h, 72):
            canvas.paste(tile, (tx, ty))

    # 2) Paredão vertical (y = 84..214, altura = 130 px ≈ 1.8m @ 72 ppu)
    cliff_y0 = top_h
    cliff_h = 130
    cliff_strip = tile_surface(paredao_im, dw, cliff_h)
    cpx = cliff_strip.load()
    for y in range(cliff_h):
        # Sombra projetada da beirada no topo + AO de contato no pé do paredão
        for x in range(dw):
            wave_top = int(3.0 * math.sin(x * 0.14) + 2.0 * math.cos(x * 0.31))
            if y < 14 + wave_top:
                # Sombra fria sob o lábio da beirada
                t = max(0.0, (y) / max(1.0, 14.0 + wave_top))
                f = 0.56 + 0.44 * t
                cpx[x, y] = shade_rgb(cpx[x, y], (f * 0.94, f * 0.96, f * 1.06))
            elif y > cliff_h - 14:
                # Oclusão ambiental suave no encontro vertical-horizontal
                t = (cliff_h - y) / 14.0
                f = 0.72 + 0.28 * t
                cpx[x, y] = shade_rgb(cpx[x, y], (f * 0.96, f * 0.98, f * 1.04))
    canvas.paste(cliff_strip, (0, cliff_y0))

    # 3) Beirada saliente 3D coroando o paredão (y = top_h - 10 .. top_h + 10)
    lip_y0 = top_h - 11
    lip_h = 20
    lip_strip = tile_surface(beirada_im, dw, lip_h)
    lpx = lip_strip.load()
    out_px = canvas.load()
    for x in range(dw):
        # Contorno orgânico pixelado dos tufos pendendo sobre o paredão
        tuft_drop = int(round(3.0 * math.sin(x * 0.22) + 2.2 * math.cos(x * 0.47)))
        for y in range(lip_h):
            if y > lip_h - 5 + tuft_drop:
                continue
            col = lpx[x, y]
            if y < 3:
                # Catch-light alto-esquerda no lábio superior da grama
                col = shade_rgb(col, (1.14, 1.14, 1.08))
            elif y > lip_h - 8 + tuft_drop:
                # Sub-face escura da borda suspensa
                col = shade_rgb(col, (0.76, 0.78, 0.84))
            out_px[x, lip_y0 + y] = col

    # 4) Chão inferior (y = 214..340): grama -> trilha -> margem -> água com transições orgânicas 2.5D
    low_y0 = cliff_y0 + cliff_h
    low_h = dh - low_y0
    low_strip = Image.new("RGBA", (dw, low_h))
    g_surf = tile_surface(grama, dw, low_h)
    t_surf = tile_surface(trilha, dw, low_h)
    m_surf = tile_surface(margem, dw, low_h)
    a_surf = tile_surface(agua, dw, low_h)
    gpx, tpx, mpx, apx = g_surf.load(), t_surf.load(), m_surf.load(), a_surf.load()
    lwpx = low_strip.load()
    for y in range(low_h):
        for x in range(dw):
            w1 = int(round(5.0 * math.sin(y * 0.17) + 3.0 * math.cos(y * 0.39)))
            w2 = int(round(4.0 * math.sin(y * 0.14 + 1.2) + 2.5 * math.cos(y * 0.33)))
            if x < 126 + w1:
                col = gpx[x, y]
                if x > 118 + w1:
                    col = shade_rgb(col, (0.86, 0.86, 0.90))
            elif x < 292 + w2:
                col = tpx[x, y]
                if x < 136 + w1:
                    # sombra da grama sobre a trilha rebaixada
                    col = shade_rgb(col, (0.76, 0.76, 0.82))
            elif x < 332 + w2:
                col = mpx[x, y]
                if x > 324 + w2:
                    col = shade_rgb(col, (0.78, 0.80, 0.86))
            else:
                col = apx[x, y]
                dist_bank = x - (332 + w2)
                if dist_bank < 14:
                    # água rasa + espuma pixelada na margem
                    col = (
                        int(col[0] * 0.65 + 111 * 0.35),
                        int(col[1] * 0.65 + 138 * 0.35),
                        int(col[2] * 0.65 + 166 * 0.35),
                        255,
                    )
                    if 6 <= dist_bank <= 8 and ((x + y) % 3 != 0):
                        col = (168, 180, 188, 255)
            lwpx[x, y] = col

    # 5) Efeito 2.5D de sombra projetada no pé do paredão (_edge_code = 0.35 -> alcance ~28px)
    for y in range(low_h):
        for x in range(dw):
            wave = int(round(4.0 * math.sin(x * 0.12) + 2.5 * math.cos(x * 0.27)))
            shadow_reach = 28 + wave
            if y < shadow_reach:
                # Sombra de contato + sombra projetada do paredão (atenua brilhos + tom frio)
                if y < 10:
                    f = 0.60
                else:
                    f = 0.68
                r, g, b, a = lwpx[x, y]
                avg = (r + g + b) / 3.0
                r = int(round((r * 0.84 + avg * 0.16) * f))
                g = int(round((g * 0.84 + avg * 0.16) * f * 0.98))
                b = int(round((b * 0.84 + avg * 0.16) * f * 1.05))
                lwpx[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)), a)
    canvas.paste(low_strip, (0, low_y0))

    # 6) Mestre de Classes (72 ppu) de pé no caminho inferior para conferir escala e leitura!
    mestre_path = ROOT / "assets" / "art" / "personagens" / "mestre_de_classes.png"
    if mestre_path.exists():
        mestre = Image.open(mestre_path).convert("RGBA")
        # Pivot (44, 119) pousado na trilha inferior
        mx = 166
        foot_y = low_y0 + 102
        my = foot_y - 119
        sd = ImageDraw.Draw(canvas, "RGBA")
        sd.ellipse(
            [mx + 18, foot_y - 7, mx + mestre.width - 18, foot_y + 6],
            fill=(14, 18, 26, 130),
        )
        canvas.alpha_composite(mestre, (mx, my))

    return canvas


def build_preview_sheet(
    paredao_im: Image.Image,
    paredao_n: Image.Image,
    beirada_im: Image.Image,
    beirada_n: Image.Image,
) -> Path:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    # Prancha 1020×420 em fundo escuro neutro do Art Board
    pw, ph = 1020, 420
    sheet = Image.new("RGBA", (pw, ph), (20, 22, 26, 255))
    draw = ImageDraw.Draw(sheet)

    # Cabeçalho
    draw.text((20, 14), "SECAO 4 · RELEVO 2.5D (72 PPU · 144x144 TRIPLANAR + NORMAL OPENGL + SOMBRA PE DE PAREDAO)", fill=(235, 224, 198, 255))

    # Bloco A: paredao (mosaico 2x2 reduzido 50% -> 144x144 + albedo 1:1 144x144 + normal 144x144)
    # Melhor ainda: mosaico 2x2 1:1 cropado para 168x168 (mostra costura X e Y no centro!) + _n 144x144
    def paste_2x2_seam_crop(im: Image.Image, x: int, y: int, box: int = 156) -> None:
        m2 = tile_surface(im, N * 2, N * 2)
        # Centraliza na junção (N, N) onde os 4 tiles se encontram!
        cx0 = N - box // 2
        cy0 = N - box // 2
        crop = m2.crop((cx0, cy0, cx0 + box, cy0 + box))
        sheet.paste(crop, (x, y))
        draw.rectangle([x - 1, y - 1, x + box, y + box], outline=(78, 86, 98, 255))
        # Pequenas marcas externas apontando a linha de costura (sem desenhar sobre a arte)
        mid = box // 2
        draw.line([(x + mid, y - 5), (x + mid, y - 1)], fill=(47, 184, 180, 255))
        draw.line([(x - 5, y + mid), (x - 1, y + mid)], fill=(47, 184, 180, 255))

    # Linha 1: paredao
    draw.text((20, 40), "paredao.png · costura 2x2 (1:1)", fill=(180, 196, 210, 255))
    paste_2x2_seam_crop(paredao_im, 20, 58, 156)
    draw.text((196, 40), "paredao_n.png (OpenGL)", fill=(180, 196, 210, 255))
    sheet.paste(paredao_n, (196, 58))
    draw.rectangle([195, 57, 196 + N, 58 + N], outline=(78, 86, 98, 255))

    # Linha 2: beirada
    draw.text((20, 224), "beirada.png · costura 2x2 (1:1)", fill=(180, 196, 210, 255))
    paste_2x2_seam_crop(beirada_im, 20, 242, 156)
    draw.text((196, 224), "beirada_n.png (OpenGL)", fill=(180, 196, 210, 255))
    sheet.paste(beirada_n, (196, 242))
    draw.rectangle([195, 241, 196 + N, 242 + N], outline=(78, 86, 98, 255))

    # Bloco B: Diorama 2.5D ao lado direito (escala 1:1 72 ppu)
    draw.text((370, 40), "DIORAMA 2.5D (72 PPU): PLATO -> BEIRADA 3D -> PAREDAO -> SOMBRA DE PE + MESTRE", fill=(47, 184, 180, 255))
    diorama = build_diorama_25d(paredao_im, beirada_im)
    # Espaço amplo: cola 432×340 (e à direita da caixa, legenda técnica)
    dx, dy = 370, 58
    sheet.paste(diorama, (dx, dy))
    draw.rectangle([dx - 1, dy - 1, dx + diorama.width, dy + diorama.height], outline=(47, 184, 180, 255))

    # Legenda lateral
    lx = dx + diorama.width + 18
    notes = [
        ("MATERIAL", (47, 184, 180, 255)),
        ("paredao 144x144", (228, 224, 214, 255)),
        ("beirada 144x144", (228, 224, 214, 255)),
        ("72 ppu · 2x2 m", (164, 174, 188, 255)),
        ("", (0, 0, 0, 0)),
        ("EFEITO 2.5D", (47, 184, 180, 255)),
        ("1. Beirada 3D", (228, 224, 214, 255)),
        ("   projeta sombra", (164, 174, 188, 255)),
        ("   no paredao", (164, 174, 188, 255)),
        ("2. Normal OpenGL", (228, 224, 214, 255)),
        ("   estratos/tufos", (164, 174, 188, 255)),
        ("3. Pe do paredao", (228, 224, 214, 255)),
        ("   edge=0.35:", (164, 174, 188, 255)),
        ("   sombra NW +", (164, 174, 188, 255)),
        ("   AO 360 graus", (164, 174, 188, 255)),
        ("4. Escala real", (228, 224, 214, 255)),
        ("   Mestre 72 ppu", (164, 174, 188, 255)),
    ]
    cy = 64
    for txt, col in notes:
        if txt:
            draw.text((lx, cy), txt, fill=col)
        cy += 18

    out_path = PREVIEW_DIR / "prancha_sec4_relevo_25d.png"
    sheet.save(out_path)
    return out_path


def main() -> None:
    pal = load_palette()
    pal_set = set(pal)
    snap = snap_factory(pal, forbid_neon=True)
    CENARIO_DIR.mkdir(parents=True, exist_ok=True)

    outputs: dict[str, tuple[Image.Image, Image.Image]] = {}
    for name, spec in RAW_SPECS.items():
        src_path: Path = spec["src"]
        assert src_path.exists(), f"Imagem crua não encontrada: {src_path}"
        raw = Image.open(src_path)
        patch = downsample_cropped_median(raw, N + OV, N + OV, spec["crop_frac"], snap)
        grid = make_toroidal_tile(patch, n=N, ov=OV)
        cleanup_orphans_toroidal(grid)
        albedo = grid_to_image(grid, pal_set)
        normal = build_normal_map(grid, strength=spec["normal_strength"])
        albedo.save(CENARIO_DIR / f"{name}.png")
        normal.save(CENARIO_DIR / f"{name}_n.png")
        outputs[name] = (albedo, normal)
        print(f"OK {name}: {albedo.size} + {name}_n.png (strength={spec['normal_strength']})")

    prancha = build_preview_sheet(
        outputs["paredao"][0],
        outputs["paredao"][1],
        outputs["beirada"][0],
        outputs["beirada"][1],
    )
    print(f"OK prancha: {prancha}")


if __name__ == "__main__":
    main()
