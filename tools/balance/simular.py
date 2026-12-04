#!/usr/bin/env python3
"""Simulador de balanceamento de papel (Infinity Adventure, região inicial, níveis 1–15).

Determinístico: toda aleatoriedade sai de random.Random com semente fixa (SEMENTE).
Python 3 puro, sem dependências. NÃO é teste no jogo: é um modelo simplificado dos GDDs
(design/gdd/*.md) e do código (src/shared/*.gd), com hipóteses marcadas como HIPÓTESE.

Uso:
    python3 tools/balance/simular.py              # números com os ajustes propostos (AJUSTES)
    python3 tools/balance/simular.py --antes      # números dos GDDs antes do balanceamento
    python3 tools/balance/simular.py --saida x.md # grava o relatório em markdown

Estrutura:
  P       parâmetros (cada um com o GDD/seção de origem);
  AJUSTES mudanças propostas, aplicadas por cima de P (desligadas com --antes);
  §A combate (Monte Carlo por luta, passo de 25 ms), §B progressão 1→15, §C economia,
  §D classes no 15, §E Rolamento × preparo, §F clima, §G Exposição × Ilsa, §H pets,
  §I estratégias degeneradas (coleta para ouro, pet carregando o dono).
"""
import argparse
import copy
import math
import random
import sys

SEMENTE = 20261203
DT = 0.025  # passo da luta (s)

