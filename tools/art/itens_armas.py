"""Receitas 40×40 px para as 19 armas restantes (categoria 01 · Armas; 3 já estão em itens_piloto.py)."""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def porrete() -> Image.Image:
    """Porrete de trincheira: cabo de pinho engrossando na cabeça com cinta de ferro e pregos."""
    c = Canvas40()
    # Cabo de madeira engrossando para o topo-direita
    c.cilindro(6.5, 34.0, 17.0, 23.5, 2.0, 2.5, mat="madeira", z0=2.0)
    c.cilindro(17.0, 23.5, 31.0, 9.5, 2.5, 5.2, mat="madeira", z0=2.2)
    c.esfera(31.5, 9.0, 5.2, 5.2, mat="madeira", z0=2.3, rz=4.5)
    # Empunhadura enfaixada em couro escuro
    c.cilindro(7.5, 33.0, 14.5, 26.0, 2.4, 2.5, mat="couro_escuro", z0=2.5)
    c.esfera(5.5, 35.0, 2.2, 2.2, mat="couro", z0=2.8)
    # Cinta de ferro batido abraçando a cabeça
    c.cilindro(25.0, 15.5, 28.5, 12.0, 4.7, 5.2, mat="ferro", z0=3.4, metal="fosco")
    # Pregos curtos de caixote saindo da cabeça
    for (x0, y0, x1, y1) in (
        (29.0, 5.5, 27.5, 2.5),
        (34.0, 7.0, 36.8, 5.2),
        (34.5, 11.5, 37.5, 12.5),
        (27.0, 12.0, 24.0, 10.5),
    ):
        c.cilindro(x0, y0, x1, y1, 1.2, 0.7, mat="ferro", z0=3.2, metal="polido")
    return c.render()


def porrete_cravejado() -> Image.Image:
    """Porrete cravejado (T2): madeira escura reforçada com bandas de ferro, rebites e cravos de aço."""
    c = Canvas40()
    c.cilindro(6.0, 34.5, 17.5, 23.0, 2.1, 2.7, mat="casca", z0=2.0)
    c.cilindro(17.5, 23.0, 30.8, 9.8, 2.7, 5.5, mat="casca", z0=2.2)
    c.esfera(31.2, 9.2, 5.5, 5.5, mat="casca", z0=2.3, rz=4.8)
    # Cabo de couro + pomo de latão
    c.cilindro(7.2, 33.3, 14.5, 26.0, 2.5, 2.6, mat="couro_escuro", z0=2.5)
    c.cilindro(5.0, 35.5, 7.2, 33.3, 2.6, 2.4, mat="latao", z0=2.8, metal="polido")
    # Duas cintas pesadas de ferro rebitado com aro de latão
    p_c1 = c.cilindro(22.5, 18.0, 25.5, 15.0, 4.3, 4.8, mat="ferro", z0=3.5, metal="fosco")
    c.cilindro(27.0, 13.5, 31.0, 9.5, 5.5, 5.8, mat="ferro", z0=3.8, metal="polido")
    c.cilindro(25.2, 15.3, 27.2, 13.3, 4.8, 5.1, mat="latao", z0=3.9, metal="polido")
    c.rebite(24, 16, mat="latao", part=p_c1)
    # Cravos de couraça salientes em aço claro
    for (x0, y0, x1, y1) in (
        (28.5, 5.2, 27.5, 2.0),
        (33.5, 5.8, 36.8, 3.2),
        (35.2, 10.5, 38.2, 11.2),
        (32.5, 14.5, 35.2, 17.0),
        (25.5, 10.2, 22.8, 8.2),
    ):
        c.cilindro(x0, y0, x1, y1, 1.5, 0.7, mat="aco_claro", z0=4.2, metal="polido")
    return c.render()


