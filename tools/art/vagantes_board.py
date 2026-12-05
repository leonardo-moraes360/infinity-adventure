"""Monta a prancha de validação técnica dos Vagantes (Síntese 5) e a página `Personagens`
no workspace Paprika `Magicless: After Effect · Art Board` (2q7vet1rhb), usando
instâncias reais da biblioteca `Magicless · Biblioteca de Itens` (jysbht3scc, v3).

Uso:
    python3 tools/art/vagantes_board.py prancha       # gera prancha de validação técnica
    python3 tools/art/vagantes_board.py paprika-push  # monta página Personagens no Paprika
"""
from __future__ import annotations

import base64
import io
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TOOLS_ART = Path(__file__).resolve().parent
if str(TOOLS_ART) not in sys.path:
    sys.path.insert(0, str(TOOLS_ART))

import itens_lib as L  # noqa: E402

WS_ID = "2q7vet1rhb"
LIB_ID = "jysbht3scc"
PAGE_NAME = "Personagens"

VAG_DIR = ROOT / "docs" / "arte" / "personagens" / "vagantes"
CONC_DIR = ROOT / "docs" / "arte" / "conceito"
OLD_CHAR_DIR = ROOT / "assets" / "art" / "personagens"

VAGANTES = [
    {
        "id": "vagante_sem_graca_m",
        "titulo": "Vagante sem Graça · Masculino",
        "sub": "Nível 1 · Trincheira & Corrente · D18 cabelo curto · D19",
        "desc": "Capote oliva/lona aberto, ombreira vermelha lascada, peitoral de ferro simples, acumulador ciano aceso, perneiras com barro e porrete rebitado baixo.",
        "postura": "Postura baixa, pronto no impacto (squash 3%, inclinação +1 px, sem antecipação longa).",
        "kit": [
            ("porrete", "c65fzwb224", "Porrete"),
            ("pocao_vida", "2srdoxw3fr", "Vida ×3"),
            ("pocao_mana", "p1jglwe317", "Mana ×3"),
            ("pocao_estamina", "xk5admyrbp", "Estam. ×3"),
            ("cristal_corrente", "5wzuwlhmqh", "Corrente"),
        ],
    },
    {
        "id": "vagante_sem_graca_f",
        "titulo": "Vagante sem Graça · Feminino",
        "sub": "Nível 1 · Trincheira & Corrente · D18 cabelo longo · D19",
        "desc": "Mesma linguagem de trincheira em corpo 7,5 cabeças: cabelo longo (ganha máscara _m.png), capote aberto, ombreira lascada, acumulador ciano, barro nas botas e porrete.",
        "postura": "Postura baixa, pronto no impacto (squash 3%, barra e cabelo longo com follow-through).",
        "kit": [
            ("porrete", "c65fzwb224", "Porrete"),
            ("pocao_vida", "2srdoxw3fr", "Vida ×3"),
            ("pocao_mana", "p1jglwe317", "Mana ×3"),
            ("pocao_estamina", "xk5admyrbp", "Estam. ×3"),
            ("cristal_corrente", "5wzuwlhmqh", "Corrente"),
        ],
    },
    {
        "id": "vagante_com_graca_m",
        "titulo": "Vagante com Graça · Masculino",
        "sub": "Nível 1 · Império & Academia · D21 · EQ-11 (latão apagado)",
        "desc": "Sobrecasaca de viagem azul-ardósia limpa (zero lama), debrum carmim/creme discreto, fivela de latão apagada (sem cristal ciano no corpo) e cajado rúnico vertical.",
        "postura": "Postura ereta e composta (V3: preparo curto com stretch 5%, capote ondula +30%).",
        "kit": [
            ("cajado_carvalho", "9g8wberlre", "Cajado"),
            ("pocao_vida", "2srdoxw3fr", "Vida ×3"),
            ("pocao_mana", "p1jglwe317", "Mana ×3"),
            ("pocao_estamina", "xk5admyrbp", "Estam. ×3"),
        ],
    },
    {
        "id": "vagante_com_graca_f",
        "titulo": "Vagante com Graça · Feminino",
        "sub": "Nível 1 · Império & Academia · D21 · EQ-11 (latão apagado)",
        "desc": "Sobrecasaca de viagem azul-ardósia com painel carmim sóbrio, cabelo longo escuro (máscara _m.png), botas limpas sem lama, fivela de latão apagada e cajado vertical.",
        "postura": "Postura ereta e composta (V3: preparo curto com stretch 5%, soltar limpo sem tremor).",
        "kit": [
            ("cajado_carvalho", "9g8wberlre", "Cajado"),
            ("pocao_vida", "2srdoxw3fr", "Vida ×3"),
            ("pocao_mana", "p1jglwe317", "Mana ×3"),
            ("pocao_estamina", "xk5admyrbp", "Estam. ×3"),
        ],
    },
]