# ======================================================================================
# PARÂMETROS
# ======================================================================================
P = {
    # ---------------- Progressão ----------------
    "meta_horas_15": 10.0,              # V19 corrigida (decisoes-r1); economia.md §3.4
    "tol_horas": 0.15,                  # pedido do dono: ±15%
    "alvo_horas_faixa": {"A": 1.25, "B": 3.25, "C": 5.5},  # economia.md §3.4 (tabela)
    "faixas": {"A": (1, 5), "B": (5, 10), "C": (10, 15)},  # economia.md §3.4
    # Curva XP próx. nível = 100 × nível: aprovada, não muda (progression.gd:12)
    "k_xp_abate": 0.10,                 # bestiario-e-ecologia.md §4 (XP de abate)
    "coef_nivel": {"hp": 0.12, "dmg": 0.08, "xp": 0.15},  # bestiario §4
    "piso_xp_abate": 0,                 # bestiario §4: sem piso (round pode dar 0)
    "k_vida_hostil": 1.0,               # bestiario §4 (não existe: 1,0 = hp_base de fauna.gd/wolf.gd)
    "k_dano_hostil": 1.0,               # bestiario §4 (idem, dano)

    # ---------------- Missões (missoes.md §4; D26; historia §4) ----------------
    # D26 aprovado (não muda): (nome, nível, XP, ouro, minutos fora de combate HIPÓTESE)
    "missoes_d26": [("Lenha", 1, 60, 20, 5), ("Ervas", 1, 80, 25, 6), ("Peixe", 1, 70, 30, 6),
                    ("Galinheiro", 2, 120, 30, 4), ("Rastros do Cinzento", 5, 300, 60, 4)],
    # 7 passos de história restantes (12 passos − 5 do D26; missoes §3.8). Níveis HIPÓTESE
    # escolhidos para bater a checagem de missoes §4 (~3 800 XP de arco).
    "historia_niveis": [7, 9, 10, 12, 13, 14, 14],
    "f_historia": 0.6, "g_historia": 12, "passos_por_missao": 1.5,  # missoes §4 (divisão 1,5)
    "secundarias_niveis": [2, 3, 3, 4, 4, 5, 5, 6],  # 8 secundárias, média ~4 (missoes §4)
    "f_secundaria": 0.35, "g_secundaria": 8,          # missoes §4
    "f_contrato": 0.10, "g_contrato": 5,               # missoes §4
    "contratos_por_sessao": 2,          # HIPÓTESE: teto 3/dia (missoes §3.5); historia supõe 1, economia 3
    "sessao_h": 2.0,                    # economia §4.7 (sessão de 2 h)
    "min_historia": 12, "min_secundaria": 8, "min_contrato": 6,  # HIPÓTESE: tempo fora de combate
    "min_viagem_vila_por_h": 5,         # HIPÓTESE: conserto/venda/Ilsa, 5 min por hora de caça
    "volta_apos_morte_s": 90,           # HIPÓTESE: renasce em 3 s (player.gd:16) + caminhada

    # ---------------- Classes (game_classes.gd + classes.md) ----------------
    # hp, hp_pl, res, res_pl, atk, atk_pl, alcance, recarga, custo, vel, arma (kit, items.gd:276)
    "classes": {
        "vagante":   dict(graca=False, hp=100, hp_pl=10, res=60, res_pl=4, atk=8, atk_pl=1,
                          alcance=1.6, cd=0.6, custo=6, vel=4.0, arma="porrete"),
        "vagante_g": dict(graca=True, hp=90, hp_pl=9, res=80, res_pl=6, atk=8, atk_pl=1,
                          alcance=5.0, cd=0.8, custo=6, vel=3.9, arma="cajado"),
        "guerreiro": dict(graca=False, hp=150, hp_pl=15, res=80, res_pl=5, atk=14, atk_pl=2,
                          alcance=1.8, cd=0.7, custo=8, vel=4.0, arma="espada_escudo"),
        "arqueiro":  dict(graca=False, hp=110, hp_pl=10, res=90, res_pl=5, atk=11, atk_pl=1,
                          alcance=7.0, cd=0.8, custo=7, vel=4.4, arma="arco"),
        "mago":      dict(graca=True, hp=90, hp_pl=8, res=100, res_pl=8, atk=16, atk_pl=2,
                          alcance=6.0, cd=1.0, custo=10, vel=3.8, arma="cajado"),
        "curador":   dict(graca=True, hp=100, hp_pl=9, res=110, res_pl=9, atk=8, atk_pl=1,
                          alcance=5.0, cd=0.8, custo=8, vel=3.8, arma="cajado_folha"),
        "invocador": dict(graca=True, hp=95, hp_pl=8, res=100, res_pl=8, atk=12, atk_pl=2,
                          alcance=6.0, cd=0.9, custo=9, vel=3.8, arma="livro"),
    },
    "hp_regen": 1.0,                    # game_classes.gd:134 (fora e dentro de combate)
    "stamina_regen": 14.0,              # classes.md §3.1 / F1 (código: 10)
    "stamina_delay": 0.6,               # classes.md §3.1
    "exausto_s": 1.2,                   # classes.md §3.1
    "mana_regen": 3.0, "mana_calma": 9.0, "calm_delay": 1.5,  # classes.md §3.1 / F3
    "cast_windup": 0.18,                # classes.md §3.1 (com Graça)
    "fecho_windup": 0.12, "fecho_mult": 1.4, "fecho_recarga": 1.4,  # habilidades §3.2
    "brecha": 0.20, "deseq_s": 1.0,     # habilidades §3.3 item 7, §3.2
    "variacao_dano": 0.08,              # habilidades §3.3 item 7
    "defesa_fator": 0.5,                # player.gd:18 (mitigate)
    # Cadência e ataque da arma (classes.md §3.4 / F2; ataque tier 1 de items.gd GEAR)
    "armas": {"porrete": (1.05, 2), "adagas": (0.75, 3), "espada_escudo": (1.0, 4),
              "arco": (1.0, 3), "cajado": (1.0, 4), "cajado_folha": (0.95, 2),
              "livro": (1.1, 3), "orbe": (0.85, 4)},
    "vel_projetil": {"cajado": 10.0, "arco": 14.0, "cajado_folha": 10.0, "livro": 9.0, "orbe": 11.0},
    # Assinaturas (classes.md §3.3, F4–F7)
    "impeto_bonus": 0.06, "impeto_max": 3, "pe_firme": 0.30, "pe_firme_frac": 0.6,
    "presa_bonus_espirito": 0.35, "guarda_reducao": 0.15,
    "bola_de_fogo": dict(custo=15, cd=5.0, mult=1.4, brasa=0.45),  # skills.gd + habilidades F5
    "espirito_lobo": dict(mult=0.6, mordida=1.1, dur=15.0, cd=20.0),  # skills.gd + spirit.gd:10
    # Skills (skills.gd + habilidades §3.6/§3.7)
    "golpe_firme": dict(custo=10, cd=4.0, cd_r=0.3, mult=1.5, mult_r=0.1),
    "centelha": dict(custo=8, cd=3.0, cd_r=0.2, mult=1.3, mult_r=0.1),
    "rolamento": dict(custo=15, cd=6.0, cd_r=0.5, ativo=0.18, recover=0.08, dist=3.0, invuln_extra=0.1),
    "folego": dict(cd=20.0, cd_r=1.0, amount=20, amount_r=10),
    "alento": dict(custo=12, cd=12.0, cd_r=0.8, amount=20, amount_r=8, windup=0.3),
    "circuito_lamina": dict(carga=20, cd=6.0, mult=2.0),   # D24
    "carga_por_abate": 5, "carga_cristal": 25,             # D24 / circuits.gd
    "transbordar": 0.25,                                   # classes.md §3.1 item 4
    "circuito_desde_nivel": 8,          # HIPÓTESE: Lâmina (lobo 4%) costuma cair na faixa B
    "exposicao_por_uso": 1.0,           # D24 / itens §4.4 (Comum)

    # ---------------- Equipamento por faixa (HIPÓTESE; itens §3.12, economia §3.5) -----
    # (bônus de ataque além da arma do kit, defesa somada)
    "equip": {"A": (0, 0), "B": (0, 5), "C": (2, 6)},
    "equip_nivel_compra": 6,            # corpo + cabeça tier 1 comprados no nível 6 (HIPÓTESE)

    # ---------------- Bestiário (fauna.gd, wolf.gd, bestiario §3.5 / §4) ----------------
    # hp, xp, Lb (nível base), faixa de nível, dano, alcance, recarga, preparo, perseguição,
    # temperamento, fuga, medo, ouro [min,max] (economia §4.1), drops (bestiario §3.11)
    "especies": {
        "coelho": dict(hp=8, xp=6, Lb=1, niv=(1, 2), temp="foge", fuga=3.8, medo=3.2, voa=False,
                       diel="crep", ouro=(0, 0), drops=[("carne", 1, 0.6)]),
        "esquilo": dict(hp=6, xp=5, Lb=1, niv=(1, 2), temp="foge", fuga=3.4, medo=3.0, voa=False,
                        diel="dia", ouro=(0, 0), drops=[("carne", 1, 0.3)]),
        "passaro": dict(hp=4, xp=4, Lb=1, niv=(1, 1), temp="foge", fuga=4.2, medo=3.5, voa=True,
                        diel="dia", ouro=(0, 0), drops=[("pena", 2, 0.8)]),
        # raposa e corvo são novos no GDD sem atributos: HIPÓTESE (pequenos, fogem)
        "raposa": dict(hp=15, xp=10, Lb=3, niv=(3, 5), temp="foge", fuga=4.2, medo=4.0, voa=False,
                       diel="crep", ouro=(0, 0), drops=[("pele_raposa", 1, 0.7)]),
        "corvo": dict(hp=8, xp=6, Lb=2, niv=(2, 2), temp="foge", fuga=4.2, medo=3.5, voa=True,
                      diel="dia", ouro=(0, 0), drops=[("pena", 2, 0.8)]),
        "veado": dict(hp=30, xp=15, Lb=3, niv=(3, 6), temp="foge", fuga=4.0, medo=4.5, voa=False,
                      diel="dia", ouro=(1, 4), drops=[("couro", 1, 0.8), ("carne", 2, 0.8)]),
        "cobra": dict(hp=20, xp=20, Lb=4, niv=(4, 7), temp="revida", dano=6, alc=1.0, cd=1.3,
                      prep=0.5, pers=2.0, ouro=(1, 3), drops=[("couro", 1, 0.4)]),
        "javali": dict(hp=45, xp=35, Lb=5, niv=(5, 10), temp="revida", dano=9, alc=1.1, cd=1.5,
                       prep=0.8, pers=2.9, ouro=(5, 12),
                       drops=[("couro", 1, 0.8), ("carne", 2, 0.9), ("presa_javali", 1, 0.3),
                              ("cristal", 1, 0.10)]),
        "lobo": dict(hp=30, xp=40, Lb=5, niv=(5, 12), temp="agressivo", dano=7, alc=1.1, cd=1.4,
                     prep=0.45, pers=2.6, aggro=5.5, ouro=(3, 8),
                     drops=[("pele_lobo", 1, 0.7), ("carne", 1, 0.5), ("cristal", 1, 0.15),
                            ("pocao", 1, 0.10)]),
        "lobo_jovem": dict(hp=30, xp=40, Lb=5, niv=(2, 3), temp="agressivo", dano=7, alc=1.1, cd=1.4,
                           prep=0.45, pers=2.6, aggro=5.5, ouro=(2, 5),
                           drops=[("pele_lobo", 1, 0.7), ("carne", 1, 0.5), ("cristal", 1, 0.15)]),
        "urso": dict(hp=120, xp=80, Lb=11, niv=(11, 15), temp="agressivo", dano=16, alc=1.4, cd=2.0,
                     prep=1.0, pers=2.4, aggro=4.5, ouro=(15, 30),
                     drops=[("pele_urso", 1, 1.0), ("carne", 3, 1.0), ("cristal", 2, 0.5)]),
    },
    "alfa_hp": 1.30,                    # bestiario §3.1 (matilha)
    "marcado": dict(hp=1.5, dano=1.2, xp=2.0, pausa=0.6, chance_z4=0.12),  # bestiario §4
    "tolerancia_alcance": 1.15,         # bestiario §4
    # Zonas: faixa de nível (bestiario §3.5), pesos (spawn_tables.gd + bestiario §3.5 + economia §3.4)
    "zonas": {
        2: dict(nome="Orla", niv=(1, 4), pesos={"coelho": 25, "esquilo": 25, "passaro": 20,
                "veado": 15, "raposa": 10, "lobo_jovem": 5}, bandos={"lobo_jovem": (1, 2)}),
        5: dict(nome="Campos", niv=(1, 5), pesos={"coelho": 35, "passaro": 25, "raposa": 20,
                "cobra": 20}, bandos={}),
        3: dict(nome="Floresta das Bruxas", niv=(4, 10), pesos={"lobo": 35, "cobra": 20, "javali": 20,
                "veado": 15, "coelho": 10}, bandos={"lobo": (2, 3)}),
        6: dict(nome="Colinas", niv=(3, 12), pesos={"javali": 50, "corvo": 35, "urso": 15},
                bandos={"javali": (1, 2)}),
        4: dict(nome="Pinheiral das Cinzas", niv=(10, 15), pesos={"lobo": 30, "javali": 30, "veado": 15,
                "urso": 15, "esquilo": 10}, bandos={"lobo": (3, 5), "javali": (1, 2)}),
    },
    # Onde cada nível caça (economia §3.4): lista de (zona, peso)
    "zona_por_nivel": {1: [(5, 1), (2, 1)], 2: [(5, 1), (2, 1)], 3: [(2, 1), (5, 1)], 4: [(2, 1), (5, 1)],
                       5: [(3, 1)], 6: [(3, 3), (6, 1)], 7: [(3, 3), (6, 1)], 8: [(3, 2), (6, 1)],
                       9: [(3, 2), (6, 1)], 10: [(4, 1)], 11: [(4, 1)], 12: [(4, 1)], 13: [(4, 1)],
                       14: [(4, 1)], 15: [(4, 1)]},
    # HIPÓTESE central do modelo: tempo médio entre um abate e o próximo encontro (andar,
    # procurar, inventário, olhar o mapa). Jogador típico, não o "farmador ótimo" (×0,6).
    # 7 mobs por chunk 32×32 (spawn_tables.gd) põem o próximo alvo a ~10–15 m; o resto é ritmo.
    "busca_s": {2: 12.0, 5: 12.0, 3: 16.0, 6: 16.0, 4: 20.0},
    "fator_ritmo": 1.0,                 # multiplica busca_s (sensibilidade em §B)
    "saque_s": 2.0,                     # HIPÓTESE: pegar o loot (D3)
    "pocao_no_descanso": 0.5,           # HIPÓTESE: metade dos jogadores bebe poção em vez de descansar
    "engaja_presa": 0.7,                # HIPÓTESE: fração das presas vistas que o jogador caça
    "perseguir_max_s": 5.0,             # HIPÓTESE: desiste de presa acordada depois disso
    "fracao_dormindo": {"dia": 0.40, "crep": 0.80},  # bestiario §3.2 (noite 0,55–0,95; crepuscular)
    "medo_dormindo": 0.40, "golpe_furtivo": 0.50,     # bestiario §3.2
    "descanso_hp": 0.70,                # HIPÓTESE: descansa até 70% da vida antes de puxar
    "pocao_abaixo": 0.30, "pocao_vida": 50, "pocao_cd": 1.0,  # items.gd POTIONS
    "pocoes_iniciais": 3,               # items.gd STARTING_POTIONS (+2 da Marta, D26)
    "precisao": {"corpo": 0.95, "projetil": 0.88},  # HIPÓTESE (mira livre D7)

    # ---------------- Esquiva (Rolamento) ----------------
    "latencia_ida": 0.100,              # pedido do dono (100 ms)
    "tick_servidor": 1 / 60,            # Godot padrão 60 Hz
    "reacao_media": 0.24, "reacao_dp": 0.05,  # HIPÓTESE: reação a aviso visual+sonoro
    "trava_max": 0.15,                  # habilidades §3.1 regra 5 (trecho não cancelável)
    "fracao_travado": 0.35,             # HIPÓTESE: chance de o aviso chegar durante uma trava
    "atencao": 0.85,                    # HIPÓTESE: chance de ver o aviso no meio da luta
    "compensa_lag": False,              # se o servidor julga a esquiva pelo carimbo do cliente
    "kite_base": 0.75,                  # HIPÓTESE: quanto o atirador consegue recuar (1 alvo)
    "passo_atras_corpo": 0.25,          # HIPÓTESE: corpo a corpo sai do alcance sem rolar

    # ---------------- Clima (cenario §4.4 pesos; habilidades §3.8 efeitos) ----------------
    "clima_pesos": {
        2: {"limpo": .45, "nublado": .25, "garoa": .15, "chuva": .05, "vento": .10},
        5: {"limpo": .45, "nublado": .20, "garoa": .20, "chuva": .10, "vento": .05},
        3: {"limpo": .30, "nublado": .25, "garoa": .15, "neblina": .25, "chuva": .05},
        6: {"limpo": .25, "nublado": .25, "neblina": .10, "chuva": .05, "vento": .35},
        4: {"nublado": .30, "neblina": .20, "cinza": .50},
    },
    "clima_efeitos": {  # habilidades §3.8
        "limpo": {}, "nublado": {},
        "neblina": {"alcance_proj": 0.9, "percepcao": 0.75},
        "garoa": {"stamina_regen": 0.9, "brasa": 0.75},
        "chuva": {"percepcao": 0.8},
        "vento": {"vel_proj": 0.9, "calm_delay_add": 0.5},
        "cinza": {"percepcao": 0.85, "mana_calma": 0.85, "circuito": 1.1},
    },

    # ---------------- Economia (economia.md) ----------------
    "k_ouro_abate": 0.65,               # economia §4.1
    "V": {"carne": 3, "couro": 6, "pele_lobo": 6, "pele_urso": 16, "pele_raposa": 5,
          "presa_javali": 5, "pena": 2, "cristal": 12, "madeira": 2, "erva": 4, "fruta": 2,
          "maca": 2, "peixe": 3, "raiz": 4, "flor_lua": 6, "resina": 8},  # itens §3.8
    "s_venda": 0.25, "s_sat": 0.10, "cota_dia": 40,  # economia §3.6/§4.2 (V18)
    "fracao_vendida": 0.6,              # economia §4.7 (~60% vendido; resto ofício/pet)
    "preco_pocao": 15,                  # economia §3.3
    "conserto_ponto": 0.2,              # D16
    "tier_medio": {"A": 1.0, "B": 1.0, "C": 1.5},  # economia §4.3
    "desgaste_morte": 0.1, "dur_max_total": 500,    # items.gd (200+150+150)
    "loja_finita": {"A": 40, "B": 60, "C": 60},     # economia §4.7 (arma A; corpo+cabeça B; capa+capuz C)
    "taxas_oficio_h": {"A": 0, "B": 20, "C": 40},   # economia §4.7 (orçamento, sem preço definido)
    "comida_pet_h": {"A": 0, "B": 15, "C": 15},     # economia §4.7 (orçamento, sem item à venda)
    "caixas_bau_h": {"A": 0, "B": 0, "C": 20},      # economia §4.7
    "tributo_h": 0,                     # economia §4.6: povos só depois do 15
    "ilsa_ponto": 5, "ilsa_trata_em": 50,  # D22; HIPÓTESE: trata quando fica Exposto
    "exp_morte": 10, "exp_decai_h": 60,  # D22
    "C_evo": 500,                       # economia §4.8
    "R_alvo": (0.25, 0.45), "B15_alvo": (1100, 1900),  # economia §4.7
    "q_sem_graca": 0.5,                 # economia §4.4

    # ---------------- Coleta (oficios §3.2/§4.2; D23) ----------------
    "coleta_s": 2.0, "cargas_ponto": 3, "coleta_desloc_s": 10.0,  # HIPÓTESE: andar entre pontos
    "coleta_mix": {"madeira": 0.35, "erva": 0.30, "fruta": 0.20, "maca": 0.15},

    # ---------------- Pets (pets.gd, pets.md §4, D25) ----------------
    "pet": dict(especie="lobo", dano=5, dano_pl=1, cd=1.2, hp0=40, hp_pl=0.10, xp_frac=0.5,
                xp_next=60, nivel_doma=6, fome_h=200, alvo_pet=0.30),
}