def espada_aco() -> Image.Image:
    """Espada e broquel de aço (T2): lâmina larga de aço de fundição em primeiro plano + broquel rebitado atrás."""
    c = Canvas40()
    # Broquel de aço e latão atrás-direita
    cx, cy, rx, ry = 23.5, 25.5, 8.8, 9.2
    p_aro = c.esfera(cx, cy, rx, ry, mat="latao", z0=2.0, rz=1.9, metal="polido")
    c.esfera(cx, cy, rx - 1.8, ry - 1.8, mat="ferro", z0=2.7, rz=2.0, metal="polido", bias=-0.05)
    c.esfera(cx, cy, 3.0, 3.0, mat="latao", z0=4.8, rz=1.4, metal="polido")
    c.esfera(cx, cy, 1.8, 1.8, mat="aco_claro", z0=5.8, rz=1.3, metal="polido")
    for ang_deg in (30, 120, 210, 315):
        a = math.radians(ang_deg)
        c.rebite(int(round(cx + math.cos(a) * (rx - 1.2))), int(round(cy + math.sin(a) * (ry - 1.2))), mat="aco_claro", part=p_aro)

    # Espada de aço de fundição em primeiro plano (guarda em cruz de latão + lâmina dupla brilhante)
    p_lam = c.lamina(13.0, 27.0, 36.2, 3.8, w0=3.4, w1=2.4, ponta=7.0, mat="aco_claro", gume_mat="aco_claro", z0=8.2)
    for k in range(11):
        c.detalhe_pixel(18 + k, 22 - k, "ferro", 4, part=p_lam)
    # Cruzeta de latão robusta
    c.cilindro(8.2, 22.0, 18.8, 32.2, 2.0, 1.8, mat="latao", z0=9.6, metal="polido")
    c.esfera(8.2, 22.0, 2.0, 2.0, mat="latao", z0=9.8, metal="polido")
    c.esfera(18.8, 32.2, 2.0, 2.0, mat="latao", z0=9.8, metal="polido")
    # Punho de couro escuro com espiral de latão + pomo facetado
    c.cilindro(5.5, 34.5, 13.5, 26.5, 2.1, 2.0, mat="couro_escuro", z0=9.0)
    c.cilindro(8.0, 32.0, 9.8, 30.2, 2.2, 2.2, mat="latao", z0=9.2, metal="polido")
    c.esfera(4.8, 35.2, 2.6, 2.6, mat="latao", z0=9.8, metal="polido")
    return c.render()


def machado_aco() -> Image.Image:
    """Machado de sapa forjado (T2): cabeça de aço de fundição larga, contra-pico duplo e cabo com arame."""
    c = Canvas40()
    c.cilindro(6.0, 34.8, 29.8, 11.0, 2.4, 2.2, mat="casca", z0=2.0)
    # Arame/faixa metálica enrolada no cabo
    c.cilindro(8.0, 32.8, 15.8, 25.0, 2.7, 2.6, mat="couro_escuro", z0=2.3)
    for t in (0.15, 0.45, 0.75):
        mx = 8.0 + (15.8 - 8.0) * t
        my = 32.8 + (25.0 - 32.8) * t
        c.cilindro(mx - 0.6, my + 0.6, mx + 0.6, my - 0.6, 2.8, 2.8, mat="aco_claro", z0=2.5, metal="polido")
    c.cilindro(4.8, 36.0, 7.6, 33.2, 2.7, 2.5, mat="latao", z0=2.7, metal="polido")

    def norm_l(px: float, py: float) -> tuple[float, float, float, float]:
        dx, dy = (px - 26.0) / 10.0, (py - 16.0) / 10.0
        nx, ny = dx * 0.55 - 0.15, dy * 0.55 - 0.15
        nz = math.sqrt(max(0.15, 1.0 - min(0.85, nx * nx + ny * ny)))
        return (nx, ny, nz, nz * 2.6)

    pts_lam = [
        (22.0, 14.5), (27.5, 8.2), (35.0, 12.8), (37.2, 19.5),
        (35.4, 27.2), (30.2, 30.0), (28.0, 25.5), (25.2, 20.8), (22.0, 18.0),
    ]
    p_head = c.poligono(pts_lam, mat="ferro", z0=3.2, normal_fn=norm_l, metal="polido")
    pts_gume = [
        (32.0, 11.8), (35.1, 13.0), (37.3, 19.5), (35.5, 27.2),
        (30.2, 30.0), (29.0, 27.0), (32.8, 24.6), (34.0, 19.5), (32.0, 14.5),
    ]
    c.poligono(pts_gume, mat="aco_claro", z0=3.7, normal_fn=norm_l, metal="polido", part=p_head)
    # Contra-pico forjado em aço
    c.poligono([(22.5, 14.8), (27.5, 8.8), (20.5, 4.5), (13.5, 4.0), (18.2, 10.2)], mat="aco_claro", z0=3.2, metal="polido")
    p_olhal = c.cilindro(22.5, 18.2, 29.8, 11.0, 3.2, 3.0, mat="latao", z0=4.2, metal="polido")
    c.cilindro(28.8, 12.0, 31.2, 9.6, 2.4, 2.0, mat="aco_claro", z0=4.8, metal="polido")
    c.rebite(25, 15, mat="aco_claro", part=p_olhal)
    return c.render()


