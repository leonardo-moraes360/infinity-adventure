---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
---

# Índice de sistemas — Infinity Adventure (Magicless)

Mapa dos sistemas que existem no código (`src/`), do GDD que é dono de cada um e da ordem de design. O estado real do código manda sobre a intenção; decisões D1–D26 estão em `docs/design/sistemas-de-personagem.md` e não são reabertas aqui.

**Legenda de status:** *Implementado* (no código, sem GDD) · *GDD rascunho* (escrito nesta rodada) · *Parcial* (parte no código) · *Não iniciado*.

## 1. GDDs desta rodada

| GDD | Sistemas cobertos |
|---|---|
| `design/gdd/historia-e-progressao.md` | arco do jogador até o nível 15 e além, XP, marcos, história do mundo no jogo |
| `design/gdd/missoes.md` | missões (D26), cadeias, repetíveis, recompensas |
| `design/gdd/npcs.md` | aldeões, serviços (ferreiro, curandeira, barbeira, mercador, Mestre de Classes), diálogo |
| `design/gdd/classes.md` | nascimento com/sem Graça, Vagante, evolução, armas por classe, Exposição como custo de classe |
| `design/gdd/habilidades-e-efeitos.md` | combate, skills, ranks, barra, status, circuitos como ação |
| `design/gdd/itens.md` | itens, raridade, feitios, qualidade de artesão, catálogo de materiais, consumíveis, circuitos como item, valor V, lista da loja, o que o espólio de povos entrega, proteção de clima |
| `design/gdd/economia.md` | **dono** das fontes e sumidouros de ouro: moedas de abate (`k_ouro_abate`), venda de materiais, preços da loja do Otávio, conserto (D16), tratamento da Ilsa (D22), tributo de rendição (τ), orçamentos de ouro de missões/ofícios/pets, alvo de R |
| `design/gdd/oficios-e-producao.md` | coleta, pesca, forja, alquimia, desmonte, receitas, taxas de bancada (dentro do orçamento de economia) |
| `design/gdd/pets.md` | doma (com o bestiário), fome, comida, combate do pet |
| `design/gdd/bestiario-e-ecologia.md` | fauna, lobos, spawn por chunk, noite, pressão de caça, drops por criatura, doma |
| `design/gdd/cenario-e-mapa.md` | Pedravale, floresta, zonas, chunks, dia e noite, pontos de coleta no mapa |
| `design/gdd/construcoes.md` | estruturas de acampamento (D12), fogueira, bancada, baú, bolsas |
| `design/gdd/personagens-e-animacao.md` | camadas de sprite, aparência, desgaste visível, NPCs em sheet |
| `design/gdd/som.md` | cues de som, ambiente, música |
| `design/ux/interface-e-componentes.md` | HUD, janelas, tooltip, barra, minimapa, nameplates, texto flutuante |

## 2. Lista de sistemas

