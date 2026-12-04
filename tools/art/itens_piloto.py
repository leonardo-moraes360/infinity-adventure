"""Lote piloto de 8 itens-chave (40×40 px) no estilo Magicless · Síntese 5.

Cobre todos os pilares visuais do catálogo antes de escalar para os 100 itens:
  1. espada_ferro         — Baioneta e escudo de chapa (Arma Trincheira T1)
  2. machado_ferro        — Machado de sapa (Arma Trincheira T1)
  3. cajado_carvalho      — Cajado rúnico de carvalho (Arma Academia T1)
  4. elmo_ferro           — Elmo de chapa (Cabeça Trincheira T1)
  5. baioneta_3o_batalhao — Baioneta do 3º Batalhão (Relíquia T2)
  6. circuito_lamina      — Circuito: Lâmina carregada (Circuito Sem Graça)
  7. pocao_vida           — Poção de vida (Consumível Pedravale)
  8. cristal_corrente     — Cristal de Corrente (Carga / Material icônico)
"""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def espada_ferro() -> Image.Image:
    """Baioneta e escudo de chapa: arma em primeiro plano (baioneta de trincheira longa + guarda de soco) com broquel rebitado atrás."""
    c = Canvas40()

    # 1. Broquel de chapa batida atrás e deslocado para baixo-direita (acompanha, nunca esconde a arma!)
    cx, cy, rx, ry = 23.5, 25.5, 8.8, 9.2
    p_aro = c.esfera(cx, cy, rx, ry, mat="ferro", z0=2.0, rz=1.8, metal="fosco", bias=-0.04)
    c.esfera(cx, cy, rx - 1.8, ry - 1.8, mat="ferro", z0=2.5, rz=2.0, metal="fosco", bias=0.08)
    for y in range(17, 35):
        for x in range(15, 33):
            dx = (x + 0.5 - cx) / (rx - 2.0)
            dy = (y + 0.5 - cy) / (ry - 2.0)
            if dx * dx + dy * dy <= 0.96:
                band = (x - cx) * 0.72 + (y - cy) * 0.68
                if -2.2 <= band <= 2.0 and not (25 <= x <= 26 and 28 <= y <= 29):
                    c.mat[y][x] = "tinta_vermelha"
                    c.metal_mode[y][x] = ""
    c.esfera(cx, cy, 2.7, 2.7, mat="latao", z0=4.6, rz=1.2, metal="polido")
    c.esfera(cx, cy, 1.6, 1.6, mat="ferro", z0=5.5, rz=1.2, metal="polido")
    for ang_deg in (30, 110, 210, 315):
        a = math.radians(ang_deg)
        c.rebite(int(round(cx + math.cos(a) * (rx - 1.3))), int(round(cy + math.sin(a) * (ry - 1.3))), mat="latao", part=p_aro)

    # 2. HEROI EM PRIMEIRO PLANO: Baioneta longa de fuzil montada em cabo de trincheira (corta o quadro inteiro!)
    # Lâmina longa e afiada de (13, 27) até a ponta (36, 4) — leitura imediata de arma!
    p_lam = c.lamina(13.0, 27.0, 36.2, 3.8, w0=3.1, w1=2.3, ponta=7.0, mat="ferro", gume_mat="aco_claro", z0=8.0)
    # Sulco militar (fuller) ao longo da lâmina de baioneta
    for k in range(11):
        c.detalhe_pixel(18 + k, 22 - k, "ferro", 6, part=p_lam)

    # Guarda de trincheira (cruzeta de ferro + aro de encaixe de baioneta no topo-esquerdo!)
    c.cilindro(9.0, 22.0, 18.5, 31.5, 1.8, 1.6, mat="ferro", z0=9.4, metal="fosco")
    # Anel de encaixe de fuzil (detalhe icônico de baioneta!)
    c.esfera(10.5, 22.2, 2.2, 2.2, mat="ferro", z0=9.2, rz=1.2, metal="polido")
    c.detalhe_pixel(10, 22, "couro_escuro", 6)

    # Punho de madeira/couro rebitado + guarda de soco de ferro + pomo de latão
    c.cilindro(5.5, 34.5, 13.5, 26.5, 2.1, 2.0, mat="couro_escuro", z0=8.8)
    c.cilindro(7.5, 32.5, 9.8, 30.2, 2.2, 2.2, mat="madeira", z0=9.0)
    # Arco protetor de punho (knuckle bow de trincheira)
    c.cilindro(15.5, 29.0, 12.5, 35.0, 1.1, 1.1, mat="ferro", z0=8.6, metal="fosco")
    c.cilindro(12.5, 35.0, 6.2, 35.2, 1.1, 1.1, mat="ferro", z0=8.6, metal="fosco")
    c.esfera(4.8, 35.2, 2.3, 2.3, mat="latao", z0=9.5, metal="polido")

    return c.render()