def lanca_ferro() -> Image.Image:
    """Lança de patrulha: haste comprida, ponta de ferro fosco em folha e amarra de couro."""
    c = Canvas40()
    # Haste longa atravessando a diagonal toda
    c.cilindro(4.5, 35.5, 26.5, 13.5, 1.8, 1.8, mat="madeira", z0=2.0)
    # Ponteira inferior simples
    c.cilindro(3.8, 36.2, 6.2, 33.8, 1.9, 1.8, mat="ferro", z0=2.3, metal="fosco")
    # Amarra de couro no colar
    c.cilindro(21.5, 18.5, 25.5, 14.5, 2.3, 2.3, mat="couro_escuro", z0=2.6)
    # Soquete + ponta de lança em folha de ferro/aço
    c.cilindro(24.5, 15.5, 27.5, 12.5, 2.5, 2.0, mat="ferro", z0=3.0, metal="fosco")
    c.lamina(25.5, 14.5, 36.8, 3.2, w0=3.4, w1=2.6, ponta=8.5, mat="ferro", gume_mat="aco_claro", z0=3.4)
    return c.render()


def lanca_aco() -> Image.Image:
    """Lança de patrulha de aço (T2): ponta de aço de fundição com cruzeta, anel de latão e flâmula vermelha."""
    c = Canvas40()
    c.cilindro(4.5, 35.5, 26.0, 14.0, 1.8, 1.9, mat="casca", z0=2.0)
    c.cilindro(3.6, 36.4, 6.5, 33.5, 2.0, 1.9, mat="latao", z0=2.4, metal="polido")
    # Flâmula de patrulha rasgada pendendo do colar
    c.poligono([(21.5, 18.5), (25.5, 14.8), (27.2, 23.0), (24.0, 21.5), (22.5, 25.5), (20.2, 21.0)], mat="tinta_vermelha", z0=1.2)
    # Colar e travessa de latão
    c.cilindro(23.5, 16.5, 26.8, 13.2, 2.6, 2.4, mat="latao", z0=3.0, metal="polido")
    c.cilindro(22.0, 12.5, 28.0, 18.5, 1.4, 1.4, mat="latao", z0=3.5, metal="polido")
    # Ponta larga de aço de fundição
    c.lamina(25.0, 15.0, 37.0, 3.0, w0=3.8, w1=2.8, ponta=9.0, mat="aco_claro", gume_mat="aco_claro", z0=3.8)
    return c.render()


def besta_leve() -> Image.Image:
    """Besta de parapeito: coronha diagonal de madeira, arco curvo de campanha, corda e virote."""
    c = Canvas40()
    # Arco curvo atravessado na ponta superior-direita (perpendicular à coronha)
    pts_arco = [(10.0, 6.5), (17.0, 9.0), (24.5, 15.5), (30.5, 23.0), (33.5, 30.0)]
    for a, b in zip(pts_arco, pts_arco[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], 1.9, 1.7, mat="madeira", z0=3.0)
    # Corda esticada em V até a trava da coronha
    c.cilindro(10.5, 7.0, 17.5, 22.5, 0.85, 0.85, mat="lona", z0=2.2)
    c.cilindro(33.0, 29.5, 17.5, 22.5, 0.85, 0.85, mat="lona", z0=2.2)
    # Coronha robusta de madeira na diagonal
    c.cilindro(6.5, 33.5, 27.5, 12.5, 2.9, 2.3, mat="madeira", z0=4.0)
    c.cilindro(5.5, 34.5, 11.0, 29.0, 3.4, 2.8, mat="couro_escuro", z0=4.2)
    # Abraçadeira de ferro no encontro do arco + gatilho
    c.cilindro(23.0, 17.0, 26.8, 13.2, 3.1, 2.9, mat="ferro", z0=5.0, metal="fosco")
    c.cilindro(15.5, 26.5, 18.0, 29.5, 1.2, 1.0, mat="ferro", z0=3.5, metal="fosco")
    # Virote armado pronto para disparo
    c.cilindro(18.0, 22.0, 33.0, 7.0, 1.0, 1.0, mat="couro", z0=5.5)
    c.lamina(30.0, 10.0, 36.2, 3.8, w0=2.2, w1=1.4, ponta=4.5, mat="ferro", gume_mat="aco_claro", z0=5.8)
    return c.render()