SLOT_KEY = "vovbs057vb"


def _png_data_url(im_or_path: Image.Image | Path) -> str:
    if isinstance(im_or_path, Path):
        raw = im_or_path.read_bytes()
    else:
        buf = io.BytesIO()
        im_or_path.save(buf, format="PNG")
        raw = buf.getvalue()
    return "data:image/png;base64," + base64.b64encode(raw).decode("ascii")


def _silhouette(im: Image.Image, color=(20, 16, 15, 255)) -> Image.Image:
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sp = im.load()
    op = out.load()
    for y in range(im.height):
        for x in range(im.width):
            if sp[x, y][3] > 0:
                op[x, y] = color
    return out


def _draw_bones_overlay(im: Image.Image) -> Image.Image:
    """Desenha guia de proporção 7,5 cabeças + linha pescoco_y + linha de ação (2x)."""
    sc = 2
    w, h = im.width * sc, im.height * sc
    canvas = Image.new("RGBA", (w, h), (38, 32, 28, 255))
    # sprite levemente escurecido ao fundo para os marcos lerem limpos
    dim = im.copy()
    px = dim.load()
    for y in range(dim.height):
        for x in range(dim.width):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (int(r * 0.65), int(g * 0.65), int(b * 0.65), 255)
    canvas.alpha_composite(dim.resize((w, h), Image.Resampling.NEAREST), (0, 0))

    bbox = im.getbbox()
    if not bbox:
        return canvas
    _, y0, _, y1 = bbox
    # altura real do corpo (ignora ponta de cajado que passa acima da cabeça)
    # acha o topo da cabeça na faixa central x in [30..58]
    head_y0 = y1
    sp = im.load()
    for y in range(y0, y1):
        for x in range(30, 58):
            if sp[x, y][3] > 0:
                head_y0 = y
                break
        if head_y0 < y1:
            break
    body_h = max(1, y1 - head_y0)
    head_u = body_h / 7.5
    d = ImageDraw.Draw(canvas)
    # divisões de 7,5 cabeças (0 = topo cabeça, 1 = queixo, 1.33 = pescoco_y, 3 = cintura, 4 = pelve, 5.75 = joelho, 7.5 = sola)
    marks = [
        (0.0, "0 topo", (168, 154, 132, 170)),
        (1.0, "1 queixo", (216, 188, 124, 180)),
        (1.33, "pescoco_y", (126, 240, 224, 240)),
        (3.0, "3 cintura", (168, 154, 132, 140)),
        (4.0, "4 pelve", (216, 188, 124, 170)),
        (5.75, "5.75 joelho", (168, 154, 132, 140)),
        (7.5, "7.5 sola", (216, 188, 124, 220)),
    ]
    for mult, lbl, col in marks:
        yy = int(round((head_y0 + mult * head_u) * sc))
        d.line([(0, yy), (w - 1, yy)], fill=col, width=1)
        d.text((3, max(0, yy - 10)), lbl, fill=col)

    # linha de ação (eixo central com leve contraposto)
    cx = int(round(44 * sc))
    pts = [
        (cx + 2, int(round((head_y0 + 0.5 * head_u) * sc))),
        (cx, int(round((head_y0 + 1.33 * head_u) * sc))),
        (cx - 2, int(round((head_y0 + 3.0 * head_u) * sc))),
        (cx - 3, int(round((head_y0 + 4.0 * head_u) * sc))),
        (cx - 5, int(round((head_y0 + 5.75 * head_u) * sc))),
        (cx - 6, int(round((head_y0 + 7.4 * head_u) * sc))),
    ]
    d.line(pts, fill=(126, 240, 224, 220), width=2)
    for px_c, py_c in pts:
        d.rectangle([px_c - 2, py_c - 2, px_c + 2, py_c + 2], fill=(244, 236, 220, 255))
    return canvas


