"""Receitas 40×40 px para os 22 itens da categoria 04 · Materiais do Slice & Moeda."""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def carne() -> Image.Image:
    """Carne crua: posta fresca de caça com osso claro e veio de gordura."""
    c = Canvas40()
    # Osso saindo para baixo-esquerda
    c.cilindro(7.5, 32.0, 16.5, 23.0, 2.5, 2.3, mat="creme", z0=3.0)
    c.esfera(6.2, 30.8, 2.4, 2.4, mat="creme", z0=3.4)
    c.esfera(8.8, 33.4, 2.4, 2.4, mat="creme", z0=3.4)
    # Corte de carne crua (`tinta_vermelha` + miolo `capa_vermelha` + capa creme)
    c.esfera(23.5, 16.5, 11.4, 9.6, mat="tinta_vermelha", z0=4.5, rz=6.0)
    c.esfera(22.5, 16.0, 8.6, 7.2, mat="capa_vermelha", z0=5.8, rz=5.2)
    c.cilindro(16.5, 14.0, 26.5, 11.5, 1.2, 1.0, mat="creme", z0=10.0)
    c.esfera(20.5, 18.5, 2.1, 1.8, mat="creme", z0=10.2)
    return c.render()


def couro() -> Image.Image:
    """Couro: manta de couro curtido enrolada em cilindro e amarrada com barbante de lona."""
    c = Canvas40()
    # Aba desenrolada por baixo
    c.poligono([(7.0, 22.0), (26.0, 14.0), (34.5, 26.0), (15.0, 34.0)], mat="couro", z0=2.5)
    # Rolo principal de couro em diagonal
    c.cilindro(11.0, 24.0, 28.0, 11.0, 6.2, 6.2, mat="couro", z0=4.5)
    # Ponta espiral escura do rolo (embaixo-esquerda)
    c.esfera(11.0, 24.0, 5.4, 5.8, mat="couro_escuro", z0=8.8, rz=2.5)
    c.esfera(11.0, 24.0, 2.6, 2.8, mat="couro", z0=10.5, rz=1.5)
    # Amarração dupla em barbante de lona
    c.cilindro(16.5, 14.0, 23.0, 22.5, 1.4, 1.4, mat="lona", z0=10.2)
    c.cilindro(20.5, 11.0, 27.0, 19.5, 1.4, 1.4, mat="lona", z0=10.2)
    return c.render()


def _pele_base(c: Canvas40, mat: str, dorso: str, claro: str, cauda: bool = True, orelhas: bool = False) -> None:
    # Corpo estendido da pele
    c.poligono([
        (11.0, 9.0), (29.0, 9.0), (31.5, 29.0), (20.0, 31.5), (8.5, 29.0),
    ], mat=mat, z0=3.5)
    # 4 patas estendidas nas diagonais
    for (x0, y0, x1, y1) in (
        (12.0, 11.5, 5.0, 6.5), (28.0, 11.5, 35.0, 6.5),
        (10.5, 27.5, 5.5, 33.0), (29.5, 27.5, 34.5, 33.0),
    ):
        c.cilindro(x0, y0, x1, y1, 2.6, 1.8, mat=mat, z0=3.2)
    # Faixa dorsal central
    c.cilindro(20.0, 10.0, 20.0, 29.0, 4.2, 3.5, mat=dorso, z0=4.8)
    if orelhas:
        c.esfera(20.0, 7.8, 5.2, 4.2, mat=mat, z0=5.0)
        c.esfera(14.5, 5.5, 2.2, 2.2, mat=dorso, z0=4.5)
        c.esfera(25.5, 5.5, 2.2, 2.2, mat=dorso, z0=4.5)
    if cauda:
        c.cilindro(20.0, 29.0, 23.0, 36.2, 2.8, 2.0, mat=mat, z0=4.6)
        c.esfera(23.5, 36.2, 2.0, 2.0, mat=claro, z0=5.2)


def pele_lobo() -> Image.Image:
    c = Canvas40()
    _pele_base(c, "pelo", "pelo_escuro", "pelo_claro", cauda=True)
    return c.render()


def pele_urso() -> Image.Image:
    c = Canvas40()
    _pele_base(c, "urso", "couro_escuro", "urso_focinho", cauda=False, orelhas=True)
    c.esfera(20.0, 9.2, 3.0, 2.2, mat="urso_focinho", z0=6.5)
    return c.render()


