#!/usr/bin/env python3
"""Gera o mapa da região de Pedravale (320 × 240) em assets/mapa/pedravale/.

Roteiro: docs/design/regiao-inicial.md. Formato e paleta: docs/adr/0003-mapa-em-chunks.md e
assets/mapa/PALETA.md.

    uv run --with numpy --with pillow python3 tools/mapa/gerar_pedravale.py
    uv run --with numpy --with pillow python3 tools/mapa/gerar_marcas.py
    godot --headless --path . -s tools/mapa/compilar.gd

Escala compacta (10 × 7,5 chunks): reduz tempos mortos de caminhada (~1/4 da área anterior),
mantém a vila coesa em torno da Praça do Poço (CORE em (32, 105)), liga todos os portões e
marcos por estradas em circuito (sem becos sem saída) e povoa Campos e Colinas.
"""

import json
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OLD = ROOT / "tests/fixtures/mapas/antigo"
OUT = ROOT / "assets/mapa/pedravale"

W, H = 320, 240
SEED = 2026_12_03

# Centro da vila do mapa antigo (23 × 18): praça/spawn em (44, 114), Mestre em (46, 113).
CORE = (32, 105)
CORE_W, CORE_H = 23, 18

# Zonas (ids de MapPalette.ZONAS).
VILA, ORLA, MATA, PINHEIRAL, CAMPOS, COLINAS = 1, 2, 3, 4, 5, 6

