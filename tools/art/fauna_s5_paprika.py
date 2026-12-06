"""Publica o catálogo completo da Fauna Região Inicial 1–15 (Síntese 5 · 72 ppu) + Escada
Evolutiva da Contaminação do Estilhaço (Lobo, Javali e Corvo × Saudável → Quebrado →
Estilhaçado → Cindido) na página `Fauna` (`vbmpc6t6h7`) do Art Board Paprika (`2q7vet1rhb`).

Uso (com o Paprika rodando em http://localhost:4777/mcp):
    python3 tools/art/fauna_s5_paprika.py
"""
from __future__ import annotations

import base64
import json
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
S5_DIR = ROOT / "docs/arte/fauna/sintese5"
PROG_PNG = ROOT / "docs/arte/fauna/prancha_progressao_estilhaco_completa.png"
VALIDATION_PNG = ROOT / "docs/arte/fauna/prancha_fauna_regiao_inicial.png"

URL = "http://localhost:4777/mcp"
WS_ID = "2q7vet1rhb"
PAGE_ID = "vbmpc6t6h7"
BATCH = "fauna-sintese5-estilhaco-completo"

COLS_X = [40, 425, 810, 1195]
CARD_W, CARD_H = 365, 380
GROUND_Y = 324

SECTIONS = [
    {
        "id": "sec1",
        "title": "1 · FAUNA SILVESTRE & AVES — REGIÃO INICIAL (8 ESPÉCIES · 72 PPU · ESCALA 2×)",
        "color": "#7ef0e0",
        "stroke": "#2fb8b4",
        "sub_color": "#7ef0e0",
        "y_lbl": 176,
        "rows": [
            [
                ("veado",   "Veado",         "Cervídeo · FAU-12 · Clareira",       (92, 120),  (46, 112), "69×104"),
                ("raposa",  "Raposa",        "Canídeo · FAU-03 · Pinheiral",       (88, 68),   (44, 61),  "71×50"),
                ("coruja",  "Coruja (Bufo)", "Strigiforme · FAU-02 · Noturna",     (56, 56),   (28, 50),  "29×45"),
                ("corvo",   "Corvo",         "Corvídeo · FAU-01 · Necrófago",      (56, 56),   (28, 50),  "41×36"),
            ],
            [
                ("galinha", "Galinha",       "Galiforme · FAU-16 · Vila/Campos",   (48, 48),   (24, 42),  "24×30"),
                ("passaro", "Pássaro",       "Passeriforme · FAU-11 · Vila/Orla",  (48, 48),   (24, 42),  "29×28"),
                ("coelho",  "Coelho",        "Lagomorfo · FAU-09 · Campos",        (48, 48),   (24, 42),  "32×34"),
                ("esquilo", "Esquilo",       "Roedor · FAU-10 · Pinheiral",        (48, 48),   (24, 42),  "30×34"),
            ],
        ],
    },
    {
        "id": "sec2",
        "title": "2 · PREDADORES & FAUNA HOSTIL / CAÇA (4 ESPÉCIES · 72 PPU · ESCALA 2×)",
        "color": "$latao_300",
        "stroke": "$latao_700",
        "sub_color": "$latao_300",
        "y_lbl": 1006,
        "rows": [
            [
                ("lobo",   "Lobo",           "Canídeo · FAU-05 · BOM P0",          (104, 84),  (52, 76),  "87×65"),
                ("urso",   "Urso",           "Ursídeo · FAU-15 · Predador Grande", (116, 104), (58, 96),  "97×86"),
                ("javali", "Javali",         "Suídeo · FAU-14 · Territorial/Bruto",(88, 74),   (44, 67),  "68×58"),
                ("cobra",  "Cobra (Víbora)", "Ofídio · FAU-13 · Peçonhenta",       (68, 58),   (34, 51),  "49×41"),
            ],
        ],
    },
    {
        "id": "sec3",
        "title": "3 · CHEFE & VARIANTES DA MATILHA — PEDRA DO UIVO, ORLA E PINHEIRAL (4 CRIATURAS · 72 PPU · 2×)",
        "color": "#ff9d8f",
        "stroke": "$rar_reliquia_aro",
        "sub_color": "#ff9d8f",
        "y_lbl": 1446,
        "rows": [
            [
                ("cinzento",        "O Cinzento",      "Chefe nv 15 · INI-12 · Pedra do Uivo", (148, 114), (74, 106), "132×94"),
                ("lobo_alfa",       "Lobo Alfa",       "Líder de Matilha · INI-01 (+30% HP)",  (104, 90),  (52, 82),  "79×73"),
                ("lobo_jovem",      "Lobo Jovem",      "Orla nv 2–3 · INI-02 · Sem Matilha",   (76, 66),   (38, 59),  "55×49"),
                ("lobo_chamuscado", "Lobo Chamuscado", "Missão · INI-13 · Cinza no Pelo",      (104, 84),  (52, 76),  "86×64"),
            ],
        ],
    },
    {
        "id": "sec4",
        "title": "4 · CONTAMINAÇÃO DO ESTILHAÇO — ESCADA EVOLUTIVA COMPLETA (LOBO · JAVALI · CORVO × SAUDÁVEL → QUEBRADO → ESTILHAÇADO → CINDIDO)",
        "color": "#7ef0e0",
        "stroke": "#2fb8b4",
        "sub_color": "#7ef0e0",
        "y_lbl": 1886,
        "rows": [
            [
                ("lobo",             "Lobo · Grau 0 (Saudável)",    "Referência · Orgânico intacto",              (104, 84), (52, 76), "87×65"),
                ("lobo_quebrado",    "Lobo · Grau 1 (Quebrado)",    "Esquálido · pele seca · fissuras cianas",    (104, 84), (52, 76), "87×64"),
                ("lobo_estilhacado", "Lobo · Grau 2 (Estilhaçado)", "Semi-mumificado · ossos + cristais cianos",  (108, 90), (54, 82), "88×70"),
                ("lobo_cindido",     "Lobo · Grau 3 (Cindido)",     "Carcaça fendida · núcleo ciano · esqueleto", (108, 90), (54, 82), "90×69"),
            ],
            [
                ("javali",             "Javali · Grau 0 (Saudável)",    "Referência · Orgânico intacto",              (88, 74), (44, 67), "68×58"),
                ("javali_quebrado",    "Javali · Grau 1 (Quebrado)",    "Esquálido · costelas sob pele · fissuras",   (88, 74), (44, 67), "68×58"),
                ("javali_estilhacado", "Javali · Grau 2 (Estilhaçado)", "Semi-mumificado · costelas + cristais",      (88, 82), (44, 75), "70×64"),
                ("javali_cindido",     "Javali · Grau 3 (Cindido)",     "Crânio + presas · tórax oco · núcleo ciano", (88, 82), (44, 75), "69×62"),
            ],
            [
                ("corvo",             "Corvo · Grau 0 (Saudável)",    "Referência · Plumagem intacta",              (56, 56), (28, 50), "41×36"),
                ("corvo_quebrado",    "Corvo · Grau 1 (Quebrado)",    "Muda seca · pele exposta · veias cianas",    (56, 56), (28, 50), "41×36"),
                ("corvo_estilhacado", "Corvo · Grau 2 (Estilhaçado)", "Semi-mumificado · peito ósseo + cristais",   (56, 56), (28, 50), "44×42"),
                ("corvo_cindido",     "Corvo · Grau 3 (Cindido)",     "Carcaça aviar fendida · núcleo · esqueleto", (56, 56), (28, 50), "43×38"),
            ],
        ],
    },
]