def machado_ferro() -> Image.Image:
    """Machado de sapa: lâmina curva côncava/convexa, contra-pico de trincheira e cabo enfaixado."""
    c = Canvas40()

    # 1. Cabo de madeira + empunhadura em couro + ponteira de latão
    c.cilindro(6.5, 34.5, 29.5, 11.5, 2.4, 2.1, mat="madeira", z0=2.0)
    c.cilindro(8.2, 32.8, 15.8, 25.2, 2.7, 2.6, mat="couro_escuro", z0=2.3)
    c.cilindro(10.5, 30.5, 12.2, 28.8, 2.75, 2.75, mat="couro", z0=2.4)
    c.cilindro(5.5, 35.5, 7.8, 33.2, 2.6, 2.5, mat="latao", z0=2.5, metal="polido")

    # 2. Cabeça de sapa com barba côncava abaixo e gume convexo curvo
    def normal_lamina(px: float, py: float) -> tuple[float, float, float, float]:
        dx = (px - 26.0) / 10.0
        dy = (py - 16.0) / 10.0
        nx = dx * 0.55 - 0.15
        ny = dy * 0.55 - 0.15
        nz = math.sqrt(max(0.15, 1.0 - min(0.85, nx * nx + ny * ny)))
        return (nx, ny, nz, nz * 2.5)

    pts_lam = [
        (22.5, 14.5), (27.5, 9.0), (34.2, 13.5), (36.8, 19.5),
        (35.0, 26.5), (30.5, 29.0), (28.5, 25.2), (25.5, 20.5), (22.5, 18.0),
    ]
    p_head = c.poligono(pts_lam, mat="ferro", z0=3.2, normal_fn=normal_lamina, metal="fosco")

    # Gume afiado de aço claro na borda externa curva
    pts_gume = [
        (32.5, 13.0), (34.4, 13.8), (36.9, 19.5), (35.1, 26.6),
        (30.6, 29.0), (29.5, 26.4), (32.8, 24.4), (34.0, 19.5), (32.2, 15.2),
    ]
    c.poligono(pts_gume, mat="aco_claro", z0=3.6, normal_fn=normal_lamina, metal="polido", part=p_head)

    # Contra-pico afiado para cavar trincheira
    pts_pico = [(22.5, 14.8), (27.2, 9.2), (21.5, 5.2), (14.5, 4.5), (18.5, 10.0)]
    c.poligono(pts_pico, mat="ferro", z0=3.1, metal="fosco")

    # Braçadeira / olhal rebitado
    p_olhal = c.cilindro(23.0, 18.0, 29.5, 11.5, 3.1, 2.9, mat="ferro", z0=4.0, metal="fosco", bias=-0.08)
    c.cilindro(28.5, 12.5, 30.8, 10.2, 2.3, 2.0, mat="latao", z0=4.6, metal="polido")
    c.rebite(25, 15, mat="latao", part=p_olhal)
    c.rebite(28, 18, mat="latao", part=p_head)

    return c.render()