# Vila compacta (66 × 62): x 18..84, z 82..144
VILLAGE = (18, 84, 82, 144)  # x0, x1, z0, z1
GATE_Z = (110, 116)          # vão do Portão Leste na cerca viva
NORTH_GAP_X = (44, 50)       # vão norte (estrada das colinas/pedreira)
SOUTH_GAP_X = (44, 50)       # vão sul (campos da Marta e Rio Claro)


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
        self.keep_clear = np.zeros((H, W), dtype=bool)
        self.ent = {"escadas": [], "casas": [], "aldeoes": [], "animais": []}

    def disc(self, cx, cz, r):
        zz, xx = np.ogrid[:H, :W]
        return (xx - cx) ** 2 + (zz - cz) ** 2 <= r * r

    def path(self, points, ground="=", width=2, clear=1, bridge_over_water=False):
        """Trilha pela polilinha suavizada, `width` tiles de largura."""
        pts = catmull_rom(points)
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            steps = int(max(abs(x1 - x0), abs(z1 - z0)) * 3) + 1
            for i in range(steps + 1):
                x = x0 + (x1 - x0) * i / steps
                z = z0 + (z1 - z0) * i / steps
                xi, zi = int(round(x)), int(round(z))
                self._brush(xi, zi, width, ground, bridge_over_water)
                self._clear(xi, zi, width + clear * 2)

    def _brush(self, x, z, size, ground, bridge_over_water):
        for dz in range(size):
            for dx in range(size):
                px, pz = x + dx, z + dz
                if 0 <= px < W and 0 <= pz < H:
                    if self.ground[pz, px] == "~" and bridge_over_water:
                        self.ground[pz, px] = "#"
                    else:
                        self.ground[pz, px] = ground
                    self.obj[pz, px] = ""

    def _clear(self, x, z, size):
        h = size // 2
        self.keep_clear[max(0, z - h):z + h + 1, max(0, x - h):x + h + 1] = True

    def house(self, x, z, facing):
        self.obj[z:z + 2, x:x + 2] = "H"
        self.keep_clear[max(0, z - 1):min(H, z + 3), max(0, x - 1):min(W, x + 3)] = True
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

    # --- zonas (320 × 240) ---------------------------------------------------
    # Colinas ao norte (z 0..48), Campos e Rio Claro ao sul (z 176..240) e oeste da vila.
    # Floresta em 3 faixas L-O: Orla (84..156), Mata (156..234), Pinheiral (234..320).
    r.zone[:48, :] = COLINAS
    r.zone[176:, :] = CAMPOS
    band = (zz >= 48) & (zz < 176)
    r.zone[band & (xx < 84)] = CAMPOS
    r.zone[band & (xx >= 84) & (xx < 156)] = ORLA
    r.zone[band & (xx >= 156) & (xx < 234)] = MATA
    r.zone[band & (xx >= 234)] = PINHEIRAL
    vx0, vx1, vz0, vz1 = VILLAGE
    r.zone[vz0:vz1, vx0:vx1] = VILA

    # --- chão e árvores por faixa -------------------------------------------
    patches = noise(rng, 10)
    clumps = noise(rng, 7)
    tree_roll = rng.random((H, W))
    bush_roll = rng.random((H, W))
    zone = r.zone
    r.ground[(zone == ORLA) & (patches > 0.45)] = ","
    r.ground[(zone == MATA) | (zone == PINHEIRAL)] = ","
    r.ground[(zone == COLINAS) & (patches > 0.72)] = ","

    def trees(mask, prob, kinds):
        hit = mask & (tree_roll < prob * (0.45 + 1.15 * clumps))
        pick = rng.random((H, W))
        acc = 0.0
        for ch, share in kinds:
            sel = hit & (pick >= acc) & (pick < acc + share)
            r.obj[sel] = ch
            acc += share

    trees(zone == ORLA, 0.11, [("O", 0.82), ("F", 0.18)])
    trees(zone == MATA, 0.16, [("O", 0.55), ("T", 0.45)])
    trees(zone == PINHEIRAL, 0.21, [("T", 0.90), ("O", 0.10)])
    trees(zone == COLINAS, 0.06, [("O", 0.45), ("T", 0.55)])
    trees(zone == CAMPOS, 0.03, [("O", 0.75), ("F", 0.25)])
    forest = (zone == ORLA) | (zone == MATA) | (zone == PINHEIRAL)
    r.obj[forest & (r.obj == "") & (bush_roll < 0.035)] = "b"
    r.obj[forest & (r.obj == "") & (bush_roll > 0.988)] = "B"

    # Bosque das Frutíferas (Orla norte, no caminho entre Toco Grande e Mirante)
    bosque = r.disc(126, 74, 12) & (tree_roll < 0.14)
    r.obj[bosque] = np.where(bush_roll[bosque] < 0.65, "F", "B")

    # --- Rio Claro (sul) e Riacho da Mata (leste da Clareira) ----------------
    river_c = 212 + 4 * np.sin(xx / 32.0) + 2 * np.sin(xx / 11.0)
    river = (zz >= river_c - 3) & (zz <= river_c + 3)
    r.ground[river] = "~"
    r.obj[river] = ""

    creek_c = 224 + 3 * np.sin(zz / 16.0)
    creek = (zz >= 48) & (zz < river_c) & (xx >= creek_c - 1) & (xx <= creek_c)
    r.ground[creek] = "~"
    r.obj[creek] = ""

    # --- borda da região: mata fechada (anel de 3 tiles) ---------------------
    edge = (xx < 3) | (xx >= W - 3) | (zz < 3) | (zz >= H - 3)
    r.ground[edge & (r.ground == "~")] = ","
    r.obj[edge] = "T"

    # --- vila compacta (66 × 62): cerca viva orgânica + 4 núcleos coesos -----
    # Limpa o interior da vila e deixa só frutíferas/carvalhos raros em quintais
    r.obj[vz0:vz1, vx0:vx1] = ""
    # Pequena ondulação orgânica na borda da cerca viva (sem quebrar portões)
    for x in range(vx0, vx1):
        jitter_n = int(round(1.0 * np.sin(x / 7.0))) if not (NORTH_GAP_X[0] - 2 <= x <= NORTH_GAP_X[1] + 2) else 0
        jitter_s = int(round(1.0 * np.cos(x / 8.0))) if not (SOUTH_GAP_X[0] - 2 <= x <= SOUTH_GAP_X[1] + 2) else 0
        if not NORTH_GAP_X[0] <= x < NORTH_GAP_X[1]:
            r.obj[vz0 + max(0, jitter_n), x] = "O"
            if jitter_n > 0:
                r.obj[vz0, x] = "O"
        if not SOUTH_GAP_X[0] <= x < SOUTH_GAP_X[1]:
            r.obj[vz1 - 1 - max(0, jitter_s), x] = "O"
            if jitter_s > 0:
                r.obj[vz1 - 1, x] = "O"
    for z in range(vz0, vz1):
        r.obj[z, vx0] = "O"
        if not GATE_Z[0] <= z < GATE_Z[1]:
            r.obj[z, vx1 - 1] = "O"

    # Árvores pontuais nos quintais/margens internas da vila (assimétricas, longe das ruas)
    yard_mask = (r.zone == VILA) & (r.obj == "") & ~r.keep_clear
    yard_inner = (xx >= vx0 + 2) & (xx < vx1 - 2) & (zz >= vz0 + 2) & (zz < vz1 - 2)
    yard_trees = yard_mask & yard_inner & (tree_roll < 0.022 * (0.4 + 1.2 * clumps))
    r.obj[yard_trees] = np.where(bush_roll[yard_trees] < 0.55, "F", "O")

    # Centro antigo da vila (CORE 23 × 18 em (32, 105))
    g, o, lv, old = load_old(chao_pal, obj_pal)
    cx, cz = CORE
    r.ground[cz:cz + CORE_H, cx:cx + CORE_W] = g
    r.obj[cz:cz + CORE_H, cx:cx + CORE_W] = o
    r.level[cz:cz + CORE_H, cx:cx + CORE_W] = lv
    ring = (xx >= cx - 2) & (xx < cx + CORE_W + 2) & (zz >= cz - 2) & (zz < cz + CORE_H + 2)
    inner = (xx >= cx) & (xx < cx + CORE_W) & (zz >= cz) & (zz < cz + CORE_H)
    r.obj[ring & ~inner] = ""

    def off(t):
        return [t[0] + cx, t[1] + cz]

    r.ent["nascimento"] = off(old["nascimento"])  # [44, 114]
    r.ent["mestre"] = off(old["mestre"])          # [46, 113]
    for e in old["escadas"]:
        if e["tile"][0] < CORE_W:
            r.ent["escadas"].append({"tile": off(e["tile"]), "sobe": e["sobe"]})
    for e in old["casas"]:
        r.ent["casas"].append({"tile": off(e["tile"]), "fachada": e["fachada"]})

    # --- ruas da vila: todas conectam a Praça aos 3 portões e aos 4 bairros --
    # 1) Avenida do Portão Leste (da Praça ao Portão Leste)
    r.path([(cx + 22, 112), (vx1 - 1, 112)], ground="#", width=2, clear=1)
    # 2) Rua do Ofício (sai do leste do CORE, corre a norte e fecha no Portão Leste)
    r.path([(cx + 22, 112), (57, 103), (62, 99), (74, 99), (76, 105), (76, 112)], ground="#", width=2, clear=1)
    # 3) Rua Sul / Mercado (sai do sul do CORE até o Portão Sul + anel do Mercado até a rua do Portão)
    r.path([(47, cz + 18), (47, vz1 - 1)], ground="#", width=2, clear=1)
    r.path([(47, 125), (60, 125), (74, 125), (76, 118), (76, 113)], ground="#", width=2, clear=1)
    # 4) Rua Norte (sai do lado leste do platô/CORE e sobe até o Portão Norte)
    r.path([(cx + 22, cz + 2), (55, 97), (47, 92), (47, vz0)], ground="#", width=2, clear=1)
    # 5) Bairro Oeste / Enfermaria (sai do oeste do CORE, atende enfermaria e fecha na Rua Sul e Rua Norte)
    r.path([(cx - 1, 114), (27, 114)], ground="#", width=2, clear=1)
    r.path([(27, 96), (27, 114), (27, 132), (46, 134)], ground="#", width=2, clear=1)
    r.path([(27, 96), (36, 93), (46, 92)], ground="#", width=2, clear=1)

    # --- casas da vila (14 novas + 6 do CORE = 20 casas densas e bem voltadas) ---
    # Rua do Ofício (norte da rua + lateral leste): Forja, Oficina, Estufa e Serraria ficam aqui
    for x in (59, 65, 71):
        r.house(x, 94, "s")
    r.house(60, 105, "n")
    r.house(69, 105, "n")
    # Bairro do Mercado (ao sul da Rua do Portão, voltadas para o anel do Mercado)
    for x in (58, 66):
        r.house(x, 117, "n")
        r.house(x + 1, 129, "n")
    # Bairro Oeste / Enfermaria
    r.house(22, 101, "l")
    r.house(22, 109, "l")
    r.house(22, 119, "l")
    r.house(22, 127, "l")
    # Bairro Norte (perto da saída norte)
    r.house(39, 87, "l")
    r.house(52, 86, "o")

    # Reaplica o CORE para garantir fidelidade exata aos 23×18 tiles centrais (test_regiao)
    r.ground[cz:cz + CORE_H, cx:cx + CORE_W] = g
    r.obj[cz:cz + CORE_H, cx:cx + CORE_W] = o
    r.level[cz:cz + CORE_H, cx:cx + CORE_W] = lv

    # --- aldeões da vila (distribuídos nos bairros com funções reais) --------
    villager_specs = [
        ("ferreiro",    [60, 102], []),  # Rua do Ofício (Forja)
        ("camponesa",   [46, 148], []),  # Campos logo ao sul do Portão Sul
        ("mercador",    [48, 114], []),  # Praça do Poço / Mercado
        ("barbeira",    [40, 116], []),  # Praça oeste
        ("curandeira",  [28, 113], []),  # Enfermaria (Bairro Oeste)
        ("crianca",     [44, 116], []),  # Praça / Poço
        ("guarda",      [80, 112], [[80, 112], [80, 114], [77, 114], [77, 112]]),  # Portão Leste
        ("herbolaria",  [70, 102], []),  # Rua do Ofício (Estufa)
        ("pescador",    [46, 120], []),  # Lagoa / desce ao rio
        ("carpinteiro", [65, 103], []),  # Rua do Ofício (Serraria)
        ("viuva",       [59, 123], []),  # Mercado / Sul-leste
        ("coveiro",     [77, 113], []),  # Perto do Portão Leste / cemitério
        ("passante",    [48, 112], []),  # Praça / Taverna
    ]
    for kind, home, route in villager_specs:
        r.ent["aldeoes"].append({"tipo": kind, "casa": home, "rota": route})

    # --- malha de estradas externas (curvas orgânicas + circuitos entre marcos) ---
    gx = vx1  # 84 (Portão Leste)
    # 1) Estrada Central (Portão Leste → Toco Grande → Posto → Clareira → Pinheiral → Pedra do Uivo)
    r.path([(gx - 1, 112), (98, 111), (114, 114), (138, 119), (156, 116), (172, 122),
            (188, 118), (202, 112), (218, 114), (228, 114), (246, 111), (264, 115), (282, 116)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 2) Estrada Norte (Portão Norte → Pedreira → crista das Colinas → Mirante → Mina → Toca do Urso → Pedra do Uivo)
    r.path([(47, vz0), (44, 66), (48, 46), (50, 28), (78, 22), (116, 29), (160, 26),
            (196, 22), (230, 31), (258, 30), (272, 50), (268, 76), (279, 96), (282, 116)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 3) Descida do Mirante / Transversal Oeste (Mirante → Bosque das Frutíferas → Toco Grande → Campos → Rio)
    r.path([(160, 26), (146, 48), (126, 74), (118, 94), (114, 114), (108, 138), (116, 158), (122, 192)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 4) Estrada Sul (Portão Sul → Campos da Marta → curva até a margem do Rio Claro → Cais do Pescador)
    r.path([(47, vz1), (47, 152), (52, 172), (62, 194), (92, 198), (122, 192), (158, 197), (188, 196), (208, 200)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 5) Circuito da Margem Sul do Rio Claro (atravessa reto nas pontes x=62 e x=208)
    r.path([(62, 194), (62, 206), (62, 220), (88, 226), (138, 224), (184, 227), (208, 221), (208, 210), (208, 200)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 6) Transversal Leste (Cais → Floresta Sul → Clareira da Lua → Trilha Norte → Colinas)
    r.path([(208, 200), (200, 176), (206, 158), (198, 134), (202, 112), (208, 90), (202, 72), (196, 48), (196, 22)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 7) Trilha Sul da Floresta (Transversal Oeste → Floresta Sul → ponte do Riacho → Pedra do Uivo)
    r.path([(116, 158), (148, 162), (178, 154), (206, 158), (220, 156), (228, 156), (254, 152), (272, 136), (282, 116)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # 8) Trilha Norte da Floresta (Bosque das Frutíferas → Transversal Leste → ponte do Riacho → Toca do Urso)
    r.path([(126, 74), (156, 68), (182, 76), (202, 72), (220, 74), (228, 74), (250, 71), (268, 76)],
           ground="=", width=2, clear=1, bridge_over_water=True)

    # Reforça pontes de pedra largas sobre o Rio Claro (em x≈62 e x≈208) e Riacho (z≈74, 114, 156)
    for x0, x1 in [(60, 65), (206, 211)]:
        sel = river.copy()
        sel[:, :x0] = False
        sel[:, x1:] = False
        r.ground[sel] = "#"
        r.obj[sel] = ""
    for z0, z1 in [(72, 77), (112, 117), (154, 159)]:
        sel = creek.copy()
        sel[:z0, :] = False
        sel[z1:, :] = False
        r.ground[sel] = "#"
        r.obj[sel] = ""

    # --- clareiras (marcos) --------------------------------------------------
    landmarks = [
        (47, 152, 8),    # Campos / Galinheiro da Marta (logo ao sul do portão)
        (34, 154, 5),    # Curral
        (114, 114, 7),   # Toco Grande (Orla)
        (126, 74, 7),    # Bosque das Frutíferas
        (172, 122, 6),   # Posto de suprimento abandonado
        (202, 112, 8),   # Clareira da Lua (Bruxa)
        (268, 76, 6),    # Toca do Urso / Colmeias
        (282, 116, 10),  # Pedra do Uivo (chefe + rito)
        (50, 28, 8),     # Pedreira abandonada
        (160, 26, 8),    # Mirante (posto de vigia)
        (258, 30, 7),    # Mina rasa
        (208, 204, 6),   # Cais do Pescador
    ]
    for x, z, rad in landmarks:
        d = r.disc(x, z, rad)
        r.keep_clear |= d
        r.obj[d & (r.obj != "H")] = ""
        if (x, z) in [(114, 114), (202, 112), (282, 116)]:
            r.ground[d & (r.ground != "~") & (r.ground != "=") & (r.ground != "#")] = "."

    # Limpa vegetação sobre trilhas/clareiras fora da vila e sobre água
    r.obj[r.keep_clear & np.isin(r.obj, ["O", "T", "F", "b", "B"]) & (r.zone != VILA)] = ""
    r.obj[r.ground == "~"] = ""
    # Garante área livre para todos os aldeões (casa e rota) e estações
    for a in r.ent["aldeoes"]:
        for tx, tz in [a["casa"]] + a["rota"]:
            if r.obj[tz, tx] not in ("", "b", "B"):
                r.obj[tz, tx] = ""
    # Limpa área imediata das estações de ofício na Rua do Ofício
    for sx, sz in [(60, 101), (65, 101), (70, 101), (64, 104)]:
        r.obj[sz - 1:sz + 2, sx - 1:sx + 2] = np.where(r.obj[sz - 1:sz + 2, sx - 1:sx + 2] == "H", "H", "")

    # --- densidade da máscara de spawn (agora inclui Campos e Colinas!) ------
    base = {
        ORLA: 175,
        MATA: 205,
        PINHEIRAL: 195,
        CAMPOS: 110,
        COLINAS: 135,
    }
    for zid, v in base.items():
        m = r.zone == zid
        r.density[m] = np.clip(v * (0.55 + 0.6 * patches[m]), 0, 255).astype(np.uint8)
    # Zona calma perto dos portões da vila e nos Campos da Marta
    calm = r.disc(vx1, 112, 14) | r.disc(47, vz1 + 8, 16) | r.disc(47, vz0 - 4, 10)
    r.density[calm] = (r.density[calm] * 0.35).astype(np.uint8)
    r.density[r.zone == VILA] = 0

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
    save(colorize(r.obj, dict(obj_pal), alpha_empty=True), "objetos.png")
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
