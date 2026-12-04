"""Receitas 40×40 px para os 28 itens da categoria 05 · Autômatos, Rendidos, Missão, P4 & Item no Chão."""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def arame() -> Image.Image:
    """Arame de trincheira: rolo espesso de arame farpado escuro com pontas de aço limpas."""
    c = Canvas40()
    # Duas voltas contínuas de arame (passo fino 6° -> borda lisa, 0 cantos em L!)
    for ox, oy, z0 in ((-1.8, 1.2, 3.5), (1.8, -1.2, 5.5)):
        for deg in range(0, 360, 6):
            a = math.radians(deg)
            x = 20.0 + ox + math.cos(a) * 10.5
            y = 20.0 + oy + math.sin(a) * 10.5
            c.esfera(x, y, 2.2, 2.2, mat="ferro", z0=z0 + math.sin(a) * 1.0, metal="fosco")
    # Farpas grossas e legíveis em aço claro presas ao rolo (sem chuvisco)
    for deg in (35, 125, 215, 305):
        a = math.radians(deg)
        bx = 20.0 + math.cos(a) * 10.8
        by = 20.0 + math.sin(a) * 10.8
        c.cilindro(bx - 2.6, by - 2.2, bx + 2.6, by + 2.2, 1.2, 1.0, mat="aco_claro", z0=8.5, metal="polido")
        c.cilindro(bx - 2.2, by + 2.6, bx + 2.2, by - 2.6, 1.2, 1.0, mat="aco_claro", z0=8.5, metal="polido")
    return c.render()


def engrenagem() -> Image.Image:
    """Engrenagem de circuito: roda dentada industrial de latão com cubo de ferro."""
    c = Canvas40()
    # 8 dentes radiais robustos em latão
    for k in range(8):
        a = math.radians(k * 45.0)
        x0, y0 = 20.0 + math.cos(a) * 10.5, 20.0 + math.sin(a) * 10.5
        x1, y1 = 20.0 + math.cos(a) * 15.2, 20.0 + math.sin(a) * 15.2
        c.cilindro(x0, y0, x1, y1, 2.6, 2.3, mat="latao", z0=4.0, metal="polido")
    # Aro principal de latão + miolo rebaixado de ferro + furo do eixo
    c.esfera(20.0, 20.0, 12.5, 12.5, mat="latao", z0=4.5, rz=2.6, metal="polido")
    c.esfera(20.0, 20.0, 8.2, 8.2, mat="ferro", z0=6.2, rz=2.0, metal="fosco")
    c.esfera(20.0, 20.0, 4.4, 4.4, mat="latao", z0=7.6, rz=1.6, metal="polido")
    c.esfera(20.0, 20.0, 2.2, 2.2, mat="couro_escuro", z0=9.0, rz=1.0, bias=0.4)
    return c.render()


def nucleo_andador() -> Image.Image:
    """Núcleo de andador: cilindro blindado de autômato de cerco com núcleo de Corrente exposto."""
    c = Canvas40()
    # Tampas blindadas pesadas (topo e base) em ferro e latão
    c.poligono([(9.0, 5.5), (31.0, 5.5), (33.5, 12.0), (6.5, 12.0)], mat="ferro", z0=5.5, metal="fosco")
    c.poligono([(6.5, 28.0), (33.5, 28.0), (31.0, 34.5), (9.0, 34.5)], mat="ferro", z0=5.5, metal="fosco")
    c.cilindro(8.5, 12.0, 31.5, 12.0, 2.0, 2.0, mat="latao", z0=6.5, metal="polido")
    c.cilindro(8.5, 28.0, 31.5, 28.0, 2.0, 2.0, mat="latao", z0=6.5, metal="polido")
    # Núcleo energético central ciano intenso
    p_c = c.cilindro(20.0, 13.0, 20.0, 27.0, 8.8, 8.8, mat="cristal", z0=4.0)
    for y in range(15, 25):
        c.detalhe_pixel(16, y, "cristal", 0, part=p_c)
    # 3 colunas de proteção de ferro na frente
    for cx in (10.5, 20.0, 29.5):
        c.cilindro(cx, 11.5, cx, 28.5, 1.8, 1.8, mat="ferro", z0=8.8, metal="polido")
    return c.render()