# ======================================================================================
# AJUSTES propostos (aplicados por cima de P; desligados com --antes)
# Cada um: (caminho, valor novo, "arquivo §", motivo). Preenchido depois da 1ª rodada.
# ======================================================================================
AJUSTES = [
    ("k_vida_hostil", 1.5, "bestiario-e-ecologia.md §4, §7",
     "lutas sem tensão: TTK de 1–2 s, dano por luta 3–7% da vida, 0 mortes em 10 h"),
    ("k_dano_hostil", 1.5, "bestiario-e-ecologia.md §4, §7",
     "idem; 2,0 já cria um penhasco no Pinheiral para o com Graça (3,6 mortes na faixa C)"),
    ("k_xp_abate", 0.075, "bestiario-e-ecologia.md §4, §7",
     "com ~200 abates/h de caça (jogador típico) o 15 chegava em ~7,5 h; 0,075 põe o total em ~10,4 h"),
    ("coef_nivel.xp", 0.08, "bestiario-e-ecologia.md §4, §7",
     "a XP por abate crescia 1,6× de B para C e encurtava a faixa C"),
    ("piso_xp_abate", 1, "bestiario-e-ecologia.md §4", "com k baixo, coelho, pássaro e esquilo davam 0 de XP"),
    ("k_ouro_abate", 0.16, "economia.md §4.1, §7",
     "moedas eram ~60% de F; R 0,75–0,85 em todas as faixas e B_15 ≈ 4 800"),
    ("especies.javali.ouro", [3, 8], "economia.md §4.1 (GOLD_DROP)",
     "o javali (5–12) era a maior fonte da faixa B (Colinas 50%), que tem poucos sumidouros"),
    ("g_historia", 4, "missoes.md §4, §7", "ouro de missão única (≈ 1 050 até o 15) passava 2,6× o orçamento de economia §3.7"),
    ("g_secundaria", 3, "missoes.md §4, §7", "idem"),
    ("s_sat", 0.05, "economia.md §3.6, §4.2, §7",
     "coleta pura acima da cota (0,10) rendia ~190/h, mais que o ouro líquido de caçar"),
    ("loja_finita", {"A": 40, "B": 120, "C": 0}, "economia.md §4.7 (modelo)",
     "Capuz e Capa de clima são comprados na faixa B (vento 35% nas Colinas, neblina na Floresta)"),
    ("comida_pet_h", {"A": 0, "B": 0, "C": 0}, "economia.md §3.3, §3.7, §4.7",
     "não há comida à venda (V18: Otávio vende poções, ferramentas e tier 1); o sumidouro era fantasma"),
    ("classes.guerreiro.atk", 12, "classes.md §4 F9 (nova)", "TTK 34% abaixo da média das evoluções no 15 (forte demais)"),
    ("classes.guerreiro.atk_pl", 1.5, "classes.md §4 F9 (nova)", "idem"),
    ("classes.arqueiro.atk_pl", 1.25, "classes.md §4 F9 (nova)", "TTK +13–17% depois dos outros ajustes"),
    ("classes.curador.atk", 16, "classes.md §4 F9 (nova)", "TTK 60% acima da média no 15 (fraco demais para jogar sozinho)"),
    ("classes.curador.atk_pl", 1.5, "classes.md §4 F9 (nova)", "idem"),
    ("espirito_lobo.mult", 0.35, "habilidades-e-efeitos.md §3.7", "TTK do Invocador 30% abaixo da média (forte demais)"),
    ("classes.vagante_g.cd", 0.75, "classes.md §4 F9 (nova)",
     "Vagante com Graça 18–28% mais lento que o sem Graça nas mesmas zonas"),
    ("compensa_lag", True, "habilidades-e-efeitos.md §3.1 regra 5",
     "com 100 ms de ida e sem compensação, o Rolamento contra o lobo (0,45 s) sai a tempo em ~31% das vezes"),
]


def aplicar_ajustes(p, ajustes):
    p = copy.deepcopy(p)
    for caminho, valor, _onde, _motivo in ajustes:
        alvo = p
        partes = caminho.split(".")
        for k in partes[:-1]:
            alvo = alvo[int(k) if isinstance(alvo, dict) and k.isdigit() and int(k) in alvo else k]
        ult = partes[-1]
        if isinstance(alvo, dict) and ult.isdigit() and int(ult) in alvo:
            ult = int(ult)
        alvo[ult] = valor
    return p


def rnd(x):
    """round meio para longe do zero (roundi do GDScript)."""
    return int(math.floor(x + 0.5)) if x >= 0 else -int(math.floor(-x + 0.5))


# ======================================================================================
# §A COMBATE
# ======================================================================================
def nivel_mob(rng, zona, esp, p):
    zmin, zmax = p["zonas"][zona]["niv"]
    smin, smax = p["especies"][esp]["niv"]
    lo, hi = max(zmin, smin), min(zmax, smax)
    if lo > hi:  # espécie fora da faixa da zona: fica na ponta mais próxima
        lo = hi = smax if smax < zmin else smin
    # peso 2× nos dois terços de baixo (bestiario §4)
    niveis = list(range(lo, hi + 1))
    corte = lo + (hi - lo) * 2 / 3
    pesos = [2 if n <= corte else 1 for n in niveis]
    return rng.choices(niveis, pesos)[0]


def stats_mob(esp, L, p, marcado=False, alfa=False):
    e = p["especies"][esp]
    c = p["coef_nivel"]
    d = L - e["Lb"]
    hp = e["hp"] * (1 + c["hp"] * d)
    xp = e["xp"] * (1 + c["xp"] * d)
    dano = e.get("dano", 0) * (1 + c["dmg"] * d)
    if marcado:
        hp *= p["marcado"]["hp"]; dano *= p["marcado"]["dano"]; xp *= p["marcado"]["xp"]
    if alfa:
        hp *= p["alfa_hp"]
    if e["temp"] != "foge":
        hp *= p["k_vida_hostil"]; dano *= p["k_dano_hostil"]
    xp_final = max(p["piso_xp_abate"], rnd(xp * p["k_xp_abate"]))
    return dict(esp=esp, L=L, hp=max(1.0, hp), hpmax=max(1.0, hp), dano=dano, xp=xp_final,
                marcado=marcado, alfa=alfa)


class Jogador:
    def __init__(self, cls, L, p, faixa, clima, pet=None, circuito=None):
        d = p["classes"][cls]
        self.p, self.cls, self.d, self.L = p, cls, d, L
        self.graca = d["graca"]
        cad, atk_arma = p["armas"][d["arma"]]
        self.cad = cad
        bon_atk, defesa = p["equip"][faixa]
        if faixa == "B" and L < p["equip_nivel_compra"]:
            defesa = 0
        self.A = d["atk"] + d["atk_pl"] * (L - 1) + atk_arma + bon_atk
        self.defesa = defesa
        self.hpmax = d["hp"] + d["hp_pl"] * (L - 1)
        self.resmax = d["res"] + d["res_pl"] * (L - 1)
        self.hp, self.res = self.hpmax, self.resmax
        self.cd_base = d["cd"] * cad
        self.alcance = d["alcance"]
        self.projetil = self.alcance > 3
        ef = p["clima_efeitos"][clima]
        self.ef = ef
        if self.projetil:
            self.alcance *= ef.get("alcance_proj", 1.0)
            self.vproj = p["vel_projetil"].get(d["arma"], 12.0) * ef.get("vel_proj", 1.0)
        self.vel = d["vel"]
        self.ranks = self.distribuir_pontos(L)
        self.circuito = circuito if circuito is not None else (
            (not self.graca) and L >= p["circuito_desde_nivel"])
        self.pet = pet
        self.carga = 0.0
        self.pocoes = 0
        self.reset_luta()

    def distribuir_pontos(self, L):
        # 1 ponto por nível (skills.gd); prioridade: dano, rolamento, recurso/cura
        if self.graca:
            ordem = [("centelha", 1), ("rolamento", 3), ("alento", 4), ("folego", 6)]
        else:
            ordem = [("golpe_firme", 1), ("rolamento", 3), ("folego", 6)]
        ranks = {k: 0 for k, _ in ordem}
        pts = L
        while pts > 0:
            mudou = False
            for k, lib in ordem:
                if pts > 0 and L >= lib and ranks[k] < 5:
                    ranks[k] += 1; pts -= 1; mudou = True
            if not mudou:
                break
        return ranks

    def reset_luta(self):
        self.t_ataque = 0.0
        self.elo = 0
        self.t_ult_gasto = -99.0
        self.t_ult_mana = -99.0
        self.cds = {}
        self.exausto = 0.0
        self.deseq_ate = -1.0
        self.impeto = 0
        self.trava = 0.0
        self.invuln = 0.0
        self.t_ult_acerto = -99.0
        self.espirito_t = 0.0