def pele_raposa() -> Image.Image:
    c = Canvas40()
    _pele_base(c, "raposa_pelo", "raposa_meia", "pelo_claro", cauda=True)
    # Meias escuras nas pontas das patas
    for (x, y) in ((5.2, 6.8), (34.8, 6.8), (5.8, 32.8), (34.2, 32.8)):
        c.esfera(x, y, 2.0, 2.0, mat="raposa_meia", z0=4.5)
    return c.render()


def presa_javali() -> Image.Image:
    """Presa curva e pesada de javali com raiz escurecida."""
    c = Canvas40()
    pts = [(9.0, 33.5), (12.5, 23.5), (19.0, 15.0), (27.5, 9.5), (34.5, 7.5)]
    rads = [4.6, 4.0, 3.1, 2.0, 0.9]
    for a, b, ra, rb in zip(pts, pts[1:], rads, rads[1:]):
        c.cilindro(a[0], a[1], b[0], b[1], ra, rb, mat="creme", z0=4.0)
    # Raiz escura manchada de barro/chifre
    c.cilindro(8.2, 34.5, 11.5, 27.0, 4.9, 4.4, mat="chifre", z0=4.5)
    c.esfera(8.5, 34.2, 4.2, 3.2, mat="couro_escuro", z0=5.5)
    return c.render()


def pena() -> Image.Image:
    """Pena rajada de ave silvestre com raque creme."""
    c = Canvas40()
    # Barba da pena em polígono curvo diagonal com recortes discretos
    pts = [
        (11.0, 29.0), (12.0, 20.5), (18.0, 12.0), (27.5, 6.5),
        (34.0, 5.5), (32.5, 12.5), (26.5, 20.5), (19.0, 26.0),
    ]
    p_p = c.poligono(pts, mat="coruja", z0=3.5)
    # Faixas claras típicas de pena de coruja/ave da mata
    for k in range(3):
        c.cilindro(15.0 + k * 5.0, 21.0 - k * 4.5, 21.0 + k * 4.5, 23.5 - k * 4.5, 1.5, 1.3, mat="coruja_peito", z0=4.6)
    # Raque central creme fina saindo até o cálamo embaixo-esquerda
    c.cilindro(6.0, 34.5, 33.0, 6.5, 1.2, 0.8, mat="creme", z0=5.8)
    _ = p_p
    return c.render()


def peixe_lambari() -> Image.Image:
    """Lambari: peixe pequeno prateado de rio com dorso cinza e faixa dourada."""
    c = Canvas40()
    # Corpo oval inclinado
    c.cilindro(12.0, 26.5, 28.5, 13.5, 4.5, 6.8, mat="aco_claro", z0=4.0, metal="polido")
    c.esfera(27.5, 14.2, 6.5, 5.4, mat="aco_claro", z0=4.4, rz=4.0, metal="polido")
    # Faixa lateral dourada
    c.cilindro(14.5, 25.0, 26.5, 15.5, 1.4, 1.5, mat="latao", z0=8.6, metal="polido")
    # Cauda bifurcada e barbatanas
    c.poligono([(13.5, 26.0), (6.0, 25.0), (9.5, 29.5), (6.5, 34.0), (14.5, 30.5)], mat="ferro", z0=3.4)
    c.poligono([(18.5, 17.0), (20.5, 10.5), (25.0, 12.5)], mat="ferro", z0=3.2)
    c.esfera(29.8, 12.5, 1.4, 1.4, mat="preto_feltro", z0=9.6)
    return c.render()


def peixe_truta() -> Image.Image:
    """Truta: peixe comprido oliva pintalgado com faixa rosada-tinta."""
    c = Canvas40()
    c.cilindro(10.0, 29.0, 30.0, 11.5, 3.8, 5.6, mat="oliva", z0=4.0)
    c.esfera(29.5, 12.0, 5.4, 4.4, mat="oliva", z0=4.4, rz=3.6)
    c.cilindro(12.5, 27.5, 27.5, 14.5, 1.3, 1.4, mat="tinta_vermelha", z0=8.2)
    c.poligono([(11.5, 28.0), (5.0, 27.0), (8.0, 31.2), (5.5, 35.0), (12.8, 32.0)], mat="pelo_escuro", z0=3.4)
    c.poligono([(18.0, 19.0), (19.5, 12.5), (24.0, 14.0)], mat="oliva", z0=3.2)
    c.esfera(31.5, 10.5, 1.3, 1.3, mat="preto_feltro", z0=9.4)
    return c.render()