def po_de_eco() -> Image.Image:
    """Pó de eco: saquinho de lona aberto derramando cinza vítrea com brilho ciano."""
    c = Canvas40()
    # Montinho de cinza vítrea na frente
    c.esfera(23.5, 30.0, 11.0, 5.2, mat="pedra", z0=4.0, rz=3.5)
    c.esfera(24.5, 28.5, 6.2, 3.2, mat="cristal", z0=6.5, rz=2.2)
    # Saquinho de lona tombado à esquerda-atrás
    c.esfera(14.5, 22.0, 9.2, 10.5, mat="lona", z0=5.0, rz=5.5)
    c.cilindro(9.5, 13.0, 19.5, 13.0, 2.0, 2.0, mat="couro_escuro", z0=9.5)
    c.poligono([(10.5, 7.0), (18.5, 7.0), (17.5, 13.0), (11.5, 13.0)], mat="lona", z0=4.5)
    # Faíscas ciano subindo suavemente (2 px cada, sem chuvisco!)
    c.esfera(26.0, 19.0, 1.6, 1.6, mat="cristal", z0=9.0)
    c.esfera(30.5, 23.0, 1.4, 1.4, mat="cristal", z0=9.0)
    return c.render()


def amuleto_rendido() -> Image.Image:
    """Amuleto pessoal (tributo do Espinho): medalhão de pedra e madeira em cordão de couro."""
    c = Canvas40()
    # Cordão em arco no topo
    for deg in range(180, 361, 12):
        a = math.radians(deg)
        c.esfera(20.0 + math.cos(a) * 8.0, 15.0 + math.sin(a) * 9.5, 1.4, 1.4, mat="couro_escuro", z0=3.0)
    # Medalhão rústico de casca com pedra polida encravada
    c.esfera(20.0, 25.5, 9.5, 10.2, mat="casca", z0=4.5, rz=5.0)
    c.esfera(20.0, 25.5, 6.0, 6.6, mat="pedra", z0=7.5, rz=3.5)
    c.cilindro(16.5, 22.0, 23.5, 29.0, 1.1, 1.1, mat="couro_escuro", z0=10.8)
    c.cilindro(23.5, 22.0, 16.5, 29.0, 1.1, 1.1, mat="couro_escuro", z0=10.8)
    return c.render()


def presa_rendido() -> Image.Image:
    """Presa entalhada (tributo orc): presa curva com faixas vermelhas gravadas e argola de couro."""
    c = Canvas40()
    pts = [(9.0, 33.0), (13.0, 23.0), (19.5, 14.5), (28.0, 9.0), (34.5, 7.0)]
    rads = [4.5, 3.9, 3.0, 2.0, 0.9]
    for a, b, ra, rb in zip(pts, pts[1:], rads, rads[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], ra, rb, mat="chifre", z0=4.0)
    # Amarra de couro + entalhes vermelhos de clã
    c.cilindro(8.5, 33.5, 12.2, 26.0, 4.8, 4.4, mat="couro_escuro", z0=4.8)
    c.cilindro(13.5, 21.0, 18.0, 23.5, 1.3, 1.3, mat="tinta_vermelha", z0=8.2)
    c.cilindro(16.5, 16.5, 21.0, 19.0, 1.3, 1.3, mat="tinta_vermelha", z0=8.2)
    return c.render()