| # | Sistema | Categoria | Status | Código | Dono (GDD) | Depende de |
|---|---|---|---|---|---|---|
| 1 | Rede e servidor autoritativo | Foundation | Implementado | `autoload/network.gd`, `server/server_main.gd`, `server/interest.gd` | ADRs (fora de GDD) | — |
| 2 | Persistência (contas, personagem, itens) | Foundation | Implementado | `server/persistence/store.gd`, `autoload/session.gd` | ADRs | 1 |
| 3 | Mapa, zonas e chunks | Foundation | Implementado | `shared/world_layout.gd`, `map_data.gd`, `map_palette.gd`, `world/chunk_streamer.gd` | cenario-e-mapa | 1 |
| 4 | Movimento e câmera 2.5D | Foundation | Implementado | `shared/iso.gd`, `dir8.gd`, `client/dir_anim.gd` | personagens-e-animacao | 3 |
| 5 | Modelo de item e inventário (slots + peso) | Foundation | Implementado | `shared/items.gd`, `inventory.gd` | itens | 2 |
| 6 | Classes e nascimento | Core | Implementado | `shared/game_classes.gd` | classes | 2 |
| 7 | Atributos e recursos (vida, mana, estamina) | Core | Implementado | `shared/character_stats.gd` | classes | 6 |
| 8 | Combate (mira, padrões, projéteis) | Core | Implementado | `shared/combat.gd`, `server/shot_system.gd` | habilidades-e-efeitos | 4, 7 |
| 9 | Skills, ranks e barra rápida | Core | Implementado | `shared/skills.gd`, `client/skill_book.gd` | habilidades-e-efeitos | 6, 8 |
| 10 | Efeitos de status | Core | Implementado | `shared/status_effects.gd` | habilidades-e-efeitos | 8 |
| 11 | Progressão (XP, nível, evolução no 15) | Core | Implementado | `shared/progression.gd` | historia-e-progressao | 6, 12 |
| 12 | Fauna, lobos e spawn por chunk | Core | Implementado | `shared/fauna.gd`, `spawn_tables.gd`, `world/spawn_director.gd`, `entities/wolf.gd`, `animal.gd` | bestiario-e-ecologia | 3, 8 |
| 13 | Drop no chão com reserva | Core | Implementado | `entities/ground_item.gd`, `player.gd:810-843` | itens | 5, 12 |
| 14 | Equipamento, durabilidade e conserto | Feature | Implementado | `items.gd:21-27, 220-272` | itens | 5, 8 |
| 15 | Raridade, feitios e qualidade de artesão | Feature | GDD rascunho | (só `BONUS_ROLLS`) | itens | 14, 19 |
| 16 | Exposição (a Queima) | Feature | Implementado | `shared/exposure.gd` | classes | 7 |
| 17 | Circuitos e Carga | Feature | Implementado | `shared/circuits.gd` | habilidades-e-efeitos (ação), itens (objeto) | 9, 16, 5 |
| 18 | Ofícios livres: coleta e pesca | Feature | Implementado | `shared/crafts.gd`, `gathering.gd` | oficios-e-producao | 3, 5 |
| 19 | Ofícios de produção (forja, alquimia, construção) | Feature | GDD rascunho | — | oficios-e-producao + construcoes | 18, 5, 23 |
| 20 | Construções de acampamento | Feature | Não iniciado | — | construcoes | 19, 3 |
| 21 | Pets (doma, fome, combate) | Feature | Implementado | `shared/pets.gd`, `entities/pet.gd` | pets (doma com bestiario-e-ecologia) | 12, 5, 23 |
| 22 | Missões | Feature | Parcial (5 missões) | `shared/quests.gd` | missoes | 24, 12, 5 |
| 23 | Economia de ouro e loja | Feature | GDD rascunho (sem código da loja) | `character_stats.gd:315-327`, `items.gd:14-18` | **economia** (fluxos e preços); itens (V e lista) | 5, 13, 24 |
| 24 | NPCs e serviços da vila | Feature | Implementado | `entities/villager.gd`, `player.gd` (serviços) | npcs | 3 |
| 25 | História do mundo no jogo | Feature | Parcial (texto de NPC) | `villager.gd` | historia-e-progressao | 22, 24 |
| 26 | Aparência e customização | Presentation | Implementado | `shared/appearance.gd`, `client/creation_window.gd` | personagens-e-animacao | 27 |
| 27 | Sprites em camadas e animação | Presentation | Implementado | `client/sprite_sheet.gd` | personagens-e-animacao | 4 |
| 28 | Cenário 3D, props e dia/noite | Presentation | Implementado | `world/world_visuals.gd`, `props3d.gd`, `house3d.gd`, `client/atmosphere.gd`, `day_clock.gd` | cenario-e-mapa | 3 |
| 29 | HUD, janelas e minimapa | Presentation | Implementado | `client/hud.gd`, `inventory_window.gd`, `repair_window.gd`, `minimap.gd`, `ui_kit.gd` | ux/interface-e-componentes | 5, 9 |
| 30 | Som | Presentation | Implementado (cues) | `autoload/sfx.gd` | som | 8, 29 |
| 31 | Feedback de golpe e skill (fx, números) | Polish | Implementado | `client/skill_fx.gd`, `floating_text.gd`, `nameplates.gd` | habilidades-e-efeitos + ux | 8, 29 |
| 32 | Qualidade gráfica | Polish | Implementado | `shared/quality.gd` | ADR/técnico | 28 |
| 33 | Troca entre jogadores (V32: direta, sem leilão) | Feature | Não iniciado | — | **economia** §3.8 (regras); itens (o que troca); ux (janela de troca) | 5, 14, 23, 29 |

Nota: `quality.gd` é a qualidade **gráfica**; a qualidade de artesão (D13) é o sistema 15 e ainda não tem código.

## 3. Ordem de design

1. **Foundation** — já no código; só itens (5) ganha GDD agora, porque raridade, valor e materiais apoiam quase tudo que vem depois.
2. **Core** — classes (6, 7, 16) → habilidades-e-efeitos (8, 9, 10, 17) → bestiario-e-ecologia (12, 13) → historia-e-progressao (11).
3. **Feature** — itens (14, 15) → economia (23) → npcs (24, loja) → missoes (22) → oficios-e-producao (18, 19) → construcoes (20) → pets (21).
4. **Presentation** — cenario-e-mapa, personagens-e-animacao, ux/interface-e-componentes, som.
5. **Polish** — feedback de golpe, qualidade gráfica.

