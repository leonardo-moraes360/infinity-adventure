"""Extrai, normaliza, quantiza na paleta mestre e audita as folhas de referência
T-Pose (Frente) + Perfil (Lado) + Costas (Trás) dos 4 Vagantes aprovados.

Salva em `docs/arte/personagens/vagantes/referencias/`:
  - ref_<vagante>_tpose.png  (112×128, T-pose frontal completo sem armas)
  - ref_<vagante>_perfil.png (88×128, perfil lateral direito)
  - ref_<vagante>_costas.png (88×128, costas em A-pose)
  - prancha_referencia_vagantes.png (T-Pose | 3/4 Conceito | Perfil | Costas × 4 Vagantes)
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402

BRAIN = Path("/home/leonardo/.gemini/antigravity/brain/695adaf3-023d-40a2-b20f-19f4a797ce1e")
VAG_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes"
REF_DIR = VAG_DIR / "referencias"

SOURCES = [
    ("vagante_sem_graca_m", "Vagante Sem Graca - M", BRAIN / "turnaround_vagante_sem_graca_m_1796461566594.jpg"),
    ("vagante_sem_graca_f", "Vagante Sem Graca - F", BRAIN / "turnaround_vagante_sem_graca_f_1796461568509.jpg"),
    ("vagante_com_graca_m", "Vagante Com Graca - M", BRAIN / "turnaround_vagante_com_graca_m_1796461565346.jpg"),
    ("vagante_com_graca_f", "Vagante Com Graca - F", BRAIN / "turnaround_vagante_com_graca_f_1796461570458.jpg"),
]


def _is_magenta(r: int, g: int, b: int) -> bool:
    return r > 145 and b > 145 and g < 120 and (min(r, b) - g) > 55


def _strip_magenta(im: Image.Image) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    # Passo 1: remove fundo magenta (inclusive bolsões fechados entre braços/pernas)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0 or _is_magenta(r, g, b):
                px[x, y] = (0, 0, 0, 0)
    # Passo 2: limpa halo roxo de compressão JPG na borda de 1–2 px
    for _ in range(2):
        kill = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if (min(r, b) - g) > 28 and r > 90 and b > 90:
                    # verifica se toca transparência
                    touches = False
                    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                        nx, ny = x + dx, y + dy
                        if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                            touches = True
                            break
                    if touches:
                        kill.append((x, y))
        for x, y in kill:
            px[x, y] = (0, 0, 0, 0)
    return rgba


def _split_three_figures(im: Image.Image) -> list[Image.Image]:
    """Separa exatamente as 3 figuras (T-pose, Perfil, Costas) via componentes conexos 8-vizinhos.

    Evita cortes verticais quando a mão do T-pose passa sobre a barra esvoaçante do perfil!
    """
    w, h = im.size
    px = im.load()
    # Trabalha em grade reduzida 4x para achar os 3 componentes principais em <50ms, depois projeta para 1x
    sw, sh = max(1, w // 4), max(1, h // 4)
    small = im.resize((sw, sh), Image.Resampling.BOX)
    spx = small.load()
    vis = bytearray(sw * sh)
    comps: list[tuple[int, float, list[tuple[int, int]]]] = []
    for sy in range(sh):
        for sx in range(sw):
            if spx[sx, sy][3] > 30 and not vis[sy * sw + sx]:
                stack = [(sx, sy)]
                vis[sy * sw + sx] = 1
                pts: list[tuple[int, int]] = []
                sum_x = 0
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    sum_x += cx
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < sw and 0 <= ny < sh and not vis[ny * sw + nx] and spx[nx, ny][3] > 30:
                                vis[ny * sw + nx] = 1
                                stack.append((nx, ny))
                if len(pts) > 60:
                    comps.append((len(pts), sum_x / len(pts), pts))
    # Pega os 3 maiores componentes conexos e ordena da esquerda para a direita
    top3 = sorted(sorted(comps, key=lambda c: c[0], reverse=True)[:3], key=lambda c: c[1])
    crops: list[Image.Image] = []
    for _area, _cx, pts in top3:
        mask_s = Image.new("L", (sw, sh), 0)
        mpx = mask_s.load()
        for x, y in pts:
            mpx[x, y] = 255
        # Dilata 1 px na grade reduzida para incluir 100% da borda original
        mask_full = mask_s.resize((w, h), Image.Resampling.NEAREST)
        mf = mask_full.load()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0 = max(0, min(xs) * 4 - 4)
        y0 = max(0, min(ys) * 4 - 4)
        x1 = min(w, (max(xs) + 1) * 4 + 4)
        y1 = min(h, (max(ys) + 1) * 4 + 4)
        sub = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        subpx = sub.load()
        for y in range(y0, y1):
            for x in range(x0, x1):
                if mf[x, y] > 0 and px[x, y][3] > 0:
                    subpx[x - x0, y - y0] = px[x, y]
        bb = sub.getbbox()
        if bb:
            sub = sub.crop(bb)
        crops.append(sub)
    return crops


def _load_gpl_palette() -> list[tuple[int, int, int]]:
    cols: list[tuple[int, int, int]] = []
    for line in L.PALETTE_GPL.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith(("#", "GIMP", "Name:", "Columns:")):
            continue
        parts = s.split()
        if len(parts) >= 3 and parts[0].isdigit():
            cols.append((int(parts[0]), int(parts[1]), int(parts[2])))
    return cols


_PAL_CACHE: list[tuple[int, int, int]] | None = None


def _normalize_to_canvas(fig: Image.Image, tw: int, th: int, target_h: int = 110, foot_y: int = 119) -> Image.Image:
    """Redimensiona mantendo proporção exata para altura canônica (110 px, solas em y=119) e quantiza na paleta mestre."""
    global _PAL_CACHE
    if _PAL_CACHE is None:
        _PAL_CACHE = _load_gpl_palette()
    pal = _PAL_CACHE
    fw, fh = fig.size
    scale = target_h / float(fh)
    nw = max(1, int(round(fw * scale)))
    nh = max(1, int(round(fh * scale)))
    if nw > tw - 4:
        scale = (tw - 4) / float(fw)
        nw = max(1, int(round(fw * scale)))
        nh = max(1, int(round(fh * scale)))
    # Downscale limpo com BOX (preserva clusters de pixel art sem halo), seguido de alfa binário e quantização mestre
    small = fig.resize((nw, nh), Image.Resampling.BOX)
    spx = small.load()
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    opx = out.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    ox = (tw - nw) // 2
    oy = foot_y - nh
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = spx[x, y]
            if a < 140 or _is_magenta(r, g, b):
                continue
            rgb = (r, g, b)
            if rgb not in cache:
                cache[rgb] = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            dx, dy = ox + x, oy + y
            if 0 <= dx < tw and 0 <= dy < th:
                opx[dx, dy] = (*cache[rgb], 255)
    # Remove furos isolados de 1 px e pixels órfãos
    for y in range(1, th - 1):
        for x in range(1, tw - 1):
            if opx[x, y][3] == 0:
                if all(opx[nx, ny][3] > 0 for nx, ny in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]):
                    opx[x, y] = opx[x, y - 1]
    for y in range(1, th - 1):
        for x in range(1, tw - 1):
            if opx[x, y][3] > 0:
                n8 = sum(1 for dy in (-1, 0, 1) for dx in (-1, 0, 1) if (dx or dy) and opx[x + dx, y + dy][3] > 0)
                if n8 == 0:
                    opx[x, y] = (0, 0, 0, 0)
    return out


def main() -> int:
    REF_DIR.mkdir(parents=True, exist_ok=True)
    rows_data: list[tuple[str, str, dict[str, Image.Image]]] = []
    fails = 0
    total = 0

    for vid, label, src_path in SOURCES:
        raw = Image.open(src_path)
        clean = _strip_magenta(raw)
        figs = _split_three_figures(clean)
        if len(figs) != 3:
            raise RuntimeError(f"Esperava 3 vistas em {src_path}, achou {len(figs)}")
        tpose = _normalize_to_canvas(figs[0], 112, 128, target_h=110, foot_y=119)
        perfil = _normalize_to_canvas(figs[1], 88, 128, target_h=110, foot_y=119)
        costas = _normalize_to_canvas(figs[2], 88, 128, target_h=110, foot_y=119)
        conceito = Image.open(VAG_DIR / f"{vid}.png").convert("RGBA")

        for k, im in [("tpose", tpose), ("perfil", perfil), ("costas", costas)]:
            p = REF_DIR / f"ref_{vid}_{k}.png"
            im.save(p)
            total += 1
            chk = subprocess.run(
                ["pixely", "checar", str(p), "--paleta", str(L.PALETTE_GPL)],
                capture_output=True, text=True, check=False,
            )
            if chk.returncode != 0:
                fails += 1
                print(f"[FAIL] {p.name}: {chk.stdout.strip()[:200]}")

        rows_data.append((vid, label, {
            "tpose": tpose,
            "conceito": conceito,
            "perfil": perfil,
            "costas": costas,
        }))

    # Monta a Prancha Mestre de Referência (4 Vagantes × 4 perspectivas: T-Pose | 3/4 Conceito | Perfil | Costas)
    sc = 2
    col_specs = [
        ("tpose", "1. T-POSE (FRENTE)", 112),
        ("conceito", "2. 3/4 FRENTE (CONCEITO)", 88),
        ("perfil", "3. PERFIL (LADO)", 88),
        ("costas", "4. COSTAS (TRAS)", 88),
    ]
    pad = 14
    lbl_w = 210
    col_ws = [w * sc for _, _, w in col_specs]
    row_h = 128 * sc + 26
    bw = lbl_w + sum(col_ws) + (len(col_specs) + 1) * pad
    bh = 56 + len(rows_data) * (row_h + pad) + pad
    board = Image.new("RGBA", (bw, bh), (26, 20, 18, 255))
    dr = ImageDraw.Draw(board)
    dr.text((pad, 10), "FOLHA DE REFERENCIA DE PERSONAGENS (VAGANTES) - T-POSE FRONTAL + MULTIPLAS PERSPECTIVAS (SINTESE 5 · PALETA MESTRE)", fill=(126, 240, 224, 255))
    dr.text((pad, 28), "Consulta obrigatoria para novas animacoes, angulos e armaduras: bracos/ombros desobstruidos, perfil lateral e costas completas.", fill=(233, 223, 198, 255))

    # Cabeçalho de colunas
    cx = lbl_w
    for (_k, title, w), cw in zip(col_specs, col_ws):
        dr.text((cx + 6, 46), title, fill=(216, 188, 124, 255))
        cx += cw + pad

    for ri, (vid, label, views) in enumerate(rows_data):
        ry = 64 + ri * (row_h + pad)
        accent = (111, 138, 166, 255) if "com_graca" in vid else (47, 184, 180, 255)
        dr.rectangle([pad, ry, lbl_w - pad, ry + 128 * sc - 1], fill=(34, 28, 24, 255), outline=accent)
        dr.text((pad + 10, ry + 92), label, fill=(244, 236, 220, 255))
        dr.text((pad + 10, ry + 112), vid, fill=accent)
        dr.text((pad + 10, ry + 134), "Altura: 110px (y=9..119)\nPaleta mestre: 100%\nAlfa binario: OK", fill=(180, 168, 148, 255))

        cx = lbl_w
        for (k, _title, w), cw in zip(col_specs, col_ws):
            ch = 128 * sc
            dr.rectangle([cx, ry, cx + cw - 1, ry + ch - 1], fill=(38, 32, 28, 255), outline=(90, 64, 46, 255))
            # Linhas-guia sutis de topo da cabeça (y=9), pescoço (y=26), cintura (y=52) e solo (y=119)
            for gy, gc in [(9, (72, 62, 54, 160)), (26, (47, 184, 180, 100)), (52, (90, 74, 56, 120)), (119, (216, 188, 124, 150))]:
                dr.line([(cx + 2, ry + gy * sc), (cx + cw - 3, ry + gy * sc)], fill=gc, width=1)
            board.alpha_composite(views[k].resize((cw, ch), Image.Resampling.NEAREST), (cx, ry))
            dr.text((cx + 6, ry + ch + 4), f"{w}x128 ({k})", fill=(190, 178, 158, 255))
            cx += cw + pad

    out_board = REF_DIR / "prancha_referencia_vagantes.png"
    board.save(out_board)
    print(f"Referências geradas: {total - fails}/{total} pixely OK | prancha: {out_board.relative_to(ROOT)} ({bw}x{bh})")
    return fails


if __name__ == "__main__":
    raise SystemExit(main())