def p_reacao(margem, p):
    """Chance de reagir dentro de `margem` s (reação ~ Normal(média, dp))."""
    if margem <= 0:
        return 0.0
    z = (margem - p["reacao_media"]) / p["reacao_dp"]
    return 0.5 * (1 + math.erf(z / math.sqrt(2)))


def chance_esquiva(prep, p, travado_extra=True):
    """Chance de o Rolamento sair a tempo contra um preparo de `prep` s."""
    lat = p["latencia_ida"]
    base = prep - lat - p["tick_servidor"] - (0 if p["compensa_lag"] else lat)
    livre = p_reacao(base, p)
    if not travado_extra:
        return livre
    # parte do tempo o aviso chega numa trava (até 0,15 s), média metade
    travado = p_reacao(base - p["trava_max"] / 2, p)
    f = p["fracao_travado"]
    return (1 - f) * livre + f * travado


def simular_luta(rng, j, grupo, p, stats):
    """Luta de um jogador contra um grupo hostil. Retorna (mortos, morreu, tempo)."""
    j.reset_luta()
    e0 = grupo[0]["esp"]
    esp = p["especies"][e0]
    ag = esp["temp"] == "agressivo"
    perc = j.ef.get("percepcao", 1.0)
    inim = []
    for m in grupo:
        e = p["especies"][m["esp"]]
        if j.projetil:
            d0 = min(j.alcance, 7.0) if not ag else max(min(j.alcance, 7.0), e.get("aggro", 5) * perc)
        else:
            d0 = e.get("aggro", 5) * perc if ag else j.alcance  # corpo a corpo chega até o que revida
        m.update(d=d0 + rng.uniform(0, 1.0), estado="vem" if ag else "parado", timer=0.0,
                 esquivado=False, ataques=0)
        inim.append(m)
    t = 0.0
    pendentes = []  # (t_dano, alvo, dano)
    mortos = 0
    n0 = len(inim)
    kite = j.projetil and rng.random() < p["kite_base"] / (n0 ** 0.7)
    pet = j.pet
    pet_hp = pet["hp"] if pet else 0
    pet_t = 0.0
    while True:
        vivos = [m for m in inim if m["hp"] > 0]
        if not vivos:
            break
        # moral da matilha (bestiario §4)
        if n0 >= 2 and len(vivos) / n0 < 0.5 and not any(m["alfa"] for m in vivos):
            break
        if t > 120:
            break
        t += DT
        # ---- regeneração
        j.hp = min(j.hpmax, j.hp + p["hp_regen"] * DT)
        if j.graca:
            calma = (t - j.t_ult_mana) >= p["calm_delay"] + j.ef.get("calm_delay_add", 0)
            r = p["mana_calma"] * j.ef.get("mana_calma", 1.0) if calma else p["mana_regen"]
            j.res = min(j.resmax, j.res + r * DT)
        elif t - j.t_ult_gasto >= p["stamina_delay"]:
            j.res = min(j.resmax, j.res + p["stamina_regen"] * j.ef.get("stamina_regen", 1.0) * DT)
        for k in list(j.cds):
            j.cds[k] -= DT
        j.t_ataque -= DT
        j.trava = max(0.0, j.trava - DT)
        j.invuln = max(0.0, j.invuln - DT)
        j.exausto = max(0.0, j.exausto - DT)
        # ---- dano pendente (projéteis, fecho)
        for pend in [x for x in pendentes if x[0] <= t]:
            pendentes.remove(pend)
            alvo = pend[1]
            if alvo["hp"] > 0:
                alvo["hp"] -= pend[2]
                stats["golpes_dados"] += 1
                if alvo["hp"] <= 0:
                    mortos += 1
                    j.carga = min(100, j.carga + p["carga_por_abate"]) if not j.graca else 0
        # ---- poção
        if j.hp < p["pocao_abaixo"] * j.hpmax and j.cds.get("pocao", 0) <= 0 and j.pocoes > 0:
            j.hp = min(j.hpmax, j.hp + p["pocao_vida"]); j.pocoes -= 1
            j.cds["pocao"] = p["pocao_cd"]; stats["pocoes"] += 1
        # ---- inimigos
        vivos = [m for m in inim if m["hp"] > 0]
        if not vivos:
            break
        alvo_j = min(vivos, key=lambda m: m["d"])
        if kite and alvo_j["d"] < 2.0 and rng.random() < 0.85:
            recuo = j.vel * 0.8 * DT
            for m in vivos:
                m["d"] += recuo
        for m in vivos:
            e = p["especies"][m["esp"]]
            if m["estado"] == "parado":
                continue
            if m["estado"] == "vem":
                if m["d"] > e["alc"]:
                    m["d"] = max(e["alc"] * 0.9, m["d"] - e["pers"] * DT)
                else:
                    m["estado"], m["timer"] = "prep", e["prep"]
                    m["esquivado"] = False
                    # reação do jogador ao início do preparo
                    if rng.random() < p["atencao"]:
                        rol = p["rolamento"]
                        rk = j.ranks.get("rolamento", 0)
                        custo_rol = 0 if j.exausto > 0 else rol["custo"]
                        pode_rolar = rk > 0 and j.cds.get("rolamento", 0) <= 0 and j.res >= custo_rol
                        quer_rolar = (j.hp < 0.8 * j.hpmax) or e["prep"] >= 0.8 or n0 >= 3
                        if j.projetil and kite and rng.random() < p_reacao(
                                e["prep"] - p["latencia_ida"] * 2 - p["tick_servidor"], p):
                            m["esquivado"] = True
                        elif pode_rolar and quer_rolar and rng.random() < chance_esquiva(e["prep"], p):
                            m["esquivado"] = True
                            j.res -= custo_rol
                            if not j.graca:
                                j.t_ult_gasto = t
                            else:
                                j.t_ult_mana = t
                            j.cds["rolamento"] = rol["cd"] - rol["cd_r"] * (rk - 1)
                            j.trava = rol["ativo"] + rol["recover"]
                            stats["rolamentos"] += 1
                            if not j.projetil:  # rolou para longe: precisa voltar
                                for mm in vivos:
                                    mm["d"] += rol["dist"] * 0.6
                        elif (not j.projetil) and rng.random() < p["passo_atras_corpo"] * p_reacao(
                                e["prep"] - 2 * p["latencia_ida"], p):
                            m["esquivado"] = True
                            j.trava = 0.2
            elif m["estado"] == "prep":
                m["timer"] -= DT
                if m["timer"] <= 0:
                    acerta = (not m["esquivado"]) and m["d"] <= e["alc"] * p["tolerancia_alcance"]
                    if acerta:
                        bruto = m["dano"] * rng.uniform(1 - p["variacao_dano"], 1 + p["variacao_dano"])
                        if pet and pet_hp > 0 and rng.random() < p["pet"]["alvo_pet"]:
                            pet_hp -= bruto
                            stats["dano_no_pet"] += bruto
                        else:
                            dano = max(1.0, bruto - j.defesa * p["defesa_fator"])
                            j.hp -= dano
                            stats["dano_tomado"] += dano
                            stats["golpes_recebidos"] += 1
                    else:
                        stats["ataques_evitados"] += 1
                    m["estado"] = "cd"
                    m["timer"] = e["cd"] + (p["marcado"]["pausa"] if m["marcado"] else 0)
            elif m["estado"] == "cd":
                m["timer"] -= DT
                if m["timer"] <= 0:
                    m["estado"] = "vem"
            if j.hp <= 0:
                return mortos, True, t
        # ---- pet
        if pet and pet_hp > 0:
            pet_t -= DT
            if pet_t <= 0:
                alvo = min(vivos, key=lambda m: m["hp"])
                dano = pet["dano"]
                alvo["hp"] -= dano
                stats["dano_pet"] += dano
                pet_t = pet["cd"]
                if alvo["hp"] <= 0:
                    mortos += 1
        # ---- espírito lobo (Invocador): 15 s ativos a cada 20 s, prioriza a Presa (+35%)
        if j.cls == "invocador":
            el = p["espirito_lobo"]
            if (t % el["cd"]) < el["dur"]:
                j.espirito_t -= DT
                if j.espirito_t <= 0:
                    alvo = min(vivos, key=lambda m: m["d"])
                    alvo["hp"] -= j.A * el["mult"] * (1 + p["presa_bonus_espirito"])
                    j.espirito_t = el["mordida"]
                    if alvo["hp"] <= 0:
                        mortos += 1
        # ---- jogador ataca
        if j.trava > 0:
            continue
        vivos = [m for m in inim if m["hp"] > 0]
        if not vivos:
            continue
        alvo = min(vivos, key=lambda m: (m["d"] > j.alcance, m["hp"]))
        if alvo["d"] > j.alcance:
            # corpo a corpo anda até o alvo; atirador avança um pouco
            passo = j.vel * DT
            alvo["d"] -= passo
            if alvo["estado"] == "parado":
                pass
            continue
        if alvo["estado"] == "parado":
            alvo["estado"] = "vem"  # revida
        # cura (Graça): Alento abaixo de 50%
        if j.graca and j.ranks.get("alento", 0) and j.hp < 0.5 * j.hpmax and j.cds.get("alento", 0) <= 0:
            al = p["alento"]; rk = j.ranks["alento"]
            if j.res >= al["custo"]:
                j.res -= al["custo"]; j.t_ult_mana = t
                j.hp = min(j.hpmax, j.hp + al["amount"] + al["amount_r"] * (rk - 1))
                j.cds["alento"] = al["cd"] - al["cd_r"] * (rk - 1)
                j.trava = al["windup"]
                continue
        # Fôlego
        fo = p["folego"]
        if j.ranks.get("folego", 0) and j.res < 0.3 * j.resmax and j.cds.get("folego", 0) <= 0:
            rk = j.ranks["folego"]
            j.res = min(j.resmax, j.res + fo["amount"] + fo["amount_r"] * (rk - 1))
            j.cds["folego"] = fo["cd"] - fo["cd_r"] * (rk - 1)
        if j.t_ataque > 0:
            continue
        brecha = 1 + p["brecha"] if t <= j.deseq_ate else 1.0
        if j.cls == "guerreiro":  # Ímpeto (classes F4)
            if t - j.t_ult_acerto > 2.5:
                j.impeto = 0
            brecha *= 1 + p["impeto_bonus"] * j.impeto
            j.impeto = min(p["impeto_max"], j.impeto + 1)
            j.t_ult_acerto = t
        elif j.cls == "arqueiro" and rng.random() < p["pe_firme_frac"]:  # Pé firme (F5)
            brecha *= 1 + p["pe_firme"]
        var = rng.uniform(1 - p["variacao_dano"], 1 + p["variacao_dano"])
        acerto = rng.random() < (p["precisao"]["projetil"] if j.projetil else p["precisao"]["corpo"])
        atraso = (p["cast_windup"] + alvo["d"] / j.vproj) if j.projetil else 0.0
        reserva = p["rolamento"]["custo"] if j.ranks.get("rolamento", 0) else 0
        # circuito (sem Graça)
        lam = p["circuito_lamina"]
        if j.circuito and j.carga >= lam["carga"] and j.cds.get("lamina", 0) <= 0:
            mult = lam["mult"] * (1 + p["transbordar"] if j.carga >= 100 else 1) * j.ef.get("circuito", 1.0)
            j.carga -= lam["carga"]
            j.cds["lamina"] = lam["cd"]
            stats["usos_circuito"] += 1
            j.deseq_ate = t + p["deseq_s"]
            if acerto:
                pendentes.append((t + 0.1, alvo, j.A * mult * brecha * var))
            j.t_ataque = j.cd_base
            continue
        bf = p["bola_de_fogo"]
        if j.cls == "mago" and j.cds.get("bola", 0) <= 0 and j.res >= bf["custo"]:
            j.res -= bf["custo"]; j.t_ult_mana = t
            j.cds["bola"] = bf["cd"]
            mult = bf["mult"] + bf["brasa"] * j.ef.get("brasa", 1.0)
            if acerto:
                pendentes.append((t + atraso, alvo, j.A * mult * brecha * var))
            j.t_ataque = j.cd_base
            continue
        sk = "centelha" if j.graca else "golpe_firme"
        rk = j.ranks.get(sk, 0)
        s = p[sk]
        if rk and j.cds.get(sk, 0) <= 0 and j.res >= s["custo"] + reserva:
            j.res -= s["custo"]
            if j.graca:
                j.t_ult_mana = t
            else:
                j.t_ult_gasto = t
            j.cds[sk] = s["cd"] - s["cd_r"] * (rk - 1)
            mult = s["mult"] + s["mult_r"] * (rk - 1)
            if acerto:
                pendentes.append((t + (atraso if j.projetil else 0.12), alvo, j.A * mult * brecha * var))
            if not j.projetil:
                j.deseq_ate = t + p["deseq_s"]
                j.elo = 0
            j.t_ataque = j.cd_base
            continue
        # básico
        custo = j.d["custo"]
        if j.graca and j.res < 0.2 * j.resmax:
            custo = custo / 2
        if j.res < custo:
            if (not j.graca) and j.exausto <= 0 and j.res < 1:
                j.exausto = p["exausto_s"]
                custo = 0  # próximo básico sai sem custo
            else:
                continue
        j.res -= custo
        if j.graca:
            j.t_ult_mana = t
        else:
            j.t_ult_gasto = t
        arma = 0.6 + 0.4 * j.cad
        if j.projetil:
            mult = 1.0
            j.t_ataque = j.cd_base
            if acerto:
                pendentes.append((t + atraso, alvo, j.A * arma * mult * brecha * var))
        else:
            fecho = j.elo == 2
            mult = p["fecho_mult"] if fecho else 1.0
            j.t_ataque = j.cd_base * (p["fecho_recarga"] if fecho else 1.0)
            if acerto:
                pendentes.append((t + (p["fecho_windup"] if fecho else 0.0), alvo,
                                  j.A * arma * mult * brecha * var))
            if fecho:
                j.deseq_ate = t + p["fecho_windup"] + p["deseq_s"]
            j.elo = (j.elo + 1) % 3
    return mortos, False, t