def cajado_carvalho() -> Image.Image:
    """Cajado rúnico de carvalho (Academia): haste limpa com anéis de latão, fita oficial e cristal da Graça."""
    c = Canvas40()

    # 1. Haste esguia de carvalho com anéis de latão polido (sem pontos soltos de chuvisco!)
    c.cilindro(5.8, 34.8, 27.0, 13.5, 1.9, 2.1, mat="madeira", z0=2.0)
    c.cilindro(4.6, 36.0, 7.6, 33.0, 2.2, 2.0, mat="latao", z0=2.5, metal="polido")
    c.cilindro(14.0, 26.5, 15.6, 24.9, 2.2, 2.2, mat="latao", z0=2.4, metal="polido")

    # Fita azul-oficial da Academia com caimento claro
    c.poligono([(22.0, 18.2), (26.2, 15.0), (27.0, 24.0), (23.2, 26.5), (21.8, 22.0)], mat="azul_oficial", z0=1.2)
    c.cilindro(23.8, 16.7, 27.6, 12.9, 2.8, 3.0, mat="latao", z0=3.1, metal="polido")

    # 2. Gaiola / coroa de latão envolvendo o cristal da Graça
    c.cilindro(26.5, 13.0, 25.5, 7.0, 1.4, 1.2, mat="latao", z0=3.5, metal="polido")
    c.cilindro(25.5, 7.0, 30.8, 4.4, 1.2, 1.1, mat="latao", z0=3.5, metal="polido")
    c.cilindro(27.5, 14.0, 33.5, 14.5, 1.4, 1.2, mat="latao", z0=3.5, metal="polido")
    c.cilindro(33.5, 14.5, 35.6, 9.2, 1.2, 1.1, mat="latao", z0=3.5, metal="polido")
    c.esfera(34.6, 5.4, 1.6, 1.6, mat="latao", z0=4.2, metal="polido")

    # 3. Cristal facetado da Graça no centro da gaiola (único acento saturado)
    pts_c_esq = [(34.2, 5.2), (27.0, 7.8), (27.2, 13.0), (30.8, 9.5)]
    pts_c_dir = [(34.2, 5.2), (30.8, 9.5), (27.2, 13.0), (33.0, 12.8)]
    p_cl = c.poligono(pts_c_esq, mat="cristal", z0=4.5, normal_fn=lambda px, py: (-0.65, -0.55, 0.52, 2.2))
    c.poligono(pts_c_dir, mat="cristal", z0=4.5, normal_fn=lambda px, py: (0.45, 0.45, 0.77, 1.8), bias=0.14)
    c.detalhe_pixel(30, 8, "cristal", 0, part=p_cl)
    c.detalhe_pixel(31, 7, "cristal", 0, part=p_cl)

    return c.render()