def besta_pesada() -> Image.Image:
    """Besta pesada de parapeito (T2): arco de aço, coronha escura, manivela de latão e estribo."""
    c = Canvas40()
    # Estribo de ferro na ponta frontal
    c.cilindro(28.5, 11.5, 33.0, 7.0, 1.2, 1.2, mat="ferro", z0=2.4, metal="polido")
    c.cilindro(25.0, 8.0, 29.5, 3.5, 1.2, 1.2, mat="ferro", z0=2.4, metal="polido")
    c.cilindro(29.5, 3.5, 33.0, 7.0, 1.2, 1.2, mat="ferro", z0=2.4, metal="polido")
    # Arco reforçado em aço claro/ferro
    pts_arco = [(9.0, 6.0), (16.5, 8.5), (24.5, 15.5), (31.0, 23.5), (34.0, 31.0)]
    for a, b in zip(pts_arco, pts_arco[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], 2.2, 2.0, mat="ferro", z0=3.2, metal="polido")
    c.esfera(9.0, 6.0, 2.0, 2.0, mat="latao", z0=3.8, metal="polido")
    c.esfera(34.0, 31.0, 2.0, 2.0, mat="latao", z0=3.8, metal="polido")
    # Corda metálica
    c.cilindro(9.5, 6.5, 16.5, 23.5, 0.9, 0.9, mat="aco_claro", z0=2.5)
    c.cilindro(33.5, 30.5, 16.5, 23.5, 0.9, 0.9, mat="aco_claro", z0=2.5)
    # Coronha escura + manivela de latão na lateral
    c.cilindro(5.8, 34.2, 27.5, 12.5, 3.2, 2.6, mat="casca", z0=4.2)
    c.esfera(14.5, 28.0, 3.0, 3.0, mat="latao", z0=5.5, metal="polido")
    c.esfera(14.5, 28.0, 1.3, 1.3, mat="ferro", z0=6.6, metal="fosco")
    c.cilindro(22.5, 17.5, 26.8, 13.2, 3.3, 3.0, mat="latao", z0=5.2, metal="polido")
    # Virote de aço pesado
    c.cilindro(17.5, 22.5, 33.5, 6.5, 1.1, 1.1, mat="ferro", z0=5.8)
    c.lamina(30.5, 9.5, 37.0, 3.0, w0=2.5, w1=1.6, ponta=5.0, mat="aco_claro", gume_mat="aco_claro", z0=6.2)
    return c.render()


def adagas_ferro() -> Image.Image:
    """Adagas de trincheira: par cruzado em X de facas curtas com guarda de soco de ferro."""
    c = Canvas40()
    # Adaga esquerda (atrás): cabo embaixo-direita -> ponta cima-esquerda
    c.lamina(26.5, 26.5, 6.5, 6.5, w0=2.6, w1=1.8, ponta=6.0, mat="ferro", gume_mat="aco_claro", z0=2.5)
    c.cilindro(22.0, 29.0, 29.0, 22.0, 1.5, 1.5, mat="ferro", z0=3.4, metal="fosco")
    c.cilindro(26.5, 26.5, 33.5, 33.5, 1.9, 1.8, mat="couro_escuro", z0=3.0)
    c.esfera(34.2, 34.2, 2.1, 2.1, mat="ferro", z0=3.5, metal="fosco")

    # Adaga direita (na frente): cabo embaixo-esquerda -> ponta cima-direita
    c.lamina(13.5, 26.5, 33.5, 6.5, w0=2.8, w1=1.9, ponta=6.2, mat="ferro", gume_mat="aco_claro", z0=6.0)
    c.cilindro(11.0, 22.0, 18.0, 29.0, 1.6, 1.6, mat="ferro", z0=7.0, metal="fosco")
    c.cilindro(6.5, 33.5, 13.5, 26.5, 2.0, 1.9, mat="couro_escuro", z0=6.5)
    # Guarda de soco de trincheira na adaga da frente
    c.cilindro(15.5, 28.0, 12.0, 34.0, 1.0, 1.0, mat="ferro", z0=6.4, metal="fosco")
    c.cilindro(12.0, 34.0, 6.5, 34.0, 1.0, 1.0, mat="ferro", z0=6.4, metal="fosco")
    c.esfera(5.8, 34.2, 2.2, 2.2, mat="latao", z0=7.2, metal="polido")
    return c.render()