def caca_presa(rng, j, m, p, stats):
    """Presa que foge (bestiario §3.2). Retorna (morta, tempo)."""
    e = p["especies"][m["esp"]]
    dorme = rng.random() < p["fracao_dormindo"][e["diel"]]
    medo = e["medo"] * (p["medo_dormindo"] if dorme else 1.0)
    arma = 0.6 + 0.4 * j.cad
    dano = j.A * arma * (1 + p["golpe_furtivo"] if dorme else 1.0)
    t = 0.0
    prec = p["precisao"]["projetil"] if j.projetil else p["precisao"]["corpo"]
    if j.projetil:
        if j.alcance < medo:
            gap = medo - j.alcance
            v = j.vel - e["fuga"]
            if e["voa"] or v <= 0.05 or gap / v > p["perseguir_max_s"]:
                return False, p["perseguir_max_s"]
            t += gap / v
        d = min(j.alcance, medo) * 0.95
        hp = m["hp"]
        tiros = 0
        while hp > 0 and tiros < 4:
            t += p["cast_windup"] + d / j.vproj
            tiros += 1
            if rng.random() < (prec if tiros == 1 else prec * 0.8):
                hp -= dano * rng.uniform(0.92, 1.08)
                stats["golpes_dados"] += 1
                dano = j.A * arma
            d += e["fuga"] * j.cd_base - j.vel * 0.8 * j.cd_base
            if d > j.alcance:
                return False, t + 1.0
            t += max(0, j.cd_base - p["cast_windup"])
        return hp <= 0, t
    # corpo a corpo
    if j.alcance < medo:
        gap = medo - j.alcance
        v = j.vel - e["fuga"]
        if e["voa"] or v <= 0.05 or gap / v > p["perseguir_max_s"]:
            return False, p["perseguir_max_s"]
        t += gap / v
    hp = m["hp"]
    golpes = 0
    while hp > 0:
        golpes += 1
        if rng.random() < prec:
            hp -= dano * rng.uniform(0.92, 1.08)
            stats["golpes_dados"] += 1
        dano = j.A * arma
        if hp <= 0:
            break
        # acordou e fugiu: corre atrás de novo
        v = j.vel - e["fuga"]
        if e["voa"] or v <= 0.05 or golpes >= 3:
            return False, t + 2.0
        t += min(p["perseguir_max_s"], 1.0 / v)
        if t > p["perseguir_max_s"] * 1.5:
            return False, t
    return True, t + j.cd_base


def sortear_clima(rng, zona, p):
    pesos = p["clima_pesos"][zona]
    return rng.choices(list(pesos), list(pesos.values()))[0]


def sessao(cls, L, zonas, p, faixa, n_eng=220, semente=0, clima_fixo=None, pet_nivel=None,
           circuito=None, so_hostis=False):
    """Simula n_eng encontros de caça. Retorna médias por hora e por abate."""
    rng = random.Random(SEMENTE * 1000 + semente)
    stats = dict(tempo=0.0, abates=0, xp=0, ouro=0.0, mortes=0, pocoes=0, golpes_dados=0,
                 golpes_recebidos=0, dano_tomado=0.0, usos_circuito=0, rolamentos=0,
                 ataques_evitados=0, dano_pet=0.0, dano_no_pet=0.0, tempo_luta=0.0,
                 tempo_descanso=0.0, mats={}, cristais_usados=0, pocoes_drop=0, lutas=0,
                 abates_hostis=0, tempo_hostil=0.0)
    pet = None
    if pet_nivel:
        pp = p["pet"]
        pet = dict(dano=pp["dano"] + pp["dano_pl"] * (pet_nivel - 1), cd=pp["cd"],
                   hp=round(pp["hp0"] * (1 + pp["hp_pl"] * (pet_nivel - 1))))
    hp_atual = None
    carga = 0.0
    pocoes = p["pocoes_iniciais"]
    for i in range(n_eng):
        zona = rng.choices([z for z, _ in zonas], [w for _, w in zonas])[0]
        clima = clima_fixo or sortear_clima(rng, zona, p)
        j = Jogador(cls, L, p, faixa, clima, pet=pet, circuito=circuito)
        j.carga = carga
        j.pocoes = max(pocoes, 2)  # repõe na vila (compra); contamos o consumo
        if hp_atual is not None:
            j.hp = hp_atual
        z = p["zonas"][zona]
        pesos = dict(z["pesos"])
        if so_hostis:
            pesos = {k: v for k, v in pesos.items() if p["especies"][k]["temp"] != "foge"}
        for k in pesos:
            if p["especies"][k]["temp"] == "foge":
                pesos[k] *= p["engaja_presa"]
        esp = rng.choices(list(pesos), list(pesos.values()))[0]
        e = p["especies"][esp]
        busca = p["busca_s"][zona] * p["fator_ritmo"]
        stats["tempo"] += busca
        # regen andando
        j.hp = min(j.hpmax, j.hp + p["hp_regen"] * busca)
        # descanso
        if j.hp < 0.5 * j.hpmax and rng.random() < p["pocao_no_descanso"]:
            j.hp = min(j.hpmax, j.hp + p["pocao_vida"]); stats["pocoes"] += 1
        if j.hp < p["descanso_hp"] * j.hpmax:
            falta = (p["descanso_hp"] * j.hpmax - j.hp) / p["hp_regen"]
            if j.graca and j.ranks.get("alento", 0):  # cura entre lutas com mana
                al = p["alento"]; rk = j.ranks["alento"]
                cura = al["amount"] + al["amount_r"] * (rk - 1)
                n = math.ceil((p["descanso_hp"] * j.hpmax - j.hp) / cura)
                falta = min(falta, n * max(al["cd"] - al["cd_r"] * (rk - 1), al["custo"] / p["mana_calma"]))
            stats["tempo"] += falta; stats["tempo_descanso"] += falta
            j.hp = p["descanso_hp"] * j.hpmax
        n = 1
        if esp in z["bandos"]:
            n = rng.randint(*z["bandos"][esp])
        L_m = nivel_mob(rng, zona, esp, p)
        grupo = []
        for k in range(n):
            marcado = esp == "lobo" and zona == 4 and rng.random() < p["marcado"]["chance_z4"]
            grupo.append(stats_mob(esp, L_m if k == 0 else nivel_mob(rng, zona, esp, p), p,
                                   marcado=marcado, alfa=(esp == "lobo" and n >= 2 and k == 0)))
        if e["temp"] == "foge":
            ok, t = caca_presa(rng, j, grupo[0], p, stats)
            mortos, morreu = (1 if ok else 0), False
        else:
            stats["lutas"] += 1
            mortos, morreu, t = simular_luta(rng, j, grupo, p, stats)
            stats["tempo_hostil"] += t
            stats["abates_hostis"] += mortos
        stats["tempo"] += t
        stats["tempo_luta"] += t
        pocoes = j.pocoes
        if morreu:
            stats["mortes"] += 1
            stats["tempo"] += p["volta_apos_morte_s"]
            hp_atual = None
            carga = j.carga
        else:
            hp_atual = j.hp
            carga = j.carga
        # recompensas dos mortos
        for m in sorted(grupo, key=lambda m: m["hp"])[:mortos]:
            stats["abates"] += 1
            stats["xp"] += m["xp"]
            ee = p["especies"][m["esp"]]
            lo, hi = ee["ouro"]
            if hi > 0:
                stats["ouro"] += rnd(rng.randint(lo, hi) * p["k_ouro_abate"])
            for item, q, ch in ee["drops"]:
                if rng.random() < ch:
                    if item == "pocao":
                        stats["pocoes_drop"] += q
                        pocoes += q
                    elif item == "cristal" and not j.graca and carga < 75:
                        carga = min(100, carga + p["carga_cristal"] * q)
                        stats["cristais_usados"] += q
                    else:
                        stats["mats"][item] = stats["mats"].get(item, 0) + q
            stats["tempo"] += p["saque_s"]
    h = stats["tempo"] / 3600
    stats["horas"] = h
    return stats