def fruta_silvestre() -> Image.Image:
    """Fruta silvestre: cacho cheio de amoras escuras com galho e folhas."""
    c = Canvas40()
    # Talo e duas folhas no topo
    c.cilindro(20.0, 5.5, 20.0, 13.5, 1.3, 1.3, mat="casca", z0=3.0)
    c.esfera(13.5, 11.5, 5.8, 3.0, mat="folha", z0=3.4)
    c.esfera(26.5, 11.5, 5.8, 3.0, mat="folha", z0=3.4)
    # Cacho volumoso de bagas roxas (amora)
    bagas = [
        (14.5, 18.0, 4.5), (20.0, 17.5, 4.8), (25.5, 18.0, 4.5),
        (13.5, 24.0, 4.6), (20.0, 23.5, 5.0), (26.5, 24.0, 4.6),
        (16.5, 29.5, 4.4), (23.5, 29.5, 4.4), (20.0, 32.8, 4.2),
    ]
    for bx, by, br in bagas:
        c.esfera(bx, by, br, br, mat="amora", z0=4.5 + (by - 17.0) * 0.12, rz=3.5)
    return c.render()


def maca() -> Image.Image:
    """Maçã: fruto rústico de pomar com dois lóbulos, talo e folha."""
    c = Canvas40()
    # Dois lóbulos sobrepostos formando o recorte natural da maçã
    c.esfera(16.5, 23.5, 9.5, 11.2, mat="maca", z0=4.0, rz=7.0)
    c.esfera(23.5, 23.5, 9.5, 11.2, mat="maca", z0=3.8, rz=6.8, bias=0.05)
    # Cavidade do talo + talo de casca + folha verde
    c.esfera(20.0, 13.5, 3.2, 1.8, mat="casca", z0=8.8)
    c.cilindro(20.0, 13.5, 21.5, 6.2, 1.3, 1.1, mat="casca", z0=9.0)
    c.poligono([(21.0, 9.0), (29.5, 6.0), (31.5, 10.5), (24.5, 13.0)], mat="folha", z0=9.2)
    return c.render()


def bolota() -> Image.Image:
    """Bolota de carvalho com cúpula texturizada e raminho."""
    c = Canvas40()
    # Corpo oval da bolota terminando em pontinha
    c.esfera(20.0, 24.5, 9.5, 10.5, mat="couro", z0=4.0, rz=6.5)
    c.esfera(20.0, 34.5, 2.2, 2.4, mat="couro_escuro", z0=4.5)
    # Cúpula larga escamosa de carvalho no topo
    c.esfera(20.0, 15.2, 11.2, 6.2, mat="urso", z0=6.2, rz=5.2)
    c.cilindro(10.0, 18.2, 30.0, 18.2, 1.8, 1.8, mat="casca", z0=8.5)
    # Raminho no topo
    c.cilindro(20.0, 9.8, 22.5, 5.0, 1.5, 1.2, mat="casca", z0=8.0)
    return c.render()


def erva() -> Image.Image:
    """Erva: maço cheio de ramos medicinais amarrado com cordão de lona."""
    c = Canvas40()
    # 5 ramos em leque
    ramos = [(20.0, 34.0, 9.0, 10.0), (20.0, 34.0, 15.0, 6.5), (20.0, 34.0, 21.0, 5.5), (20.0, 34.0, 27.0, 8.0), (20.0, 34.0, 31.5, 13.0)]
    for (x0, y0, x1, y1) in ramos:
        c.cilindro(x0, y0, x1, y1, 1.6, 1.2, mat="pinho", z0=3.0)
        c.esfera(x1, y1 + 1.5, 3.6, 3.2, mat="folha", z0=4.5)
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        c.esfera(mx, my, 3.2, 2.6, mat="folha", z0=4.2)
    # Amarra de lona clara no terço inferior
    c.cilindro(14.0, 27.5, 26.0, 27.5, 2.2, 2.2, mat="lona", z0=7.5)
    c.cilindro(14.5, 30.0, 25.5, 30.0, 1.8, 1.8, mat="couro_escuro", z0=7.2)
    return c.render()


