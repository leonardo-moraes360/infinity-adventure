"""Receitas 40×40 px para os 12 itens restantes de Consumíveis, Circuitos & Ferramentas (pocao_vida, cristal_corrente e circuito_lamina estão no piloto)."""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def pocao_mana() -> Image.Image:
    """Poção de mana (Academia): frasco facetado elegante de vidro fumê, líquido azul-safira e selo de latão."""
    c = Canvas40()
    # Rolha + pescoço fino com aro duplo de latão (largura limpa sem bicos L)
    c.cilindro(20.0, 4.5, 20.0, 9.2, 2.8, 2.6, mat="madeira", z0=3.0)
    c.cilindro(20.0, 8.8, 20.0, 14.8, 3.8, 4.4, mat="ferro", z0=3.4, bias=0.14)
    c.cilindro(16.2, 9.8, 23.8, 9.8, 1.5, 1.5, mat="latao", z0=5.5, metal="polido")
    c.cilindro(16.4, 13.8, 23.6, 13.8, 1.5, 1.5, mat="latao", z0=5.5, metal="polido")
    # Corpo facetado em diamante/hexágono da Academia
    pts_vidro = [(15.5, 14.5), (24.5, 14.5), (31.5, 24.0), (27.5, 34.5), (12.5, 34.5), (8.5, 24.0)]
    p_v = c.poligono(pts_vidro, mat="ferro", z0=4.0, bias=0.18)
    # Líquido azul-safira (`manto`) enchendo 76% do frasco
    for y in range(18, 35):
        for x in range(9, 31):
            if c.part[y][x] == p_v and y >= 19:
                c.mat[y][x] = "manto"
                c.metal_mode[y][x] = ""
                c.tone_bias[y][x] = -0.30 if y <= 20 else -0.02
    # Selo pendente de latão no pescoço + especular do vidro
    c.esfera(20.0, 17.0, 2.2, 2.2, mat="latao", z0=7.5, metal="polido")
    for bx, by, t in ((12, 21, 0), (13, 21, 1), (11, 22, 0), (11, 23, 1), (12, 24, 1)):
        c.detalhe_pixel(bx, by, "aco_claro", t, part=p_v)
    return c.render()


def pocao_estamina() -> Image.Image:
    """Poção de estamina: cantil baixo quadrado de campanha com tônico verde-erva e alça de couro."""
    c = Canvas40()
    # Rolha larga + gargalo curto
    c.cilindro(20.0, 5.5, 20.0, 10.5, 3.2, 3.0, mat="madeira", z0=3.0)
    c.cilindro(20.0, 10.0, 20.0, 15.0, 4.2, 4.6, mat="ferro", z0=3.4, bias=0.16)
    c.cilindro(15.0, 11.2, 25.0, 11.2, 1.6, 1.6, mat="latao", z0=5.5, metal="polido")
    # Corpo baixo chanfrado de cantil de campanha (silhueta própria!)
    pts_cantil = [(11.0, 15.0), (29.0, 15.0), (32.5, 19.0), (32.5, 31.5), (29.0, 35.0), (11.0, 35.0), (7.5, 31.5), (7.5, 19.0)]
    p_v = c.poligono(pts_cantil, mat="ferro", z0=4.0, bias=0.20)
    for y in range(19, 34):
        for x in range(8, 32):
            if c.part[y][x] == p_v:
                c.mat[y][x] = "folha"
                c.metal_mode[y][x] = ""
                c.tone_bias[y][x] = -0.28 if y <= 20 else -0.02
    # Correias cruzadas de couro + fivela
    c.cilindro(8.0, 26.5, 32.0, 26.5, 1.6, 1.6, mat="couro_escuro", z0=8.0)
    c.cilindro(20.0, 26.5, 20.0, 34.5, 1.6, 1.6, mat="couro_escuro", z0=7.8)
    c.esfera(20.0, 26.5, 2.2, 2.2, mat="latao", z0=9.6, metal="polido")
    for bx, by, t in ((11, 19, 0), (12, 19, 1), (10, 20, 0), (10, 21, 1)):
        c.detalhe_pixel(bx, by, "aco_claro", t, part=p_v)
    return c.render()