# ======================================================================================
# §B PROGRESSÃO
# ======================================================================================
def missoes_por_nivel(p):
    """{nível: (xp, ouro, minutos)} das missões únicas; contratos à parte."""
    out = {}

    def add(L, xp, ouro, minutos):
        a = out.get(L, (0, 0, 0))
        out[L] = (a[0] + xp, a[1] + ouro, a[2] + minutos)
    for _n, L, xp, ouro, minutos in p["missoes_d26"]:
        add(L, xp, ouro, minutos)
    for L in p["historia_niveis"]:
        add(L, rnd(p["f_historia"] * 100 * L / p["passos_por_missao"]),
            rnd(p["g_historia"] * L / p["passos_por_missao"]), p["min_historia"])
    for L in p["secundarias_niveis"]:
        add(L, rnd(p["f_secundaria"] * 100 * L), rnd(p["g_secundaria"] * L), p["min_secundaria"])
    return out


def faixa_de(L, p):
    for f, (a, b) in p["faixas"].items():
        if a <= L < b:
            return f
    return "C"


def tabela_niveis(cls, p, pet=False, n_eng=220):
    """Simula cada nível 1..14 para uma classe de partida."""
    res = {}
    for L in range(1, 15):
        faixa = faixa_de(L, p)
        pet_nivel = None
        if pet and L >= p["pet"]["nivel_doma"]:
            pet_nivel = 1 + (L - p["pet"]["nivel_doma"]) // 2  # aproximação; ver §H
        res[L] = sessao(cls, L, p["zona_por_nivel"][L], p, faixa, n_eng=n_eng, semente=L * 7 + (1 if pet else 0),
                        pet_nivel=pet_nivel)
    return res


def progressao(cls, p, tab):
    """Caminha do nível 1 ao 15 somando tempo de caça e de missões."""
    mis = missoes_por_nivel(p)
    cr = p["contratos_por_sessao"] / p["sessao_h"] / 3600  # contratos por segundo
    t = 0.0
    xp_sobra = 0.0
    por_faixa = {f: dict(horas=0.0, xp_abate=0.0, xp_missao=0.0, abates=0, ouro_abate=0.0,
                         ouro_missao=0.0, mortes=0, pocoes=0, pocoes_drop=0, golpes_dados=0,
                         golpes_recebidos=0, usos_circuito=0, mats={}, h_caca=0.0, h_missao=0.0,
                         contratos=0.0, cristais=0)
                 for f in p["faixas"]}
    for L in range(1, 15):
        f = faixa_de(L, p)
        pf = por_faixa[f]
        need = 100 * L
        xp_m, ouro_m, min_m = mis.get(L, (0, 0, 0))
        xp = xp_sobra + xp_m
        pf["xp_missao"] += xp_m; pf["ouro_missao"] += ouro_m
        t_m = min_m * 60
        # contratos rendem por hora total (inclusive o tempo de missão)
        s = tab[L]
        seg_por_abate = s["tempo"] / max(1, s["abates"])
        xp_por_abate = s["xp"] / max(1, s["abates"])
        xp_contr_s = cr * p["f_contrato"] * 100 * L
        t_contr_s = cr * p["min_contrato"] * 60  # overhead por segundo de jogo
        # tempo de jogo para fechar o nível: xp + t*(xp_contr + xp_abate/seg) >= need
        xp += xp_contr_s * t_m
        resto = need - xp
        t_caca = 0.0
        if resto > 0:
            taxa = xp_por_abate / seg_por_abate * (1 - t_contr_s) + xp_contr_s
            # a fração t_contr_s do tempo vai para os contratos
            t_caca = resto / max(1e-9, taxa)
            xp = need
        xp_sobra = xp - need
        abates = t_caca * (1 - t_contr_s) / seg_por_abate
        viagem = t_caca * p["min_viagem_vila_por_h"] / 60
        t_nivel = t_m + t_caca + viagem
        t += t_nivel
        pf["horas"] += t_nivel / 3600
        pf["h_caca"] += t_caca * (1 - t_contr_s) / 3600
        pf["h_missao"] += (t_m + t_caca * t_contr_s + viagem) / 3600
        pf["xp_abate"] += abates * xp_por_abate
        pf["contratos"] += cr * t_nivel
        pf["xp_missao"] += xp_contr_s * (t_m + t_caca)
        pf["ouro_missao"] += cr * t_nivel * p["g_contrato"] * L
        pf["abates"] += abates
        k = abates / max(1, s["abates"])
        for chave in ("ouro_abate", "mortes", "pocoes", "pocoes_drop", "golpes_dados",
                      "golpes_recebidos", "usos_circuito", "cristais"):
            src = {"ouro_abate": "ouro", "cristais": "cristais_usados"}.get(chave, chave)
            pf[chave] += s[src] * k
        for item, q in s["mats"].items():
            pf["mats"][item] = pf["mats"].get(item, 0) + q * k
    return por_faixa, t / 3600


# ======================================================================================
# §C ECONOMIA
# ======================================================================================
def venda_materiais(mats, horas, p):
    """Ouro de venda com cota diária (1 dia = 1 sessão de sessao_h)."""
    dias = max(1.0, horas / p["sessao_h"])
    total = 0.0
    for item, q in mats.items():
        q *= p["fracao_vendida"]
        V = p["V"].get(item, 3)
        dentro = min(q, p["cota_dia"] * dias)
        fora = q - dentro
        total += V * (p["s_venda"] * dentro + p["s_sat"] * fora)
    return total


def economia(por_faixa, graca, p):
    out = {}
    saldo = 0.0
    for f, pf in por_faixa.items():
        h = pf["horas"]
        F = {}
        F["Moedas de abate"] = pf["ouro_abate"]
        F["Venda de materiais"] = venda_materiais(pf["mats"], h, p)
        F["Missões (únicas + quadro)"] = pf["ouro_missao"]
        F["Caixas e baús"] = p["caixas_bau_h"][f] * h
        F["Tributo"] = p["tributo_h"] * h
        S = {}
        tier = p["tier_medio"][f]
        S["Conserto (golpes)"] = p["conserto_ponto"] * tier * (
            pf["golpes_dados"] + pf["golpes_recebidos"] * (2 if f != "A" else 0))
        S["Desgaste de morte"] = pf["mortes"] * p["dur_max_total"] * p["desgaste_morte"] * p["conserto_ponto"] * tier
        compradas = max(0.0, pf["pocoes"] - pf["pocoes_drop"] - (2 if f == "A" else 0))
        S["Poções compradas"] = compradas * p["preco_pocao"]
        S["Loja tier 1 (finita)"] = p["loja_finita"][f]
        S["Taxas de ofício (orçamento)"] = p["taxas_oficio_h"][f] * h
        S["Comida de pet (orçamento)"] = p["comida_pet_h"][f] * h
        if not graca:
            eps = (pf["mortes"] * p["exp_morte"] + pf["usos_circuito"] * p["exposicao_por_uso"]) - 10 * (f == "A")
            liq = max(0.0, eps - p["exp_decai_h"] * h)
            S["Ilsa"] = liq * p["ilsa_ponto"]
        else:
            S["Ilsa"] = 0.0
        Ft, St = sum(F.values()), sum(S.values())
        saldo += Ft - St
        out[f] = dict(F=F, S=S, Ft=Ft, St=St, R=1 - St / Ft if Ft > 0 else 0, h=h, saldo=saldo,
                      Fh=Ft / h if h else 0, Sh=St / h if h else 0)
    return out


def economia_sem_fantasmas(por_faixa, graca, p):
    p2 = copy.deepcopy(p)
    p2["taxas_oficio_h"] = {k: 0 for k in p2["taxas_oficio_h"]}
    p2["comida_pet_h"] = {k: 0 for k in p2["comida_pet_h"]}
    return economia(por_faixa, graca, p2)


# ======================================================================================
# §D CLASSES NO 15 (Pinheiral) e Vagantes por zona
# ======================================================================================
def ttk_classes(p, L=15, zona=4, n_eng=260):
    out = {}
    for cls in ("guerreiro", "arqueiro", "mago", "curador", "invocador"):
        s = sessao(cls, L, [(zona, 1)], p, "C", n_eng=n_eng, semente=900 + L, clima_fixo="nublado",
                   so_hostis=True, circuito=False)
        out[cls] = s
    return out


# ======================================================================================
# Relatório
# ======================================================================================
def fmt(x, d=1):
    if isinstance(x, str):
        return x
    s = f"{x:,.{d}f}".replace(",", "X").replace(".", ",").replace("X", " ")
    return s


def tabela(cab, linhas):
    o = ["| " + " | ".join(cab) + " |", "|" + "|".join(["---"] * len(cab)) + "|"]
    for l in linhas:
        o.append("| " + " | ".join(fmt(c) if not isinstance(c, str) else c for c in l) + " |")
    return "\n".join(o)