def adagas_aco() -> Image.Image:
    """Adagas de aço de fundição (T2): par cruzado brilhante com guarda e pomos de latão."""
    c = Canvas40()
    # Adaga trás
    c.lamina(26.5, 26.5, 6.0, 6.0, w0=2.8, w1=1.9, ponta=6.5, mat="aco_claro", gume_mat="aco_claro", z0=2.5)
    c.cilindro(21.5, 29.5, 29.5, 21.5, 1.7, 1.6, mat="latao", z0=3.6, metal="polido")
    c.cilindro(26.5, 26.5, 33.8, 33.8, 2.0, 1.9, mat="couro_escuro", z0=3.2)
    c.esfera(34.5, 34.5, 2.3, 2.3, mat="latao", z0=3.8, metal="polido")

    # Adaga frente
    c.lamina(13.5, 26.5, 34.0, 6.0, w0=3.0, w1=2.0, ponta=6.5, mat="aco_claro", gume_mat="aco_claro", z0=6.2)
    c.cilindro(10.5, 21.5, 18.5, 29.5, 1.8, 1.7, mat="latao", z0=7.4, metal="polido")
    c.cilindro(6.2, 33.8, 13.5, 26.5, 2.0, 1.9, mat="couro_escuro", z0=6.8)
    c.cilindro(15.5, 28.0, 12.2, 34.2, 1.1, 1.1, mat="latao", z0=6.6, metal="polido")
    c.cilindro(12.2, 34.2, 6.2, 34.2, 1.1, 1.1, mat="latao", z0=6.6, metal="polido")
    c.esfera(5.5, 34.5, 2.4, 2.4, mat="latao", z0=7.6, metal="polido")
    return c.render()


def arco_curto() -> Image.Image:
    """Arco curto: teixo de sebe curvado, corda encerada e flecha armada."""
    c = Canvas40()
    # Corda esticada
    c.cilindro(10.5, 6.5, 33.5, 29.5, 0.9, 0.9, mat="lona", z0=2.0)
    # Arco curvo em C voltado para topo-direita
    pts = [(10.0, 6.0), (18.5, 7.5), (26.5, 13.5), (32.5, 21.5), (34.0, 30.0)]
    for a, b in zip(pts, pts[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], 2.0, 1.8, mat="madeira", z0=3.5)
    # Empunhadura de couro no meio do arco
    c.cilindro(24.0, 11.5, 28.5, 16.0, 2.5, 2.5, mat="couro_escuro", z0=4.0)
    # Flecha cruzando da corda até além do arco
    c.cilindro(10.5, 29.5, 32.0, 8.0, 1.0, 1.0, mat="madeira", z0=5.0)
    c.lamina(29.5, 10.5, 35.8, 4.2, w0=2.1, w1=1.4, ponta=4.5, mat="ferro", gume_mat="aco_claro", z0=5.5)
    # Empenamento de penas na cauda da flecha
    c.poligono([(7.0, 33.0), (12.5, 27.5), (10.0, 26.0), (6.5, 29.5)], mat="creme", z0=4.8)
    c.poligono([(7.0, 33.0), (12.5, 27.5), (14.0, 30.0), (10.5, 33.5)], mat="creme", z0=4.8)
    return c.render()


def arco_longo() -> Image.Image:
    """Arco longo (T2): arco recurvo da guarda da vila em madeira escura com ponteiras de latão."""
    c = Canvas40()
    c.cilindro(8.0, 5.5, 34.5, 32.0, 0.95, 0.95, mat="creme", z0=2.0)
    pts = [(7.5, 5.0), (17.5, 6.0), (26.5, 13.0), (33.5, 22.0), (35.0, 32.5)]
    for a, b in zip(pts, pts[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], 2.2, 2.0, mat="casca", z0=3.6)
    # Ponteiras de latão nas extremidades
    c.esfera(7.5, 5.0, 2.2, 2.2, mat="latao", z0=4.2, metal="polido")
    c.esfera(35.0, 32.5, 2.2, 2.2, mat="latao", z0=4.2, metal="polido")
    # Empunhadura reforçada com latão e couro
    c.cilindro(23.5, 10.8, 29.2, 16.5, 2.7, 2.7, mat="couro_escuro", z0=4.2)
    c.cilindro(25.2, 12.2, 27.5, 14.5, 2.9, 2.9, mat="latao", z0=4.4, metal="polido")
    # Flecha de aço emplumada em vermelho-lacre
    c.cilindro(9.5, 30.5, 32.5, 7.5, 1.05, 1.05, mat="madeira", z0=5.2)
    c.lamina(29.8, 10.2, 36.8, 3.2, w0=2.4, w1=1.5, ponta=5.0, mat="aco_claro", gume_mat="aco_claro", z0=5.8)
    c.poligono([(6.0, 34.0), (11.5, 28.5), (9.0, 27.0), (5.5, 30.5)], mat="tinta_vermelha", z0=5.0)
    c.poligono([(6.0, 34.0), (11.5, 28.5), (13.0, 31.0), (9.5, 34.5)], mat="tinta_vermelha", z0=5.0)
    return c.render()