def insignia_rendido() -> Image.Image:
    """Insígnia de sucata (tributo goblin): medalha de lata/latão batido pendurada em fita oliva."""
    c = Canvas40()
    # Fita militar oliva no topo
    c.poligono([(13.0, 5.5), (27.0, 5.5), (25.5, 17.5), (14.5, 17.5)], mat="oliva", z0=3.5)
    c.cilindro(13.0, 6.5, 27.0, 6.5, 1.5, 1.5, mat="ferro", z0=5.5, metal="fosco")
    # Medalha irregular de latão com centro de ferro
    c.esfera(20.0, 25.5, 10.2, 10.2, mat="latao", z0=5.0, rz=3.0, metal="polido")
    c.esfera(20.0, 25.5, 6.2, 6.2, mat="ferro", z0=7.5, rz=2.2, metal="fosco")
    c.esfera(20.0, 25.5, 2.8, 2.8, mat="latao", z0=9.5, rz=1.5, metal="polido")
    return c.render()


def pelo_chamuscado() -> Image.Image:
    """Pelo chamuscado (pista do Cinzento): tufo cinzento com pontas enegrecidas por queimadura."""
    c = Canvas40()
    # Tufos de pelo cinzento em leque
    c.poligono([(10.0, 32.0), (8.0, 18.0), (14.5, 7.5), (19.5, 17.0), (17.5, 32.5)], mat="pelo", z0=4.0)
    c.poligono([(15.5, 33.5), (17.0, 14.0), (22.0, 5.5), (26.5, 16.5), (24.5, 33.5)], mat="pelo", z0=4.8)
    c.poligono([(21.5, 32.5), (25.5, 18.0), (32.5, 10.5), (32.0, 24.5), (27.5, 33.0)], mat="pelo_escuro", z0=3.8)
    # Pontas chamuscadas em preto-feltro no alto
    c.esfera(14.5, 9.5, 3.2, 3.2, mat="preto_feltro", z0=6.2)
    c.esfera(22.0, 7.5, 3.6, 3.6, mat="preto_feltro", z0=6.8)
    c.esfera(31.2, 12.5, 3.0, 3.0, mat="preto_feltro", z0=5.8)
    return c.render()


def amuleto_galho() -> Image.Image:
    """Amuleto de galho: três galhos trançados em triângulo com amarra de lona e folha."""
    c = Canvas40()
    # Triângulo de galhos cruzados além dos vértices
    c.cilindro(8.0, 33.0, 22.0, 5.5, 2.1, 1.8, mat="casca", z0=4.0)
    c.cilindro(32.0, 33.0, 18.0, 5.5, 2.1, 1.8, mat="casca", z0=4.4)
    c.cilindro(6.0, 29.0, 34.0, 29.0, 2.1, 2.1, mat="casca", z0=4.8)
    # Amarras de lona nos 3 encontros + folha verde presa no topo
    for (ax, ay) in ((20.0, 9.5), (10.5, 29.0), (29.5, 29.0)):
        c.esfera(ax, ay, 2.8, 2.8, mat="lona", z0=6.8)
    c.esfera(25.5, 11.0, 4.2, 2.6, mat="folha", z0=7.5)
    # Fundo escuro leve para não abrir buraco interno gigante caso o triângulo feche
    c.poligono([(13.5, 27.5), (20.0, 13.5), (26.5, 27.5)], mat="couro_escuro", z0=1.2, bias=0.40)
    return c.render()


def amuleto_seiva() -> Image.Image:
    """Amuleto de seiva: aro de madeira e latão com gota luminosa de seiva viva no centro."""
    c = Canvas40()
    c.esfera(20.0, 21.0, 12.5, 13.5, mat="casca", z0=4.0, rz=4.5)
    c.esfera(20.0, 21.0, 9.2, 10.0, mat="latao", z0=6.2, rz=3.0, metal="polido")
    c.esfera(20.0, 21.0, 6.8, 7.6, mat="couro_escuro", z0=7.5, rz=1.5, bias=0.35)
    p_s = c.esfera(20.0, 22.0, 5.0, 5.8, mat="cristal_verde", z0=8.8, rz=3.6)
    c.detalhe_pixel(18, 20, "cristal_verde", 0, part=p_s)
    c.esfera(20.0, 6.8, 2.6, 2.6, mat="latao", z0=6.5, metal="polido")
    return c.render()