def unguento_resina() -> Image.Image:
    """Unguento de resina: pote baixo de barro com tampa de pano amarrada e resina âmbar escorrendo."""
    c = Canvas40()
    # Corpo bojudo de pote de barro/cerâmica rústica
    c.esfera(20.0, 25.5, 12.2, 9.8, mat="couro", z0=3.5, rz=6.5)
    c.cilindro(11.0, 32.5, 29.0, 32.5, 2.5, 2.5, mat="urso", z0=3.0)
    # Tampa de pano de lona amarrada com barbante sobre a boca
    c.esfera(20.0, 14.2, 10.6, 4.8, mat="lona", z0=6.0, rz=3.5)
    c.cilindro(10.5, 17.5, 29.5, 17.5, 1.8, 1.8, mat="couro_escuro", z0=8.2)
    # Gotas espessas de resina âmbar dourada escorrendo da borda
    c.cilindro(15.0, 18.0, 14.5, 24.5, 2.0, 1.6, mat="latao", z0=9.5, metal="polido")
    c.esfera(14.5, 25.2, 2.1, 2.4, mat="ouro", z0=9.8)
    c.cilindro(24.0, 18.0, 24.5, 22.0, 1.6, 1.3, mat="ouro", z0=9.4)
    c.esfera(24.5, 22.8, 1.7, 1.9, mat="ouro", z0=9.6)
    return c.render()


def carne_assada() -> Image.Image:
    """Carne assada: posta tostada na fogueira com osso à mostra e marcas de brasa."""
    c = Canvas40()
    # Osso saindo para baixo-esquerda
    c.cilindro(7.5, 32.0, 16.5, 23.0, 2.6, 2.4, mat="creme", z0=3.0)
    c.esfera(6.2, 30.8, 2.5, 2.5, mat="creme", z0=3.4)
    c.esfera(8.8, 33.4, 2.5, 2.5, mat="creme", z0=3.4)
    # Posta grande tostada de carne assada (`urso` + casquinha `couro` quente)
    p_c = c.esfera(23.5, 16.5, 11.5, 9.8, mat="urso", z0=4.5, rz=6.5)
    c.esfera(21.5, 14.5, 7.5, 6.2, mat="couro", z0=6.2, rz=5.2, part=p_c)
    # Três marcas diagonais escuras de grelha/brasa (2 px de largura)
    for k in range(3):
        c.cilindro(17.0 + k * 4.5, 12.0 + k * 1.5, 22.5 + k * 4.0, 18.5 + k * 1.5, 1.0, 1.0, mat="couro_escuro", z0=10.5)
    return c.render()


def peixe_brasa() -> Image.Image:
    """Peixe na brasa: peixe dourado inteiro com cauda aberta e barbatanas no espeto de madeira."""
    c = Canvas40()
    # Espeto de madeira atravessando na diagonal
    c.cilindro(4.0, 35.5, 36.0, 4.5, 1.2, 1.0, mat="madeira", z0=2.5)
    # Corpo do peixe tostado inclinado
    c.cilindro(13.0, 26.5, 27.5, 12.5, 4.2, 6.8, mat="couro", z0=4.2)
    c.esfera(26.8, 13.2, 6.4, 5.2, mat="couro", z0=4.6, rz=4.2)
    # Cauda bifurcada larga e barbatana dorsal (silhueta 100% peixe!)
    c.poligono([(14.0, 26.0), (6.0, 21.5), (9.5, 28.5), (10.5, 35.5), (16.5, 29.5)], mat="urso", z0=3.6)
    c.poligono([(16.0, 18.0), (17.5, 10.5), (24.0, 12.5)], mat="urso", z0=3.4)
    # Marcas de grelha escuras no flanco + olho
    for k in range(3):
        c.cilindro(16.5 + k * 3.4, 18.0 - k * 2.4, 21.0 + k * 3.4, 22.5 - k * 2.4, 0.9, 0.9, mat="couro_escuro", z0=9.8)
    c.esfera(29.2, 11.5, 1.3, 1.3, mat="preto_feltro", z0=10.2)
    return c.render()