def cajado_teixo() -> Image.Image:
    """Cajado rúnico de teixo (Academia T2): madeira escura polida, selo de prata e prisma violeta."""
    c = Canvas40()
    c.cilindro(5.5, 35.0, 26.5, 14.0, 2.0, 2.2, mat="casca", z0=2.0)
    c.cilindro(4.4, 36.1, 7.4, 33.1, 2.3, 2.1, mat="aco_claro", z0=2.6, metal="polido")
    c.cilindro(14.0, 26.5, 16.0, 24.5, 2.4, 2.4, mat="latao", z0=2.6, metal="polido")
    # Fita escura roxo-Academia
    c.poligono([(21.8, 18.5), (26.2, 15.0), (27.5, 24.5), (23.5, 27.0), (21.5, 22.0)], mat="roxo_escuro", z0=1.2)
    # Colar duplo prata + latão
    c.cilindro(23.5, 17.0, 27.5, 13.0, 3.0, 3.2, mat="aco_claro", z0=3.2, metal="polido")
    # Coroa de prata/aço com anel externo
    c.cilindro(26.0, 13.0, 24.5, 6.2, 1.5, 1.3, mat="aco_claro", z0=3.6, metal="polido")
    c.cilindro(24.5, 6.2, 31.2, 3.8, 1.3, 1.1, mat="aco_claro", z0=3.6, metal="polido")
    c.cilindro(27.5, 14.2, 34.2, 15.0, 1.5, 1.3, mat="aco_claro", z0=3.6, metal="polido")
    c.cilindro(34.2, 15.0, 36.2, 8.8, 1.3, 1.1, mat="aco_claro", z0=3.6, metal="polido")
    c.esfera(35.2, 4.8, 1.7, 1.7, mat="latao", z0=4.5, metal="polido")
    # Prisma violeta da Academia (cristal_roxo)
    pts_l = [(34.8, 4.8), (26.8, 7.6), (27.0, 13.2), (31.0, 9.5)]
    pts_r = [(34.8, 4.8), (31.0, 9.5), (27.0, 13.2), (33.5, 13.0)]
    p_l = c.poligono(pts_l, mat="cristal_roxo", z0=4.8, normal_fn=lambda px, py: (-0.65, -0.55, 0.52, 2.2))
    c.poligono(pts_r, mat="cristal_roxo", z0=4.8, normal_fn=lambda px, py: (0.45, 0.45, 0.77, 1.8), bias=0.14)
    c.detalhe_pixel(30, 8, "cristal_roxo", 0, part=p_l)
    return c.render()


def cajado_folha() -> Image.Image:
    """Cajado de folha (Academia T1): galho vivo brotando folhas + lanterna pequena de latão."""
    c = Canvas40()
    # Galho vivo levemente sinuoso
    c.cilindro(5.5, 35.0, 17.0, 23.0, 2.0, 2.1, mat="madeira", z0=2.0)
    c.cilindro(17.0, 23.0, 27.5, 11.5, 2.1, 2.2, mat="madeira", z0=2.1)
    c.cilindro(27.5, 11.5, 32.5, 6.5, 2.0, 1.4, mat="madeira", z0=2.2)
    # Ramo lateral em forquilha para lanterna/seiva
    c.cilindro(25.0, 14.5, 32.0, 15.0, 1.5, 1.2, mat="madeira", z0=2.3)
    # Copa de folhas vivas no topo
    c.esfera(29.0, 7.5, 4.5, 3.2, mat="folha", z0=3.4)
    c.esfera(33.5, 9.5, 3.8, 3.0, mat="folha", z0=3.2)
    c.esfera(24.5, 9.5, 3.4, 2.8, mat="folha_clara", z0=3.6)
    # Lanterna pequena de latão com núcleo de seiva verde pendendo sob a forquilha
    c.cilindro(31.5, 15.0, 31.5, 17.5, 1.0, 1.0, mat="latao", z0=3.0, metal="polido")
    c.esfera(31.5, 20.5, 3.0, 3.4, mat="latao", z0=3.4, metal="polido")
    p_g = c.esfera(31.5, 20.5, 2.0, 2.3, mat="cristal_verde", z0=4.4)
    c.detalhe_pixel(31, 19, "cristal_verde", 0, part=p_g)
    # Anel de latão na base
    c.cilindro(4.8, 35.7, 7.2, 33.3, 2.2, 2.1, mat="latao", z0=2.6, metal="polido")
    return c.render()