def elmo_ferro() -> Image.Image:
    """Elmo de chapa (capacete de aba de trincheira rebitado, forro de lona e jugular)."""
    c = Canvas40()

    # 1. Sombra interna e forro de lona sob a aba
    c.esfera(20.0, 23.0, 12.5, 5.5, mat="couro_escuro", z0=1.0, rz=1.2, bias=0.38)
    c.esfera(20.0, 24.2, 8.8, 4.0, mat="lona", z0=1.8, rz=1.4, bias=0.22)

    # 2. Jugular de couro com fivela de latão
    c.cilindro(11.5, 24.0, 12.0, 32.5, 1.8, 1.6, mat="couro_escuro", z0=2.8)
    c.cilindro(12.0, 32.5, 17.0, 35.0, 1.6, 1.4, mat="couro_escuro", z0=2.8)
    c.cilindro(28.5, 24.0, 27.5, 31.5, 1.7, 1.5, mat="couro_escuro", z0=2.4)
    c.esfera(12.2, 30.5, 2.3, 2.1, mat="latao", z0=4.5, metal="polido")
    c.detalhe_pixel(12, 30, "couro_escuro", 5)

    # 3. Aba larga de trincheira em 3/4 frontal
    def normal_aba(px: float, py: float) -> tuple[float, float, float, float]:
        dx = (px - 20.0) / 16.5
        dy = (py - 21.5) / 6.5
        nx = dx * 0.55
        ny = -0.35 + dy * 0.65
        nz = math.sqrt(max(0.15, 1.0 - min(0.85, nx * nx + ny * ny)))
        return (nx, ny, nz, nz * 2.2)

    pts_aba = [
        (4.0, 22.5), (7.5, 18.0), (20.0, 16.0), (32.5, 18.0),
        (36.0, 22.5), (33.5, 26.0), (20.0, 27.2), (6.5, 26.0),
    ]
    p_aba = c.poligono(pts_aba, mat="ferro", z0=3.5, normal_fn=normal_aba, metal="fosco")
    for x in range(7, 21):
        c.detalhe_pixel(x, 25, "ferro", 1, part=p_aba)

    # 4. Cúpula de chapa batida com nervura baixa
    p_cup = c.esfera(20.0, 16.5, 11.8, 10.2, mat="ferro", z0=5.2, rz=6.0, metal="fosco")
    c.cilindro(19.5, 7.0, 19.5, 19.2, 1.6, 1.4, mat="ferro", z0=10.5, metal="polido", bias=-0.10)

    # Rebites limpos na base da cúpula
    for rx, ry in ((12, 20), (17, 21), (23, 21), (28, 20)):
        c.rebite(rx, ry, mat="latao", part=p_cup)

    return c.render()


def baioneta_3o_batalhao() -> Image.Image:
    """Relíquia: Baioneta do 3º Batalhão — baioneta longa de oficial em primeiro plano, guarda de latão, broquel atrás e lacre de cera."""
    c = Canvas40()

    # 1. Broquel do 3º Batalhão atrás (deslocado baixo-direita) com aro de latão e faixa dupla vermelha
    cx, cy, rx, ry = 23.5, 25.0, 9.0, 9.4
    p_aro = c.esfera(cx, cy, rx, ry, mat="latao", z0=2.0, rz=2.0, metal="polido")
    c.esfera(cx, cy, rx - 1.9, ry - 1.9, mat="ferro", z0=2.7, rz=2.0, metal="polido", bias=0.05)
    for y in range(16, 35):
        for x in range(15, 33):
            dx = (x + 0.5 - cx) / (rx - 2.1)
            dy = (y + 0.5 - cy) / (ry - 2.1)
            if dx * dx + dy * dy <= 0.95:
                band = (x - cx) * 0.72 + (y - cy) * 0.68
                if -3.0 <= band <= 2.6 and abs(band) > 0.55:
                    c.mat[y][x] = "tinta_vermelha"
                    c.metal_mode[y][x] = ""
    c.esfera(cx, cy, 2.8, 2.8, mat="latao", z0=4.8, rz=1.4, metal="polido")
    c.esfera(cx, cy, 1.7, 1.7, mat="aco_claro", z0=5.8, rz=1.3, metal="polido")
    for ang_deg in (30, 120, 210, 315):
        a = math.radians(ang_deg)
        c.rebite(int(round(cx + math.cos(a) * (rx - 1.2))), int(round(cy + math.sin(a) * (ry - 1.2))), mat="aco_claro", part=p_aro)

    # 2. HEROI EM PRIMEIRO PLANO: Baioneta longa de aço de fundição com guarda de latão e fita lacre
    p_lam = c.lamina(12.5, 27.5, 36.6, 3.2, w0=3.3, w1=2.3, ponta=7.2, mat="aco_claro", gume_mat="aco_claro", z0=8.2)
    for k in range(12):
        c.detalhe_pixel(17 + k, 23 - k, "ferro", 5, part=p_lam)

    # Guarda trabalhada em latão + anel de baioneta + arco de soco dourado
    c.cilindro(8.5, 21.8, 18.8, 32.0, 2.0, 1.8, mat="latao", z0=9.6, metal="polido")
    c.esfera(10.0, 21.8, 2.3, 2.3, mat="latao", z0=9.5, rz=1.3, metal="polido")
    c.detalhe_pixel(10, 22, "couro_escuro", 6)
    c.cilindro(5.2, 34.8, 13.5, 26.5, 2.2, 2.0, mat="couro_escuro", z0=9.0)
    c.cilindro(7.5, 32.5, 9.8, 30.2, 2.3, 2.3, mat="latao", z0=9.2, metal="polido")
    c.cilindro(15.8, 29.2, 12.6, 35.2, 1.2, 1.2, mat="latao", z0=8.8, metal="polido")
    c.cilindro(12.6, 35.2, 6.0, 35.5, 1.2, 1.2, mat="latao", z0=8.8, metal="polido")
    c.esfera(4.6, 35.4, 2.5, 2.5, mat="latao", z0=9.8, metal="polido")

    # 3. Selo de cera da Relíquia (V17) + fita lacre no broquel
    p_selo = c.esfera(28.5, 31.5, 3.3, 3.3, mat="lacre_reliquia", z0=10.5, rz=1.8)
    c.detalhe_pixel(28, 31, "latao", 1, part=p_selo)

    return c.render()