Lacunas de dono fechadas na rodada 3 (2026-12-03): **ofícios** → `oficios-e-producao.md`, **pets** → `pets.md`, **economia** → `economia.md`, cada um GDD próprio.

## 4. Diagnóstico do loop e da economia

### 4.1 O loop hoje

Sair da vila → matar e coletar → voltar → consertar, tratar Exposição, subir ranks → repetir até o nível 15. Os pontos duros:

- **Uma meta só.** O único objetivo com forma é evoluir no 15 (`progression.gd:8`); até lá, XP linear `100 × nível` (`progression.gd:12-13`) sem marco no meio além das skills em 3/6 e do 2º encaixe de circuito no 15 (`circuits.gd:21`).
- **Volta à vila sem motivo forte.** Os serviços são consertar (`player.gd:1240`), tratar Exposição e refazer pontos; nada para comprar (`villager.gd:20`: "Um dia abro uma loja"). Ferramentas são de graça (`player.gd:1163-1176`).
- **Coleta sem destino.** Madeira, erva, peixe e frutas só servem a 3 missões únicas e à fome do pet (`quests.gd:20-34`, `pets.gd:12-13`); não há produção (`crafts.gd:3-4`).
- **Drop sem leitura.** Equipamento raro sorteado fora da classe (`items.gd:261-272`) e tier 2 sem fonte (ver `itens.md` §0).
- **Peso pune sem escolha.** Pele de lobo (2,5 kg, 70% do lobo, `items.gd:133`) não tem uso: ≈ 22 peles/h ≈ 55 kg/h contra carga de 30 + nível kg (`inventory.gd:11-12`). O jogador larga lixo a cada 30 min; o sistema de peso (D9) vira tarefa, não decisão.
- **Missões acabam.** 5 missões únicas, 630 XP no total (`quests.gd`), menos de 7% da XP até o 15 (10 500); nenhuma repetível.
- **O que tem vida:** spawn por chunk com noite e pressão de caça (`spawn_tables.gd:33-53`) e Exposição/Carga para o sem Graça (`exposure.gd`, `circuits.gd`). São o modelo de "sistema que responde" para o resto.

### 4.2 Fontes e sumidouros de ouro (estimativa, zona 3, nível ~8)

Hipóteses *(provisório)*: 1 abate a cada 40 s (90/h); mistura da zona 3 (`spawn_tables.gd:27`: lobo 35, cobra 20, javali 20, veado 15, coelho 10); ~2 golpes por abate; ~1 golpe recebido por abate; 1 morte/h.

**Ouro médio por abate:** `G = Σ p_i · ḡ_i` = 0,35·5,5 + 0,20·2 + 0,20·8,5 + 0,15·2,5 + 0,10·0 ≈ **4,4** (`items.gd:14-16`).

| Fluxo | Fórmula | Ouro/h |
|---|---|---|
| **Fonte:** moedas de abate | 90 · 4,4 | **≈ 396** |
| **Fonte:** missões (única vez) | 20+25+30+30+60 | 165 total |
| Sumidouro: conserto da arma | 90·2 · 0,2 · T(1) (`items.gd:257`) | ≈ 36 |
| Sumidouro: conserto da armadura | 90·1 · 0,2 · peças (0–2) | 0–36 |
| Sumidouro: morte (10% da máx.) | ≤ 50 pontos · 0,2 | ≤ 10 |
| Sumidouro: Exposição (sem Graça) | 10/morte − 60/h de queda natural (`exposure.gd:15`) | ≈ 0 (cai sozinha) |
| Sumidouros únicos | respec 100, barbeira 20/50 | — |

**Retenção:** `R = 1 − S/F`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| F | float | ≥ 0 | ouro que entra por hora |
| S | float | ≥ 0 | ouro gasto por hora |
| R | float | −∞ a 1 | fração do ouro que fica (negativo = empobrece) |

Hoje: S ≈ 46–82, F ≈ 396 → **R ≈ 0,79–0,88**. Em 10 h até o nível 15 (**Decidido (Leonardo, 2026-12-03; V19, corrigido às 14:54Z de ~6 h para 10 h)**) o jogador junta ≈ 3 100–3 500 de ouro sem ter onde gastar (396 · 0,79…0,88 · 10). Ouro não tem preço porque nada tem preço. Mesmo quadro nas poções: ≈ 23 caem por hora (lobo 35%, animais 20%) contra um uso bem menor.

