"""Pipeline Síntese 5 para os retratos 96×96 dos NPCs (RET-01 e RET-03, ux §3.3 V15).

Especificação aprovada:
  - Formato: 96×96 px nativos (cabeça ~46 px, busto 3/4 voltado à direita, rumo ao texto).
  - Fundo: transparente (alfa binário 0/255) — encaixa direto na moldura de latão `UiKit.slot(true)`.
  - Paleta: quantização estrita na paleta mestre `docs/arte/itens_v2/paleta_itens.gpl` (Síntese 5).
  - Contorno seletivo: `#17100f` na borda de sombra/base (baixo e direita).
  - Saída no jogo: `assets/art/retratos/<kind>.png` (carregado por `NpcDialog.portrait(kind)`).
  - Fallback `RET-03`: `assets/art/retratos/_silhueta.png` (silhueta carimbada em tinta de ofício).

Uso:
    uv run --offline --with numpy --with pillow python tools/art/retratos_sintese.py silhueta
    uv run --offline --with numpy --with pillow python tools/art/retratos_sintese.py normalizar <raw_dir> [ids...]
    uv run --offline --with numpy --with pillow python tools/art/retratos_sintese.py prancha [ids...]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

SIZE = 96
OUT_GAME = ROOT / "assets" / "art" / "retratos"
OUT_DOCS = ROOT / "docs" / "arte" / "retratos"
PALETTE_GPL = ROOT / "docs" / "arte" / "itens_v2" / "paleta_itens.gpl"

# Catálogo dos 15 NPCs (14 com sprite Síntese 5 + Bruxa da Clareira)
# Chaves = `kind` exato usado por NpcDialog.portrait(kind)
RETRATO_SPECS: dict[str, dict[str, str]] = {
    "mestre_de_classes": {
        "nome": "Mestre de Classes",
        "sheet": "mestre_de_classes",
        "grupo": "piloto",
        "prompt": "Elder imperial wizard (~68yo), dark slate-blue pointed hat with worn brass band, long white-silver beard, slate-blue overcoat with dull brass trim, burgundy collar, glowing cyan crystal orb finial peeking lower-right.",
    },
    "ferreiro": {
        "nome": "Ferreiro Bruno",
        "sheet": "aldeao_ferreiro",
        "grupo": "piloto",
        "prompt": "Rugged mature blacksmith (~48yo), tanned weathered skin, short dark brown graying hair, full trimmed salt-and-pepper beard, cream open-collar linen shirt, worn dark brown leather blacksmith apron with riveted brass straps.",
    },
    "curandeira": {
        "nome": "Curandeira Ilsa",
        "sheet": "aldeao_curandeira",
        "grupo": "piloto",
        "prompt": "Gentle mature healer (~58yo), warm weathered skin with soft wisdom lines, silver-gray hair parted under cream linen kerchief/bonnet, cream long-sleeve dress, muted sage-olive apron, small brass/wood pendant.",
    },
    "mercador": {
        "nome": "Mercador Otávio",
        "sheet": "aldeao_mercador",
        "grupo": "lote_a",
        "prompt": "Shrewd genial traveling merchant (~45yo), burgundy felt hat with small cream feather, trimmed mustache and goatee, warm ochre-mustard wool doublet with leather straps and brass clasp.",
    },
    "barbeira": {
        "nome": "Barbeira Rosa",
        "sheet": "aldeao_barbeira",
        "grupo": "lote_a",
        "prompt": "Lively cheerful village barber (~34yo), auburn-red hair in a neat high bun with loose curls, friendly bright eyes, cream blouse with plum-burgundy bodice and white apron straps.",
    },
    "carpinteiro": {
        "nome": "Carpinteiro Abel",
        "sheet": "aldeao_carpinteiro",
        "grupo": "lote_a",
        "prompt": "Dependable carpenter (~38yo), short brown hair, clean-shaven strong jaw, calm focused eyes, off-white rolled work shirt, tan leather tool apron straps.",
    },
    "pescador": {
        "nome": "Pescador Tomé",
        "sheet": "aldeao_pescador",
        "grupo": "lote_a",
        "prompt": "Quiet weathered fisherman (~52yo), wide-brimmed worn straw/felt sun hat, grizzled beard, faded navy-blue vest over cream shirt, sun-tanned squint.",
    },
    "herbolaria": {
        "nome": "Herbolária Joana",
        "sheet": "aldeao_herbolaria",
        "grupo": "lote_a",
        "prompt": "Calm earthy herbalist (~42yo), muted moss-green headscarf over dark brown hair, warm gentle gaze, olive-brown vest over cream linen shirt, dried herb pouch strap.",
    },
    "guarda": {
        "nome": "Guarda",
        "sheet": "aldeao_guarda",
        "grupo": "lote_b",
        "prompt": "Stern imperial village guard (~40yo), dark steel helmet with crimson plume crest, weathered resolute face and stubble under open visor, riveted dark steel pauldrons and gorget with muted crimson tabard edge.",
    },
    "coveiro": {
        "nome": "Coveiro",
        "sheet": "aldeao_coveiro",
        "grupo": "lote_b",
        "prompt": "Solemn thin gravedigger (~56yo), dark charcoal wide-brimmed hat, gaunt weathered face with gray stubble, heavy dark olive-charcoal long coat with high collar.",
    },
    "camponesa": {
        "nome": "Marta",
        "sheet": "aldeao_camponesa",
        "grupo": "lote_b",
        "prompt": "Direct honest village peasant woman (~36yo), white linen headcloth over light brown hair, warm freckled face, terracotta-rust bodice over cream linen shirt.",
    },
    "viuva": {
        "nome": "Viúva do moleiro",
        "sheet": "aldeao_viuva",
        "grupo": "lote_b",
        "prompt": "Sorrowful dignified widow (~62yo), dark slate-charcoal mourning veil over silver hair, tired compassionate eyes, dark charcoal wool shawl and collar.",
    },
    "crianca": {
        "nome": "Lia",
        "sheet": "aldeao_crianca",
        "grupo": "lote_b",
        "prompt": "Curious bright young girl (~10yo), golden-blonde hair in pigtails/ribbons, wide eager eyes, muted slate-blue dress with cream pinafore straps.",
    },
    "passante": {
        "nome": "Passante",
        "sheet": "aldeao_passante",
        "grupo": "lote_b",
        "prompt": "Weary frontier traveler / discharged soldier (~35yo), olive-khaki field cap, light stubble, tired watchful eyes, worn olive-khaki trench jacket with backpack leather straps.",
    },
    "bruxa": {
        "nome": "Bruxa da Clareira",
        "sheet": "aldeao_camponesa",
        "grupo": "lote_b",
        "prompt": "Enigmatic forest witch of the Clearing (~45yo), dark moss-green hooded mantle draped over silver-streaked dark hair, intense calm eyes, braided twig charm at collar, subtle pale cyan Current glint.",
    },
}

PILOTO_IDS = [k for k, v in RETRATO_SPECS.items() if v["grupo"] == "piloto"]
OUTLINE_RGB = (23, 16, 15)  # #17100f contorno seletivo Síntese 5


def load_palette(path: Path = PALETTE_GPL) -> list[tuple[int, int, int]]:
    cols: list[tuple[int, int, int]] = []
    seen: set[tuple[int, int, int]] = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        parts = line.strip().split()
        if len(parts) >= 3 and parts[0].isdigit():
            c = (int(parts[0]), int(parts[1]), int(parts[2]))
            if c not in seen:
                seen.add(c)
                cols.append(c)
    return cols


def _snap(rgb: tuple[int, int, int], pal: list[tuple[int, int, int]], cache: dict) -> tuple[int, int, int]:
    if rgb not in cache:
        r, g, b = rgb
        cache[rgb] = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
    return cache[rgb]


def _is_magenta(r: int, g: int, b: int) -> bool:
    return r > 170 and b > 170 and g < 110 and (r - g) > 85 and (b - g) > 85


def _clean_holes_and_orphans(im: Image.Image) -> None:
    """Fecha furos internos de 1 px (alfa) e remove pixels órfãos sem vizinhos 4-conexos."""
    w, h = im.size
    px = im.load()
    # Fecha buraco transparente completamente cercado por 4 vizinhos opacos
    to_fill: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y][3] == 0:
                nbs = [px[x - 1, y], px[x + 1, y], px[x, y - 1], px[x, y + 1]]
                if all(c[3] == 255 for c in nbs):
                    to_fill.append((x, y, nbs[0]))
    for x, y, col in to_fill:
        px[x, y] = col
    # Remove órfãos de 1 px isolados
    to_clear: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 255:
                has_nb = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                        has_nb = True
                        break
                if not has_nb:
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)


def _apply_selective_outline(im: Image.Image) -> None:
    """Aplica contorno seletivo #17100f na borda de sombra (direita e baixo) da silhueta."""
    w, h = im.size
    px = im.load()
    mask = [[px[x, y][3] == 255 for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            shadow_edge = (x + 1 >= w or not mask[y][x + 1]) or (y + 1 < h and not mask[y + 1][x])
            if shadow_edge:
                px[x, y] = (*OUTLINE_RGB, 255)


def normalizar_retrato(raw_path: Path, out_path: Path, pal: list[tuple[int, int, int]] | None = None) -> Image.Image:
    """Normaliza imagem bruta (com fundo magenta #FF00FF) para retrato 96×96 na paleta mestre."""
    if pal is None:
        pal = load_palette()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    src = Image.open(raw_path).convert("RGBA")
    sw, sh = src.size
    spx = src.load()

    # Encontra bounding box não-magenta/não-transparente
    x0, y0, x1, y1 = sw, sh, 0, 0
    for y in range(sh):
        for x in range(sw):
            r, g, b, a = spx[x, y]
            if a >= 140 and not _is_magenta(r, g, b):
                if x < x0:
                    x0 = x
                if y < y0:
                    y0 = y
                if x > x1:
                    x1 = x
                if y > y1:
                    y1 = y
    if x1 <= x0 or y1 <= y0:
        raise ValueError(f"Nenhum pixel de figura encontrado em {raw_path}")

    crop = src.crop((x0, y0, x1 + 1, y1 + 1))
    cw, ch = crop.size
    cpx = crop.load()

    # Encaixa busto ocupando 92% da altura (âncora na base y=95, margem superior ~7 px)
    target_h = 88
    scale = target_h / float(ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    if nw > SIZE - 4:
        scale = (SIZE - 4) / float(cw)
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))

    ox = (SIZE - nw) // 2
    oy = SIZE - nh  # busto encostado na base da moldura
    cell_w = cw / float(nw)
    cell_h = ch / float(nh)

    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    opx = out.load()
    for y in range(nh):
        sy0 = max(0, int(y * cell_h + cell_h * 0.22))
        sy1 = min(ch, max(sy0 + 1, int((y + 1) * cell_h - cell_h * 0.22)))
        for x in range(nw):
            sx0 = max(0, int(x * cell_w + cell_w * 0.22))
            sx1 = min(cw, max(sx0 + 1, int((x + 1) * cell_w - cell_w * 0.22)))
            rs, gs, bs = [], [], []
            total = 0
            for sy in range(sy0, sy1):
                for sx in range(sx0, sx1):
                    total += 1
                    r, g, b, a = cpx[sx, sy]
                    if a >= 140 and not _is_magenta(r, g, b):
                        rs.append(r)
                        gs.append(g)
                        bs.append(b)
            if not rs or len(rs) * 2 < total:
                continue
            rs.sort()
            gs.sort()
            bs.sort()
            m = len(rs) // 2
            rgb = _snap((rs[m], gs[m], bs[m]), pal, cache)
            dx, dy = ox + x, oy + y
            if 0 <= dx < SIZE and 0 <= dy < SIZE:
                opx[dx, dy] = (*rgb, 255)

    _clean_holes_and_orphans(out)
    _apply_selective_outline(out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)
    return out


def gerar_silhueta_ret03(out_path: Path = OUT_GAME / "_silhueta.png") -> Image.Image:
    """Gera RET-03 (96×96): silhueta carimbada de busto em tinta de ofício (paleta mestre).

    Usada como fallback enquanto um NPC ou povo ainda não tem retrato individual.
    Fundo transparente (alfa binário), 4 tons da rampa de tinta/couro da paleta mestre,
    luz do alto-esquerda e contorno seletivo #17100f.
    """
    pal = load_palette()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    ink_hi = _snap((90, 64, 46), pal, cache)      # #5a402e (luz suave de carimbo)
    ink_mid = _snap((62, 44, 33), pal, cache)     # #3e2c21 (tinta média)
    ink_dark = _snap((40, 29, 23), pal, cache)    # #281d17 (tinta funda)
    ink_out = _snap(OUTLINE_RGB, pal, cache)      # #17100f (borda sombra)
    brass = _snap((169, 138, 76), pal, cache)     # #a98a4c (broche/marca discreta)

    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = im.load()

    # Geometria contínua de silhueta de busto (cabeça + capuz/gola de ofício + ombros suaves)
    for y in range(SIZE):
        for x in range(SIZE):
            inside = False
            shade = 0.0  # -1 sombra, +1 luz (alto-esquerda)

            # 1) Cabeça anatômica suave (crânio redondo em cima, mandíbula suavemente afinada no queixo)
            if 13 <= y <= 50:
                u = (y - 31.5) / 18.5  # -1 topo, +1 queixo
                base_r = math.sqrt(max(0.0, 1.0 - u * u))
                w_head = 15.0 * base_r * (1.0 - 0.16 * max(0.0, u))
                cx_head = 47.0 + 0.8 * (1.0 - u * u)
                dx = (x - cx_head) / max(0.5, w_head)
                if abs(dx) <= 1.0:
                    inside = True
                    nz = math.sqrt(max(0.0, 1.0 - min(1.0, dx * dx * 0.8 + u * u * 0.6)))
                    shade = (-dx * 0.72 - u * 0.38 + nz * 0.22)

            # 2) Pescoço com transição suave para a gola (y = 44..58)
            if 44 <= y <= 58:
                tn = (y - 44.0) / 14.0
                w_neck = 6.5 + 3.5 * tn * tn
                dx = (x - 46.5) / w_neck
                if abs(dx) <= 1.0:
                    inside = True
                    shade = -dx * 0.6 - 0.35

            # 3) Ombros e manto/capote contínuos (curva smoothstep sem quina, y = 54..95)
            if 54 <= y <= 95:
                t = (y - 54.0) / 41.0
                s = 1.0 - math.exp(-4.2 * t)
                half_w = 10.5 + 31.5 * s
                cx = 47.0 - 1.0 * t
                dx = (x - cx) / max(1.0, half_w)
                if abs(dx) <= 1.0:
                    inside = True
                    shade = -dx * 0.72 - (t - 0.25) * 0.30

            if not inside:
                continue

            # Lapela em V do capote + broche discreto de latão gasto no peito
            on_collar = (55 <= y <= 76) and abs(abs(x - 47.0) - (76 - y) * 0.48) <= 1.25
            on_brooch = ((x - 47.0) ** 2 + (y - 77.0) ** 2) <= 7.0
            if on_brooch:
                col = brass if (x - 46.0 + y - 76.0) < 1.0 else ink_hi
            elif on_collar:
                col = ink_hi
            elif shade > 0.20:
                col = ink_hi
            elif shade > -0.22:
                col = ink_mid
            else:
                col = ink_dark
            px[x, y] = (*col, 255)

    _clean_holes_and_orphans(im)
    # Contorno seletivo na sombra/base
    w, h = im.size
    mask = [[px[x, y][3] == 255 for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            if (x + 1 >= w or not mask[y][x + 1]) or (y + 1 < h and not mask[y + 1][x]):
                px[x, y] = (*ink_out, 255)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    im.save(out_path)
    return im


def gerar_prancha(ids: list[str], out_path: Path = OUT_DOCS / "prancha_retratos.png") -> Path:
    """Monta prancha de revisão (1× nativo + 3× nearest + silhueta + cinza) para o Paprika."""
    card_w, card_h = 340, 420
    cols = min(3, max(1, len(ids)))
    rows = (len(ids) + cols - 1) // cols
    pad = 20
    sheet = Image.new("RGBA", (cols * card_w + (cols + 1) * pad, rows * card_h + (rows + 1) * pad), (31, 22, 17, 255))
    draw = ImageDraw.Draw(sheet)

    for idx, kind in enumerate(ids):
        p = OUT_GAME / f"{kind}.png"
        if not p.exists():
            continue
        im = Image.open(p).convert("RGBA")
        c = idx % cols
        r = idx // cols
        x0 = pad + c * (card_w + pad)
        y0 = pad + r * (card_h + pad)
        draw.rectangle([x0, y0, x0 + card_w, y0 + card_h], fill=(40, 29, 23, 255), outline=(169, 138, 76, 255), width=2)
        spec = RETRATO_SPECS.get(kind, {"nome": kind})
        draw.text((x0 + 12, y0 + 10), f"{spec['nome']} ({kind}.png · 96×96)", fill=(244, 236, 220, 255))
        # 3× principal (288×288)
        im3 = im.resize((SIZE * 3, SIZE * 3), Image.Resampling.NEAREST)
        draw.rectangle([x0 + 24, y0 + 34, x0 + 24 + 288, y0 + 34 + 288], fill=(31, 22, 17, 255), outline=(118, 96, 47, 255))
        sheet.alpha_composite(im3, (x0 + 24, y0 + 34))
        # Rodapé: 1× nativo + silhueta + cinza (64×64 miniatura)
        sheet.alpha_composite(im, (x0 + 24, y0 + 328))
        sil = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        spx = sil.load()
        ipx = im.load()
        gray = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        gpx = gray.load()
        for yy in range(SIZE):
            for xx in range(SIZE):
                rr, gg, bb, aa = ipx[xx, yy]
                if aa == 255:
                    spx[xx, yy] = (23, 16, 15, 255)
                    lum = int(0.299 * rr + 0.587 * gg + 0.114 * bb)
                    gpx[xx, yy] = (lum, lum, lum, 255)
        sheet.alpha_composite(sil, (x0 + 130, y0 + 328))
        sheet.alpha_composite(gray, (x0 + 236, y0 + 328))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    return out_path


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] == "silhueta":
        out = OUT_GAME / "_silhueta.png"
        gerar_silhueta_ret03(out)
        print(f"OK silhueta RET-03 -> {out}")
        return 0
    cmd = argv[1]
    if cmd == "normalizar":
        raw_dir = Path(argv[2])
        ids = argv[3:] or list(RETRATO_SPECS.keys())
        pal = load_palette()
        for kind in ids:
            for ext in (".png", ".jpg", ".jpeg"):
                cand = raw_dir / f"{kind}_raw{ext}"
                if not cand.exists():
                    cand = raw_dir / f"{kind}{ext}"
                if cand.exists():
                    normalizar_retrato(cand, OUT_GAME / f"{kind}.png", pal)
                    print(f"OK {kind} -> {OUT_GAME / f'{kind}.png'}")
                    break
        return 0
    if cmd == "prancha":
        ids = argv[2:] or PILOTO_IDS
        p = gerar_prancha(ids)
        print(f"OK prancha -> {p}")
        return 0
    print("Uso: retratos_sintese.py [silhueta | normalizar <dir> [ids...] | prancha [ids...]]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