def rodar(p, titulo):
    L = []
    w = L.append
    w(f"# Simulação de balanceamento ({titulo})\n")
    w(f"Semente {SEMENTE}. Simulação de papel (modelo dos GDDs), não teste no jogo.\n")

    # ---------- §B progressão
    resultados = {}
    for cls, nome in (("vagante", "Sem Graça (Vagante, estamina)"), ("vagante_g", "Com Graça (Vagante, mana)")):
        tab = tabela_niveis(cls, p)
        pf, total = progressao(cls, p, tab)
        resultados[cls] = (tab, pf, total)
    w("## B. Progressão 1→15\n")
    lin = []
    for cls, nome in (("vagante", "Sem Graça"), ("vagante_g", "Com Graça")):
        tab, pf, total = resultados[cls]
        for f in ("A", "B", "C"):
            d = pf[f]
            lin.append([nome, f, d["horas"], p["alvo_horas_faixa"][f], d["h_caca"], d["h_missao"],
                        d["abates"], d["abates"] / max(1e-9, d["h_caca"]),
                        d["xp_abate"] / max(1, d["abates"]), d["xp_abate"], d["xp_missao"],
                        (d["xp_abate"] + d["xp_missao"]) / max(1e-9, d["horas"]), d["mortes"]])
        lin.append([nome, "**total**", total, p["meta_horas_15"], sum(pf[f]["h_caca"] for f in pf),
                    sum(pf[f]["h_missao"] for f in pf), sum(pf[f]["abates"] for f in pf), "", "",
                    sum(pf[f]["xp_abate"] for f in pf), sum(pf[f]["xp_missao"] for f in pf), "",
                    sum(pf[f]["mortes"] for f in pf)])
    w(tabela(["Nascimento", "Faixa", "Horas", "Alvo", "h caça", "h missão/vila", "Abates",
              "Abates/h caça", "XP/abate", "XP abates", "XP missões", "XP/h", "Mortes"], lin))
    w("")
    # sensibilidade ao ritmo (a hipótese que mais pesa)
    w("### Sensibilidade: horas até o 15 conforme o ritmo do jogador (busca_s × fator)\n")
    lin = []
    for fr in (0.6, 1.0, 1.5):
        p2 = copy.deepcopy(p); p2["fator_ritmo"] = fr
        hs = []
        for cls in ("vagante", "vagante_g"):
            tab = tabela_niveis(cls, p2, n_eng=120)
            pf2, tot = progressao(cls, p2, tab)
            hs.append((tot, sum(pf2[f]["abates"] for f in pf2) / max(1e-9, sum(pf2[f]["h_caca"] for f in pf2))))
        lin.append([f"×{fr}", hs[0][1], hs[0][0], hs[1][0]])
    w(tabela(["Ritmo", "Abates/h de caça (sem G)", "Horas sem G", "Horas com G"], lin))
    w("")
    # por nível
    w("### Por nível (caça): segundos por abate, XP/abate, TTK de luta hostil, mortes/h\n")
    lin = []
    for Lv in range(1, 15):
        row = [Lv]
        for cls in ("vagante", "vagante_g"):
            s = resultados[cls][0][Lv]
            row += [s["tempo"] / max(1, s["abates"]), s["xp"] / max(1, s["abates"]),
                    s["tempo_hostil"] / max(1, s["abates_hostis"]), s["mortes"] / s["horas"],
                    s["dano_tomado"] / max(1, s["lutas"])]
        lin.append(row)
    w(tabela(["Nív.", "s/abate sem G", "XP/abate", "TTK hostil", "mortes/h", "dano/luta",
              "s/abate com G", "XP/abate", "TTK hostil", "mortes/h", "dano/luta"], lin))
    w("")

    # ---------- §C economia
    w("## C. Economia de ouro por faixa\n")
    econ = {}
    for cls, nome in (("vagante", "Sem Graça"), ("vagante_g", "Com Graça")):
        tab, pf, total = resultados[cls]
        econ[cls] = economia(pf, cls == "vagante_g", p)
    # média da população (q sem Graça)
    q = p["q_sem_graca"]
    lin = []
    for f in ("A", "B", "C"):
        a, b = econ["vagante"][f], econ["vagante_g"][f]
        Ft = q * a["Ft"] + (1 - q) * b["Ft"]
        St = q * a["St"] + (1 - q) * b["St"]
        h = q * a["h"] + (1 - q) * b["h"]
        lin.append([f, h, Ft / h, St / h, fmt(1 - St / Ft, 2), fmt(a["R"], 2), fmt(b["R"], 2),
                    q * a["saldo"] + (1 - q) * b["saldo"]])
    w(tabela(["Faixa", "Horas", "F/h", "S/h", "R (pop.)", "R sem G", "R com G", "Saldo acumulado"], lin))
    w("")
    for cls, nome in (("vagante", "Sem Graça"), ("vagante_g", "Com Graça")):
        e = econ[cls]
        chaves_f = list(e["A"]["F"]); chaves_s = list(e["A"]["S"])
        lin = [[k] + [e[f]["F"][k] / e[f]["h"] for f in "ABC"] for k in chaves_f]
        lin.append(["**F/h**"] + [e[f]["Fh"] for f in "ABC"])
        lin += [[k] + [e[f]["S"][k] / e[f]["h"] for f in "ABC"] for k in chaves_s]
        lin.append(["**S/h**"] + [e[f]["Sh"] for f in "ABC"])
        lin.append(["**R**"] + [fmt(e[f]["R"], 2) for f in "ABC"])
        lin.append(["Saldo acumulado"] + [e[f]["saldo"] for f in "ABC"])
        w(f"### {nome}: ouro/h por fonte e sumidouro\n")
        w(tabela(["Item", "A", "B", "C"], lin))
        w("")
    b15 = q * econ["vagante"]["C"]["saldo"] + (1 - q) * econ["vagante_g"]["C"]["saldo"]
    w(f"**B_15 (população):** {fmt(b15, 0)} (alvo {p['B15_alvo'][0]}–{p['B15_alvo'][1]}); "
      f"sem Graça {fmt(econ['vagante']['C']['saldo'], 0)}, com Graça {fmt(econ['vagante_g']['C']['saldo'], 0)}. "
      f"Depois da evolução ({p['C_evo']}): {fmt(b15 - p['C_evo'], 0)}.\n")
    ef = {cls: economia_sem_fantasmas(resultados[cls][1], cls == "vagante_g", p) for cls in econ}
    w("Sem os sumidouros-orçamento que ainda não têm preço nem item (taxas de ofício, comida de pet): "
      + ", ".join(f"faixa {f}: R = {fmt(q * 0 + 1 - (q * ef['vagante'][f]['St'] + (1 - q) * ef['vagante_g'][f]['St']) / (q * ef['vagante'][f]['Ft'] + (1 - q) * ef['vagante_g'][f]['Ft']), 2)}" for f in "ABC")
      + f"; B_15 = {fmt(q * ef['vagante']['C']['saldo'] + (1 - q) * ef['vagante_g']['C']['saldo'], 0)}.\n")

    # ---------- §D classes
    w("## D. Combate: DPS e TTK por classe\n")
    w("### Vagantes por zona (lutas hostis, clima sorteado)\n")
    lin = []
    for zona, Lz in ((5, 3), (2, 3), (3, 7), (6, 8), (4, 12)):
        row = [f"{zona} {p['zonas'][zona]['nome']}", Lz]
        vals = []
        for cls in ("vagante", "vagante_g"):
            s = sessao(cls, Lz, [(zona, 1)], p, faixa_de(Lz, p), n_eng=200, semente=500 + zona, so_hostis=True)
            if s["abates_hostis"] == 0:
                row += ["—", "—", "—"]; vals.append(None)
                continue
            ttk = s["tempo_hostil"] / s["abates_hostis"]
            vals.append(ttk)
            row += [ttk, s["dano_tomado"] / max(1, s["lutas"]), s["mortes"] / max(1, s["lutas"]) * 100]
        if None not in vals:
            m = sum(vals) / 2
            row += [f"{(vals[0] / m - 1) * 100:+.0f}% / {(vals[1] / m - 1) * 100:+.0f}%"]
        else:
            row += ["—"]
        lin.append(row)
    w(tabela(["Zona", "Nív.", "TTK sem G (s/abate)", "dano/luta", "% lutas c/ morte",
              "TTK com G", "dano/luta", "% lutas c/ morte", "desvio da média"], lin))
    w("")
    cl = ttk_classes(p)
    ttks = {c: s["tempo_hostil"] / max(1, s["abates_hostis"]) for c, s in cl.items()}
    media = sum(ttks.values()) / len(ttks)
    lin = []
    for c, s in cl.items():
        dev = ttks[c] / media - 1
        lin.append([c, ttks[c], f"{dev * 100:+.0f}%", "**fora**" if abs(dev) > 0.20 else "ok",
                    s["dano_tomado"] / max(1, s["lutas"]), s["mortes"] / max(1, s["lutas"]) * 100])
    w("### Classes evoluídas no nível 15, Pinheiral (nublado, sem circuito, só hostis)\n")
    w(tabela(["Classe", "TTK (s/abate)", "Desvio da média", "±20%", "dano/luta", "% lutas c/ morte"], lin))
    w("")

    # ---------- §E Rolamento
    w("## E. Rolamento contra o preparo\n")
    lin = []
    for prep, nome in ((0.35, "enxame (0,35)"), (0.40, "enxame (0,40)"), (0.45, "lobo (0,45)"), (0.5, "padrão (0,5)"),
                       (0.8, "javali (0,8)"), (1.0, "urso (1,0)")):
        for comp in (False, True):
            p2 = dict(p); p2["compensa_lag"] = comp
            lat = p2["latencia_ida"]
            margem = prep - lat - p2["tick_servidor"] - (0 if comp else lat)
            lin.append([nome, "sim" if comp else "não", margem, margem - p["trava_max"],
                        chance_esquiva(prep, p2, False) * 100, chance_esquiva(prep, p2, True) * 100])
    w(f"Latência de ida {int(p['latencia_ida'] * 1000)} ms; reação ~ Normal({p['reacao_media']}; {p['reacao_dp']}) s; "
      f"tick {p['tick_servidor'] * 1000:.0f} ms; trava não cancelável até {p['trava_max']} s.\n")
    w(tabela(["Preparo", "Servidor compensa lag?", "Margem livre (s)", "Margem pior caso (s)",
              "P(esquiva) livre %", "P(esquiva) média c/ travas %"], lin))
    w("")

    # ---------- §F clima
    w("## F. Clima: efeito médio ponderado por zona\n")
    lin = []
    for zona, Lz in ((2, 3), (5, 3), (3, 7), (6, 8), (4, 12)):
        for cls in ("vagante", "vagante_g"):
            base = sessao(cls, Lz, [(zona, 1)], p, faixa_de(Lz, p), n_eng=160, semente=700 + zona,
                          clima_fixo="limpo", so_hostis=True)
            ttk0 = base["tempo_hostil"] / max(1, base["abates_hostis"])
            dano0 = base["dano_tomado"] / max(1, base["lutas"])
            pond_ttk = pond_d = 0.0
            pior = ("", 0)
            for clima, wgt in p["clima_pesos"][zona].items():
                if clima in ("limpo", "nublado"):
                    pond_ttk += wgt * ttk0; pond_d += wgt * dano0
                    continue
                s = sessao(cls, Lz, [(zona, 1)], p, faixa_de(Lz, p), n_eng=160, semente=700 + zona,
                           clima_fixo=clima, so_hostis=True)
                tk = s["tempo_hostil"] / max(1, s["abates_hostis"])
                dn = s["dano_tomado"] / max(1, s["lutas"])
                pond_ttk += wgt * tk; pond_d += wgt * dn
                if abs(tk / ttk0 - 1) > abs(pior[1]):
                    pior = (clima, tk / ttk0 - 1)
            lin.append([f"{zona} {p['zonas'][zona]['nome']}", "sem G" if cls == "vagante" else "com G",
                        f"{(pond_ttk / ttk0 - 1) * 100:+.1f}%", f"{(pond_d / max(1e-9, dano0) - 1) * 100:+.1f}%",
                        f"{pior[0]} {pior[1] * 100:+.0f}%"])
    w(tabela(["Zona", "Nascimento", "TTK médio vs limpo", "Dano tomado vs limpo", "Pior estado (TTK)"], lin))
    w("")

    # ---------- §G Exposição
    w("## G. Exposição (sem Graça) × Ilsa\n")
    pf = resultados["vagante"][1]
    lin = []
    for f in "ABC":
        d = pf[f]
        h = d["horas"]
        ganho = d["mortes"] * p["exp_morte"] + d["usos_circuito"] * p["exposicao_por_uso"]
        lin.append([f, d["mortes"] / h, d["usos_circuito"] / h, ganho / h, p["exp_decai_h"],
                    max(0, ganho / h - p["exp_decai_h"]) * p["ilsa_ponto"], econ["vagante"][f]["Fh"]])
    w(tabela(["Faixa", "Mortes/h", "Usos de circuito/h", "Exposição ganha/h", "Queda/h (D22)",
              "Custo Ilsa/h (excesso)", "F/h sem G"], lin))
    usos_max = 3600 / p["circuito_lamina"]["cd"]
    w(f"\nAbuso: com Carga infinita, o teto de Lâmina é {usos_max:.0f} usos/h (recarga {p['circuito_lamina']['cd']} s); "
      f"a Carga real (5/abate + cristais) limita a ~{(100 * 5 + 14 * 25) / p['circuito_lamina']['carga']:.0f} usos/h em 100 abates/h. "
      f"Cada morte a mais custa {p['exp_morte'] * p['ilsa_ponto']} de ouro na Ilsa se não decair.\n")

    # ---------- §H pets
    w("## H. Pets (lobo)\n")
    lin = []
    pp = p["pet"]
    for Lv, pet_nivel in ((7, 1), (9, 2), (12, 4), (14, 6), (15, 10), (15, 20)):
        sp = sessao("vagante", Lv, p["zona_por_nivel"][Lv], p, faixa_de(Lv, p), n_eng=160, semente=300 + Lv,
                    pet_nivel=pet_nivel, so_hostis=True)
        s0 = sessao("vagante", Lv, p["zona_por_nivel"][Lv], p, faixa_de(Lv, p), n_eng=160, semente=300 + Lv,
                    so_hostis=True)
        t0 = s0["tempo_hostil"] / max(1, s0["abates_hostis"])
        t1 = sp["tempo_hostil"] / max(1, sp["abates_hostis"])
        dps_pet = (pp["dano"] + pp["dano_pl"] * (pet_nivel - 1)) / pp["cd"]
        j = Jogador("vagante", Lv, p, faixa_de(Lv, p), "limpo")
        dps_j = j.A * (0.6 + 0.4 * j.cad) / j.cd_base
        lin.append([Lv, pet_nivel, dps_pet, dps_j, f"{dps_pet / dps_j * 100:.0f}%", t0, t1,
                    f"{(t1 / t0 - 1) * 100:+.0f}%", s0["dano_tomado"] / max(1, s0["lutas"]),
                    sp["dano_tomado"] / max(1, sp["lutas"])])
    w(tabela(["Nív. dono", "Nív. pet", "DPS pet", "DPS básico dono", "pet/dono", "TTK sem pet", "TTK com pet",
              "Δ TTK", "dano/luta sem", "dano/luta com"], lin))
    # nível do pet ao chegar no 15
    tab = resultados["vagante"][1]
    xp_pet = sum(tab[f]["xp_abate"] for f in "BC") * pp["xp_frac"] * 0.85  # domado no início da faixa B
    nv, x = 1, xp_pet
    while nv < 20 and x >= pp["xp_next"] * nv:
        x -= pp["xp_next"] * nv; nv += 1
    fome_h = pp["fome_h"]
    w(f"\nPet domado no nível {pp['nivel_doma']} chega ao nível **{nv}** quando o dono chega ao 15 "
      f"(metade da XP de abate, D25). Fome: {fome_h}/h → {fome_h / 40:.1f} carnes/h (ou {fome_h / 50:.1f} assadas); "
      f"os abates soltam ~{sum(tab[f]['mats'].get('carne', 0) for f in 'BC') / sum(tab[f]['horas'] for f in 'BC'):.0f} carnes/h na caça. "
      f"Custo de oportunidade da comida: {fome_h / 40 * p['V']['carne'] * p['s_venda']:.1f} ouro/h.\n")

    # ---------- §I degenerados
    w("## I. Estratégias degeneradas\n")
    # coleta pura
    ciclo = p["cargas_ponto"] * p["coleta_s"] + p["coleta_desloc_s"]
    itens_h = 3600 / ciclo * p["cargas_ponto"]
    V_med = sum(p["V"][k] * w_ for k, w_ in p["coleta_mix"].items())
    cota_itens = p["cota_dia"] * len(p["coleta_mix"])
    ouro_dia_cota = sum(p["cota_dia"] * p["V"][k] * p["s_venda"] for k in p["coleta_mix"])
    lin = []
    for h in (1, 2, 4):
        itens = itens_h * h
        dentro = min(itens, cota_itens)
        ouro = 0.0
        for k, w_ in p["coleta_mix"].items():
            q_ = itens * w_
            den = min(q_, p["cota_dia"])
            ouro += p["V"][k] * (p["s_venda"] * den + p["s_sat"] * (q_ - den))
        lin.append([h, itens, ouro, ouro / h])
    w(tabela(["Horas de coleta no dia", "Itens", "Ouro", "Ouro/h"], lin))
    pop = {f: q * econ["vagante"][f]["Fh"] + (1 - q) * econ["vagante_g"][f]["Fh"] -
           (q * econ["vagante"][f]["Sh"] + (1 - q) * econ["vagante_g"][f]["Sh"]) for f in "ABC"}
    w(f"\nCompare com o ouro **líquido** por hora de jogo normal (F − S, população): "
      + ", ".join(f"{f} {fmt(pop[f], 0)}/h" for f in "ABC") + ". Coleta não dá XP de personagem nem gasta conserto.\n")
    return dict(resultados=resultados, econ=econ, ttk_classes=ttks, b15=b15, pop_liq=pop,
                texto="\n".join(L))