def _old_vagante(sex: str, hair: str, wpn: str) -> Image.Image:
    b = Image.open(OLD_CHAR_DIR / "corpo" / f"vagante_{sex}.png").convert("RGBA").crop((0, 0, 128, 224))
    w = Image.open(OLD_CHAR_DIR / "arma" / f"{wpn}_{sex}.png").convert("RGBA").crop((0, 0, 128, 224))
    h = Image.open(OLD_CHAR_DIR / "cabeca" / f"{hair}_{sex}.png").convert("RGBA").crop((0, 0, 128, 224))
    out = b.copy()
    out.alpha_composite(w)
    out.alpha_composite(h)
    bb = out.getbbox()
    if bb:
        out = out.crop(bb)
    # ajusta para altura 112 px (compatível com 88x128)
    ratio = 110.0 / max(1, out.height)
    nw = max(1, int(round(out.width * ratio)))
    nh = max(1, int(round(out.height * ratio)))
    out = out.resize((nw, nh), Image.Resampling.NEAREST)
    box = Image.new("RGBA", (88, 128), (0, 0, 0, 0))
    box.alpha_composite(out, ((88 - nw) // 2, 120 - nh))
    return box


def build_validation_board() -> Path:
    VAG_DIR.mkdir(parents=True, exist_ok=True)
    imgs = {v["id"]: Image.open(VAG_DIR / f"{v['id']}.png").convert("RGBA") for v in VAGANTES}

    # Board 1320 x 900 com 3 faixas:
    # 1) Silhueta 100% preta a 64 px (1x e 2x)
    # 2) Cânone 7,5 cabeças + ossos + pescoco_y (2x)
    # 3) Comparativo: pseudo_px atual x Sintese 5 referencia x Vagantes Nivel 1
    bw, bh = 1320, 880
    board = Image.new("RGBA", (bw, bh), (28, 22, 19, 255))
    d = ImageDraw.Draw(board)
    d.text((20, 12), "VALIDACAO TECNICA | VAGANTES (SINTESE 5) | SILHUETA 64 PX | CANONE 7.5 CABECAS & OSSOS | ANTES vs DEPOIS", fill=(233, 223, 198, 255))

    # --- Faixa 1: Silhuetas 100% pretas a 64 px (sobre papel_100 para contraste real) ---
    y1 = 40
    d.text((20, y1), "1. TESTE DE SILHUETA A 64 PX (personagens-e-animacao.md 3.5: leitura imediata sem cor)", fill=(216, 188, 124, 255))
    y1 += 18
    d.rectangle([20, y1, bw - 20, y1 + 160], fill=(233, 223, 198, 255), outline=(118, 96, 47, 255))
    labels_sil = [
        ("vagante_sem_graca_m", "Sem Graca M (porrete)"),
        ("vagante_sem_graca_f", "Sem Graca F (porrete)"),
        ("vagante_com_graca_m", "Com Graca M (cajado)"),
        ("vagante_com_graca_f", "Com Graca F (cajado)"),
    ]
    for i, (vid, lbl) in enumerate(labels_sil):
        sil = _silhouette(imgs[vid])
        # reduz para 44x64 (altura 64 px real!)
        sil64 = sil.resize((44, 64), Image.Resampling.NEAREST)
        sil128 = sil64.resize((88, 128), Image.Resampling.NEAREST)
        bx = 50 + i * 310
        board.alpha_composite(sil64, (bx, y1 + 70))
        board.alpha_composite(sil128, (bx + 64, y1 + 10))
        d.text((bx, y1 + 142), f"{lbl}  (64px + 2x)", fill=(42, 30, 22, 255))

    # --- Faixa 2: Cânone 7,5 cabeças + ossos + pescoco_y ---
    y2 = y1 + 178
    d.text((20, y2), "2. OVERLAY DE OSSOS, LINHA DE ACAO E CANONE 7.5 CABECAS (pixel-artist 3 e 8 | pescoco_y rigido)", fill=(216, 188, 124, 255))
    y2 += 18
    for i, (vid, lbl) in enumerate(labels_sil):
        ov = _draw_bones_overlay(imgs[vid])
        bx = 36 + i * 320
        board.alpha_composite(ov, (bx, y2))
        d.rectangle([bx, y2, bx + ov.width, y2 + ov.height], outline=(90, 64, 46, 255))
        d.text((bx + 6, y2 + ov.height + 4), lbl, fill=(233, 223, 198, 255))

    # --- Faixa 3: Antes (pseudo_px) x Referencia (Sintese 5) x Novo (Vagantes Nv.1) ---
    y3 = y2 + 282
    d.text((20, y3), "3. EVOLUCAO VISUAL: ATUAL NO JOGO (pseudo_px)  ->  CONCEITO SINTESE 5  ->  PROPOSTA VAGANTES NIVEL 1", fill=(126, 240, 224, 255))
    y3 += 20
    old_m = _old_vagante("m", "cabelo_curto", "porrete")
    old_f = _old_vagante("f", "cabelo_longo", "cajado")
    ref_sg = Image.open(CONC_DIR / "sem_graca_veterano.png").convert("RGBA")
    ref_cg = Image.open(CONC_DIR / "com_graca_oficial_bruxa.png").convert("RGBA")
    comp_items = [
        (old_m, "Atual: Vagante M"),
        (old_f, "Atual: Vagante F"),
        (ref_sg, "Ref: Sintese 5 (SG)"),
        (ref_cg, "Ref: Sintese 5 (CG)"),
        (imgs["vagante_sem_graca_m"], "Novo: Sem Graca M"),
        (imgs["vagante_com_graca_f"], "Novo: Com Graca F"),
    ]
    for i, (im, lbl) in enumerate(comp_items):
        up = im.resize((88 * 2, 128 * 2), Image.Resampling.NEAREST)
        bx = 24 + i * 214
        d.rectangle([bx, y3, bx + up.width, y3 + up.height], fill=(38, 32, 28, 255), outline=(90, 64, 46, 255))
        board.alpha_composite(up, (bx, y3))
        d.text((bx + 8, y3 + up.height + 5), lbl, fill=(233, 223, 198, 255))

    out_p = VAG_DIR / "prancha_validacao_vagantes.png"
    board.save(out_p)
    print(f"prancha gerada: {out_p.relative_to(ROOT)} ({bw}x{bh})")
    return out_p


def paprika_push() -> None:
    p = L.PaprikaClient()
    # Garante biblioteca carregada na v3
    p.call("load_library", {"workspaceId": WS_ID, "libraryId": LIB_ID, "onConflict": "keep-local"})

    # Garante página Personagens
    pg_res = p.call("create_page", {"workspaceId": WS_ID, "name": PAGE_NAME, "ensure": True})
    page_id = pg_res["structuredContent"]["page"]
    p.call("update_nodes", {"workspaceId": WS_ID, "updates": [{"id": page_id, "props": {"fill": "#1e1a18"}}]})

    # Limpa conteúdo anterior da página Personagens para re-sync limpo
    got = p.call("get_nodes", {"workspaceId": WS_ID, "ids": [page_id]})
    page_node = got.get("structuredContent", {}).get("nodes", [{}])[0]
    old_kids = [c if isinstance(c, str) else c["id"] for c in page_node.get("children", [])]
    if old_kids:
        p.call("delete_nodes", {"workspaceId": WS_ID, "ids": old_kids, "batch": "personagens-reset"})

    batch = "personagens-vagantes-v1"

    # Header editorial
    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": page_id,
        "batch": batch,
        "nodes": [
            {
                "type": "frame",
                "name": "Header · Personagens · Vagantes",
                "x": 40, "y": 40, "width": 1520, "height": 122,
                "fill": "#281d17", "radius": 10,
                "stroke": {"color": "#76602f", "width": 2},
                "layout": {"mode": "column", "gap": 6, "padding": [18, 26]},
                "children": [
                    {
                        "type": "text", "name": "titulo",
                        "text": "PERSONAGENS · 01 · VAGANTES (SEM GRAÇA × COM GRAÇA · NÍVEL 1)",
                        "fontSize": 24, "fontWeight": 700, "color": "#d8bc7c",
                    },
                    {
                        "type": "text", "name": "sub",
                        "text": "Conceito adotado: Síntese 5 (Front, Graça e Motor) · Realista 7,5 cabeças (88×128 nativo @ 3×) · Paleta mestre · Alfa binário · 4/4 pixely OK (0 defeitos)",
                        "fontSize": 13, "color": "#e9dfc6",
                    },
                    {
                        "type": "text", "name": "lib_note",
                        "text": "Biblioteca conectada: Magicless · Biblioteca de Itens (jysbht3scc, v3 · 110 componentes) — kits iniciais abaixo usam instâncias vinculadas reais.",
                        "fontSize": 12, "color": "#7ef0e0",
                    },
                ],
            },
            {
                "type": "text", "name": "sec1_lbl",
                "x": 40, "y": 188,
                "text": "1 · PILOTO DE VAGANTES — VISTA FRONTAL 3/4 (sprites 88×128 editáveis @ 3× + kit inicial instanciado da Biblioteca v3)",
                "fontSize": 16, "fontWeight": 700, "color": "#d8bc7c",
            },
        ],
    })

    # Seção 1: 4 cards de Vagantes com sprite editável + instâncias reais da Biblioteca de Itens
    card_w = 364
    card_h = 640
    y_cards = 220
    for idx, v in enumerate(VAGANTES):
        cx = 40 + idx * (card_w + 20)
        accent_border = "#2fb8b4" if "sem_graca" in v["id"] else "#6f8aa6"
        card_res = p.call("create_nodes", {
            "workspaceId": WS_ID,
            "parentId": page_id,
            "batch": batch,
            "nodes": [{
                "type": "frame",
                "name": f"Card · {v['titulo']}",
                "x": cx, "y": y_cards, "width": card_w, "height": card_h,
                "fill": "#2a231f", "radius": 10,
                "stroke": {"color": accent_border, "width": 2},
                "children": [
                    {"type": "text", "name": "t", "x": 18, "y": 14, "text": v["titulo"], "fontSize": 15, "fontWeight": 700, "color": "#f4ecdc"},
                    {"type": "text", "name": "s", "x": 18, "y": 36, "text": v["sub"], "fontSize": 11, "color": "#d8bc7c"},
                    {
                        "type": "frame", "name": "palco_sprite",
                        "x": 18, "y": 58, "width": 328, "height": 396,
                        "fill": "#221d1a", "radius": 8,
                        "stroke": {"color": "#3e2c21", "width": 1},
                    },
                    {"type": "text", "name": "desc", "x": 18, "y": 464, "width": 328, "text": v["desc"], "fontSize": 11, "color": "#e9dfc6"},
                    {"type": "text", "name": "post", "x": 18, "y": 512, "width": 328, "text": v["postura"], "fontSize": 10, "color": "#a89a84"},
                    {"type": "text", "name": "kit_lbl", "x": 18, "y": 546, "text": "KIT INICIAL (instâncias da Biblioteca v3):", "fontSize": 10, "fontWeight": 700, "color": "#7ef0e0"},
                ],
            }],
        })
        card_id = card_res["structuredContent"]["roots"][0]["id"]
        # Importa o Vagante como sprite pixel-art editável (88x128 @ pixelScale=3 -> 264x384)
        p.call("import_sprite", {
            "workspaceId": WS_ID,
            "parentId": card_id,
            "name": v["id"],
            "src": _png_data_url(VAG_DIR / f"{v['id']}.png"),
            "colorMode": "indexed",
            "pixelScale": 3,
            "x": 50, "y": 64, "place": "none",
            "batch": batch,
        })
        # Instancia componentes reais da biblioteca (Slot de Item 52px + Item 40x40 centralizado)
        for k_idx, (item_id, comp_key, short_lbl) in enumerate(v["kit"]):
            kx = 18 + k_idx * 64
            ky = 566
            p.call("create_instance", {
                "workspaceId": WS_ID,
                "parentId": card_id,
                "libraryId": LIB_ID,
                "componentId": SLOT_KEY,
                "name": f"slot_{item_id}",
                "x": kx, "y": ky,
                "propValues": {"raridade": "simples"},
                "onConflict": "keep-local",
                "batch": batch,
            })
            p.call("create_instance", {
                "workspaceId": WS_ID,
                "parentId": card_id,
                "libraryId": LIB_ID,
                "componentId": comp_key,
                "name": f"inst_{item_id}",
                "x": kx + 6, "y": ky + 6,
                "onConflict": "keep-local",
                "batch": batch,
            })
            p.call("create_nodes", {
                "workspaceId": WS_ID,
                "parentId": card_id,
                "batch": batch,
                "nodes": [{
                    "type": "text", "name": f"klbl_{item_id}",
                    "x": kx, "y": ky + 54, "width": 56,
                    "text": short_lbl, "fontSize": 9, "color": "#cbbd9a",
                }],
            })

    # Seção 2: Prancha de validação técnica (Silhueta 64px · Ossos 7,5 cab · Antes x Depois)
    y_sec2 = y_cards + card_h + 36
    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "text", "name": "sec2_lbl",
            "x": 40, "y": y_sec2,
            "text": "2 · VALIDAÇÃO TÉCNICA — SILHUETA 64 PX · CÂNONE 7,5 CABEÇAS / OSSOS · COMPARATIVO ANTES × SÍNTESE 5 × NOVO",
            "fontSize": 16, "fontWeight": 700, "color": "#d8bc7c",
        }],
    })
    val_path = VAG_DIR / "prancha_validacao_vagantes.png"
    vim = Image.open(val_path)
    p.call("import_image", {
        "workspaceId": WS_ID,
        "parentId": page_id,
        "src": _png_data_url(val_path),
        "x": 40, "y": y_sec2 + 28,
        "width": vim.width,
        "rendering": "pixelated",
        "place": "none",
        "label": "Validação Técnica Vagantes",
        "batch": batch,
    })

    # Seção 3: Card de especificação de produção & Customização D18
    y_sec3 = y_sec2 + 28 + vim.height + 32
    p.call("create_nodes", {
        "workspaceId": WS_ID,
        "parentId": page_id,
        "batch": batch,
        "nodes": [{
            "type": "frame",
            "name": "3 · Especificação de Produção & Customização (D18 / D19 / EQ-11)",
            "x": 40, "y": y_sec3, "width": 1520, "height": 176,
            "fill": "#281d17", "radius": 10,
            "stroke": {"color": "#5a402e", "width": 1},
            "layout": {"mode": "column", "gap": 8, "padding": [16, 24]},
            "children": [
                {"type": "text", "name": "h", "text": "3 · PLANO DE PRODUÇÃO DOS VAGANTES APÓS APROVAÇÃO DESTE PILOTO", "fontSize": 15, "fontWeight": 700, "color": "#d8bc7c"},
                {"type": "text", "name": "l1", "text": "• Contrato de spritesheet v3: 128×224 px (pivô 64, 208 · 128 ppu), 8 direções desenhadas sem espelho (s sl l nl n no o so), normal map _n.png + máscara de ondulação _m.png (capote + cabelo longo).", "fontSize": 12, "color": "#e9dfc6"},
                {"type": "text", "name": "l2", "text": "• Animações (BOM PJ-04/PJ-05): parado_* (1q) · andar_* (4q retemporizados 150/130/150/130 ms com braço oposto à perna) · atacar_* (5q: antecipa, golpe com smear, impacto, acompanha, recupera) + campo pescoco_y no JSON.", "fontSize": 12, "color": "#e9dfc6"},
                {"type": "text", "name": "l3", "text": "• Camadas & Customização D18/EQ-11: separar corpo (vagante_m/f + variante com Graça ou recolor cristal→latão), cabeça (cabelo_curto/cabelo_longo), arma (porrete/cajado); isolar rampas remapeáveis de pele (5), cabelo (5) e íris (#2a1e3a, 6 cores).", "fontSize": 12, "color": "#cbbd9a"},
                {"type": "text", "name": "l4", "text": "• Decisão aberta para alinhar antes das 8 direções: Vagante com Graça usa a sobrecasaca azul-ardósia própria (como nos cards 3 e 4 acima) ou reaproveita a malha do Vagante sem Graça só desligando o acumulador ciano (EQ-11)?", "fontSize": 12, "fontWeight": 700, "color": "#7ef0e0"},
            ],
        }],
    })

    p.call("release_nodes", {})
    print(f"Página '{PAGE_NAME}' ({page_id}) montada no workspace {WS_ID} com instâncias reais da biblioteca {LIB_ID} v3!")


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "prancha"
    if cmd == "prancha":
        build_validation_board()
        return 0
    if cmd == "paprika-push":
        build_validation_board()
        paprika_push()
        return 0
    print("Uso: python3 tools/art/vagantes_board.py [prancha|paprika-push]")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