def circuito_lamina() -> Image.Image:
    """Circuito: Lâmina carregada — placa industrial com abas de encaixe, bobina e núcleo ciano."""
    c = Canvas40()

    # 0. Abas / bornes laterais de encaixe (quebram a silhueta quadrada -> leitura imediata de circuito!)
    for y_tab in (13.0, 27.0):
        c.poligono([(3.0, y_tab - 2.0), (8.0, y_tab - 2.0), (8.0, y_tab + 2.0), (3.0, y_tab + 2.0)], mat="latao", z0=1.5, metal="polido")
        c.poligono([(32.0, y_tab - 2.0), (37.0, y_tab - 2.0), (37.0, y_tab + 2.0), (32.0, y_tab + 2.0)], mat="latao", z0=1.5, metal="polido")
    # Pino superior de trava
    c.poligono([(17.0, 3.5), (23.0, 3.5), (23.0, 7.5), (17.0, 7.5)], mat="ferro", z0=1.6, metal="fosco")

    # 1. Chapa chanfrada de ferro fosco
    pts_base = [
        (10.0, 6.5), (30.0, 6.5), (33.5, 10.0), (33.5, 30.0),
        (30.0, 33.5), (10.0, 33.5), (6.5, 30.0), (6.5, 10.0),
    ]
    def normal_placa(px: float, py: float) -> tuple[float, float, float, float]:
        dx = (px - 20.0) / 14.0
        dy = (py - 20.0) / 14.0
        nx, ny = dx * 0.35, dy * 0.35
        if px < 9.5:
            nx = -0.65
        elif px > 30.5:
            nx = 0.65
        if py < 9.5:
            ny = -0.65
        elif py > 30.5:
            ny = 0.65
        nz = math.sqrt(max(0.2, 1.0 - min(0.85, nx * nx + ny * ny)))
        return (nx, ny, nz, nz * 2.0)

    p_placa = c.poligono(pts_base, mat="ferro", z0=2.2, normal_fn=normal_placa, metal="fosco")

    # 2. Leito isolante interno de couro escuro / resina
    c.poligono([(10.5, 10.5), (29.5, 10.5), (29.5, 29.5), (10.5, 29.5)], mat="couro_escuro", z0=4.2, bias=0.10)

    # 3. Trilha condutora diagonal em formato de lâmina + bobina
    c.cilindro(12.5, 27.5, 26.5, 13.5, 1.8, 1.8, mat="latao", z0=5.2, metal="polido")
    for k in range(3):
        c.cilindro(15.0 + k * 2.3, 21.5 - k * 2.3, 18.5 + k * 2.3, 25.0 - k * 2.3, 1.05, 1.05, mat="aco_claro", z0=6.2, metal="polido")

    # 4. Terminal inferior-esquerdo + condensador de Corrente (topo-direita, único acento saturado!)
    c.esfera(12.5, 27.5, 3.0, 3.0, mat="latao", z0=6.0, rz=1.6, metal="polido")
    c.esfera(12.5, 27.5, 1.4, 1.4, mat="ferro", z0=7.4, rz=1.0, metal="fosco")
    c.esfera(26.0, 14.0, 5.2, 5.2, mat="latao", z0=6.0, rz=2.0, metal="polido")
    p_nuc = c.esfera(26.0, 14.0, 3.6, 3.6, mat="cristal", z0=7.5, rz=2.6)
    c.detalhe_pixel(24, 12, "cristal", 0, part=p_nuc)
    c.detalhe_pixel(25, 12, "cristal", 0, part=p_nuc)

    for rx, ry in ((9, 9), (29, 9), (9, 29), (29, 29)):
        c.rebite(rx, ry, mat="latao", part=p_placa)

    return c.render()