def coracao_cinza() -> Image.Image:
    """Coração de Cinza (clímax do arco do Cinzento): pedra vulcânica em forma de coração com veio ciano."""
    c = Canvas40()
    # Dois lóbulos superiores + ponta inferior formando coração mineral irregular
    c.esfera(14.5, 15.5, 8.2, 8.2, mat="preto_feltro", z0=4.0, rz=6.0)
    c.esfera(25.5, 15.5, 8.2, 8.2, mat="pedra", z0=4.2, rz=6.0, bias=0.25)
    c.poligono([(7.2, 17.5), (32.8, 17.5), (20.0, 35.5)], mat="preto_feltro", z0=4.5)
    # Veio rachado luminoso de Corrente atravessando o núcleo
    c.cilindro(19.5, 11.5, 17.5, 20.5, 1.9, 1.8, mat="cristal", z0=9.5)
    c.cilindro(17.5, 20.5, 22.5, 25.0, 1.8, 1.6, mat="cristal", z0=9.5)
    c.cilindro(22.5, 25.0, 20.0, 32.0, 1.5, 1.1, mat="cristal", z0=9.5)
    c.esfera(19.5, 21.0, 3.2, 3.2, mat="cristal", z0=10.5)
    return c.render()


def isolante_velho() -> Image.Image:
    """Isolante velho: peça cerâmica estriada de poste de Corrente com pino de ferro."""
    c = Canvas40()
    # Pino de ferro atravessando o eixo vertical
    c.cilindro(20.0, 4.5, 20.0, 35.5, 2.6, 2.6, mat="ferro", z0=3.5, metal="fosco")
    # Três discos/saias cerâmicas empilhadas (isolante elétrico clássico!)
    for y_d, rx in ((12.5, 9.5), (19.5, 11.5), (26.5, 13.0)):
        c.esfera(20.0, y_d, rx, 4.2, mat="reboco", z0=5.5 + (30.0 - y_d) * 0.08, rz=4.0)
    # Rachadura escura na saia do meio
    c.cilindro(22.0, 17.5, 27.5, 22.0, 0.95, 0.95, mat="preto_feltro", z0=11.0)
    return c.render()


def carta_filho() -> Image.Image:
    """Carta do filho da Marta: envelope dobrado de papel de ofício com lacre vermelho partido."""
    c = Canvas40()
    # Envelope levemente inclinado em papel creme/lona
    c.poligono([(5.5, 11.5), (34.5, 9.5), (35.5, 30.5), (6.5, 32.5)], mat="creme", z0=4.0)
    # Aba triangular da dobra superior (tom ligeiramente mais escuro via lona)
    c.poligono([(6.5, 12.2), (33.8, 10.4), (20.5, 22.8)], mat="lona", z0=5.2)
    # Linhas de dobra sutis
    c.cilindro(7.0, 12.2, 20.5, 22.5, 0.8, 0.8, mat="couro_escuro", z0=6.2)
    c.cilindro(33.5, 10.5, 20.5, 22.5, 0.8, 0.8, mat="couro_escuro", z0=6.2)
    # Lacre de cera vermelho partido no encontro da aba
    p_l = c.esfera(20.5, 22.0, 3.8, 3.8, mat="tinta_vermelha", z0=8.0, rz=2.0)
    c.cilindro(19.0, 20.0, 22.0, 24.0, 0.75, 0.75, mat="couro_escuro", z0=10.2)
    _ = p_l
    return c.render()


