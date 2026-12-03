#!/usr/bin/env python3
"""Gera o blockout da região de Pedravale (600 × 480) em assets/mapa/pedravale/.

Roteiro: docs/design/regiao-inicial.md. Formato e paleta: docs/adr/0003-mapa-em-chunks.md e
assets/mapa/PALETA.md.

É o PONTO DE PARTIDA do mapa: depois de gerado, as camadas PNG são a fonte e se editam à mão.
Rodar de novo SOBRESCREVE as edições manuais; só faça isso de propósito.

    python3 tools/mapa/gerar_pedravale.py
    godot --headless --path . -s tools/mapa/compilar.gd

O centro da vila (praça, casas, platô, lago e aldeões) vem do mapa antigo
(tests/fixtures/mapas/antigo), deslocado para CORE. Tudo é determinístico (semente fixa).
"""

import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OLD = ROOT / "tests/fixtures/mapas/antigo"
OUT = ROOT / "assets/mapa/pedravale"

W, H = 600, 480
SEED = 2026_12_03
# Canto do mapa antigo (x 0..22, z 0..17) dentro da região: praça em (82, 214).
CORE = (70, 205)
CORE_W, CORE_H = 23, 18

# Zonas (ids de MapPalette.ZONAS).
VILA, ORLA, MATA, PINHEIRAL, CAMPOS, COLINAS = 1, 2, 3, 4, 5, 6
VILLAGE = (20, 160, 160, 280)  # x0, x1, z0, z1
GATE_Z = (210, 216)  # vão do Portão Leste na cerca viva
ROAD_GAP_X = (84, 92)  # vão sul e norte da cerca viva


def palette():
    """Lê as cores de src/shared/map_palette.gd (fonte única da paleta)."""
    src = (ROOT / "src/shared/map_palette.gd").read_text()

    def block(name):
        body = re.search(r"const %s: Dictionary = \{(.*?)\n\}" % name, src, re.S).group(1)
        return {v.strip('"'): k for k, v in re.findall(r'"([0-9a-f]{6})":\s*("[^"]*"|\d+)', body)}

    chao = block("CHAO")
    objs = block("OBJETOS")
    zonas = {int(k): v for k, v in block("ZONAS").items()}
    return chao, objs, zonas


def rgb(hexstr):
    return tuple(int(hexstr[i:i + 2], 16) for i in (0, 2, 4))


def noise(rng, cell, lo=0.0, hi=1.0):
    """Ruído suave (valor aleatório em grade grossa, interpolado)."""
    gw, gh = W // cell + 2, H // cell + 2
    small = Image.fromarray((rng.random((gh, gw)) * 255).astype(np.uint8), "L")
    big = small.resize((gw * cell, gh * cell), Image.BICUBIC)
    a = np.asarray(big, dtype=np.float32)[:H, :W] / 255.0
    return lo + (hi - lo) * a


class Region:
    def __init__(self):
        self.ground = np.full((H, W), ".", dtype="<U1")
        self.obj = np.full((H, W), "", dtype="<U1")
        self.level = np.zeros((H, W), dtype=np.uint8)
        self.zone = np.zeros((H, W), dtype=np.uint8)
        self.density = np.zeros((H, W), dtype=np.uint8)
        self.keep_clear = np.zeros((H, W), dtype=bool)  # trilhas, clareiras, vila
        self.ent = {"escadas": [], "casas": [], "aldeoes": [], "animais": []}

    # --- pintura -------------------------------------------------------------
    def disc(self, cx, cz, r):
        zz, xx = np.ogrid[:H, :W]
        return (xx - cx) ** 2 + (zz - cz) ** 2 <= r * r

    def path(self, points, ground="=", width=2, clear=2):
        """Trilha pela polilinha suavizada, `width` tiles de largura."""
        pts = catmull_rom(points)
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            steps = int(max(abs(x1 - x0), abs(z1 - z0)) * 3) + 1
            for i in range(steps + 1):
                x = x0 + (x1 - x0) * i / steps
                z = z0 + (z1 - z0) * i / steps
                xi, zi = int(x), int(z)
                self._brush(xi, zi, width, ground)
                self._clear(xi, zi, width + clear * 2)

    def _brush(self, x, z, size, ground):
        for dz in range(size):
            for dx in range(size):
                if 0 <= x + dx < W and 0 <= z + dz < H:
                    self.ground[z + dz, x + dx] = ground
                    self.obj[z + dz, x + dx] = ""

    def _clear(self, x, z, size):
        h = size // 2
        self.keep_clear[max(0, z - h):z + h + 1, max(0, x - h):x + h + 1] = True

    def house(self, x, z, facing):
        self.obj[z:z + 2, x:x + 2] = "H"
        self.keep_clear[z - 1:z + 3, x - 1:x + 3] = True
        self.ent["casas"].append({"tile": [x, z], "fachada": facing})