**Alvo proposto:** R entre **0,25 e 0,45** do nível 1 ao 15, com o ouro restante indo para compras que mudam o jogo (tier 1 melhor, circuitos montados, bolsas).

### 4.3 Sumidouros e fontes a adicionar (donos)

| Item | Tipo | Valor *(provisório)* | Dono |
|---|---|---|---|
| Loja do Otávio (V18, itens §3.12): poções 15, ferramentas 10/15/20 (a 1ª de cada tipo grátis), tier 1 Simples 25/35/40, inclusive Capa encerada e Capuz de pele de lobo (V12) | sumidouro | ≈ 80–150/h (≈ 4 poções/h = 60, + ~1 peça tier 1 a cada 2 h ≈ 18, + ferramentas e clima) | itens (lista e preço), npcs (diálogo) |
| Venda de **só materiais** ao Otávio (V18, `max(1, round(0,25·V))`, itens §3.8) | fonte | ≈ 50/h: 22 peles de lobo·2 + ~16 couros·2 + coleta ≈ 10 ≈ 86 bruto, ~60% vendido | itens |
| Tributo de povo poupado (V5, itens §4.8) | fonte pequena, só onde há povos | ≈ 9 por rendição poupada (exemplo do orc) | itens, bestiario |
| Drop de poção: valores na tabela por criatura de `bestiario-e-ecologia.md` §3.11, que é o dono (revisão C12) | corta fonte indireta | — | bestiario-e-ecologia |
| Taxa de bancada/forja e desencaixe de circuito (30) | sumidouro | ≈ 20–40/h | oficios, npcs |
| Comida de pet comprada ou cozida | sumidouro | ≈ 10–20/h | construcoes, pets |
| Missões repetíveis do quadro (ouro baixo, XP e reputação) | fonte controlada | ≈ 150 por dia real no nível 10 (3 contratos × 5 × L, `missoes.md` §3.5); medir por sessão, não por hora (revisão C19) | missoes |
| Retêmpera (trocar um feitio): 50 × T + material | sumidouro opcional e sem teto | — | itens (próxima rodada) |

**Conta refeita (rodada 2; corrige os 50/h antigos de missão, revisão C19).** O quadro paga ≈ 150 por **dia real** no nível 10; numa sessão típica de 2 h por dia isso vale ≈ 75/h, e menos em sessões mais longas (`150 / horas_da_sessão`).

- F ≈ 396 (abates) + 50 (materiais) + 75 (quadro, sessão de 2 h) ≈ **520/h**.
- S ≈ 64 (conserto + morte) + 115 (loja) + 30 (forja/desencaixe) + 15 (pet) ≈ **225–300/h**.
- R = 1 − S/F ≈ 1 − 300/520 … 1 − 225/520 ≈ **0,42–0,57**.

Fica **acima** do alvo 0,25–0,45. Para fechar falta ≈ 70–100/h de sumidouro ou o mesmo tanto a menos de fonte. Alavancas consideradas: (a) moedas de abate ×0,8 → F ≈ 441, R ≈ 0,32–0,49 (ainda passa do teto); (b) retêmpera como sumidouro sem teto (cria laço de reforço com o poder, rejeitada); (c) preço da loja +20% (pune quem já gasta pouco).

**Decisão (rodada 2, systems-designer): moedas de abate ×0,7** (knob `k_ouro_abate` = 0,7, faixa segura 0,6–0,75, dono `economia.md` §7). Moedas de abate ≈ 395/h dos 520 de F; tirar 30% = −118,5 → **F ≈ 401,5**. `R = 1 − S/F` = 1 − 300/401,5 … 1 − 225/401,5 ≈ **0,25–0,44**, dentro do alvo. Mexe só na fonte (não muda preço nem cria sumidouro novo) e não afeta tributo de rendição nem missões. A validar em simulação. Sem o equipamento na venda (V18), o drop de equipamento não entra em F, o que já tirou a maior fonte escondida da versão anterior.