def trigo() -> Image.Image:
    """Feixe de trigo: espigas douradas/cáqui amarradas na cintura."""
    c = Canvas40()
    # Hastes em feixe X alongado na diagonal
    for (x0, y0, x1, y1) in (
        (9.5, 34.0, 28.0, 7.0), (13.0, 35.0, 32.5, 11.5),
        (7.0, 31.5, 23.0, 6.0), (11.5, 34.5, 30.0, 9.0),
    ):
        c.cilindro(x0, y0, x1, y1, 1.8, 2.2, mat="caqui", z0=3.5)
        # Espiga dourada na ponta superior
        c.esfera(x1, y1 + 1.5, 3.2, 4.2, mat="latao", z0=5.0)
    # Amarra de barbante no meio
    c.cilindro(13.0, 22.0, 22.5, 28.5, 2.2, 2.2, mat="couro_escuro", z0=8.5)
    return c.render()


def desenho_lia() -> Image.Image:
    """Desenho da Lia: folha de papel amassada com rabisco infantil a carvão de uma casa e lobo."""
    c = Canvas40()
    # Folha creme com cantos levemente irregulares
    c.poligono([(7.5, 6.0), (31.5, 7.0), (33.0, 34.0), (8.5, 33.5)], mat="creme", z0=4.0)
    # Rabisco infantil a carvão (`couro_escuro` / `tinta_vermelha`): telhado + casinha + sol
    c.cilindro(13.0, 19.0, 20.0, 12.0, 1.1, 1.1, mat="tinta_vermelha", z0=6.5)
    c.cilindro(20.0, 12.0, 27.0, 19.0, 1.1, 1.1, mat="tinta_vermelha", z0=6.5)
    c.cilindro(14.5, 19.0, 14.5, 28.5, 1.1, 1.1, mat="couro_escuro", z0=6.5)
    c.cilindro(25.5, 19.0, 25.5, 28.5, 1.1, 1.1, mat="couro_escuro", z0=6.5)
    c.cilindro(14.5, 28.5, 25.5, 28.5, 1.1, 1.1, mat="couro_escuro", z0=6.5)
    c.esfera(27.5, 11.5, 2.2, 2.2, mat="latao", z0=6.8)
    return c.render()


def amuleto_bruxa() -> Image.Image:
    """Amuleto da bruxa: crescente lunar escuro em madeira e latão com conta ciano da Clareira."""
    c = Canvas40()
    # Disco crescente formado por arco de madeira/roxo + latão
    c.esfera(18.5, 20.5, 12.5, 13.0, mat="roxo_escuro", z0=4.0, rz=4.5)
    c.esfera(23.5, 18.5, 9.5, 10.0, mat="couro_escuro", z0=5.5, rz=1.8, bias=0.42)
    # Arco metálico de latão na borda externa do crescente
    for deg in range(110, 260, 15):
        a = math.radians(deg)
        c.esfera(18.5 + math.cos(a) * 11.2, 20.5 + math.sin(a) * 11.6, 1.8, 1.8, mat="latao", z0=7.5, metal="polido")
    # Conta de cristal ciano pendendo no centro do crescente
    c.cilindro(20.5, 9.5, 20.5, 18.5, 0.9, 0.9, mat="latao", z0=8.0, metal="polido")
    p_c = c.esfera(20.5, 20.5, 4.0, 4.0, mat="cristal", z0=9.0, rz=3.0)
    c.detalhe_pixel(19, 19, "cristal", 0, part=p_c)
    return c.render()


def missao_generico() -> Image.Image:
    """Item de missão genérico: pacote selado em papel de ofício com barbante cruzado e selo de latão."""
    c = Canvas40()
    # Pacote em 3/4 isométrico
    c.poligono([(7.0, 12.0), (29.0, 9.5), (33.5, 14.5), (33.5, 31.5), (11.5, 34.0), (7.0, 29.0)], mat="creme", z0=4.0)
    c.poligono([(7.0, 12.0), (29.0, 9.5), (33.5, 14.5), (11.5, 17.0)], mat="lona", z0=4.8)
    # Barbante cruzado de couro
    c.cilindro(18.0, 10.5, 22.5, 33.0, 1.4, 1.4, mat="couro_escuro", z0=7.5)
    c.cilindro(7.5, 21.5, 33.0, 20.0, 1.4, 1.4, mat="couro_escuro", z0=7.5)
    # Selo/etiqueta de latão no cruzamento
    c.esfera(20.5, 21.0, 3.6, 3.6, mat="latao", z0=9.5, rz=2.0, metal="polido")
    return c.render()