def catmull_rom(points, per_seg=12):
    pts = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = (np.array(p, dtype=float) for p in pts[i - 1:i + 3])
        for k in range(per_seg):
            t = k / per_seg
            q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                       + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3)
            out.append((float(q[0]), float(q[1])))
    out.append(tuple(map(float, points[-1])))
    return out


def load_old(chao_pal, obj_pal):
    """Centro da vila do mapa antigo: chão, objetos, altura e entidades."""
    def img(name):
        return np.asarray(Image.open(OLD / name).convert("RGBA"))
    chao, objs, alt = img("chao.png"), img("objetos.png"), img("altura.png")
    inv_chao = {rgb(h): c for c, h in chao_pal.items()}
    inv_obj = {rgb(h): c for c, h in obj_pal.items()}
    ground = np.empty((CORE_H, CORE_W), dtype="<U1")
    obj = np.full((CORE_H, CORE_W), "", dtype="<U1")
    level = np.zeros((CORE_H, CORE_W), dtype=np.uint8)
    for z in range(CORE_H):
        for x in range(CORE_W):
            ground[z, x] = inv_chao[tuple(chao[z, x, :3])]
            if objs[z, x, 3]:
                obj[z, x] = inv_obj[tuple(objs[z, x, :3])]
            level[z, x] = alt[z, x, 0] // 32
    ent = json.loads((OLD / "entidades.json").read_text())
    return ground, obj, level, ent