class Paprika:
    def __init__(self) -> None:
        self.sid: str | None = None
        self.next_id = 1
        self._post({
            "jsonrpc": "2.0", "id": 0, "method": "initialize",
            "params": {
                "protocolVersion": "2025-06-18",
                "capabilities": {},
                "clientInfo": {"name": "fauna-s5-sync", "version": "4"},
            },
        })
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def _post(self, body: dict) -> dict:
        headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
        if self.sid:
            headers["Mcp-Session-Id"] = self.sid
        req = urllib.request.Request(URL, json.dumps(body).encode(), headers)
        with urllib.request.urlopen(req, timeout=120) as resp:
            self.sid = resp.headers.get("Mcp-Session-Id") or self.sid
            raw = resp.read().decode("utf-8", errors="replace").strip()
        if not raw:
            return {}
        if raw.startswith("{"):
            return json.loads(raw)
        for line in reversed(raw.splitlines()):
            if line.startswith("data:"):
                payload = line[5:].strip()
                if payload:
                    return json.loads(payload)
        return {}

    def call(self, name: str, args: dict) -> dict:
        self.next_id += 1
        res = self._post({
            "jsonrpc": "2.0", "id": self.next_id, "method": "tools/call",
            "params": {"name": name, "arguments": args},
        })
        if "error" in res:
            raise RuntimeError(f"{name}: {res['error']}")
        result = res["result"]
        if result.get("isError"):
            raise RuntimeError(f"{name}: {result['content'][0].get('text')}")
        return result


