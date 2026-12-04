"""Receitas 40×40 px para as 11 peças restantes de Cabeça, Corpo & Relíquias (elmo_ferro e baioneta_3o_batalhao estão no piloto)."""
from __future__ import annotations

import math
from PIL import Image

from itens_lib import Canvas40


def chapeu_mago() -> Image.Image:
    """Chapéu de aula (Academia): cartola/chapéu formal de feltro escuro com faixa azul-oficial e fivela de latão."""
    c = Canvas40()
    # Aba larga elíptica em 3/4
    c.esfera(20.0, 28.0, 16.0, 5.2, mat="preto_feltro", z0=2.5, rz=2.2)
    # Copa alta sem tampas hemisféricas (caps=False!) para não vazar sobre a aba
    c.cilindro(20.0, 27.5, 20.0, 10.0, 9.2, 10.2, mat="preto_feltro", z0=4.0, caps=False)
    c.esfera(20.0, 10.2, 10.2, 3.2, mat="preto_feltro", z0=5.5, rz=2.0)
    # Faixa azul-oficial da Academia na base da copa (caps=False -> cinta limpa!)
    c.cilindro(20.0, 27.2, 20.0, 22.0, 9.8, 9.8, mat="azul_oficial", z0=5.2, caps=False)
    # Fivela de latão em destaque na frente da faixa
    c.poligono([(15.5, 21.5), (24.5, 21.5), (24.5, 27.5), (15.5, 27.5)], mat="latao", z0=16.0, metal="polido")
    c.poligono([(17.8, 23.2), (22.2, 23.2), (22.2, 25.8), (17.8, 25.8)], mat="azul_oficial", z0=17.0)
    return c.render()


def capuz_cacador() -> Image.Image:
    """Capuz de caçador: capuz de lã oliva de campanha com cachecol enrolado e cordão de couro."""
    c = Canvas40()
    # Aba de ombro / cachecol oliva dobrado na base
    c.esfera(20.0, 30.5, 14.2, 6.2, mat="oliva", z0=3.5, rz=3.5)
    c.cilindro(11.0, 29.0, 29.0, 29.0, 3.2, 3.0, mat="lona", z0=6.2)
    # Cúpula do capuz + bico caindo para trás-direita
    c.esfera(19.0, 17.5, 11.5, 11.2, mat="oliva", z0=4.0, rz=5.2)
    c.poligono([(22.0, 8.0), (33.5, 9.0), (35.0, 15.5), (28.0, 18.0)], mat="oliva", z0=3.2)
    # Abertura escura do rosto bem na frente (z0=10.5 > cúpula!)
    c.esfera(18.5, 19.2, 6.2, 7.2, mat="couro_escuro", z0=10.5, rz=1.5, bias=0.45)
    # Cordão de couro com pontas pendendo
    c.cilindro(17.5, 29.0, 16.5, 35.5, 1.1, 0.9, mat="couro_escuro", z0=11.0)
    c.cilindro(22.0, 29.0, 23.0, 34.5, 1.1, 0.9, mat="couro_escuro", z0=11.0)
    return c.render()


def capuz_sombrio() -> Image.Image:
    """Capuz sombrio (Academia): capuz roxo-escuro com bordado de latão e meia-máscara de porcelana."""
    c = Canvas40()
    # Capa de ombro roxo-escuro com fecho de latão
    c.esfera(20.0, 31.0, 14.0, 5.8, mat="roxo_escuro", z0=3.5, rz=3.2)
    c.esfera(20.0, 30.0, 2.8, 2.8, mat="latao", z0=8.2, metal="polido")
    # Capuz pontiagudo
    c.esfera(19.5, 17.5, 11.5, 11.5, mat="roxo_escuro", z0=4.0, rz=6.0)
    c.poligono([(19.0, 5.5), (34.0, 7.5), (33.5, 14.5), (27.5, 17.5)], mat="roxo_escuro", z0=3.2)
    # Interior profundo + meia-máscara de porcelana creme (referência Invocador)
    c.esfera(19.0, 19.5, 6.6, 8.0, mat="preto_feltro", z0=8.0, rz=1.2, bias=0.45)
    c.esfera(19.0, 21.8, 5.4, 4.4, mat="creme", z0=9.2, rz=2.6)
    # Olhos discretos escuros na máscara
    c.esfera(16.8, 20.5, 1.2, 0.9, mat="preto_feltro", z0=11.5, bias=0.4)
    c.esfera(21.2, 20.5, 1.2, 0.9, mat="preto_feltro", z0=11.5, bias=0.4)
    return c.render()