def pocao_vida() -> Image.Image:
    """Poção de vida: vidro fumê neutro de botica, líquido carmesim cheio (78%), rolha e cinta de couro."""
    c = Canvas40()

    # 1. Rolha de cortiça no topo
    p_rolha = c.cilindro(20.0, 5.5, 20.0, 10.5, 3.0, 2.7, mat="madeira", z0=3.0)
    c.detalhe_pixel(19, 6, "madeira", 0, part=p_rolha)

    # 2. Pescoço de vidro fumê neutro (`ferro` frio/escuro, nunca azul de mana!) + aro de latão + amarra de couro
    c.cilindro(20.0, 9.5, 20.0, 15.8, 3.9, 4.5, mat="ferro", z0=3.4, bias=0.14)
    c.cilindro(15.2, 10.5, 24.8, 10.5, 1.6, 1.6, mat="latao", z0=5.5, metal="polido")
    c.cilindro(15.8, 14.2, 24.2, 14.2, 1.5, 1.5, mat="couro_escuro", z0=5.6)

    # 3. Bojo de vidro espesso fumê (parede externa neutra escura para fazer o carmesim brilhar!)
    cx, cy, rx, ry = 20.0, 25.0, 11.8, 10.8
    p_vidro = c.esfera(cx, cy, rx, ry, mat="ferro", z0=4.0, rz=6.0, bias=0.20)

    # 4. Líquido carmesim preenchendo ~78% do bojo (leitura instantânea de poção de vida!)
    for y in range(17, 36):
        for x in range(8, 32):
            dx = (x + 0.5 - cx) / (rx - 1.3)
            dy = (y + 0.5 - cy) / (ry - 1.3)
            if dx * dx + dy * dy <= 1.0:
                menisco = (y + 0.5) - (18.6 + 1.0 * (1.0 - min(1.0, dx * dx)))
                if menisco >= 0.0:
                    c.mat[y][x] = "capa_vermelha"
                    c.metal_mode[y][x] = ""
                    if menisco < 1.5:
                        c.tone_bias[y][x] = -0.32
                    else:
                        c.tone_bias[y][x] = -0.04

    # 5. Correia de couro com fivela de latão abraçando a base do frasco
    c.cilindro(10.0, 29.5, 30.0, 29.5, 1.6, 1.6, mat="couro_escuro", z0=9.6)
    c.esfera(20.0, 29.6, 2.3, 2.0, mat="latao", z0=10.8, metal="polido")
    c.detalhe_pixel(20, 29, "couro_escuro", 5)

    # 6. Brilho especular contínuo de vidro (arco limpo de 2 px no lado da luz, sem pixels isolados)
    for bx, by, t in ((13, 19, 0), (14, 19, 1), (12, 20, 0), (13, 20, 1), (12, 21, 0), (12, 22, 1), (12, 23, 1)):
        c.detalhe_pixel(bx, by, "aco_claro", t, part=p_vidro)
    c.detalhe_pixel(18, 12, "aco_claro", 1)
    c.detalhe_pixel(18, 13, "aco_claro", 2)

    return c.render()