def data_url(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def main() -> None:
    p = Paprika()

    page_data = p.call("get_nodes", {"workspaceId": WS_ID, "ids": [PAGE_ID]})["structuredContent"]["nodes"][0]
    old_children = page_data.get("children", [])
    if old_children:
        p.call("delete_nodes", {
            "workspaceId": WS_ID,
            "ids": old_children,
            "batch": BATCH,
            "label": "Atualizar página Fauna com escada completa do Estilhaço (Lobo, Javali e Corvo)",
        })

    nodes = [
        {
            "id": "fauna_s5_header",
            "type": "frame",
            "name": "Header · Fauna Região Inicial (Síntese 5 · 72 ppu)",
            "x": 40, "y": 40, "width": 1520, "height": 108,
            "fill": "#281d17",
            "stroke": {"color": "$latao_300", "width": 2},
            "radius": 10, "clip": True,
            "layout": {"mode": "column", "gap": 6, "padding": [16, 24, 16, 24], "align": "start", "justify": "start", "wrap": False},
            "children": [
                {
                    "id": "fauna_s5_hdr_t", "type": "text", "name": "titulo",
                    "text": "FAUNA & BESTIÁRIO — REGIÃO INICIAL 1–15 · CONCEITO SÍNTESE 5 (72 PPU)",
                    "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 22, "fontWeight": 700,
                    "lineHeight": 1.35, "color": "$latao_300",
                },
                {
                    "id": "fauna_s5_hdr_s", "type": "text", "name": "sub",
                    "text": "25 criaturas ativas: 12 espécies naturais + 4 variantes da matilha/chefe + 9 graus evolutivos do Estilhaço (Lobo, Javali e Corvo × Quebrado → Estilhaçado → Cindido) · vista 3/4 (sl) em 2×.",
                    "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400,
                    "lineHeight": 1.4, "color": "#e9dfc6",
                },
                {
                    "id": "fauna_s5_hdr_n", "type": "text", "name": "nota",
                    "text": "realismo=realista · paleta=paleta_itens.gpl (0 cores fora) · alfa=binário · luz alto-esquerda · contorno seletivo #17100f · auditoria pixely: 25/25 com 0 defeitos confirmados.",
                    "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 400,
                    "lineHeight": 1.4, "color": "#7ef0e0",
                },
            ],
        },
    ]

    sprite_jobs = []
    for sec in SECTIONS:
        nodes.append({
            "id": f"fauna_s5_{sec['id']}_lbl",
            "type": "text",
            "name": f"{sec['id']}_lbl",
            "x": 40, "y": sec["y_lbl"],
            "text": sec["title"],
            "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
            "lineHeight": 1.4, "color": sec["color"],
        })
        for r_idx, row in enumerate(sec["rows"]):
            cy = sec["y_lbl"] + 30 + r_idx * (CARD_H + 20)
            for c_idx, (sid, nome, sub, fsize, pivot, bbox_str) in enumerate(row):
                cx = COLS_X[c_idx]
                card_key = f"{sec['id']}_{sid}" if sec["id"] == "sec4" else sid
                card_id = f"fauna_s5_card_{card_key}"
                if sid in ("lobo", "cinzento") and sec["id"] != "sec4":
                    stroke_c, sub_c = "$rar_reliquia_aro", "#ff9d8f"
                elif sid.endswith("_cindido"):
                    stroke_c, sub_c = "$rar_reliquia_aro", "#ff9d8f"
                elif sec["id"] == "sec4" and c_idx == 0:
                    stroke_c, sub_c = "$latao_700", "$latao_300"
                else:
                    stroke_c, sub_c = sec["stroke"], sec["sub_color"]
                nodes.append({
                    "id": card_id,
                    "type": "frame",
                    "name": f"Síntese 5 · {nome}",
                    "x": cx, "y": cy, "width": CARD_W, "height": CARD_H,
                    "fill": "#26201c",
                    "stroke": {"color": stroke_c, "width": 2},
                    "radius": 8, "clip": True,
                    "children": [
                        {"id": f"fauna_s5_t_{card_key}", "type": "text", "name": "t", "x": 14, "y": 12,
                         "text": nome, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700, "color": "#f4ecdc"},
                        {"id": f"fauna_s5_s_{card_key}", "type": "text", "name": "s", "x": 14, "y": 32,
                         "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 400, "color": sub_c},
                        {"id": f"fauna_s5_p_{card_key}", "type": "frame", "name": "palco", "x": 12, "y": 54,
                         "width": 341, "height": 288, "fill": "#221d1a", "radius": 6},
                        {"id": f"fauna_s5_m_{card_key}", "type": "text", "name": "meta", "x": 14, "y": 354,
                         "text": f"{fsize[0]}×{fsize[1]} · silhueta {bbox_str} · pivô ({pivot[0]},{pivot[1]}) · 72 ppu · 2×",
                         "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
                    ],
                })
                sx = (CARD_W - fsize[0] * 2) // 2
                sy = GROUND_Y - pivot[1] * 2
                sprite_jobs.append((f"{card_key}_s5", card_id, S5_DIR / f"{sid}.png", sx, sy))

    # Sec 4 has 3 rows: y = 1916, 2316, 2716 -> ends at 3096
    nota_y = 3124
    nodes.append({
        "id": "fauna_s5_est_nota", "type": "frame", "name": "Diretriz · Contaminação do Estilhaço",
        "x": 40, "y": nota_y, "width": 1520, "height": 176,
        "fill": "#281d17", "stroke": {"color": "#2fb8b4", "width": 2}, "radius": 8, "clip": True,
        "layout": {"mode": "column", "gap": 8, "padding": [18, 24, 18, 24], "align": "start", "justify": "start", "wrap": False},
        "children": [
            {"id": "fauna_s5_est_nt", "type": "text", "name": "h",
             "text": "DIRETRIZ APROVADA · ESCADA EVOLUTIVA DA CONTAMINAÇÃO DO ESTILHAÇO (DECOMPOSIÇÃO SECA / MUMIFICADA · ZERO SANGUE/GORE · V4)",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 14, "fontWeight": 700, "color": "#7ef0e0"},
            {"id": "fauna_s5_est_n1", "type": "text", "name": "b1", "width": 1468,
             "text": "• Grau 1 · Quebrado (substitui 'Marcado'): bicho ainda orgânico, porém esquálido e ressecado — costelas/muda sob pele seca, postura cansada e fissuras finas de Corrente ciana.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400, "lineHeight": 1.4, "color": "#e9dfc6"},
            {"id": "fauna_s5_est_n2", "type": "text", "name": "b2", "width": 1468,
             "text": "• Grau 2 · Estilhaçado: aspecto semi-mumificado — carne/plumagem seca retraída revelando costelas, escápula e mandíbula secas, com lascas geométricas de cristal ciano irrompendo do dorso.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400, "lineHeight": 1.4, "color": "#e9dfc6"},
            {"id": "fauna_s5_est_n3", "type": "text", "name": "b3", "width": 1468,
             "text": "• Grau 3 · Cindido: carcaça esquelética/mumificada literalmente partida em segmentos, mantida unida por um núcleo ciano dentro da caixa torácica oca e filamentos de Corrente atravessando fendas abertas.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400, "lineHeight": 1.4, "color": "#ff9d8f"},
        ],
    })

    prog_y = nota_y + 200
    val_lbl_y = prog_y + 1250
    nodes.append({
        "id": "fauna_s5_val_lbl", "type": "text", "name": "val_lbl",
        "x": 40, "y": val_lbl_y,
        "text": "5 · VALIDAÇÃO TÉCNICA GERAL — 25 CRIATURAS A 72 PPU COM VAGANTE · SILHUETA PURA 1× · LUMINÂNCIA 1×",
        "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
        "lineHeight": 1.4, "color": "$latao_300",
    })

    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "nodes": nodes,
        "place": "none",
        "upsert": True,
        "batch": BATCH,
        "label": "Fauna Síntese 5 + Escada Completa do Estilhaço",
    })

    for name, parent_id, png_path, x, y in sprite_jobs:
        res = p.call("import_sprite", {
            "workspaceId": WS_ID,
            "parentId": parent_id,
            "name": name,
            "src": data_url(png_path),
            "pixelScale": 2,
            "place": "none",
            "x": x,
            "y": y,
            "batch": BATCH,
        })
        sid = res.get("structuredContent", {}).get("spriteId")
        print(f"imported {name:28s} -> {sid} @({x},{y})")

    r_prog = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(PROG_PNG),
        "rendering": "pixelated",
        "width": 1520,
        "place": "none",
        "x": 40,
        "y": prog_y,
        "batch": BATCH,
    })
    prog_id = r_prog.get("structuredContent", {}).get("ids", [None])[0]
    if prog_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": prog_id, "props": {"name": "Prancha · Escada Completa do Estilhaço (Lobo, Javali e Corvo · 4 Graus)"}}],
            "batch": BATCH,
        })

    r_val = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(VALIDATION_PNG),
        "rendering": "pixelated",
        "width": 1520,
        "place": "none",
        "x": 40,
        "y": val_lbl_y + 30,
        "batch": BATCH,
    })
    val_id = r_val.get("structuredContent", {}).get("ids", [None])[0]
    if val_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": val_id, "props": {"name": "Prancha · Validação Geral Fauna Região Inicial (25 Criaturas · 72 ppu)"}}],
            "batch": BATCH,
        })

    # -----------------------------------------------------------------------
    # SEÇÃO 6 · ROSA DOS VENTOS COMPLETA (8 DIREÇÕES AO VIVO) — LOBO FAU-05 · P0
    # -----------------------------------------------------------------------
    anim_base = ROOT / "docs/arte/fauna/animacoes_8dir"
    strips_dir = anim_base / "paprika_strips"
    sec6_lbl_y = val_lbl_y + 30 + 1140 + 44  # 5788

    sec6_nodes = [
        {
            "id": "fauna_s5_sec6_lbl", "type": "text", "name": "sec6_lbl",
            "x": 40, "y": sec6_lbl_y,
            "text": "6 · ROSA DOS VENTOS AO VIVO (8 DIREÇÕES) — LOBO (FAU-05 · P0 · CONCEPT-PIXEL CUTOUT RIG · 120×96 · 120 QUADROS · 0 PX DIFF EM SL)",
            "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
            "lineHeight": 1.4, "color": "#7ef0e0",
        },
    ]

    # Rosa dos Ventos 3×3 (largura 1520 = 3 cards de 492 + 2 gaps de 22)
    ROSA_W = 492
    ROSA_H = 286
    ROSA_X = [40, 40 + ROSA_W + 22, 40 + 2 * (ROSA_W + 22)]
    rosa_y0 = sec6_lbl_y + 30
    rosa_cells = [
        # (row, col, dir, title, sub, stroke_c, sub_c)
        (0, 0, "no", "NO · Noroeste (6q)", "3/4 Costas Esq · Relight alto-esquerda", "$latao_700", "$latao_300"),
        (0, 1, "n",  "N · Norte / Costas (6q)", "Turnaround pintado · trote simétrico", "#2fb8b4", "#7ef0e0"),
        (0, 2, "nl", "NL · Nordeste (6q)", "3/4 Costas Dir · turnaround pintado", "#2fb8b4", "#7ef0e0"),
        (1, 0, "o",  "O · Oeste / Perfil Esq (6q)", "Perfil Esq · Relight alto-esquerda", "$latao_700", "$latao_300"),
        (1, 2, "l",  "L · Leste / Perfil Dir (6q)", "Perfil Dir · turnaround pintado", "#2fb8b4", "#7ef0e0"),
        (2, 0, "so", "SO · Sudoeste (6q)", "3/4 Frente Esq · 7 subpartes + Relight", "$latao_700", "$latao_300"),
        (2, 1, "s",  "S · Sul / Frente (6q)", "Turnaround pintado · rosto & peito", "#2fb8b4", "#7ef0e0"),
        (2, 2, "sl", "SL · Sudeste · REF (6q · 0 px diff)", "Conceito aprovado exato · 7 subpartes", "$rar_reliquia_aro", "#ff9d8f"),
    ]
    anim_jobs = []
    for rr, cc, d, title, sub, sc_col, sub_col in rosa_cells:
        cx = ROSA_X[cc]
        cy = rosa_y0 + rr * (ROSA_H + 18)
        cid = f"fauna_s5_rosa_lobo_{d}"
        sec6_nodes.append({
            "id": cid, "type": "frame", "name": f"Rosa · Lobo andar_{d}",
            "x": cx, "y": cy, "width": ROSA_W, "height": ROSA_H,
            "fill": "#26201c", "stroke": {"color": sc_col, "width": 2},
            "radius": 8, "clip": True,
            "children": [
                {"id": f"{cid}_t", "type": "text", "name": "t", "x": 16, "y": 10,
                 "text": title, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 14, "fontWeight": 700, "color": "#f4ecdc"},
                {"id": f"{cid}_s", "type": "text", "name": "s", "x": 16, "y": 30,
                 "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 400, "color": sub_col},
                {"id": f"{cid}_p", "type": "frame", "name": "palco", "x": 14, "y": 50,
                 "width": ROSA_W - 28, "height": 206, "fill": "#221d1a", "radius": 6},
                {"id": f"{cid}_m", "type": "text", "name": "meta", "x": 16, "y": 263,
                 "text": f"andar_{d} · 120×96 · 2× · normal_map OK · pixely 0 defeitos",
                 "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })
        anim_jobs.append((f"lobo_andar_{d}", cid, strips_dir / f"lobo_andar_{d}.png", 120, 96, 126, 56, 120, f"andar_{d}", 6, 2))

    # Centro da Rosa (1, 1): Painel de resumo 8 direções + 12 espécies
    sec6_nodes.append({
        "id": "fauna_s5_rosa_center", "type": "frame", "name": "Rosa · Centro · Resumo 12/12",
        "x": ROSA_X[1], "y": rosa_y0 + (ROSA_H + 18), "width": ROSA_W, "height": ROSA_H,
        "fill": "#281d17", "stroke": {"color": "$latao_300", "width": 2}, "radius": 8, "clip": True,
        "layout": {"mode": "column", "gap": 8, "padding": [18, 22, 18, 22], "align": "start", "justify": "start", "wrap": False},
        "children": [
            {"id": "fauna_s5_rc_h", "type": "text", "name": "h",
             "text": "ROSA DOS VENTOS · 8 DIREÇÕES · 72 PPU",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 14, "fontWeight": 700, "color": "$latao_300"},
            {"id": "fauna_s5_rc_b1", "type": "text", "name": "b1", "width": ROSA_W - 44,
             "text": "• 12/12 espécies base concluídas em 8 direções (S, SL, L, NL, N, NO, O, SO): 96 vistas pintadas, 1.144 quadros e 256 tags canônicas.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400, "lineHeight": 1.4, "color": "#e9dfc6"},
            {"id": "fauna_s5_rc_b2", "type": "text", "name": "b2", "width": ROSA_W - 44,
             "text": "• 0 px diff garantido na pose neutra SL em todas as 12 espécies. SO/O/NO re-iluminados com luz única no alto-esquerda.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 12, "fontWeight": 400, "lineHeight": 1.4, "color": "#e9dfc6"},
            {"id": "fauna_s5_rc_b3", "type": "text", "name": "b3", "width": ROSA_W - 44,
             "text": "• Auditoria pixely v0.4.0: 12/12 com 0 defeitos confirmados, 0 cores fora de paleta_itens.gpl, alfa binário, normal_map_valido=true e 0 bordas cortadas.",
             "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 700, "lineHeight": 1.4, "color": "#7ef0e0"},
        ],
    })

    # Faixa 6B: Ataque do Lobo ao vivo (4 direções cardinais/ref: S, SL, L, N)
    atk_y = rosa_y0 + 3 * (ROSA_H + 18) + 8
    atk_specs = [
        ("s",  "S · Ataque Frente (5q)", "Investida frontal · 0 defeitos"),
        ("sl", "SL · Ataque 3/4 (5q · presas)", "Preparo 0,45 s → bote → mordida"),
        ("l",  "L · Ataque Perfil (5q)", "Avanço lateral + recuo elástico"),
        ("n",  "N · Ataque Costas (5q)", "Bote para o norte · cauda tensa"),
    ]
    for ci, (d, title, sub) in enumerate(atk_specs):
        cx = COLS_X[ci]
        cid = f"fauna_s5_lobo_atk_{d}"
        sec6_nodes.append({
            "id": cid, "type": "frame", "name": f"Ataque · Lobo atacar_{d}",
            "x": cx, "y": atk_y, "width": CARD_W, "height": 276,
            "fill": "#26201c", "stroke": {"color": "$rar_reliquia_aro", "width": 2},
            "radius": 8, "clip": True,
            "children": [
                {"id": f"{cid}_t", "type": "text", "name": "t", "x": 14, "y": 10,
                 "text": title, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 14, "fontWeight": 700, "color": "#f4ecdc"},
                {"id": f"{cid}_s", "type": "text", "name": "s", "x": 14, "y": 30,
                 "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 400, "color": "#ff9d8f"},
                {"id": f"{cid}_p", "type": "frame", "name": "palco", "x": 12, "y": 50,
                 "width": CARD_W - 24, "height": 198, "fill": "#221d1a", "radius": 6},
                {"id": f"{cid}_m", "type": "text", "name": "meta", "x": 14, "y": 254,
                 "text": f"atacar_{d} · 120×96 · 2× · normal_map OK · pixely 0 defeitos",
                 "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })
        anim_jobs.append((f"lobo_atacar_{d}", cid, strips_dir / f"lobo_atacar_{d}.png", 120, 96, 62, 54, 130, f"atacar_{d}", 5, 2))

    # -----------------------------------------------------------------------
    # SEÇÃO 7 · TODA A FAUNA BASE EM 8 DIREÇÕES — 12 ESPÉCIES AO VIVO + MATRIZ 12×8
    # -----------------------------------------------------------------------
    sec7_lbl_y = atk_y + 276 + 44
    sec6_nodes.append({
        "id": "fauna_s5_sec7_lbl", "type": "text", "name": "sec7_lbl",
        "x": 40, "y": sec7_lbl_y,
        "text": "7 · TODA A FAUNA BASE ANIMADA (12 ESPÉCIES · 8 DIREÇÕES · 96 VISTAS · 1.144 QUADROS · 256 TAGS · PIXELY v0.4.0 12/12)",
        "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
        "lineHeight": 1.4, "color": "$latao_300",
    })

    all12_specs = [
        # (sp, titulo, acao, nq, dur, fw, fh, scale, sub)
        ("lobo",    "Lobo (FAU-05)",          "andar_sl", 6, 120, 120,  96, 2, "120q · 24 tags · parado/andar/atacar × 8dir"),
        ("urso",    "Urso Pardo (FAU-06)",    "andar_sl", 6, 145, 136, 116, 2, "120q · 24 tags · parado/andar/atacar × 8dir"),
        ("javali",  "Javali (FAU-07)",        "andar_sl", 6, 125, 108,  88, 2, "120q · 24 tags · parado/andar/atacar × 8dir"),
        ("veado",   "Veado-Galheiro (FAU-01)","andar_sl", 6, 135, 112, 132, 2, "80q · 16 tags · parado/andar × 8dir"),
        ("raposa",  "Raposa (FAU-02)",        "andar_sl", 6, 115, 104,  80, 2, "120q · 24 tags · parado/andar/atacar × 8dir"),
        ("cobra",   "Víbora (FAU-11)",        "andar_sl", 4, 150,  88,  72, 2, "104q · 24 tags · parado/andar/atacar × 8dir"),
        ("coruja",  "Coruja (FAU-03)",        "voar_sl",  4, 130,  72,  72, 2, "96q · 24 tags · parado/andar/voar × 8dir"),
        ("corvo",   "Corvo (FAU-04)",         "voar_sl",  4, 125,  72,  72, 2, "96q · 24 tags · parado/andar/voar × 8dir"),
        ("galinha", "Galinha (FAU-08)",       "andar_sl", 4, 140,  64,  64, 3, "64q · 16 tags · parado/andar × 8dir"),
        ("passaro", "Pássaro (FAU-12)",       "voar_sl",  4, 115,  64,  64, 3, "96q · 24 tags · parado/andar/voar × 8dir"),
        ("coelho",  "Coelho (FAU-09)",        "andar_sl", 4, 130,  64,  64, 3, "64q · 16 tags · parado/andar × 8dir"),
        ("esquilo", "Esquilo (FAU-10)",       "andar_sl", 4, 125,  64,  64, 3, "64q · 16 tags · parado/andar × 8dir"),
    ]
    grid7_y0 = sec7_lbl_y + 30
    CARD7_H = 296
    for idx12, (sp, title, act, nq, dur, fw, fh, sc, sub) in enumerate(all12_specs):
        rr = idx12 // 4
        cc = idx12 % 4
        cx = COLS_X[cc]
        cy = grid7_y0 + rr * (CARD7_H + 18)
        cid = f"fauna_s5_8dir_live_{sp}"
        stroke_c = "$rar_reliquia_aro" if sp in ("lobo", "urso", "javali", "cobra") else ("#2fb8b4" if sp in ("coruja", "corvo", "passaro") else "$latao_700")
        sub_c = "#ff9d8f" if sp in ("lobo", "urso", "javali", "cobra") else ("#7ef0e0" if sp in ("coruja", "corvo", "passaro") else "$latao_300")
        sec6_nodes.append({
            "id": cid, "type": "frame", "name": f"8Dir Ao Vivo · {title}",
            "x": cx, "y": cy, "width": CARD_W, "height": CARD7_H,
            "fill": "#26201c", "stroke": {"color": stroke_c, "width": 2},
            "radius": 8, "clip": True,
            "children": [
                {"id": f"{cid}_t", "type": "text", "name": "t", "x": 14, "y": 10,
                 "text": f"{title} · {act}", "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 13, "fontWeight": 700, "color": "#f4ecdc"},
                {"id": f"{cid}_s", "type": "text", "name": "s", "x": 14, "y": 29,
                 "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": sub_c},
                {"id": f"{cid}_p", "type": "frame", "name": "palco", "x": 12, "y": 48,
                 "width": CARD_W - 24, "height": 220, "fill": "#221d1a", "radius": 6},
                {"id": f"{cid}_m", "type": "text", "name": "meta", "x": 14, "y": 274,
                 "text": f"{fw}×{fh} · {sc}× · 0 px diff · normal_map OK · pixely 0 def.",
                 "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })
        sx = int((CARD_W - fw * sc) // 2)
        sy = int(48 + (220 - fh * sc) // 2)
        if sp == "veado":
            # 132*2=264; fit inside 220 stage slightly cropped at top margin or use 1x? Use 1x? Wait: 132*1.5 not integer -> align bottom at y=262 (sy=48-24) clip keeps clean
            sy = 264 - fh * sc
        anim_jobs.append((f"live_{sp}_{act}", cid, strips_dir / f"{sp}_{act}.png", fw, fh, sx, sy, dur, act, nq, sc))

    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "nodes": sec6_nodes,
        "place": "none",
        "upsert": True,
        "batch": BATCH,
        "label": "Seção 6 & 7 · Rosa dos Ventos completa (8 direções · 12 espécies base)",
    })

    for name, parent_id, png_path, fw, fh, x, y, dur, tag_name, nframes, sc in anim_jobs:
        res = p.call("import_sprite", {
            "workspaceId": WS_ID,
            "parentId": parent_id,
            "name": name,
            "src": data_url(png_path),
            "slice": {"width": fw, "height": fh, "count": nframes},
            "duration": dur,
            "tags": [{"name": tag_name, "from": 0, "to": nframes - 1, "direction": "forward"}],
            "pixelScale": sc,
            "place": "none",
            "x": x,
            "y": y,
            "batch": BATCH,
        })
        sid = res.get("structuredContent", {}).get("spriteId")
        print(f"imported 8dir anim {name:22s} ({nframes}q · {fw}x{fh}@{sc}x) -> {sid} @({x},{y})")

    # Prancha Matriz Completa 12×8 (96 vistas em escala uniforme 2×)
    mat_y = grid7_y0 + 3 * (CARD7_H + 18) + 20
    mat_png = anim_base / "prancha_fauna_8dir_completa.png"
    r_mat = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(mat_png),
        "rendering": "pixelated",
        "width": 1520,
        "place": "none",
        "x": 40,
        "y": mat_y,
        "batch": BATCH,
    })
    mat_id = r_mat.get("structuredContent", {}).get("ids", [None])[0]
    if mat_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": mat_id, "props": {"name": "Prancha · Matriz Completa 12 Espécies × 8 Direções (96 Vistas · 72 ppu · 2×)"}}],
            "batch": BATCH,
        })

    # Prancha de Contato do Lobo (8× caminhada + 4× ataque)
    lobo_sheet_png = anim_base / "lobo/prancha_lobo_8dir_cutout.png"
    r_pil = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(lobo_sheet_png),
        "rendering": "pixelated",
        "width": 1020,
        "place": "none",
        "x": 40,
        "y": mat_y + 1120,
        "batch": BATCH,
    })
    pil_id = r_pil.get("structuredContent", {}).get("ids", [None])[0]
    if pil_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": pil_id, "props": {"name": "Prancha · Lobo (FAU-05) · 8 Direções Caminhada + 4 Direções Ataque (Concept-Pixel Cutout Rig)"}}],
            "batch": BATCH,
        })

    # -----------------------------------------------------------------------
    # SEÇÃO 8 · VARIANTES DE MATILHA & CHEFE EM 8 DIREÇÕES (4/4 AO VIVO + MATRIZ 4×8)
    # -----------------------------------------------------------------------
    sec8_lbl_y = mat_y + 1120 + 1500 + 44
    sec8_nodes = [
        {
            "id": "fauna_s5_sec8_lbl", "type": "text", "name": "sec8_lbl",
            "x": 40, "y": sec8_lbl_y,
            "text": "8 · VARIANTES DE MATILHA & CHEFE EM 8 DIREÇÕES (4/4 CONCLUÍDAS & EXPORTADAS PARA GODOT · 480 QUADROS · 96 TAGS · PIXELY 0 DEFEITOS)",
            "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
            "lineHeight": 1.4, "color": "#ff9d8f",
        },
    ]
    pack4_specs = [
        ("cinzento",        "O Cinzento (Chefe)",    "andar_sl", 6, 140, 168, 128, 2, "120q · 24t · chefe direwolf cicatrizado"),
        ("lobo_alfa",       "Lobo Alfa (Matilha)",   "andar_sl", 6, 125, 124, 104, 2, "120q · 24t · juba escura + olhos âmbar"),
        ("lobo_chamuscado", "Lobo Chamuscado",       "andar_sl", 6, 120, 120,  96, 2, "120q · 24t · pelagem fuligem/cinzas"),
        ("lobo_jovem",      "Lobo Jovem",            "andar_sl", 6, 110,  92,  80, 2, "120q · 24t · porte juvenil esguio"),
    ]
    pack8_y = sec8_lbl_y + 30
    pack_jobs = []
    for ci, (sp, title, act, nq, dur, fw, fh, sc, sub) in enumerate(pack4_specs):
        cx = COLS_X[ci]
        cid = f"fauna_s5_8dir_pack_{sp}"
        sec8_nodes.append({
            "id": cid, "type": "frame", "name": f"8Dir Ao Vivo · {title}",
            "x": cx, "y": pack8_y, "width": CARD_W, "height": 310,
            "fill": "#26201c", "stroke": {"color": "$rar_reliquia_aro" if sp == "cinzento" else "$latao_700", "width": 2},
            "radius": 8, "clip": True,
            "children": [
                {"id": f"{cid}_t", "type": "text", "name": "t", "x": 14, "y": 10,
                 "text": f"{title} · {act}", "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 13, "fontWeight": 700, "color": "#f4ecdc"},
                {"id": f"{cid}_s", "type": "text", "name": "s", "x": 14, "y": 29,
                 "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#ff9d8f" if sp == "cinzento" else "$latao_300"},
                {"id": f"{cid}_p", "type": "frame", "name": "palco", "x": 12, "y": 48,
                 "width": CARD_W - 24, "height": 234, "fill": "#221d1a", "radius": 6},
                {"id": f"{cid}_m", "type": "text", "name": "meta", "x": 14, "y": 288,
                 "text": f"{fw}×{fh} · {sc}× · 0 px diff · normal_map OK · exportado Godot",
                 "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })
        sx = int((CARD_W - fw * sc) // 2)
        sy = int(276 - fh * sc) if fh * sc > 220 else int(48 + (234 - fh * sc) // 2)
        pack_jobs.append((f"live_{sp}_{act}", cid, strips_dir / f"{sp}_{act}.png", fw, fh, sx, sy, dur, act, nq, sc))

    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "nodes": sec8_nodes,
        "place": "none",
        "upsert": True,
        "batch": BATCH,
        "label": "Seção 8 · Variantes de Matilha & Chefe em 8 direções",
    })
    for name, parent_id, png_path, fw, fh, x, y, dur, tag_name, nframes, sc in pack_jobs:
        res = p.call("import_sprite", {
            "workspaceId": WS_ID,
            "parentId": parent_id,
            "name": name,
            "src": data_url(png_path),
            "slice": {"width": fw, "height": fh, "count": nframes},
            "duration": dur,
            "tags": [{"name": tag_name, "from": 0, "to": nframes - 1, "direction": "forward"}],
            "pixelScale": sc,
            "place": "none",
            "x": x,
            "y": y,
            "batch": BATCH,
        })
        sid = res.get("structuredContent", {}).get("spriteId")
        print(f"imported pack 8dir {name:26s} ({nframes}q) -> {sid} @({x},{y})")

    pack_mat_png = anim_base / "prancha_matilha_chefe_8dir.png"
    r_pmat = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(pack_mat_png),
        "rendering": "pixelated",
        "width": 1520,
        "place": "none",
        "x": 40,
        "y": pack8_y + 330,
        "batch": BATCH,
    })
    pmat_id = r_pmat.get("structuredContent", {}).get("ids", [None])[0]
    if pmat_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": pmat_id, "props": {"name": "Prancha · Matriz 4×8 Variantes de Matilha & Chefe (Cinzento, Alfa, Chamuscado, Jovem · 72 ppu)"}}],
            "batch": BATCH,
        })

    # -----------------------------------------------------------------------
    # SEÇÃO 9 · ESTÁGIOS DO ESTILHAÇO EM 8 DIREÇÕES (9/9 AO VIVO + MATRIZ 9×8)
    # -----------------------------------------------------------------------
    sec9_lbl_y = pack8_y + 330 + 470 + 44
    sec9_nodes = [
        {
            "id": "fauna_s5_sec9_lbl", "type": "text", "name": "sec9_lbl",
            "x": 40, "y": sec9_lbl_y,
            "text": "9 · PROGRESSÃO DO ESTILHAÇO EM 8 DIREÇÕES (9/9 CONCLUÍDAS · QUEBRADO → ESTILHAÇADO → CINDIDO · 1.008 QUADROS · 216 TAGS · 25/25 EXPORTADAS GODOT)",
            "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 15, "fontWeight": 700,
            "lineHeight": 1.4, "color": "#7ef0e0",
        },
    ]
    est9_specs = [
        ("lobo_quebrado",      "Lobo Quebrado (1)",      "andar_sl", 6, 125, 120,  96, 2, "120q · 24t · fissuras secas + olhar ciano"),
        ("lobo_estilhacado",   "Lobo Estilhaçado (2)",   "andar_sl", 6, 125, 124, 104, 2, "120q · 24t · costelas secas + cristais dorsais"),
        ("lobo_cindido",       "Lobo Cindido (3)",       "andar_sl", 6, 125, 124, 104, 2, "120q · 24t · esqueleto cindido + núcleo ciano"),
        ("javali_quebrado",    "Javali Quebrado (1)",    "andar_sl", 6, 130, 108,  88, 2, "120q · 24t · cerdas cinzentas + fissuras"),
        ("javali_estilhacado", "Javali Estilhaçado (2)", "andar_sl", 6, 130, 112,  96, 2, "120q · 24t · costelas + crista cristalina"),
        ("javali_cindido",     "Javali Cindido (3)",     "andar_sl", 6, 130, 112,  96, 2, "120q · 24t · crânio/costelas + arcos ciano"),
        ("corvo_quebrado",     "Corvo Quebrado (1)",     "voar_sl",  4, 125,  72,  72, 2, "96q · 24t · penas eriçadas + fissuras ciano"),
        ("corvo_estilhacado",  "Corvo Estilhaçado (2)",  "voar_sl",  4, 125,  76,  76, 2, "96q · 24t · esterno exposto + cristais nos ombros"),
        ("corvo_cindido",      "Corvo Cindido (3)",      "voar_sl",  4, 125,  76,  76, 2, "96q · 24t · esqueleto aviário + núcleo no peito"),
    ]
    # 3×3 grid (width 1520 = 3 cards of 492 + 2 gaps of 22)
    EST_W = 492
    EST_H = 296
    EST_X = [40, 40 + EST_W + 22, 40 + 2 * (EST_W + 22)]
    est9_y0 = sec9_lbl_y + 30
    est_jobs = []
    for idx9, (sp, title, act, nq, dur, fw, fh, sc, sub) in enumerate(est9_specs):
        rr, cc = idx9 // 3, idx9 % 3
        cx, cy = EST_X[cc], est9_y0 + rr * (EST_H + 18)
        cid = f"fauna_s5_8dir_est_{sp}"
        stroke_c = "$rar_reliquia_aro" if sp.endswith("_cindido") else ("#2fb8b4" if sp.endswith("_estilhacado") else "$latao_700")
        sub_c = "#ff9d8f" if sp.endswith("_cindido") else ("#7ef0e0" if sp.endswith("_estilhacado") else "$latao_300")
        sec9_nodes.append({
            "id": cid, "type": "frame", "name": f"8Dir Estilhaço · {title}",
            "x": cx, "y": cy, "width": EST_W, "height": EST_H,
            "fill": "#26201c", "stroke": {"color": stroke_c, "width": 2},
            "radius": 8, "clip": True,
            "children": [
                {"id": f"{cid}_t", "type": "text", "name": "t", "x": 16, "y": 10,
                 "text": f"{title} · {act}", "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 14, "fontWeight": 700, "color": "#f4ecdc"},
                {"id": f"{cid}_s", "type": "text", "name": "s", "x": 16, "y": 30,
                 "text": sub, "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 11, "fontWeight": 400, "color": sub_c},
                {"id": f"{cid}_p", "type": "frame", "name": "palco", "x": 14, "y": 50,
                 "width": EST_W - 28, "height": 216, "fill": "#221d1a", "radius": 6},
                {"id": f"{cid}_m", "type": "text", "name": "meta", "x": 16, "y": 273,
                 "text": f"{fw}×{fh} · {sc}× · 0 px diff · normal_map OK · exportado Godot",
                 "fontFamily": "Inter, system-ui, sans-serif", "fontSize": 10, "fontWeight": 400, "color": "#a89a84"},
            ],
        })
        sx = int((EST_W - fw * sc) // 2)
        sy = int(50 + (216 - fh * sc) // 2)
        est_jobs.append((f"live_{sp}_{act}", cid, strips_dir / f"{sp}_{act}.png", fw, fh, sx, sy, dur, act, nq, sc))

    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "nodes": sec9_nodes,
        "place": "none",
        "upsert": True,
        "batch": BATCH,
        "label": "Seção 9 · Progressão do Estilhaço em 8 direções (9/9)",
    })
    for name, parent_id, png_path, fw, fh, x, y, dur, tag_name, nframes, sc in est_jobs:
        res = p.call("import_sprite", {
            "workspaceId": WS_ID,
            "parentId": parent_id,
            "name": name,
            "src": data_url(png_path),
            "slice": {"width": fw, "height": fh, "count": nframes},
            "duration": dur,
            "tags": [{"name": tag_name, "from": 0, "to": nframes - 1, "direction": "forward"}],
            "pixelScale": sc,
            "place": "none",
            "x": x,
            "y": y,
            "batch": BATCH,
        })
        sid = res.get("structuredContent", {}).get("spriteId")
        print(f"imported est 8dir {name:28s} ({nframes}q) -> {sid} @({x},{y})")

    est_mat_png = anim_base / "prancha_estilhaco_9x8_8dir.png"
    r_emat = p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": PAGE_ID,
        "src": data_url(est_mat_png),
        "rendering": "pixelated",
        "width": 1520,
        "place": "none",
        "x": 40,
        "y": est9_y0 + 3 * (EST_H + 18) + 18,
        "batch": BATCH,
    })
    emat_id = r_emat.get("structuredContent", {}).get("ids", [None])[0]
    if emat_id:
        p.call("update_nodes", {
            "workspaceId": WS_ID,
            "updates": [{"id": emat_id, "props": {"name": "Prancha · Matriz 9×8 Estilhaço (Lobo, Javali, Corvo × Quebrado/Estilhaçado/Cindido · 72 ppu)"}}],
            "batch": BATCH,
        })

    p.call("release_nodes", {})
    print(f"Done! prog={prog_id} val={val_id} mat={mat_id} lobo_sheet={pil_id} pack_mat={pmat_id} est_mat={emat_id}")


if __name__ == "__main__":
    main()