def capuz_pele_lobo() -> Image.Image:
    """Capuz de pele de lobo: pelo espesso cinzento da Orla com orelhas e forro de couro."""
    c = Canvas40()
    # Orelhas de lobo no alto do capuz
    c.poligono([(9.5, 12.5), (11.5, 4.5), (16.5, 9.5)], mat="pelo", z0=3.5)
    c.poligono([(23.5, 9.5), (28.5, 4.5), (30.5, 12.5)], mat="pelo", z0=3.5)
    c.poligono([(11.2, 10.5), (12.0, 6.5), (14.5, 9.5)], mat="pelo_escuro", z0=4.0)
    c.poligono([(25.5, 9.5), (28.0, 6.5), (28.8, 10.5)], mat="pelo_escuro", z0=4.0)
    # Manto de ombros em pele espessa com tufos na barra
    c.esfera(20.0, 30.0, 15.0, 6.8, mat="pelo", z0=3.5, rz=3.8)
    for tx in (10.0, 15.0, 20.0, 25.0, 30.0):
        c.esfera(tx, 34.5, 2.8, 2.2, mat="pelo_claro", z0=4.5, rz=1.8)
    # Cúpula do capuz + faixa escura dorsal
    c.esfera(20.0, 18.0, 12.0, 10.5, mat="pelo", z0=4.5, rz=6.0)
    c.cilindro(20.0, 8.0, 20.0, 14.0, 3.2, 2.5, mat="pelo_escuro", z0=7.5)
    # Abertura frontal em couro escuro + tira de amarração
    c.esfera(20.0, 20.5, 6.5, 7.2, mat="couro_escuro", z0=8.8, rz=1.5, bias=0.45)
    c.cilindro(14.0, 28.5, 26.0, 28.5, 1.6, 1.6, mat="couro_escuro", z0=9.2)
    c.esfera(20.0, 28.5, 2.1, 2.1, mat="latao", z0=10.5, metal="polido")
    return c.render()


def gibao_couro() -> Image.Image:
    """Gibão encerado: colete de couro grosso encerado com ombreiras curtas, cinto e fivelas de latão."""
    c = Canvas40()
    # Tronco principal do gibão em couro escuro encerado
    pts_torso = [
        (11.0, 7.0), (16.5, 9.5), (23.5, 9.5), (29.0, 7.0),
        (35.0, 12.0), (33.0, 19.5), (29.5, 18.5), (30.0, 34.5),
        (10.0, 34.5), (10.5, 18.5), (7.0, 19.5), (5.0, 12.0),
    ]
    p_cor = c.poligono(pts_torso, mat="couro_escuro", z0=3.0)
    # Gola interna de lona clara
    c.poligono([(15.0, 8.5), (25.0, 8.5), (23.0, 13.0), (17.0, 13.0)], mat="lona", z0=4.2)
    # Placas acolchoadas frontais em couro médio (dois painéis de peito)
    c.poligono([(11.5, 12.5), (19.0, 13.0), (19.0, 25.5), (12.0, 25.5)], mat="couro", z0=5.0)
    c.poligono([(21.0, 13.0), (28.5, 12.5), (28.0, 25.5), (21.0, 25.5)], mat="couro", z0=5.0)
    # Fechos de latão centrais (3 fivelas)
    for fy in (15.5, 19.5, 23.5):
        c.cilindro(17.2, fy, 22.8, fy, 1.1, 1.1, mat="latao", z0=7.0, metal="polido")
    # Cinto pesado com fivela de latão
    c.cilindro(10.0, 28.0, 30.0, 28.0, 2.2, 2.2, mat="couro_escuro", z0=6.8)
    c.poligono([(17.0, 25.8), (23.0, 25.8), (23.0, 30.2), (17.0, 30.2)], mat="latao", z0=8.8, metal="polido")
    c.poligono([(18.8, 27.2), (21.2, 27.2), (21.2, 28.8), (18.8, 28.8)], mat="couro_escuro", z0=9.4)
    _ = p_cor
    return c.render()