def pele_coelho() -> Image.Image:
    """P4: Pele de coelho pequena e macia."""
    c = Canvas40()
    c.poligono([(12.0, 10.0), (28.0, 10.0), (30.0, 28.0), (20.0, 30.5), (10.0, 28.0)], mat="coelho", z0=4.0)
    for (x0, y0, x1, y1) in ((12.5, 12.0, 7.5, 8.5), (27.5, 12.0, 32.5, 8.5), (11.5, 26.5, 8.0, 31.5), (28.5, 26.5, 32.0, 31.5)):
        c.cilindro(x0, y0, x1, y1, 2.2, 1.5, mat="coelho", z0=3.6)
    c.esfera(20.0, 31.0, 3.5, 3.2, mat="creme", z0=5.5)
    return c.render()


def pena_negra() -> Image.Image:
    """P4: Pena negra de corvo com reflexo azul-violeta."""
    c = Canvas40()
    pts = [(11.0, 29.0), (12.0, 20.5), (18.0, 12.0), (27.5, 6.5), (34.0, 5.5), (32.5, 12.5), (26.5, 20.5), (19.0, 26.0)]
    c.poligono(pts, mat="corvo", z0=3.5)
    c.cilindro(6.0, 34.5, 33.0, 6.5, 1.2, 0.8, mat="corvo_bico", z0=5.5)
    return c.render()


def olho_coruja() -> Image.Image:
    """P4: Olho âmbar de coruja preservado em frasquinho de vidro."""
    c = Canvas40()
    c.cilindro(20.0, 5.0, 20.0, 10.5, 3.0, 2.8, mat="madeira", z0=3.0)
    c.cilindro(15.5, 10.5, 24.5, 10.5, 1.6, 1.6, mat="latao", z0=5.5, metal="polido")
    c.esfera(20.0, 24.0, 11.2, 11.2, mat="ferro", z0=4.0, rz=6.0, bias=0.22)
    c.esfera(20.0, 24.0, 7.2, 7.2, mat="olho_coruja", z0=8.0, rz=4.5)
    c.esfera(20.0, 24.0, 3.2, 4.2, mat="preto_feltro", z0=11.5, rz=2.0)
    c.esfera(17.5, 21.5, 1.6, 1.6, mat="aco_claro", z0=13.0)
    return c.render()


def galhada() -> Image.Image:
    """P4: Galhada ramificada de veado."""
    c = Canvas40()
    # Base craniana + dois chifres simétricos com pontas
    c.esfera(20.0, 31.5, 4.8, 3.4, mat="casca", z0=4.0)
    for s in (-1.0, 1.0):
        c.cilindro(20.0 + s * 2.5, 30.5, 20.0 + s * 11.5, 21.5, 2.3, 1.8, mat="chifre", z0=4.5)
        c.cilindro(20.0 + s * 11.5, 21.5, 20.0 + s * 14.0, 9.5, 1.8, 1.0, mat="chifre", z0=4.5)
        # Pontas secundárias
        c.cilindro(20.0 + s * 7.5, 25.5, 20.0 + s * 6.5, 15.0, 1.5, 0.9, mat="chifre", z0=4.8)
        c.cilindro(20.0 + s * 12.2, 17.0, 20.0 + s * 7.5, 10.0, 1.4, 0.9, mat="chifre", z0=4.8)
    return c.render()