def cristal_corrente() -> Image.Image:
    """Cristal de Corrente: prisma ciano facetado preso em braçadeira industrial de ferro e latão."""
    c = Canvas40()

    # 1. Estilhaço secundário encaixado à esquerda (sem fresta/furo entre os cristais)
    pts_sub_l = [(12.0, 14.5), (8.5, 22.0), (11.5, 28.0), (14.5, 22.5)]
    pts_sub_r = [(12.0, 14.5), (14.5, 22.5), (11.5, 28.0), (16.5, 26.5)]
    c.poligono(pts_sub_l, mat="cristal", z0=3.0, normal_fn=lambda px, py: (-0.7, -0.45, 0.55, 1.8))
    c.poligono(pts_sub_r, mat="cristal", z0=3.0, normal_fn=lambda px, py: (0.4, 0.4, 0.82, 1.5), bias=0.18)

    # 2. Prisma principal hexagonal de cristal ciano (3 facetas verticais duras)
    pts_f1 = [(21.0, 4.0), (13.5, 13.0), (14.5, 27.5), (18.5, 28.5), (18.5, 12.5)]
    pts_f2 = [(21.0, 4.0), (18.5, 12.5), (18.5, 28.5), (24.0, 28.0), (24.5, 12.5)]
    pts_f3 = [(21.0, 4.0), (24.5, 12.5), (24.0, 28.0), (28.0, 25.5), (27.5, 13.5)]

    p_f1 = c.poligono(pts_f1, mat="cristal", z0=4.5, normal_fn=lambda px, py: (-0.78, -0.48, 0.40, 2.2), bias=-0.12)
    p_f2 = c.poligono(pts_f2, mat="cristal", z0=4.5, normal_fn=lambda px, py: (-0.18, -0.25, 0.95, 2.8), bias=0.02)
    c.poligono(pts_f3, mat="cristal", z0=4.5, normal_fn=lambda px, py: (0.72, 0.35, 0.58, 1.8), bias=0.22)

    for y in range(7, 25):
        c.detalhe_pixel(18, y, "cristal", 0 if y < 16 else 1, part=p_f1)
    c.detalhe_pixel(20, 6, "cristal", 0, part=p_f2)
    c.detalhe_pixel(21, 7, "cristal", 0, part=p_f2)

    # 3. Soquete / braçadeira de extração em ferro fosco e latão
    pts_base = [(11.5, 27.0), (29.5, 27.0), (31.0, 33.0), (27.0, 35.5), (14.0, 35.5), (10.0, 33.0)]
    p_soq = c.poligono(pts_base, mat="ferro", z0=7.5, metal="fosco")
    c.cilindro(11.5, 27.5, 29.5, 27.5, 2.0, 2.0, mat="latao", z0=8.2, metal="polido")
    c.cilindro(28.0, 27.0, 27.0, 20.5, 1.3, 1.1, mat="latao", z0=8.4, metal="polido")
    c.cilindro(13.0, 27.0, 14.0, 22.0, 1.3, 1.1, mat="latao", z0=8.4, metal="polido")
    c.rebite(15, 31, mat="latao", part=p_soq)
    c.rebite(24, 31, mat="latao", part=p_soq)

    return c.render()


RECEITAS = {
    "espada_ferro": espada_ferro,
    "machado_ferro": machado_ferro,
    "cajado_carvalho": cajado_carvalho,
    "elmo_ferro": elmo_ferro,
    "baioneta_3o_batalhao": baioneta_3o_batalhao,
    "circuito_lamina": circuito_lamina,
    "pocao_vida": pocao_vida,
    "cristal_corrente": cristal_corrente,
}