def atadura_couro() -> Image.Image:
    """Atadura de couro: rolo espesso de bandagem creme com ponta desenrolada e cinta de couro."""
    c = Canvas40()
    # Ponta desenrolada saindo para direita-baixo
    c.poligono([(21.0, 24.5), (35.5, 27.5), (34.5, 34.5), (18.0, 32.5)], mat="creme", z0=3.0)
    # Cilindro grosso da bandagem enrolada em 3/4
    c.esfera(18.0, 20.5, 11.2, 11.5, mat="creme", z0=4.5, rz=6.5)
    # Miolo espiralado na face frontal
    c.esfera(17.5, 20.0, 5.2, 5.2, mat="lona", z0=9.5, rz=2.0)
    c.esfera(17.5, 20.0, 2.6, 2.6, mat="couro_escuro", z0=10.5, rz=1.2)
    # Tira de couro escuro prendendo o rolo + fivela de latão
    c.cilindro(9.0, 26.0, 27.0, 15.0, 2.1, 2.1, mat="couro_escuro", z0=11.0)
    c.esfera(19.0, 20.5, 2.6, 2.4, mat="latao", z0=12.4, metal="polido")
    return c.render()


def penacho_rastreio() -> Image.Image:
    """Penacho de rastreio: feixe de penas amarradas em haste de latão para ler vento na neblina."""
    c = Canvas40()
    # Haste fina de madeira/latão na diagonal
    c.cilindro(6.5, 34.0, 23.0, 17.5, 1.7, 1.6, mat="madeira", z0=3.0)
    c.cilindro(5.2, 35.2, 8.5, 32.0, 2.1, 2.0, mat="latao", z0=3.5, metal="polido")
    # Três penas em leque saindo do colar de couro
    c.poligono([(19.0, 18.0), (24.0, 6.0), (28.5, 5.5), (27.5, 14.5), (22.5, 19.5)], mat="penas", z0=2.8)
    c.poligono([(21.0, 19.0), (31.5, 8.0), (35.5, 10.5), (32.0, 18.5), (23.5, 21.5)], mat="creme", z0=3.4)
    c.poligono([(21.5, 20.5), (34.5, 16.0), (36.0, 21.0), (29.5, 24.5), (22.5, 22.5)], mat="penas", z0=3.0)
    # Colar de couro e anel de latão amarrando o feixe
    c.cilindro(18.0, 22.5, 23.0, 17.5, 2.7, 2.6, mat="couro_escuro", z0=5.5)
    c.cilindro(20.5, 20.0, 23.5, 17.0, 2.9, 2.8, mat="latao", z0=6.2, metal="polido")
    return c.render()