def glandula_veneno() -> Image.Image:
    """P4: Glândula/bolsa de veneno de serpente preservada em vidro com rolha."""
    c = Canvas40()
    c.cilindro(20.0, 5.5, 20.0, 10.5, 2.8, 2.6, mat="couro_escuro", z0=3.0)
    c.esfera(20.0, 24.0, 10.5, 11.2, mat="cobra_marca", z0=4.0, rz=6.0)
    c.esfera(20.0, 24.5, 7.6, 8.2, mat="cobra", z0=7.5, rz=4.5)
    c.esfera(16.5, 20.5, 2.0, 2.4, mat="folha_clara", z0=12.0)
    return c.render()


def veia_corrente() -> Image.Image:
    """P4: Filamento cristalizado escuro com núcleos ciano de criatura Marcada."""
    c = Canvas40()
    pts = [(7.0, 32.5), (14.5, 24.5), (18.0, 17.5), (26.0, 14.0), (33.5, 7.5)]
    for a, b in zip(pts, pts[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], 2.8, 2.6, mat="roxo_escuro", z0=4.0)
        c.cilindro(a[0], a[1], b[0], b[1], 1.4, 1.3, mat="cristal", z0=6.5)
    # Ramificações laterais + nós brilhantes
    c.cilindro(18.0, 17.5, 10.5, 12.5, 1.8, 1.1, mat="roxo_escuro", z0=4.2)
    c.cilindro(26.0, 14.0, 31.5, 23.0, 1.8, 1.1, mat="roxo_escuro", z0=4.2)
    for nx, ny in ((14.5, 24.5), (18.0, 17.5), (26.0, 14.0)):
        c.esfera(nx, ny, 2.6, 2.6, mat="cristal", z0=8.2)
    return c.render()


def mel() -> Image.Image:
    """P4: Favo de mel dourado com células e gota escorrendo."""
    c = Canvas40()
    # Bloco irregular de favo dourado
    pts = [(8.5, 12.5), (20.0, 6.5), (32.5, 13.0), (31.5, 28.0), (19.5, 33.5), (8.0, 26.5)]
    c.poligono(pts, mat="ouro", z0=4.0)
    # Alvéolos em latão escuro (padrão limpo 2×2)
    for (ax, ay) in ((14.5, 15.0), (22.0, 13.5), (26.5, 19.5), (18.0, 21.0), (13.5, 24.0), (23.0, 26.5)):
        c.esfera(ax, ay, 2.2, 2.2, mat="couro", z0=7.0, rz=1.2)
    # Gota gorda de mel escorrendo na base
    c.cilindro(19.5, 30.5, 19.5, 35.2, 2.2, 1.8, mat="ouro", z0=7.5)
    c.esfera(19.5, 35.5, 2.4, 2.4, mat="ouro", z0=7.8)
    return c.render()


def cardo_cinza() -> Image.Image:
    """P4: Cardo-cinza espinhoso de solo de guerra com flor roxo-apagada."""
    c = Canvas40()
    c.cilindro(20.0, 35.5, 20.0, 16.0, 1.8, 1.6, mat="oliva", z0=3.5)
    # Folhas pontiagudas acinzentadas
    c.poligono([(20.0, 27.0), (7.5, 22.0), (12.0, 29.0), (20.0, 30.5)], mat="pedra", z0=4.0)
    c.poligono([(20.0, 26.0), (32.5, 21.0), (28.0, 28.5), (20.0, 30.0)], mat="pedra", z0=4.0)
    # Cálice espinhoso + coroa roxo-escuro
    c.esfera(20.0, 16.5, 6.2, 5.5, mat="oliva", z0=5.0)
    c.esfera(20.0, 10.5, 7.0, 4.5, mat="roxo_escuro", z0=6.2)
    c.esfera(20.0, 9.0, 5.0, 3.0, mat="amora", z0=7.5)
    return c.render()