def madeira() -> Image.Image:
    """Madeira: três toras empilhadas amarradas em couro com anéis de corte à mostra."""
    c = Canvas40()
    # 3 toras em pirâmide vistas em 3/4 isométrico
    toras = [(10.0, 29.0, 26.0, 23.0, 4.6), (16.5, 31.5, 32.5, 25.5, 4.6), (13.0, 22.0, 29.0, 16.0, 4.6)]
    for (x0, y0, x1, y1, r) in toras:
        c.cilindro(x0, y0, x1, y1, r, r, mat="casca", z0=3.0 + (32.0 - y0) * 0.1)
        c.esfera(x1, y1, r * 0.85, r * 0.92, mat="madeira", z0=6.8 + (32.0 - y0) * 0.1, rz=2.0)
        c.esfera(x1, y1, r * 0.35, r * 0.38, mat="casca", z0=8.8 + (32.0 - y0) * 0.1, rz=1.0)
    # Cinta de couro amarrando o feixe
    c.cilindro(14.0, 18.0, 23.5, 32.0, 1.6, 1.6, mat="couro_escuro", z0=10.5)
    return c.render()


def raiz_de_bruxa() -> Image.Image:
    """Raiz-de-bruxa: raiz escura retorcida com nós e brotos violáceos (poção de estamina)."""
    c = Canvas40()
    # Bulbo central + raízes bifurcadas retorcidas
    c.esfera(20.0, 17.5, 6.2, 7.2, mat="casca", z0=4.5)
    c.cilindro(17.0, 21.0, 10.5, 33.5, 3.2, 1.4, mat="casca", z0=4.0)
    c.cilindro(20.0, 22.0, 20.5, 35.5, 3.4, 1.3, mat="casca", z0=4.2)
    c.cilindro(23.0, 21.0, 30.0, 32.5, 3.0, 1.4, mat="casca", z0=3.8)
    # Brotos e nódulos roxo-escuro no topo
    c.cilindro(18.5, 12.5, 14.0, 6.5, 1.8, 1.3, mat="roxo_escuro", z0=5.5)
    c.cilindro(21.5, 12.5, 26.5, 6.0, 1.8, 1.3, mat="roxo_escuro", z0=5.5)
    c.esfera(13.5, 6.2, 2.8, 2.4, mat="amora", z0=6.2)
    c.esfera(27.0, 5.8, 2.8, 2.4, mat="amora", z0=6.2)
    c.esfera(20.0, 10.0, 3.2, 2.6, mat="folha", z0=5.8)
    return c.render()


def flor_da_lua() -> Image.Image:
    """Flor-da-lua: flor noturna da Clareira da Lua com pétalas pálidas azul-ciano."""
    c = Canvas40()
    # Caule curvo e folhas verde-pinho
    c.cilindro(19.5, 35.5, 20.0, 19.5, 1.6, 1.5, mat="pinho", z0=3.0)
    c.esfera(12.5, 29.5, 5.5, 2.8, mat="pinho", z0=3.6)
    c.esfera(27.5, 28.5, 5.5, 2.8, mat="pinho", z0=3.6)
    # Corola em estrela de 5 pétalas azul-oficial + brilho ciano central
    for deg in (270, 342, 54, 126, 198):
        a = math.radians(deg)
        px = 20.0 + math.cos(a) * 8.2
        py = 14.5 + math.sin(a) * 7.2
        c.cilindro(20.0, 14.5, px, py, 3.4, 2.0, mat="azul_oficial", z0=4.5)
        c.cilindro(20.0, 14.5, 20.0 + math.cos(a) * 6.5, 14.5 + math.sin(a) * 5.8, 2.2, 1.3, mat="cristal", z0=6.0)
    p_m = c.esfera(20.0, 14.5, 3.6, 3.6, mat="cristal", z0=8.0)
    c.detalhe_pixel(19, 13, "cristal", 0, part=p_m)
    return c.render()


def resina_pinheiro() -> Image.Image:
    """Resina de pinheiro: gota espessa âmbar-ouro sobre lasca de casca de pinheiro."""
    c = Canvas40()
    # Lasca rústica de casca na base
    c.poligono([(6.5, 24.0), (33.5, 22.0), (35.0, 31.5), (12.0, 34.5), (5.5, 29.0)], mat="casca", z0=2.5)
    # Gota gorda de resina âmbar dourada repousando em cima
    c.esfera(20.0, 22.0, 10.2, 8.8, mat="latao", z0=5.0, rz=6.5, metal="polido")
    c.esfera(19.0, 18.0, 6.2, 7.5, mat="ouro", z0=6.5, rz=5.5)
    c.esfera(20.0, 10.5, 3.4, 4.8, mat="ouro", z0=6.2, rz=3.5)
    c.esfera(16.0, 18.0, 2.0, 2.5, mat="creme", z0=12.0)
    return c.render()