def build():
    chao_pal, obj_pal, zona_pal = palette()
    rng = np.random.default_rng(SEED)
    r = Region()
    zz, xx = np.mgrid[:H, :W]

    # --- zonas ---------------------------------------------------------------
    r.zone[:100, :] = COLINAS
    r.zone[360:, :] = CAMPOS
    band = (zz >= 100) & (zz < 360)
    r.zone[band & (xx < 160)] = CAMPOS  # oeste da vila: pasto
    r.zone[band & (xx >= 160) & (xx < 320)] = ORLA
    r.zone[band & (xx >= 320) & (xx < 470)] = MATA
    r.zone[band & (xx >= 470)] = PINHEIRAL
    vx0, vx1, vz0, vz1 = VILLAGE
    r.zone[vz0:vz1, vx0:vx1] = VILA

    # --- chão e árvores por faixa ------------------------------------------------
    patches = noise(rng, 14)
    clumps = noise(rng, 9)
    tree_roll = rng.random((H, W))
    bush_roll = rng.random((H, W))
    zone = r.zone
    r.ground[(zone == ORLA) & (patches > 0.45)] = ","
    r.ground[(zone == MATA) | (zone == PINHEIRAL)] = ","
    r.ground[(zone == COLINAS) & (patches > 0.7)] = ","

    def trees(mask, prob, kinds):
        hit = mask & (tree_roll < prob * (0.4 + 1.2 * clumps))
        pick = rng.random((H, W))
        acc = 0.0
        for ch, share in kinds:
            sel = hit & (pick >= acc) & (pick < acc + share)
            r.obj[sel] = ch
            acc += share

    trees(zone == ORLA, 0.10, [("O", 0.85), ("F", 0.15)])
    trees(zone == MATA, 0.16, [("O", 0.55), ("T", 0.45)])
    trees(zone == PINHEIRAL, 0.22, [("T", 0.9), ("O", 0.1)])
    trees(zone == COLINAS, 0.06, [("O", 0.5), ("T", 0.5)])
    trees(zone == CAMPOS, 0.025, [("O", 0.8), ("F", 0.2)])
    trees(zone == VILA, 0.015, [("O", 0.6), ("F", 0.4)])
    forest = (zone == ORLA) | (zone == MATA) | (zone == PINHEIRAL)
    r.obj[forest & (r.obj == "") & (bush_roll < 0.035)] = "b"
    r.obj[forest & (r.obj == "") & (bush_roll > 0.99)] = "B"

    # Bosque das Frutíferas (Orla norte): frutíferas e arbustos de fruta
    bosque = r.disc(250, 140, 20) & (tree_roll < 0.12)
    r.obj[bosque] = np.where(bush_roll[bosque] < 0.6, "F", "B")

    # --- Rio Claro e riacho --------------------------------------------------------
    river_c = 446 + 7 * np.sin(xx / 55.0) + 3 * np.sin(xx / 17.0)
    river = (zz >= river_c - 4) & (zz <= river_c + 4)
    r.ground[river] = "~"
    r.obj[river] = ""
    creek_c = 432 + 6 * np.sin(zz / 23.0)
    creek = (zz >= 100) & (zz < 446) & (xx >= creek_c - 1) & (xx <= creek_c)
    r.ground[creek] = "~"
    r.obj[creek] = ""

    # --- borda da região: mata fechada (anel de 3 tiles) -----------------------------
    edge = (xx < 3) | (xx >= W - 3) | (zz < 3) | (zz >= H - 3)
    r.obj[edge & (r.ground != "~")] = "T"
    r.ground[edge & (r.ground == "~")] = ","  # sem água na borda (objeto não vai sobre água)
    r.obj[edge] = "T"

    # --- vila: cerca viva de carvalhos com portões --------------------------------------
    r.obj[vz0:vz1, vx0:vx1] = np.where(r.obj[vz0:vz1, vx0:vx1] == "F", "F", "")
    r.obj[vz0:vz1, vx0:vx1][tree_roll[vz0:vz1, vx0:vx1] < 0.012] = "O"
    for x in range(vx0, vx1):
        for z in (vz0, vz1 - 1):
            if not ROAD_GAP_X[0] <= x < ROAD_GAP_X[1]:
                r.obj[z, x] = "O"
    for z in range(vz0, vz1):
        r.obj[z, vx0] = "O"
        if not GATE_Z[0] <= z < GATE_Z[1]:
            r.obj[z, vx1 - 1] = "O"
    r.keep_clear[vz0 + 1:vz1 - 1, vx0 + 1:vx1 - 1] = False

    # centro antigo da vila
    g, o, lv, old = load_old(chao_pal, obj_pal)
    cx, cz = CORE
    r.ground[cz:cz + CORE_H, cx:cx + CORE_W] = g
    r.obj[cz:cz + CORE_H, cx:cx + CORE_W] = o
    r.level[cz:cz + CORE_H, cx:cx + CORE_W] = lv
    # anel de grama em volta do centro, para o platô não encostar em árvore nova
    ring = (xx >= cx - 3) & (xx < cx + CORE_W + 3) & (zz >= cz - 3) & (zz < cz + CORE_H + 3)
    inner = (xx >= cx) & (xx < cx + CORE_W) & (zz >= cz) & (zz < cz + CORE_H)
    r.obj[ring & ~inner] = ""

    def off(t):
        return [t[0] + cx, t[1] + cz]

    r.ent["nascimento"] = off(old["nascimento"])
    r.ent["mestre"] = off(old["mestre"])
    for e in old["escadas"]:
        if e["tile"][0] < CORE_W:
            r.ent["escadas"].append({"tile": off(e["tile"]), "sobe": e["sobe"]})
    for e in old["casas"]:
        r.ent["casas"].append({"tile": off(e["tile"]), "fachada": e["fachada"]})
    for e in old["aldeoes"]:
        if e["tipo"] == "guarda":  # o guarda passa a vigiar o Portão Leste
            r.ent["aldeoes"].append({"tipo": "guarda", "casa": [vx1 - 4, 212],
                                     "rota": [[vx1 - 4, 212], [vx1 - 4, 215], [vx1 - 8, 215], [vx1 - 8, 212]]})
        else:
            r.ent["aldeoes"].append({"tipo": e["tipo"], "casa": off(e["casa"]),
                                     "rota": [off(p) for p in e["rota"]]})

    # ruas da vila (calçamento) e casas novas: Rua do Ofício (norte), Mercado (sul)
    r.path([(cx + 22, 212), (vx1 - 1, 212)], ground="=", width=2, clear=1)  # rua do portão
    r.path([(cx + 15, cz + 18), (cx + 15, 250), (88, vz1 + 2)], ground="#", width=2, clear=1)
    r.path([(cx - 3, cz + 9), (40, 214)], ground="#", width=2, clear=1)
    r.path([(cx + 23, cz + 2), (120, 196), (150, 196)], ground="#", width=2, clear=1)
    for i, x in enumerate(range(100, 150, 9)):  # Rua do Ofício
        r.house(x, 191, "s")
        r.house(x, 200, "n") if i % 2 else None
    for i, x in enumerate(range(96, 150, 10)):  # Mercado, ao sul da rua do portão
        r.house(x, 222, "n")
        r.house(x, 236, "n") if i % 2 == 0 else None
    r.path([(48, 214), (48, 272)], ground="#", width=2, clear=1)
    for z in range(230, 272, 12):  # casas a oeste, dos dois lados da rua
        r.house(40, z, "l")
        r.house(56, z, "o")

    # --- trilhas: saem do Portão Leste para leste -------------------------------------
    gx = vx1
    r.path([(gx, 212), (200, 214), (250, 208), (300, 216), (350, 210), (395, 214),
            (440, 220), (500, 214), (560, 222)])                       # central
    r.path([(gx, 212), (180, 190), (205, 150), (250, 140), (300, 136), (360, 142),
            (420, 134), (480, 146), (535, 150)])                       # norte
    r.path([(gx, 213), (185, 250), (220, 296), (270, 300), (330, 306), (390, 300),
            (432, 312), (480, 300), (530, 296)])                       # do rio
    r.path([(88, vz1), (92, 320), (110, 380), (112, 436), (112, 458), (118, 476)], width=3)  # estrada sul
    r.path([(88, vz0), (80, 120), (60, 70), (60, 40)], width=2)        # estrada norte (pedreira)
    r.path([(gx, 213), (200, 330), (260, 400), (380, 410), (400, 436), (400, 458)], width=2)  # campos → cais

    # pontes de pedra onde as estradas cruzam o rio (nas trilhas, o riacho vira vau de terra)
    for x0, x1 in [(109, 117), (397, 404)]:
        sel = river.copy()
        sel[:, :x0] = False
        sel[:, x1:] = False
        r.ground[sel] = "#"

    # --- clareiras (marcos) ---------------------------------------------------------
    for x, z, rad in [(225, 216, 10), (288, 300, 8), (395, 214, 10), (545, 150, 9),
                      (566, 222, 11), (530, 270, 7), (60, 40, 14), (300, 50, 12), (520, 60, 10),
                      (250, 400, 16), (400, 450, 6)]:
        d = r.disc(x, z, rad)
        r.keep_clear |= d
        r.obj[d & (r.obj != "H")] = ""
        if (x, z) in [(225, 216), (395, 214), (566, 222)]:
            r.ground[d & (r.ground != "~") & (r.ground != "=")] = "."

    r.obj[r.keep_clear & np.isin(r.obj, ["O", "T", "F", "b", "B"]) & (r.zone != VILA)] = ""
    r.obj[r.ground == "~"] = ""

    # --- densidade da máscara de spawn ----------------------------------------------------
    base = {ORLA: 170, MATA: 200, PINHEIRAL: 190}
    for zid, v in base.items():
        m = r.zone == zid
        r.density[m] = np.clip(v * (0.55 + 0.6 * patches[m]), 0, 255).astype(np.uint8)
    # perto do portão a orla é mais calma
    calm = r.disc(vx1, 212, 24)
    r.density[calm] = (r.density[calm] * 0.4).astype(np.uint8)

    return r, (chao_pal, obj_pal, zona_pal)