def capa_encerada() -> Image.Image:
    """Capa encerada: poncho/capa de lona oliva impermeabilizada com resina, pala de couro e fecho de latão."""
    c = Canvas40()
    # Corpo amplo da capa com barra irregular e dobras grandes (sem dithering!)
    pts_capa = [
        (13.0, 6.5), (27.0, 6.5), (34.5, 33.5), (26.0, 35.5),
        (20.0, 34.0), (13.5, 35.5), (5.5, 33.5),
    ]
    c.poligono(pts_capa, mat="oliva", z0=3.0)
    # Três grandes dobras verticais em relevo cilíndrico (leitura de tecido pesado encerado)
    c.cilindro(15.5, 12.0, 11.5, 34.0, 3.4, 4.4, mat="oliva", z0=4.2)
    c.cilindro(20.0, 12.0, 20.0, 33.5, 3.2, 4.0, mat="oliva", z0=4.6)
    c.cilindro(24.5, 12.0, 28.5, 34.0, 3.4, 4.4, mat="oliva", z0=4.0, bias=0.06)
    # Pala impermeável sobre os ombros em couro escuro
    c.poligono([(12.0, 6.5), (28.0, 6.5), (32.0, 15.5), (20.0, 18.0), (8.0, 15.5)], mat="couro_escuro", z0=6.5)
    # Gola levantada + fecho duplo de latão
    c.esfera(20.0, 8.0, 6.2, 3.2, mat="couro_escuro", z0=7.5, rz=2.0)
    c.cilindro(15.5, 13.5, 24.5, 13.5, 1.4, 1.4, mat="latao", z0=9.2, metal="polido")
    c.esfera(16.0, 13.5, 2.0, 2.0, mat="latao", z0=9.8, metal="polido")
    c.esfera(24.0, 13.5, 2.0, 2.0, mat="latao", z0=9.8, metal="polido")
    return c.render()


def cota_malha() -> Image.Image:
    """Cota de malha rebitada (T2): túnica de anéis de malha com ombreira de chapa e cinto pesado."""
    c = Canvas40()
    # Silhueta de cota de malha com mangas curtas
    pts_malha = [
        (11.0, 7.0), (16.5, 9.5), (23.5, 9.5), (29.0, 7.0),
        (36.0, 13.5), (33.5, 20.5), (29.5, 19.0), (30.5, 34.5),
        (9.5, 34.5), (10.5, 19.0), (6.5, 20.5), (4.0, 13.5),
    ]
    p_m = c.poligono(pts_malha, mat="malha", z0=3.0, metal="fosco")
    # Textura limpa de fileiras de malha (faixas alternadas 2×1, sem chuvisco!)
    for y in range(11, 33, 3):
        for x in range(11, 29, 3):
            if c.part[y][x] == p_m:
                c.detalhe_pixel(x, y, "malha", 5, part=p_m)
                c.detalhe_pixel(x + 1, y, "malha", 5, part=p_m)
    # Ombreira de trincheira em lâminas no ombro esquerdo (fiel à diretriz dieselpunk!)
    c.esfera(9.5, 12.0, 5.2, 4.4, mat="ferro", z0=6.0, rz=2.6, metal="polido")
    c.esfera(30.5, 12.0, 4.8, 4.0, mat="ferro", z0=5.5, rz=2.4, metal="fosco")
    # Gola de ferro + cinto pesado de couro e latão
    c.cilindro(14.5, 9.2, 25.5, 9.2, 2.0, 2.0, mat="ferro", z0=6.5, metal="polido")
    c.cilindro(9.8, 27.0, 30.2, 27.0, 2.2, 2.2, mat="couro_escuro", z0=7.0)
    c.poligono([(17.0, 24.8), (23.0, 24.8), (23.0, 29.2), (17.0, 29.2)], mat="latao", z0=9.0, metal="polido")
    c.poligono([(18.8, 26.2), (21.2, 26.2), (21.2, 27.8), (18.8, 27.8)], mat="couro_escuro", z0=9.6)
    return c.render()