def circuito_descarga() -> Image.Image:
    """Circuito: Descarga — chapa rebitada com 4 bornes radiais de latão e condensador ciano central."""
    c = Canvas40()
    # 4 pinos de encaixe nos 4 lados (silhueta inconfundível de circuito!)
    for (x0, y0, x1, y1) in (
        (17.5, 3.0, 22.5, 7.5), (17.5, 32.5, 22.5, 37.0),
        (3.0, 17.5, 7.5, 22.5), (32.5, 17.5, 37.0, 22.5),
    ):
        c.poligono([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mat="latao", z0=1.5, metal="polido")
    pts_b = [(10.0, 6.5), (30.0, 6.5), (33.5, 10.0), (33.5, 30.0), (30.0, 33.5), (10.0, 33.5), (6.5, 30.0), (6.5, 10.0)]
    p_pl = c.poligono(pts_b, mat="ferro", z0=2.2, metal="fosco")
    c.poligono([(10.5, 10.5), (29.5, 10.5), (29.5, 29.5), (10.5, 29.5)], mat="couro_escuro", z0=4.0, bias=0.10)
    # 4 trilhas radiais de latão ligando cantos ao núcleo central
    for (tx, ty) in ((12.0, 12.0), (28.0, 12.0), (12.0, 28.0), (28.0, 28.0)):
        c.cilindro(20.0, 20.0, tx, ty, 1.5, 1.4, mat="latao", z0=5.2, metal="polido")
        c.esfera(tx, ty, 2.2, 2.2, mat="aco_claro", z0=6.2, metal="polido")
    # Núcleo condensador ciano central
    c.esfera(20.0, 20.0, 6.2, 6.2, mat="latao", z0=6.2, rz=2.0, metal="polido")
    p_n = c.esfera(20.0, 20.0, 4.4, 4.4, mat="cristal", z0=7.8, rz=2.6)
    c.detalhe_pixel(18, 18, "cristal", 0, part=p_n)
    c.detalhe_pixel(19, 18, "cristal", 0, part=p_n)
    _ = p_pl
    return c.render()


def circuito_vaso() -> Image.Image:
    """Circuito: Vaso — acumulador cilíndrico de cristal ciano em gaiola de ferro e válvulas de latão."""
    c = Canvas40()
    # Válvula/rosca superior e base pesada de ferro
    c.cilindro(20.0, 4.5, 20.0, 9.5, 3.6, 4.5, mat="latao", z0=3.5, metal="polido")
    c.cilindro(10.5, 9.8, 29.5, 9.8, 2.4, 2.4, mat="ferro", z0=5.2, metal="fosco")
    c.cilindro(10.5, 30.2, 29.5, 30.2, 2.6, 2.6, mat="ferro", z0=5.2, metal="fosco")
    c.poligono([(11.5, 31.5), (28.5, 31.5), (30.5, 35.5), (9.5, 35.5)], mat="latao", z0=4.5, metal="polido")
    # Cilindro luminoso de cristal ciano no miolo (acumulador de Corrente)
    p_v = c.cilindro(20.0, 11.5, 20.0, 28.8, 7.6, 7.6, mat="cristal", z0=4.0)
    for y in range(13, 27):
        c.detalhe_pixel(16, y, "cristal", 0 if y < 22 else 1, part=p_v)
    # Barras laterais de proteção em ferro e anel central de latão
    c.cilindro(11.5, 10.0, 11.5, 30.0, 1.5, 1.5, mat="ferro", z0=8.0, metal="fosco")
    c.cilindro(28.5, 10.0, 28.5, 30.0, 1.5, 1.5, mat="ferro", z0=8.0, metal="fosco")
    c.cilindro(11.5, 20.0, 28.5, 20.0, 1.5, 1.5, mat="latao", z0=8.8, metal="polido")
    return c.render()


def foice() -> Image.Image:
    """Foice: lâmina curva em meia-lua de ferro/aço para colheita de ervas e cabo de madeira."""
    c = Canvas40()
    # Cabo curto na base-esquerda
    c.cilindro(8.5, 35.0, 16.5, 22.5, 2.4, 2.1, mat="madeira", z0=3.0)
    c.cilindro(14.5, 25.5, 17.5, 21.0, 2.5, 2.4, mat="latao", z0=3.6, metal="polido")
    # Lâmina em meia-lua fechada (do cabo sobe para cima-esquerda e curva até a ponta direita)
    pts_ext = [
        (16.0, 21.5), (12.5, 15.5), (13.5, 9.0), (19.5, 5.2),
        (28.0, 5.8), (34.5, 11.5), (34.0, 16.0), (28.0, 11.5),
        (21.5, 10.2), (17.5, 13.5), (18.8, 20.0),
    ]
    p_f = c.poligono(pts_ext, mat="ferro", z0=3.4, metal="fosco")
    # Fio brilhante na curva interna da foice
    pts_fio = [
        (34.0, 15.8), (28.2, 11.0), (21.5, 9.6), (17.0, 13.0),
        (18.2, 19.5), (19.5, 18.8), (18.6, 13.6), (22.0, 11.2), (28.0, 12.6),
    ]
    c.poligono(pts_fio, mat="aco_claro", z0=4.0, metal="polido", part=p_f)
    return c.render()


def vara_pesca() -> Image.Image:
    """Vara de pesca: vara diagonal fina de madeira, carretilha de latão, linha e boia pintada."""
    c = Canvas40()
    # Vara fina afinando até o topo-direito
    c.cilindro(5.0, 34.5, 31.5, 6.0, 2.1, 0.9, mat="madeira", z0=3.0)
    c.cilindro(5.0, 34.5, 11.5, 27.5, 2.4, 2.2, mat="couro_escuro", z0=3.4)
    # Carretilha / molinete de latão e ferro preso perto do cabo
    c.esfera(14.5, 28.5, 3.6, 3.6, mat="ferro", z0=4.2, metal="fosco")
    c.esfera(14.5, 28.5, 2.0, 2.0, mat="latao", z0=5.5, metal="polido")
    # Linha fina descendo da ponta até a boia
    c.cilindro(31.5, 6.0, 31.5, 25.0, 0.75, 0.75, mat="creme", z0=2.5)
    # Boia de cortiça pintada (metade vermelha, metade creme)
    c.esfera(31.5, 27.5, 3.2, 4.2, mat="creme", z0=4.0, rz=3.0)
    c.esfera(31.5, 25.5, 3.0, 2.4, mat="tinta_vermelha", z0=4.6, rz=2.6)
    return c.render()


def machado_lenhador() -> Image.Image:
    """Machado de lenhador: cabo longo de freixo e cabeça larga de corte (sem contra-pico militar)."""
    c = Canvas40()
    # Cabo longo levemente curvado na base
    c.cilindro(5.5, 35.0, 29.0, 11.5, 2.3, 2.2, mat="madeira", z0=2.2)
    c.cilindro(4.5, 36.0, 8.0, 32.5, 2.7, 2.3, mat="couro", z0=2.5)
    # Cabeça larga de lenhador (costas retas pesadas, lâmina larga para baixo-direita)
    pts_cab = [
        (22.0, 13.5), (27.5, 7.5), (34.0, 12.0), (36.8, 19.5),
        (33.5, 26.8), (27.5, 25.0), (24.0, 19.0),
    ]
    p_h = c.poligono(pts_cab, mat="ferro", z0=3.4, metal="fosco")
    pts_g = [
        (32.0, 11.0), (34.2, 12.2), (37.0, 19.5), (33.5, 26.8),
        (31.2, 25.5), (33.8, 19.5), (31.5, 13.5),
    ]
    c.poligono(pts_g, mat="aco_claro", z0=4.0, metal="polido", part=p_h)
    # Topo do cabo atravessando o olhal
    c.cilindro(28.0, 12.5, 30.8, 9.7, 2.2, 2.0, mat="madeira", z0=4.5)
    return c.render()


RECEITAS = {
    "pocao_mana": pocao_mana,
    "pocao_estamina": pocao_estamina,
    "unguento_resina": unguento_resina,
    "carne_assada": carne_assada,
    "peixe_brasa": peixe_brasa,
    "atadura_couro": atadura_couro,
    "penacho_rastreio": penacho_rastreio,
    "circuito_descarga": circuito_descarga,
    "circuito_vaso": circuito_vaso,
    "foice": foice,
    "vara_pesca": vara_pesca,
    "machado_lenhador": machado_lenhador,
}