def cajado_folha_antigo() -> Image.Image:
    """Cajado de folha antiga (Academia T2): galho ancestral escuro com aro de latão, folhas luminosas e núcleo de seiva."""
    c = Canvas40()
    c.cilindro(5.2, 35.2, 16.5, 23.5, 2.1, 2.3, mat="casca", z0=2.0)
    c.cilindro(16.5, 23.5, 26.8, 12.0, 2.3, 2.5, mat="casca", z0=2.2)
    c.cilindro(4.5, 36.0, 7.4, 33.1, 2.4, 2.2, mat="latao", z0=2.6, metal="polido")
    # Trepadeira de folhas claras subindo pela haste
    c.cilindro(11.0, 29.0, 15.5, 24.5, 1.4, 1.4, mat="folha_clara", z0=3.2)
    c.cilindro(18.0, 22.0, 22.5, 17.5, 1.4, 1.4, mat="folha_clara", z0=3.2)
    # Aro solar de latão abraçando a copa
    c.cilindro(24.5, 14.5, 28.0, 11.0, 3.0, 3.0, mat="latao", z0=3.5, metal="polido")
    # Copa rica + núcleo de seiva luminosa no centro
    c.esfera(28.5, 7.0, 5.2, 3.8, mat="folha", z0=3.2)
    c.esfera(34.0, 11.0, 4.4, 3.6, mat="folha", z0=3.2)
    c.esfera(24.5, 10.0, 3.8, 3.4, mat="folha_clara", z0=3.6)
    c.esfera(31.0, 10.5, 3.6, 3.6, mat="latao", z0=4.2, metal="polido")
    p_s = c.esfera(31.0, 10.5, 2.6, 2.6, mat="cristal_verde", z0=5.2)
    c.detalhe_pixel(30, 9, "cristal_verde", 0, part=p_s)
    return c.render()


def orbe_cristal() -> Image.Image:
    """Orbe de cristal (Academia T1): esfera luminosa ciano em pedestal de latão e carvalho."""
    c = Canvas40()
    # Base de madeira e latão em 3/4
    c.esfera(20.0, 33.0, 9.5, 3.6, mat="madeira", z0=2.0, rz=2.2)
    c.esfera(20.0, 30.2, 7.6, 3.0, mat="latao", z0=3.5, rz=2.2, metal="polido")
    # Garras curtas de latão segurando a esfera
    c.cilindro(13.0, 29.5, 11.5, 22.0, 1.4, 1.1, mat="latao", z0=5.5, metal="polido")
    c.cilindro(27.0, 29.5, 28.5, 22.0, 1.4, 1.1, mat="latao", z0=5.5, metal="polido")
    # Esfera principal de cristal da Graça
    p_orb = c.esfera(20.0, 18.0, 10.5, 10.5, mat="cristal", z0=4.0, rz=9.0)
    # Brilho especular limpo em arco no quadrante superior-esquerdo
    for bx, by in ((15, 12), (16, 12), (14, 13), (15, 13), (14, 14)):
        c.detalhe_pixel(bx, by, "cristal", 0, part=p_orb)
    return c.render()


def orbe_arcano() -> Image.Image:
    """Orbe selado (Academia T2): orbe violeta cercado por anéis armilares de latão e base imperial."""
    c = Canvas40()
    # Base azul-oficial e latão
    c.esfera(20.0, 33.5, 10.2, 3.8, mat="azul_oficial", z0=2.0, rz=2.4)
    c.esfera(20.0, 30.5, 8.2, 3.2, mat="latao", z0=3.5, rz=2.2, metal="polido")
    # Anel armilar inclinado atrás/ao redor do orbe
    for deg in range(0, 360, 12):
        a = math.radians(deg)
        ax = 20.0 + math.cos(a) * 13.5
        ay = 18.0 + math.sin(a) * 5.2 - math.cos(a) * 4.2
        zb = 8.5 if math.sin(a) > 0 else 1.5
        c.esfera(ax, ay, 1.5, 1.5, mat="latao", z0=zb, rz=1.2, metal="polido")
    # Esfera violeta de Graça selada
    p_orb = c.esfera(20.0, 18.0, 9.6, 9.6, mat="cristal_roxo", z0=4.0, rz=8.0)
    for bx, by in ((15, 13), (16, 13), (15, 14), (16, 14)):
        c.detalhe_pixel(bx, by, "cristal_roxo", 0, part=p_orb)
    # Selo superior de latão
    c.esfera(20.0, 7.0, 2.2, 2.2, mat="latao", z0=8.0, metal="polido")
    return c.render()