def junco() -> Image.Image:
    """P4: Feixe de juncos de margem de rio com espigas marrons (taboas)."""
    c = Canvas40()
    for (x0, y0, x1, y1) in ((12.0, 35.0, 12.0, 10.0), (20.0, 35.5, 21.0, 7.5), (27.0, 35.0, 29.5, 12.5)):
        c.cilindro(x0, y0, x1, y1, 1.5, 1.2, mat="oliva", z0=3.5)
        # Cabeça cilíndrica marrom de taboa
        c.cilindro(x1, y1 + 2.0, x1, y1 + 10.5, 2.8, 2.8, mat="urso", z0=5.5)
    c.cilindro(11.0, 27.5, 28.5, 27.5, 1.8, 1.8, mat="caqui", z0=7.5)
    return c.render()


def cogumelo_trincheira() -> Image.Image:
    """P4: Cogumelos pálidos de madeira úmida de trincheira."""
    c = Canvas40()
    # Base de madeira úmida
    c.esfera(20.0, 33.5, 12.5, 3.2, mat="couro_escuro", z0=2.5)
    # Cogumelo grande principal
    c.cilindro(18.0, 32.5, 17.5, 17.0, 3.6, 3.0, mat="lona", z0=4.0)
    c.esfera(17.5, 14.5, 11.0, 6.2, mat="pedra", z0=6.0, rz=5.5)
    # Cogumelo menor ao lado direito
    c.cilindro(28.0, 32.5, 28.5, 23.0, 2.4, 2.0, mat="lona", z0=4.5)
    c.esfera(28.5, 21.5, 6.8, 4.2, mat="lona", z0=6.5, rz=3.8)
    return c.render()


def item_chao() -> Image.Image:
    """Trouxinha de item no chão (billboard de loot/reserva): saco de lona amarrado com alça de couro."""
    c = Canvas40()
    # Corpo cheio e assentado da trouxinha de lona
    c.esfera(20.0, 25.5, 12.8, 9.8, mat="lona", z0=4.5, rz=7.0)
    # Dobras/orelhas do pano amarrado no topo
    c.poligono([(13.5, 15.0), (11.5, 7.0), (19.5, 9.5), (28.5, 6.8), (26.5, 15.0)], mat="lona", z0=4.0)
    # Correia dupla de couro escuro + fivela de latão no gargalo
    c.cilindro(12.0, 15.5, 28.0, 15.5, 2.2, 2.2, mat="couro_escuro", z0=9.0)
    c.esfera(20.0, 15.5, 2.8, 2.6, mat="latao", z0=10.8, metal="polido")
    # Remendo lateral discreto
    c.poligono([(23.0, 22.5), (29.5, 22.0), (29.0, 28.5), (22.5, 28.5)], mat="caqui", z0=10.0)
    return c.render()


RECEITAS = {
    "arame": arame,
    "engrenagem": engrenagem,
    "nucleo_andador": nucleo_andador,
    "po_de_eco": po_de_eco,
    "amuleto_rendido": amuleto_rendido,
    "presa_rendido": presa_rendido,
    "insignia_rendido": insignia_rendido,
    "pelo_chamuscado": pelo_chamuscado,
    "amuleto_galho": amuleto_galho,
    "amuleto_seiva": amuleto_seiva,
    "coracao_cinza": coracao_cinza,
    "isolante_velho": isolante_velho,
    "carta_filho": carta_filho,
    "trigo": trigo,
    "desenho_lia": desenho_lia,
    "amuleto_bruxa": amuleto_bruxa,
    "missao_generico": missao_generico,
    "pele_coelho": pele_coelho,
    "pena_negra": pena_negra,
    "olho_coruja": olho_coruja,
    "galhada": galhada,
    "glandula_veneno": glandula_veneno,
    "veia_corrente": veia_corrente,
    "mel": mel,
    "cardo_cinza": cardo_cinza,
    "junco": junco,
    "cogumelo_trincheira": cogumelo_trincheira,
    "item_chao": item_chao,
}