def write(r, pals):
    chao_pal, obj_pal, zona_pal = pals
    OUT.mkdir(parents=True, exist_ok=True)

    def save(arr_rgba, name):
        Image.fromarray(arr_rgba, "RGBA").save(OUT / name, optimize=True)

    def colorize(grid, pal, alpha_empty=False):
        img = np.zeros((H, W, 4), dtype=np.uint8)
        for ch, hx in pal.items():
            sel = grid == ch
            img[sel, :3] = rgb(hx)
            img[sel, 3] = 255
        if not alpha_empty:
            assert (img[..., 3] == 255).all()
        return img

    save(colorize(r.ground, chao_pal), "chao.png")
    obj = r.obj.copy()
    save(colorize(obj, {k: v for k, v in obj_pal.items()}, alpha_empty=True), "objetos.png")
    alt = np.zeros((H, W, 4), dtype=np.uint8)
    alt[..., :3] = (r.level * 32)[..., None]
    alt[..., 3] = 255
    save(alt, "altura.png")
    zon = np.zeros((H, W, 4), dtype=np.uint8)
    for zid, hx in zona_pal.items():
        zon[r.zone == zid, :3] = rgb(hx)
    zon[..., 3] = 255
    save(zon, "zonas.png")
    den = np.zeros((H, W, 4), dtype=np.uint8)
    den[..., 0] = den[..., 1] = den[..., 2] = r.density
    den[..., 3] = 255
    save(den, "densidade.png")
    ent = {k: r.ent[k] for k in ["nascimento", "mestre", "escadas", "casas", "aldeoes", "animais"]}
    text = json.dumps(ent, ensure_ascii=False, indent=2)
    text = re.sub(r"\[\s+(-?\d+),\s+(-?\d+)\s+\]", r"[\1, \2]", text)
    (OUT / "entidades.json").write_text(text + "\n")
    print("ok: %s (%d × %d), %d casas, %d árvores" % (
        OUT.relative_to(ROOT), W, H, len(r.ent["casas"]), int(np.isin(r.obj, ["O", "T", "F"]).sum())))


if __name__ == "__main__":
    region, pals = build()
    write(region, pals)