def musgo_de_veio() -> Image.Image:
    """Musgo-de-veio: tufo de musgo crescido sobre pedra com veios discretos da Corrente."""
    c = Canvas40()
    # Pedra de base irregular
    c.poligono([(6.0, 24.5), (14.0, 19.0), (29.0, 20.0), (34.5, 27.0), (31.0, 34.0), (9.5, 34.0)], mat="pedra", z0=3.0)
    # Aglomerados fofos de musgo verde-pinho
    for (mx, my, rx, ry) in ((14.0, 20.0, 6.8, 5.2), (22.0, 17.0, 7.5, 6.2), (27.5, 22.0, 6.2, 5.0), (19.5, 23.0, 7.0, 5.2)):
        c.esfera(mx, my, rx, ry, mat="pinho", z0=5.5, rz=4.0)
    # Filamentos luminosos de Corrente aflorando no musgo
    c.cilindro(15.5, 21.5, 21.5, 16.0, 1.3, 1.1, mat="cristal", z0=9.5)
    c.cilindro(21.5, 16.0, 26.5, 22.0, 1.2, 1.0, mat="cristal", z0=9.5)
    c.esfera(21.5, 16.0, 2.0, 2.0, mat="cristal", z0=10.5)
    return c.render()


def sucata_trincheira() -> Image.Image:
    """Sucata de trincheira: chapa de ferro dobrada, barra rebitada e bobina de latão do front."""
    c = Canvas40()
    # Chapa retorcida principal de ferro
    p_ch = c.poligono([(7.0, 14.0), (28.0, 9.5), (33.0, 26.5), (12.0, 31.0)], mat="ferro", z0=3.0, metal="fosco")
    # Barra cruzada de ferro rebitado
    c.cilindro(7.5, 28.5, 32.5, 11.5, 2.4, 2.2, mat="ferro", z0=5.5, metal="polido")
    # Roda/porca de latão + fio enrolado
    c.esfera(24.5, 25.5, 5.4, 5.4, mat="latao", z0=6.5, rz=2.4, metal="polido")
    c.esfera(24.5, 25.5, 2.2, 2.2, mat="couro_escuro", z0=9.0, rz=1.2)
    c.cilindro(10.0, 15.0, 17.5, 21.0, 1.4, 1.4, mat="latao", z0=7.5, metal="polido")
    c.rebite(14, 15, mat="latao", part=p_ch)
    c.rebite(27, 13, mat="latao", part=p_ch)
    return c.render()


def cristal_rachado() -> Image.Image:
    """Cristal rachado: estilhaço trincado de acumulador em base de pedra com fenda escura."""
    c = Canvas40()
    # Base de pedra/ferro quebrado
    c.poligono([(10.0, 27.5), (30.0, 27.5), (32.5, 34.5), (8.0, 34.5)], mat="pedra", z0=3.5)
    # Metade inferior e superior do cristal levemente deslocadas (trincado!)
    c.poligono([(13.5, 28.0), (15.0, 18.0), (26.5, 20.5), (27.0, 28.0)], mat="cristal", z0=5.0, bias=0.14)
    c.poligono([(21.5, 5.5), (14.0, 15.5), (26.0, 18.2), (27.5, 12.0)], mat="cristal", z0=5.5, bias=0.05)
    # Fenda escura diagonal separando as metades
    c.cilindro(14.5, 16.8, 26.2, 19.4, 1.2, 1.2, mat="preto_feltro", z0=8.8)
    return c.render()


def ouro() -> Image.Image:
    """Moedas de ouro: pilha de moedas cunhadas do Império em latão/ouro + moeda em pé na frente."""
    c = Canvas40()
    # Pilha traseira (4 moedas empilhadas em perspectiva 3/4)
    for k, y in enumerate((30.0, 26.0, 22.0, 18.0)):
        mat = "ouro" if k % 2 == 0 else "latao"
        c.esfera(15.5, y, 8.8, 3.6, mat=mat, z0=3.0 + k * 1.2, rz=2.2, metal="polido")
    # Pilha média à direita-atrás
    for k, y in enumerate((31.5, 27.5)):
        c.esfera(26.0, y, 7.6, 3.2, mat="latao" if k == 0 else "ouro", z0=2.5 + k * 1.2, rz=2.0, metal="polido")
    # Moeda herói em pé na frente-direita com relevo imperial
    c.esfera(25.0, 24.5, 8.2, 9.2, mat="latao", z0=9.0, rz=2.6, metal="polido")
    c.esfera(25.0, 24.5, 6.2, 7.0, mat="ouro", z0=10.5, rz=2.2, metal="polido")
    c.cilindro(25.0, 20.5, 25.0, 28.5, 1.2, 1.2, mat="latao", z0=12.8, metal="polido")
    return c.render()