def corpo_academia_t1() -> Image.Image:
    """Sobrecasaca de aula (Academia T1): casaco de oficial azul-oficial com gola alta creme e botões de latão."""
    c = Canvas40()
    # Sobrecasaca longa com abas abertas na barra (ref. 4 oficial séc. XIX)
    pts_casaco = [
        (11.5, 6.5), (16.5, 8.5), (23.5, 8.5), (28.5, 6.5),
        (35.0, 12.5), (33.0, 20.0), (29.5, 19.0), (32.0, 35.5),
        (21.5, 35.5), (20.0, 28.5), (18.5, 35.5), (8.0, 35.5),
        (10.5, 19.0), (7.0, 20.0), (5.0, 12.5),
    ]
    c.poligono(pts_casaco, mat="azul_oficial", z0=3.0)
    # Camisa / peitilho creme limpo sob as lapelas
    c.poligono([(16.0, 8.5), (24.0, 8.5), (22.0, 18.0), (18.0, 18.0)], mat="creme", z0=4.2)
    # Lapelas dobradas + dragonas de latão nos ombros
    c.poligono([(13.5, 8.0), (18.5, 16.5), (14.5, 18.5), (11.5, 11.5)], mat="azul_oficial", z0=5.2, bias=-0.10)
    c.poligono([(26.5, 8.0), (21.5, 16.5), (25.5, 18.5), (28.5, 11.5)], mat="azul_oficial", z0=5.2, bias=-0.04)
    c.cilindro(8.0, 10.5, 13.5, 8.5, 1.6, 1.4, mat="latao", z0=6.5, metal="polido")
    c.cilindro(26.5, 8.5, 32.0, 10.5, 1.4, 1.6, mat="latao", z0=6.5, metal="polido")
    # Fileira dupla de botões de latão + cinto fino
    for by in (19.0, 23.0):
        c.esfera(16.5, by, 1.3, 1.3, mat="latao", z0=7.5, metal="polido")
        c.esfera(23.5, by, 1.3, 1.3, mat="latao", z0=7.5, metal="polido")
    c.cilindro(10.2, 26.5, 29.8, 26.5, 1.8, 1.8, mat="couro_escuro", z0=7.0)
    c.esfera(20.0, 26.5, 2.2, 2.0, mat="latao", z0=8.6, metal="polido")
    return c.render()


def couraca_pele() -> Image.Image:
    """Couraça de pele (Forja T2): pele grossa de urso reforçada com peitoral de ferro rebitado."""
    c = Canvas40()
    # Manto de pele de urso nos ombros e base
    pts_pele = [
        (9.0, 7.0), (31.0, 7.0), (35.5, 14.0), (33.0, 21.5),
        (30.5, 34.5), (9.5, 34.5), (7.0, 21.5), (4.5, 14.0),
    ]
    c.poligono(pts_pele, mat="urso", z0=2.8)
    # Gola espessa peluda de urso
    for gx in (11.5, 15.5, 20.0, 24.5, 28.5):
        c.esfera(gx, 9.5, 3.6, 3.0, mat="urso", z0=5.0, rz=2.4)
    # Peitoral central de ferro batido rebitado sobre a pele
    p_peito = c.poligono(
        [(12.0, 13.0), (28.0, 13.0), (27.0, 27.5), (20.0, 30.5), (13.0, 27.5)],
        mat="ferro", z0=6.0, metal="fosco",
    )
    # Alças de couro + rebites de latão
    c.cilindro(13.0, 10.0, 14.5, 15.0, 1.5, 1.5, mat="couro_escuro", z0=8.0)
    c.cilindro(27.0, 10.0, 25.5, 15.0, 1.5, 1.5, mat="couro_escuro", z0=8.0)
    for rx, ry in ((14, 15), (25, 15), (15, 25), (24, 25)):
        c.rebite(rx, ry, mat="latao", part=p_peito)
    c.cilindro(10.0, 28.5, 30.0, 28.5, 2.0, 2.0, mat="couro_escuro", z0=8.2)
    c.esfera(20.0, 28.5, 2.3, 2.0, mat="latao", z0=9.8, metal="polido")
    return c.render()