def grimorio() -> Image.Image:
    """Grimório de estudante (Academia T1): livro encadernado em couro/vermelho com páginas creme e fecho de latão."""
    c = Canvas40()
    # Bloco de folhas creme (borda inferior e direita visíveis em 3/4)
    c.poligono([(10.5, 31.0), (31.5, 28.5), (32.5, 32.5), (11.5, 35.0)], mat="creme", z0=2.0)
    c.poligono([(29.5, 8.0), (33.0, 9.0), (32.5, 32.5), (29.5, 29.0)], mat="creme", z0=2.2)
    # Capa frontal carmesim-tinta (sóbria)
    p_capa = c.poligono([(8.0, 7.5), (30.5, 5.5), (31.0, 29.5), (9.5, 32.0)], mat="tinta_vermelha", z0=4.0)
    # Lombada de couro escuro com nervuras
    p_lomb = c.cilindro(8.2, 7.8, 9.8, 33.8, 2.8, 2.8, mat="couro_escuro", z0=4.8)
    for y_n in (12, 19, 26):
        c.cilindro(6.8, y_n, 11.2, y_n - 0.5, 1.0, 1.0, mat="latao", z0=6.8, metal="polido")
    # Fecho de latão na borda direita + brasão discreto no centro
    c.poligono([(27.0, 16.0), (34.0, 15.5), (34.0, 20.5), (27.0, 21.0)], mat="latao", z0=6.5, metal="polido")
    c.esfera(20.0, 18.0, 3.4, 4.0, mat="latao", z0=5.5, rz=1.2, metal="polido")
    c.esfera(20.0, 18.0, 1.9, 2.4, mat="couro_escuro", z0=6.5, rz=1.0)
    _ = p_capa, p_lomb
    return c.render()


def grimorio_antigo() -> Image.Image:
    """Grimório anotado (Academia T2): capa roxo-escuro, cantoneiras de latão, marcador e selo violeta."""
    c = Canvas40()
    # Marcador de pano saindo por baixo
    c.poligono([(18.0, 32.0), (22.5, 31.5), (23.5, 37.5), (20.5, 35.8), (18.2, 37.5)], mat="tinta_vermelha", z0=1.2)
    # Bloco de páginas creme espesso
    c.poligono([(10.0, 30.5), (32.0, 28.0), (33.0, 32.5), (11.0, 35.0)], mat="creme", z0=2.0)
    c.poligono([(29.5, 7.5), (33.5, 8.8), (33.0, 32.5), (29.5, 29.0)], mat="creme", z0=2.2)
    # Capa roxo-escuro da Academia
    c.poligono([(7.5, 7.0), (30.5, 5.0), (31.0, 29.5), (9.0, 32.0)], mat="roxo_escuro", z0=4.0)
    c.cilindro(7.8, 7.5, 9.4, 33.8, 3.0, 3.0, mat="preto_feltro", z0=4.8)
    for y_n in (11, 18, 25):
        c.cilindro(6.2, y_n, 11.0, y_n - 0.5, 1.1, 1.1, mat="latao", z0=6.8, metal="polido")
    # Cantoneiras de latão
    for (x0, y0) in ((26.0, 5.2), (26.5, 25.5)):
        c.poligono([(x0, y0), (x0 + 4.5, y0 - 0.4), (x0 + 4.6, y0 + 4.0), (x0 + 0.5, y0 + 4.2)], mat="latao", z0=5.8, metal="polido")
    # Fecho duplo de latão
    c.poligono([(27.5, 15.5), (34.5, 15.0), (34.5, 20.5), (27.5, 21.0)], mat="latao", z0=6.6, metal="polido")
    # Selo central com cristal violeta
    c.esfera(19.8, 18.0, 4.6, 5.2, mat="latao", z0=5.6, rz=1.5, metal="polido")
    p_g = c.esfera(19.8, 18.0, 3.0, 3.5, mat="cristal_roxo", z0=6.8, rz=1.8)
    c.detalhe_pixel(19, 17, "cristal_roxo", 0, part=p_g)
    return c.render()


RECEITAS = {
    "porrete": porrete,
    "porrete_cravejado": porrete_cravejado,
    "espada_aco": espada_aco,
    "machado_aco": machado_aco,
    "lanca_ferro": lanca_ferro,
    "lanca_aco": lanca_aco,
    "besta_leve": besta_leve,
    "besta_pesada": besta_pesada,
    "adagas_ferro": adagas_ferro,
    "adagas_aco": adagas_aco,
    "arco_curto": arco_curto,
    "arco_longo": arco_longo,
    "cajado_teixo": cajado_teixo,
    "cajado_folha": cajado_folha,
    "cajado_folha_antigo": cajado_folha_antigo,
    "orbe_cristal": orbe_cristal,
    "orbe_arcano": orbe_arcano,
    "grimorio": grimorio,
    "grimorio_antigo": grimorio_antigo,
}