def ler_dados(p):
    """Knobs de economia dos dados do jogo (ADR-0006), por cima de P e dos AJUSTES: a simulação
    e o jogo leem os mesmos números (economia §8 critério 10)."""
    import json
    import os
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data")

    def ler(*partes):
        with open(os.path.join(raiz, *partes), encoding="utf-8") as fh:
            return json.load(fh)
    p = copy.deepcopy(p)
    eco = ler("economia", "economia.json")
    venda = ler("economia", "venda.json")
    p["k_ouro_abate"] = eco["k_ouro_abate"]
    p["s_venda"], p["s_sat"], p["cota_dia"] = venda["s"], venda["s_sat"], venda["cota"]
    for esp, faixa in ler("fauna", "drops.json")["ouro"].items():
        if esp in p["especies"]:
            p["especies"][esp]["ouro"] = list(faixa)
    loja = os.path.join(raiz, "economia", "loja.json")
    if os.path.exists(loja):
        p["preco_pocao"] = ler("economia", "loja.json")["itens"]["pocao_vida"]
    return p


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--antes", action="store_true", help="sem os AJUSTES")
    ap.add_argument("--saida", help="grava o markdown neste arquivo")
    ap.add_argument("--set", action="append", default=[],
                    help="explora um valor: caminho=json (ex.: coef_nivel.hp=0.2)")
    a = ap.parse_args()
    p = P if a.antes else ler_dados(aplicar_ajustes(P, AJUSTES))
    if a.set:
        import json
        p = aplicar_ajustes(p, [(c.split("=", 1)[0], json.loads(c.split("=", 1)[1]), "--set", "")
                                for c in a.set])
    r = rodar(p, "antes dos ajustes" if a.antes else "com os ajustes propostos")
    texto = r["texto"]
    if not a.antes and AJUSTES:
        texto += "\n## Ajustes aplicados\n\n" + tabela(
            ["Parâmetro", "Novo", "Onde", "Motivo"],
            [[c, str(v), o, m] for c, v, o, m in AJUSTES])
    if a.saida:
        with open(a.saida, "w", encoding="utf-8") as fh:
            fh.write(texto + "\n")
    print(texto)


if __name__ == "__main__":
    main()