def lanterna_patrulha() -> Image.Image:
    """Relíquia: Lanterna de patrulha apagada — corpo de latão escurecido, lente fria, brasa ciano e selo de cera."""
    c = Canvas40()
    # Argola / alça superior de ferro
    for deg in range(180, 361, 15):
        a = math.radians(deg)
        c.esfera(20.0 + math.cos(a) * 5.2, 8.5 + math.sin(a) * 4.5, 1.3, 1.3, mat="ferro", z0=3.0, metal="polido")
    # Capuz cônico de latão envelhecido
    c.poligono([(15.5, 9.5), (24.5, 9.5), (29.0, 15.0), (11.0, 15.0)], mat="latao", z0=4.5, metal="polido")
    c.cilindro(10.5, 15.0, 29.5, 15.0, 1.8, 1.8, mat="latao", z0=5.5, metal="polido")
    # Câmara de vidro escuro com núcleo adormecido de Corrente ciano (acende à noite!)
    c.poligono([(12.5, 16.0), (27.5, 16.0), (26.5, 29.0), (13.5, 29.0)], mat="ferro", z0=3.2, bias=0.25)
    p_br = c.esfera(20.0, 22.5, 4.2, 5.2, mat="cristal", z0=4.8, rz=3.0)
    c.detalhe_pixel(19, 20, "cristal", 0, part=p_br)
    # Grades protetoras de latão + base pesada de ferro
    c.cilindro(12.8, 15.5, 13.5, 29.5, 1.4, 1.4, mat="latao", z0=7.5, metal="polido")
    c.cilindro(27.2, 15.5, 26.5, 29.5, 1.4, 1.4, mat="latao", z0=7.5, metal="polido")
    c.cilindro(11.0, 30.0, 29.0, 30.0, 2.2, 2.2, mat="latao", z0=7.8, metal="polido")
    c.poligono([(11.5, 31.0), (28.5, 31.0), (30.0, 35.5), (10.0, 35.5)], mat="ferro", z0=6.5, metal="fosco")
    # Selo de cera da Relíquia no canto inferior-direito
    p_s = c.esfera(27.5, 31.5, 3.2, 3.2, mat="lacre_reliquia", z0=10.2, rz=1.8)
    c.detalhe_pixel(27, 31, "latao", 1, part=p_s)
    return c.render()


def couraca_quem_voltou() -> Image.Image:
    """Relíquia: Couraça de quem voltou — peitoral de placas amassado, remendo de latão, faixa vermelha e selo de cera."""
    c = Canvas40()
    # Couraça de placas completa com gorjal e escarcelas
    pts_c = [
        (11.5, 6.5), (16.5, 8.8), (23.5, 8.8), (28.5, 6.5),
        (34.0, 11.0), (31.5, 19.5), (29.0, 29.0), (20.0, 34.0),
        (11.0, 29.0), (8.5, 19.5), (6.0, 11.0),
    ]
    def norm_couraca(px: float, py: float) -> tuple[float, float, float, float]:
        # Quilha central dura em x = 20 (armadura facetada!)
        side = -1.0 if px < 20.0 else 1.0
        dx = (px - 20.0) / 13.0
        dy = (py - 19.0) / 14.0
        nx = side * 0.35 + dx * 0.45
        ny = dy * 0.35
        nz = math.sqrt(max(0.2, 1.0 - min(0.85, nx * nx + ny * ny)))
        return (nx, ny, nz, nz * 3.5)

    p_pl = c.poligono(pts_c, mat="ferro", z0=3.5, normal_fn=norm_couraca, metal="polido")
    # Faixa diagonal vermelha desbotada na placa
    for y in range(11, 28):
        for x in range(10, 29):
            if c.part[y][x] == p_pl:
                band = (x - 20.0) * 0.65 + (y - 18.5) * 0.75
                if -2.5 <= band <= 2.0 and not (16 <= x <= 18 and 18 <= y <= 20):
                    c.mat[y][x] = "tinta_vermelha"
                    c.metal_mode[y][x] = ""
    # Placa remendada em latão sobre estilhaço no peito direito
    p_rem = c.poligono([(21.5, 14.5), (28.5, 14.0), (28.0, 21.0), (21.5, 20.5)], mat="latao", z0=7.5, metal="polido")
    c.rebite(22, 15, mat="aco_claro", part=p_rem)
    c.rebite(27, 19, mat="aco_claro", part=p_rem)
    # Gorjal de ferro + correias de couro
    c.cilindro(13.5, 8.8, 26.5, 8.8, 2.2, 2.2, mat="ferro", z0=8.0, metal="polido")
    c.cilindro(11.0, 28.0, 29.0, 28.0, 2.0, 2.0, mat="couro_escuro", z0=8.2)
    # Selo de cera da Relíquia
    p_s = c.esfera(26.5, 29.5, 3.3, 3.3, mat="lacre_reliquia", z0=10.5, rz=1.8)
    c.detalhe_pixel(26, 29, "latao", 1, part=p_s)
    return c.render()


RECEITAS = {
    "chapeu_mago": chapeu_mago,
    "capuz_cacador": capuz_cacador,
    "capuz_sombrio": capuz_sombrio,
    "capuz_pele_lobo": capuz_pele_lobo,
    "gibao_couro": gibao_couro,
    "capa_encerada": capa_encerada,
    "cota_malha": cota_malha,
    "corpo_academia_t1": corpo_academia_t1,
    "couraca_pele": couraca_pele,
    "lanterna_patrulha": lanterna_patrulha,
    "couraca_quem_voltou": couraca_quem_voltou,
}