**Confirmado na rodada 3 (`economia.md` §4.7, dono a partir daqui).** Modelo por faixa de nível (1–5, 5–10, 10–15). **Recalculado em 2026-12-03 para V19 corrigida (10 h):** 1,25 + 3,25 + 5,5 h = 10 h; com k = 0,7 a faixa 5–10 passaria do teto (R 0,46) e o saldo iria a ≈ 1 790, então `k_ouro_abate` caiu para **0,65**: R ≈ 0,31 / 0,43 / 0,36 e saldo ≈ 1 590 ao chegar ao 15 (alvo novo 1 100–1 900); a evolução de classe (V33) passou de 300 para **500**, deixando ≈ 1 090 de reserva. A XP por abate caiu (`k_xp_abate` = 0,10, bestiário §4) para a curva `100 × nível` render 10 h. A faixa 5–10 continua a mais perto do teto. **Rebalanceado de novo em 2026-12-03 pela simulação** (`design/balance/relatorio-balanceamento-2026-12-03.md`): `k_ouro_abate` 0,16, `k_xp_abate` 0,075, cota acima do teto a 0,05, R ≈ 0,73 (A, tutorial) / 0,42 / 0,29, saldo ≈ 1 265 no 15; vigentes em `economia.md`. (Antes, com ~6 h: 0,75 + 2 + 3,25 h, k = 0,7, R 0,38 / 0,42 / 0,38, saldo ≈ 1 050.) Duas correções entraram junto: venda de material **por lote** com `floor` por transação (a regra antiga pagava 50% em materiais de V 2) e **cota diária** de 40 unidades por material (acima, fator 0,10), para a coleta pura não virar a melhor fonte. As tabelas 4.2 e 4.3 acima ficam como histórico; os números vigentes são os de `economia.md`.

### 4.4 Ciclos de retroalimentação

- **Positivo, intencional:** matar → Carga → circuito → matar mais rápido (D24). Freado pela Exposição por uso (`circuits.gd:19`); `itens.md` §4.4 deixa o artesão afrouxar o freio sem tirá-lo (mínimo 0,25).
- **Positivo, a vigiar:** melhor arma → mais abates/h → mais ouro → arma melhor. Hoje inofensivo porque não há loja; com loja, o tier 2 fica fora da venda para não fechar o ciclo só com ouro.
- **Negativo, intencional:** pressão de caça alonga o respawn até ×3 (`spawn_tables.gd:52-53`) e empurra o jogador a circular pelo mapa.
- **Negativo, fraco demais:** morte custa ≤ 10 de ouro e 10 de Exposição que somem em 10 min. Para quem nasceu com Graça, a morte quase não custa. Dono: classes / habilidades-e-efeitos.

## 5. Perguntas abertas deste índice

- ~~GDDs próprios de ofícios, pets e economia?~~ **Fechado (rodada 3, 2026-12-03):** sim, `oficios-e-producao.md`, `pets.md` e `economia.md` (tabela §1).
- ~~Alavanca para R~~ **Fechado (rodada 3):** moedas de abate ×0,7, confirmado em `economia.md` §4.7; **ajustado para ×0,65** em 2026-12-03 com a meta de 10 h (V19 corrigida).
- ~~Musgo-de-veio~~ **Fechado (rodada 3):** ingrediente do Unguento de resina, sem tratar Exposição (`bestiario-e-ecologia.md` §3.10, `itens.md` §3.9).
- ~~Corte de materiais do slice (C13)~~ **Fechado (rodada 3):** `itens.md` §3.8.

## 6. Status da rodada 2 (2026-12-03)

Decisões de visão V1–V31 do Leonardo aplicadas nos GDDs donos. D1–D26 mantidas (V21 corrigida em 2026-12-03: **sem** emenda de D26).

| Antes pendente | Decidido (Leonardo, 2026-12-03; V19 e V21 corrigidas às 14:54Z) | Onde |
|---|---|---|
| Tempo até o nível 15 | V19: **10 h** (substitui ~6 h); k_ouro_abate 0,16, evolução 500, k_xp_abate 0,075 (simulação de 2026-12-03, ≈ 10,4 h) | historia-e-progressao §4; economia §3.4/§4.7–4.8; bestiario §4; este índice §4.2–4.3 |
| Armas de fogo | V20: raras, só oficiais/front; jogador não usa ("Baioneta" = lâmina de fuzil de oficial) | itens §3.1 |
| Marta | V21: **lobos na Orla** (lobo jovem nível 2–3 nas bordas da zona 2); missão do D26 (3 lobos, nível 2) sem emenda | missoes §3.8, bestiario-e-ecologia §3.5, historia-e-progressao §3.4 |
| Cura da Queima | V8: manter D22 | classes, bestiario-e-ecologia |

Neste índice: conta de fontes de ouro refeita sem os 50/h antigos (§4.3); loja do Otávio (V18), venda só de materiais e tributo de poupados (V5) entraram na tabela de fluxos; sistema 15 renomeado para "feitios".