def livro_furia_do_urso() -> Image.Image:
    """Livro: Fúria do Urso — manual de combate em couro grosso marrom com garras vermelhas na capa."""
    c = Canvas40()
    # Páginas creme na borda
    c.poligono([(10.0, 31.0), (31.5, 28.5), (32.5, 32.5), (11.0, 35.0)], mat="creme", z0=2.0)
    c.poligono([(29.5, 8.0), (33.0, 9.2), (32.5, 32.5), (29.5, 29.0)], mat="creme", z0=2.2)
    # Capa grossa em pele/couro de urso
    c.poligono([(8.0, 7.5), (30.5, 5.5), (31.0, 29.5), (9.5, 32.0)], mat="urso", z0=4.0)
    c.cilindro(8.2, 7.8, 9.8, 33.8, 2.9, 2.9, mat="couro_escuro", z0=4.8)
    # Fecho de latão + 3 riscos diagonais de garra em tinta vermelha!
    c.poligono([(27.0, 16.0), (34.0, 15.5), (34.0, 20.5), (27.0, 21.0)], mat="latao", z0=6.5, metal="polido")
    for k in range(3):
        c.cilindro(14.0 + k * 4.2, 12.5 + k * 1.2, 19.5 + k * 3.8, 24.5 + k * 0.8, 1.3, 0.9, mat="tinta_vermelha", z0=6.8)
    return c.render()


def barra_ferro() -> Image.Image:
    """Barra de ferro: lingote refundido da sucata, com a marca da forja do Bruno."""
    c = Canvas40()
    # Barra deitada em diagonal, topo chanfrado (lingote)
    c.poligono([(6.0, 24.0), (27.0, 11.0), (34.0, 17.0), (13.0, 30.5)], mat="ferro", z0=3.0, metal="fosco")
    c.poligono([(9.0, 22.5), (27.5, 12.5), (31.5, 16.0), (13.0, 26.5)], mat="ferro", z0=6.0, metal="polido")
    # Marca do martelo e rebarba de latão (procedência: sucata do front)
    c.esfera(20.0, 19.0, 2.0, 1.6, mat="couro_escuro", z0=7.0, rz=0.8)
    c.cilindro(12.0, 28.0, 15.0, 30.0, 0.9, 0.9, mat="latao", z0=4.0, metal="polido")
    return c.render()


def tabua() -> Image.Image:
    """Tábua: duas pranchas serradas, empilhadas, com veio claro e um prego torto."""
    c = Canvas40()
    c.poligono([(5.0, 25.0), (26.0, 12.5), (34.0, 18.0), (13.0, 31.0)], mat="madeira", z0=3.0)
    c.poligono([(7.0, 20.5), (27.0, 8.5), (33.0, 13.0), (13.0, 25.5)], mat="madeira", z0=7.0)
    # Veio e bordas escuras
    c.cilindro(10.0, 21.0, 28.0, 10.5, 0.7, 0.7, mat="casca", z0=8.6)
    c.cilindro(9.0, 26.5, 29.0, 15.0, 0.7, 0.7, mat="casca", z0=4.6)
    c.rebite(25, 12, mat="ferro")
    return c.render()


RECEITAS = {
    "carne": carne,
    "couro": couro,
    "pele_lobo": pele_lobo,
    "pele_urso": pele_urso,
    "pele_raposa": pele_raposa,
    "presa_javali": presa_javali,
    "pena": pena,
    "peixe_lambari": peixe_lambari,
    "peixe_truta": peixe_truta,
    "fruta_silvestre": fruta_silvestre,
    "maca": maca,
    "bolota": bolota,
    "erva": erva,
    "madeira": madeira,
    "raiz_de_bruxa": raiz_de_bruxa,
    "flor_da_lua": flor_da_lua,
    "resina_pinheiro": resina_pinheiro,
    "musgo_de_veio": musgo_de_veio,
    "sucata_trincheira": sucata_trincheira,
    "cristal_rachado": cristal_rachado,
    "ouro": ouro,
    "livro_furia_do_urso": livro_furia_do_urso,
    "barra_ferro": barra_ferro,
    "tabua": tabua,
}
