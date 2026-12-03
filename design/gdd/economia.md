---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
system: Economia de ouro (fontes, sumidouros, loja do Otávio, conserto, tratamento da Ilsa, tributo de rendição, venda de materiais)
depends_on: D16, D22, D9, D25, D26 (docs/design/sistemas-de-personagem.md); V5, V18, V19, V22 (decisões do Leonardo, 2026-12-03)
---

# Economia de ouro

## 1. Overview

Este GDD é o **dono de todo fluxo de ouro** do jogo até o nível 15: as fontes (moedas de abate, venda de materiais ao Otávio, tributo de povo poupado, ouro de missão como orçamento) e os sumidouros (loja do Otávio, conserto no Bruno, tratamento de Exposição na Ilsa, desgaste de morte, taxas de ofício como orçamento). Fixa os preços, o multiplicador de moedas de abate (`k_ouro_abate` = **0,65**, recalculado em 2026-12-03 para a meta de 10 h), o alvo de retenção **R = 1 − S/F entre 0,25 e 0,45** em cada faixa de nível, e a meta de **10 h até o nível 15** (V19, corrigida pelo Leonardo em 2026-12-03). O que cada item *é* continua em `itens.md`; quanto ele *custa* e quanto ouro entra e sai por hora é daqui. D16 (conserto 0,2 por ponto × tier) e D22 (Ilsa 5 por ponto) entram como estão.

## 2. Player Fantasy

"Cada moeda tem destino." O jogador volta da floresta com a bolsa pesada e precisa escolher: consertar o machado agora ou guardar para o gibão; tratar a Queima ou arriscar mais uma saída Exposto. Ouro nunca sobra a ponto de não importar, nem falta a ponto de travar o jogo: quem morre muito sente no bolso, quem joga com cuidado junta para a peça que quer. É uma vila pobre de pós-guerra; o Otávio paga pouco pela pele e cobra caro pela poção, e isso é o mundo, não uma punição.

## 3. Detailed Rules

### 3.1 Moeda única

- Só existe **ouro** (`Items.GOLD`, kind MOEDA). Não pesa, não ocupa slot, não cai na morte. Teto por personagem: **999 999** (proteção de inteiro, não de design).
- Toda transação com NPC grava ouro e itens **na mesma transação** no servidor (já é a regra do conserto, D16). Se uma parte falha, nada muda.
- Ouro nunca fica negativo. Nenhum sumidouro é cobrado "fiado".

### 3.2 Fontes (faucets)

| Fonte | Regra | Dono da regra | Dono do valor |
|---|---|---|---|
| **Moedas de abate** | ao matar, `GOLD_DROP` da criatura (`items.gd:14-16`) × `k_ouro_abate` (4.1); viram ouro ao pegar, com reserva de loot (D3) | bestiário (quais criaturas soltam) | **este GDD** (`k_ouro_abate`, faixas de `GOLD_DROP`) |
| **Venda de materiais ao Otávio** | só materiais do catálogo de `itens.md` §3.8 (V18); pagamento por lote (4.2) com saturação diária por material (3.6) | itens (catálogo, V de cada material) | **este GDD** (fator `s`, saturação) |
| **Tributo de povo poupado** | V5/V22: rendido poupado entrega 1 material do povo + ouro (4.6) | bestiário (rendição), itens §3.13 (o que cai) | **este GDD** (τ, fórmula) |
| **Ouro de missão** | únicas (D26: 20+25+30+30+60 = 165) e contratos do quadro (`missoes.md` §3.5, 5 × L por contrato, 3 por dia real) | missoes | missoes, dentro do **orçamento** de 3.7 |
| **Caixas de suprimento e baús de acampamento** | bestiário §3.6/§3.8 | bestiário | missoes/bestiário, dentro do orçamento de 3.7 |

Equipamento, circuito e consumível **não viram ouro** em NPC (V18). Troca entre jogadores move ouro, não cria nem destrói.

### 3.3 Sumidouros (sinks)

| Sumidouro | Preço | Tipo | Esgota? |
|---|---|---|---|
| **Conserto** (Ferreiro Bruno, D16) | 0,2 ouro por ponto de durabilidade × tier (4.3) | recorrente, escala com o tier | não |
| **Desgaste de morte** | 10% da durabilidade máxima de cada peça equipada (`DEATH_WEAR`), pago depois como conserto | recorrente | não |
| **Tratamento de Exposição** (Curandeira Ilsa, D22) | 5 ouro por ponto, até o ouro que o jogador tiver (4.4) | recorrente, só sem Graça | não |
| **Loja do Otávio** — poções | 15 cada (vida, mana, estamina) | recorrente | não |
| **Loja do Otávio** — ferramentas | Foice 10, Vara de pesca 15, Machado de lenhador 20; **a 1ª de cada tipo é grátis** | reposição | quase |
| **Loja do Otávio** — tier 1 Simples, grau Comum, sem feitio | arma 40, corpo 35 (Gibão encerado, Capa encerada, equivalentes da Academia), cabeça 25 (Elmo de chapa, Chapéu de aula, Capuz de pele de lobo) | compra de progresso | **sim** (catálogo finito; ver 3.5) |
| **Taxas de ofício** (bancada, forja, desencaixe de circuito 30) | orçamento 20–40/h na faixa 10–15 (3.7); valores por receita em `oficios-e-producao.md` | recorrente | não |
| **Comida de pet comprada** | orçamento 10–20/h; preço em `pets.md` | recorrente | não |
| **Únicos** | evolução de classe **500** (Mestre de Classes, V33; 4.8; era 300 no modelo de ~6 h), respec 100 (Mestre de Classes), barbeira 20/50 (D18/D2) | pontual | sim |

Preço final de compra = V × (1 − d), com d = desconto de reputação da Vila (`npcs.md`: 0/0/5/10%), arredondado meio para cima (4.5). Estoque infinito, sem flutuação de preço nesta rodada.

**Não está à venda:** tier 2, circuitos, Relíquias, materiais, Unguento (alquimia de jogador). Tier 2 fora da loja corta o ciclo "ouro → arma melhor → mais ouro" (systems-index §4.4).

### 3.4 Faixas de progressão (modelo de referência)

**Decidido (Leonardo, 2026-12-03, correção de V19):** **10 h até o nível 15** (substitui o rascunho de ~6 h). O modelo de 4.7 divide as 10 h em três faixas. XP para o próximo nível = 100 × L (`progression.gd:12-13`, curva aprovada, não muda); total até o 15 = 10 500. Metade vem de missões (`f_missões` = 0,5, `historia-e-progressao.md` §4); a outra metade, 5 250, de abates. Como a curva é fixa, quem paga as 10 h é a **XP por abate**, que cai (`k_xp_abate` = 0,10 em `bestiario-e-ecologia.md` §4).

| Faixa | Níveis | XP (missões + abates) | Zonas | Tempo-alvo | Abates/h | Abates na faixa | XP médio/abate (alvo) | Ouro médio/abate ḡ (antes de k) |
|---|---|---|---|---|---|---|---|---|
| A | 1–5 | 1 000 (500 + 500) | 2 Orla, 5 Campos | 1,25 h | 90 | 112 | 4,4 | 0,9 |
| B | 5–10 | 3 500 (1 750 + 1 750) | 3 Floresta, 6 Colinas | 3,25 h | 90 | 292 | 6,0 | 4,4 |
| C | 10–15 | 6 000 (3 000 + 3 000) | 4 Pinheiral | 5,5 h | 70 (presas maiores, urso) | 385 | 7,8 | 7,1 |

XP médio/abate = (XP da faixa × 0,5) / (abates/h × tempo); ex.: faixa C, 3 000 / (70 × 5,5) = 7,8. XP/h total por faixa: 800 / 1 077 / 1 091 (antes, com ~6 h: 1 333 / 1 750 / 1 846).

Mistura de abates por faixa (hipótese, a medir): A = coelho/pássaro/raposa 65%, veado 25%, lobo jovem 5% (bordas da Orla, V21), cobra 5%; B = `spawn_tables.gd:27` (lobo 35, cobra 20, javali 20, veado 15, coelho 10); C = lobo 40, javali 25, urso 10, Lobo Marcado 10, corvo 15.

### 3.5 Sumidouros que se esgotam (catálogo da loja)

A loja de tier 1 é o único sumidouro **finito**: um jogador compra no máximo 1 arma + 1 corpo + 1 cabeça da sua classe, mais a Capa encerada e o Capuz para clima (V12). Teto realista ≈ 40 + 35 + 25 + 35 + 25 = **160 ouro por personagem**. Ele se esgota na faixa B. Por isso a faixa C depende de sumidouros **recorrentes que escalam com o tier**: conserto ×2 no tier 2, mais mortes, taxas de ofício e Ilsa (o uso de circuito sobe). Nenhum sumidouro novo sem teto foi criado (a retêmpera segue rejeitada como sumidouro principal, systems-index §4.3).

### 3.6 Saturação da venda de materiais

Para que a coleta pura não vire a melhor fonte de ouro (coleta de 2 s, cargas compartilhadas, D23), o Otávio paga o fator cheio `s` só nas **primeiras 40 unidades de cada material por personagem por dia real**; acima disso paga `s_sat` (4.2). O contador zera à meia-noite do servidor. O jogador vê no diálogo: "Disso já tenho bastante hoje" e o preço novo antes de confirmar.

### 3.7 Orçamentos para outros GDDs

Este GDD não define receitas nem missões, mas fixa **quanto ouro** elas podem mover, para que R fique no alvo:

| GDD | Orçamento | Por quê |
|---|---|---|
| `missoes.md` | quadro ≤ 15 × L de ouro por dia real (3 contratos × 5 × L); únicas até o 15 ≤ 400 no total | acima disso F sobe e R passa de 0,45 na faixa B |
| `oficios-e-producao.md` | taxas somadas 20–40/h para quem produz na faixa C; desencaixe de circuito 30 | é o maior sumidouro recorrente fora do conserto na faixa C |
| `pets.md` | comida comprada 10–20/h para quem tem pet e não cozinha | sumidouro de conveniência, nunca obrigatório (cozinhar na fogueira é a alternativa grátis) |
| `bestiario-e-ecologia.md` | caixas de suprimento + baús ≤ 40 ouro/h médios na faixa C | fonte escondida; contar em F |

### 3.8 Troca entre jogadores (V32)

**Decidido (Leonardo, 2026-12-03; V32):** troca direta de itens e ouro entre dois jogadores; **não há casa de leilão** nem venda assíncrona. Regras mínimas contra abuso (decisão técnica do systems-designer, 2026-12-03):

1. **Onde:** só dentro da área segura da Vila (mesma área onde não há combate). Fora dela a opção não aparece. Motivo: tira a troca do meio da luta e dá um ponto de encontro.
2. **Quem:** dois jogadores a ≤ 5 m, nenhum dos dois em combate, rendido ou caído. Um pede, o outro aceita; o pedido expira em 30 s.
3. **Janela:** cada lado oferece até 6 pilhas de item + ouro. **Confirmação dupla:** (a) os dois travam a oferta; (b) os dois confirmam a tela final, que mostra o que cada um recebe. Qualquer mudança em qualquer lado destrava as duas ofertas e zera as confirmações.
4. **Atômica no servidor:** valida espaço, peso e ouro dos dois no tick da confirmação; se algo falha, nada muda. Fechar a janela, afastar-se > 8 m, entrar em combate ou desconectar cancela sem perda.
5. **O que não troca:** itens de missão e unidades reservadas por missão ativa (itens §5). Todo o resto troca: equipamento (com a durabilidade atual), circuitos, Relíquias, materiais, consumíveis e **livros de skill** (D14, negociáveis). Pet não é item e não troca.
6. **Economia:** a troca move ouro e itens, não cria nem destrói; não entra em F nem em S (5). Telemetria registra toda troca; o servidor marca trocas com > 300 de ouro em um sentido e nada de volta (vigia de alt e de venda por dinheiro real).

## 4. Formulas

### 4.1 Moedas de abate

`F_abate = K · ḡ · k_ouro_abate`, com `ḡ = Σ_i p_i · (min_i + max_i) / 2`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| K | float | 50–120 | abates por hora |
| p_i | float | 0–1, Σ = 1 | fração dos abates da criatura i |
| min_i, max_i | int | 0–30 | `GOLD_DROP` (lobo 3–8, lobo jovem da Orla 2–5, javali 5–12, urso 15–30, veado 1–4, cobra 1–3; os demais 0) |
| ḡ | float | 0–25 | ouro médio por abate antes do multiplicador |
| k_ouro_abate | float | 0,6–0,68 (padrão **0,65**) | multiplicador global |
| F_abate | float | 0–1 500 | ouro/h de moedas |

Moeda por abate = `round(U(min_i, max_i) · k_ouro_abate)`, sorteio inteiro uniforme no servidor, arredondamento meio para cima. Exemplo (faixa C): ḡ = 0,40·5,5 + 0,25·8,5 + 0,10·22,5 + 0,10·5,5 + 0,15·0 = **7,1**; F_abate = 70 · 7,1 · 0,65 ≈ **323/h**. Lobo com U = 3 → round(1,95) = 2. Faixa A: ḡ = 0,25·2,5 + 0,05·3,5 (lobo jovem) + 0,05·2 = **0,9**.

### 4.2 Venda de materiais (por lote, com saturação)

`G_venda = floor( Σ_m V_m · (s · a_m + s_sat · b_m) )`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| V_m | int | 2–16 | V do material m (`itens.md` §3.8) |
| a_m | int | 0–40 | unidades vendidas dentro da cota diária de m |
| b_m | int | ≥ 0 | unidades acima da cota |
| s | float | 0,15–0,35 (padrão **0,25**, V18) | fator de venda |
| s_sat | float | 0–s (padrão **0,10**) | fator acima da cota |
| G_venda | int | ≥ 0 | ouro da transação |

O `floor` é aplicado **uma vez por transação**, não por unidade: material de V 2 vale 0,5 por unidade e paga por par. Isso substitui o `max(1, round(0,25·V))` por unidade de `itens.md` §4.5, que pagava 50% em materiais baratos. Venda de 1 madeira sozinha = 0 (o diálogo avisa antes). Exemplo: 22 peles de lobo (V 6) + 16 couros (V 6) + 10 madeiras (V 2), todos na cota → floor((132 + 96 + 20) · 0,25) = floor(62) = **62**. Coleta pura de madeira acima da cota: 100 unidades → 40·2·0,25 + 60·2·0,10 = 20 + 12 = **32**.

### 4.3 Conserto e morte (D16)

`C_cons = ceil(0,2 · Σ_j (D_max,j − D_j) · T_j)`; desgaste de morte `ΔD_max,j = 0,1 · D_max,j`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| D_max,j | int | 150–200 (× Durável/grau) | durabilidade máxima da peça j (`items.gd:26`, `data.dur_max` se houver) |
| D_j | int | 0–D_max,j | durabilidade atual |
| T_j | int | 1–2 | tier |
| C_cons | int | 0–≈ 150 | ouro do conserto |

Taxa horária: `S_cons ≈ 0,2 · K · (h_a · T_arma + h_r · n_peças · T_arm)`, h_a = golpes dados por abate, h_r = golpes recebidos por abate. Exemplo (faixa C, metade dos jogadores já com tier 2 → T médio 1,5; h_a 3, h_r 1,5, 2 peças): 0,2 · 70 · (3·1,5 + 1,5·2·1,5) = 0,2 · 70 · 9 = **126/h**. Morte: 500 pontos máximos · 0,1 · 0,2 · 1,5 = **15 por morte**. `ceil` cobra a fração para cima (um ponto de tier 1 custa 1, não 0).

### 4.4 Tratamento da Ilsa (D22)

`C_Ilsa = 5 · n`, com `n = min(E, floor(ouro / 5), n_pedido)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| E | int | 0–100 | Exposição atual |
| n_pedido | int | 1–100 | pontos que o jogador pede tratar |
| n | int | 0–100 | pontos tratados |

Taxa horária de referência: `S_Ilsa = 5 · max(0, ε − 60) · q`, ε = Exposição ganha por hora (10 por morte + E_uso por circuito, `itens.md` §4.4), 60 = queda natural por hora (D22), q = fração dos jogadores sem Graça (padrão 0,5). Exemplo (faixa C, 2 mortes + 48 usos de circuito Comum): ε = 68 → 5 · 8 · 0,5 = **20/h** em média da população. Quem joga sem Graça e abusa do circuito paga 40+/h; quem tem Graça paga 0.

### 4.5 Preço de compra

`P = round(V · (1 − d))`, meio para cima.

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| V | int | 10–40 | preço de tabela (3.3) |
| d | float | 0; 0; 0,05; 0,10 | desconto por faixa de reputação da Vila (`npcs.md`) |
| P | int | 9–40 | preço pago |

Exemplo: poção com d = 0,10 → round(13,5) = **14**; Gibão com d = 0,05 → round(33,25) = **33**.

### 4.6 Tributo de povo poupado (V5, V22)

`EV_corpo = ḡ_c + c_eq · V̄_eq + Σ_m p_m · V_m`; `G_trib = max(0, round(τ · EV_corpo) − V_mat)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| ḡ_c | float | ≥ 0 | ouro médio do corpo **já com** k_ouro_abate |
| c_eq | float | 0–0,2 | chance de equipamento do corpo |
| V̄_eq | float | 25–45 | V médio do equipamento tier 1 sorteável |
| p_m, V_m | float, int | 0–1, 2–16 | chance e V de cada material do corpo |
| τ | float | 0,6–1,2 (padrão **0,8**, V22) | fração do valor do corpo paga pelo poupado |
| V_mat | int | 2–16 | V do material do povo garantido |
| G_trib | int | ≥ 0 | ouro do tributo |

Exemplo (orc hipotético, ḡ_c = 12): 12 + 0,10·45 + 0,6·8 = 21,3 → round(0,8·21,3) = 17 − 8 = **9 de ouro + 1 material**. O equipamento entra no EV por V, mas o tributo nunca entrega equipamento. Povos hostis só aparecem depois do 15 (bestiário §3.8): no modelo até o 15 o tributo vale **0/h**.

### 4.7 Retenção por faixa e saldo

`R_f = 1 − S_f / F_f`; `B_15 = B_0 + Σ_f (F_f − S_f) · t_f`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| F_f, S_f | float | ≥ 0 | ouro/h que entra e sai na faixa f |
| t_f | float | h | tempo na faixa (3.4) |
| R_f | float | alvo **0,25–0,45** | retenção |
| B_0 | int | 0 | ouro inicial |
| B_15 | int | alvo 1 100–1 900 | saldo ao chegar ao nível 15 |

Recalculado em 2026-12-03 para as 10 h (V19 corrigida). As taxas por hora de combate (abates/h, golpes, mortes, poções) não mudam; o que muda é o tempo em cada faixa, que dilui as fontes e sumidouros **finitos** (missões únicas, catálogo tier 1) e alonga o acúmulo.

**Fontes por faixa (ouro/h, k = 0,65):**

| Fonte | A | B | C |
|---|---|---|---|
| Moedas (4.1) | 90·0,9·0,65 = 53 | 90·4,4·0,65 = 257 | 70·7,1·0,65 = 323 |
| Materiais (4.2, ~60% vendido) | 10 | 50 | 60 |
| Missões únicas (165 até o nível 5 + Guarda) | 105/1,25 = 84 | 60/3,25 = 18 | 0 |
| Quadro (sessão de 2 h; 15·L/2) | 15 | 55 | 95 |
| Caixas e baús | 0 | 0 | 20 |
| **F** | **162** | **380** | **498** |

**Sumidouros por faixa (ouro/h):**

| Sumidouro | A | B | C |
|---|---|---|---|
| Conserto (4.3) | 45 (h_a 1,5; h_r 0,5; T 1) | 72 (2; 1; T 1) | 126 |
| Morte | 5 | 10 | 30 (2 mortes) |
| Ilsa (4.4) | 0 | 10 | 20 |
| Poções | 30 (2/h) | 60 (4/h) | 75 (5/h) |
| Tier 1 e clima (3.5, finito) | 40/1,25 = 32 | 100/3,25 = 31 | 60/5,5 = 11 (Capa/Capuz) |
| Taxas de ofício | 0 | 20 | 40 |
| Pet | 0 | 15 | 15 |
| **S** | **112** | **218** | **317** |
| **R = 1 − S/F** | **0,31** | **0,43** | **0,36** |
| Saldo acumulado (F − S)·t | 50·1,25 = 62 | 62 + 162·3,25 = 589 | 589 + 181·5,5 = **≈ 1 590** |

Todas as faixas ficam dentro de 0,25–0,45 e B_15 ≈ 1 590 cai no novo alvo 1 100–1 900. **Por que k caiu de 0,7 para 0,65:** com 10 h e k = 0,7 as faixas dariam R 0,33/0,46/0,39 (B passa do teto, porque o catálogo tier 1 finito se dilui em 3,25 h) e B_15 ≈ 1 790. Sem multiplicador (k = 1,0): R 0,41/0,58/0,53 e B_15 ≈ 3 030. **Por que o alvo de B_15 subiu de 700–1 300 para 1 100–1 900:** são 10 h de jogo, não 6; mantê-lo exigiria k < 0,6 e moedas de abate quase simbólicas na faixa A. A sobra a mais é absorvida pela evolução mais cara (4.8). A faixa B continua a mais apertada contra o teto (0,43); é ela que os testes 8.10–8.11 vigiam.

**Horas para comprar (taxa líquida F − S):**

| Compra | Preço | Faixa | Horas | Sessões de 2 h |
|---|---|---|---|---|
| 1ª arma tier 1 | 40 | A (50/h) | 0,80 | 0,4 |
| Corpo + cabeça tier 1 | 60 | B (162/h) | 0,37 | 0,2 |
| Respec | 100 | B | 0,62 | 0,3 |
| Capa + Capuz | 60 | C (181/h) | 0,33 | 0,2 |
| Tratar 50 de Exposição (Exposto → 0) | 250 | C | 1,38 | 0,7 |
| Evolução de classe (do zero) | 500 | C | 2,76 | 1,4 |

### 4.8 Custo de evolução de classe (V33)

`B_pós = B_15 − C_evo`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| B_15 | int | 1 100–1 900 (alvo) | saldo ao chegar ao nível 15 (4.7) |
| C_evo | int | 300–700 (padrão **500**) | ouro pago ao Mestre de Classes para evoluir (V33) |
| B_pós | int | 400–1 600 | reserva depois de evoluir |

Faixa de saída: mínimo 1 100 − 700 = 400, máximo 1 900 − 300 = 1 600; nunca negativo, porque a evolução só é oferecida com ouro ≥ C_evo. Exemplo: B_15 = 1 590, C_evo = 500 → B_pós = **1 090**, que cobre o primeiro conserto de tier 2 e as taxas de forja da faixa seguinte. No piso (B_15 = 1 100) sobram 600. Quem chega ao 15 com menos de 500 junta a diferença em no máximo ≈ 2,8 h na faixa C (181/h). **Por que 500 e não 300 (2026-12-03):** com 10 h o saldo no 15 subiu de ≈ 1 050 para ≈ 1 590; 300 deixaria ≈ 1 290 sem destino na entrada do 15–20. 500 mantém a evolução em ≈ 1/3 do saldo, como antes (300/1 050 ≈ 0,29; 500/1 590 ≈ 0,31).

**`k_ouro_abate` = 0,65 (recalculado para 10 h).** Sensibilidade: k = 0,6 → R 0,29/0,40/0,33, B_15 ≈ 1 380; k = 0,7 → R 0,33/0,46/0,39, B_15 ≈ 1 790 (passa do teto na faixa B). A faixa segura é 0,6–0,68 (k = 0,69 já põe R_B em 0,45).

## 5. Edge Cases

- **Conserto sem ouro para tudo:** "Consertar tudo" recusa a transação inteira e mostra quanto falta; o jogador conserta item a item (D16). Item a item com ouro parcial: conserta os pontos que der (`floor(ouro / (0,2·T))`) e cobra só eles.
- **Ilsa com ouro parcial:** trata `floor(ouro/5)` pontos (D22, "com o ouro que o jogador tiver"); com < 5 de ouro a opção aparece desabilitada com "Faltam N de ouro".
- **Quem nasceu com Graça na Ilsa:** a opção de tratamento não aparece; não há sumidouro de Exposição para ele.
- **Venda que daria 0 de ouro** (ex.: 1 madeira): o diálogo mostra "0 de ouro" e pede confirmação; confirmada, o material sai e nada entra (não há troco fracionário guardado).
- **Venda acima da cota:** o preço por unidade cai para `s_sat` a partir da 41ª unidade do material no dia; um lote que cruza a cota é calculado com as duas partes (4.2).
- **Material reservado por missão ativa:** venda recusada para as unidades reservadas (itens §5).
- **Compra sem espaço ou peso:** recusada inteira, nenhum ouro sai.
- **Desconto de reputação muda entre abrir a loja e comprar:** vale o desconto no tick em que o servidor processa a compra; o preço mostrado se atualiza.
- **Teto de 999 999:** ouro acima do teto não é coletado; a moeda fica no chão com reserva e o jogador vê "Bolsa cheia de ouro".
- **Morte sem ouro:** o desgaste de morte reduz a durabilidade normalmente; o conserto fica pendente. Não há dívida.
- **Item quebrado (0) e sem ouro:** o jogador pode lutar com a ferramenta grátis ou com o tier 1 mais barato; o sem-dinheiro nunca trava (piso: as ferramentas de graça e a 1ª arma de classe inicial).
- **Rendido sem escolha em 20 s:** conta como poupar (bestiário §3.8); o tributo cai no chão com reserva.
- **Venda em massa por bot/alt:** a cota é por personagem; alts somam cotas. Telemetria (8.9) vigia contas com venda > 3 cotas/dia.
- **Troca entre jogadores:** move ouro sem criar nem destruir; não entra em F nem em S. Regras em 3.8; falha de espaço, peso ou ouro em qualquer lado cancela tudo.
- **Nível 15 sem ouro para evoluir:** o Mestre de Classes mostra "Faltam N de ouro" e o jogador segue na classe inicial, ganhando XP normalmente (a XP não se perde).

## 6. Dependencies

| GDD | Este GDD usa | Esse GDD usa daqui |
|---|---|---|
| `itens.md` | catálogo de materiais e V (§3.8), lista da loja (V18, §3.12), o que o tributo entrega (§3.13), `g`, `M` de 4.5 | preços de loja, fator de venda e fórmula por lote, τ e tributo, conserto (itens §3.12, §4.5, §4.8 citam este GDD) |
| `bestiario-e-ecologia.md` | mistura de spawn por zona, `GOLD_DROP` por criatura, rendição (§3.8), caixas e baús (§3.6) | `k_ouro_abate`, orçamento de caixas e baús (3.7) |
| `npcs.md` | desconto de reputação d, diálogo e horário do Otávio, Bruno, Ilsa | preços (3.3), mensagens de saturação e de falta de ouro (5) |
| `missoes.md` | ouro das únicas e do quadro | orçamento de ouro de missão (3.7) |
| `oficios-e-producao.md` | taxas de bancada/forja, desencaixe, receitas que consomem material | orçamento de taxas (3.7); materiais com saída para o fator de venda |
| `pets.md` | comida comprada | orçamento de comida (3.7) |
| `construcoes.md` | fogueira (cozinhar grátis, alternativa à comida comprada) | — (só alternativa) |
| `classes.md` | Exposição (D22), respec (100) | preço da Ilsa e do respec como sumidouros (4.4, 3.3) |
| `historia-e-progressao.md` | meta de 10 h até o 15 (V19 corrigida, 2026-12-03), XP por nível, `f_missões` | tempos por faixa (3.4) para validar |
| `design/ux/interface-e-componentes.md` | janela de loja e de venda | preço final, aviso de "0 de ouro" e de cota |

## 7. Tuning Knobs

| Knob | Padrão | Faixa segura | Efeito |
|---|---|---|---|
| `k_ouro_abate` | 0,65 | 0,6–0,68 | maior fonte; > 0,68 passa R 0,45 na faixa B |
| `GOLD_DROP` por criatura | `items.gd:14-16` | ±30% por criatura | equilíbrio entre zonas |
| `s` (fator de venda) | 0,25 | 0,15–0,35 | valor do material; alto vira fonte grande e empurra coleta pura |
| `s_sat` | 0,10 | 0–0,15 | teto de farm de coleta |
| Cota diária por material | 40 | 20–80 | quando a saturação começa |
| Preço de poção | 15 | 12–20 | maior sumidouro recorrente das faixas A e B |
| Preços tier 1 (arma/corpo/cabeça) | 40/35/25 | ±30% | ritmo da 1ª compra (horas em 4.7) |
| Ferramentas | 10/15/20 | 5–30 | só reposição |
| Conserto por ponto (D16) | 0,2 | fixo por D16 (mudança é emenda) | — |
| Ilsa por ponto (D22) | 5 | fixo por D22 (mudança é emenda) | — |
| τ (tributo) | 0,8 | 0,6–1,2 | <1 tenta a executar; >1 premia poupar |
| Desconto de reputação d | 0/0/5/10% | 0–15% no topo | valor da reputação com a Vila |
| Alvo de R | 0,25–0,45 | 0,2–0,5 | aperto geral da economia |
| Alvo de B_15 | 1 100–1 900 | 900–2 200 | reserva ao evoluir |
| C_evo (evolução, V33) | 500 | 300–700 | peso do marco do 15; > 700 deixa o piso de B_15 com reserva < 400 |
| Distância de troca | 5 m (cancela a 8 m) | 3–10 m | facilidade de abrir troca na Vila |
| Pilhas por lado na troca | 6 | 4–12 | tamanho da troca |
| Alerta de troca desigual | 300 de ouro | 200–1 000 | sensibilidade da vigia de alt/RMT |

Todos em dados (recurso externo de economia), não no código.

## 8. Acceptance Criteria

1. **Moedas:** em 10 000 abates simulados de lobo com k = 0,65, a média fica em 3,67 ± 0,1 (valores 2, 3, 3, 4, 5, 5 para U = 3…8) e nenhum abate paga fora de [2, 5] (round(3·0,65) a round(8·0,65)).
2. **Venda por lote:** teste por tabela: 22 peles + 16 couros + 10 madeiras na cota pagam 62; 100 madeiras com cota zerada pagam 32; 1 madeira paga 0 e pede confirmação.
3. **Saturação:** a 41ª unidade de um material no mesmo dia paga `s_sat`; o contador zera à meia-noite do servidor (teste com relógio injetado).
4. **Loja:** os preços batem com 3.3 nas 4 faixas de reputação (4.5); nada de tier 2, circuito, Relíquia, material ou Unguento está à venda; a 1ª ferramenta de cada tipo custa 0 e a 2ª custa a tabela.
5. **Conserto:** `C_cons` bate com 4.3 para tier 1 e 2, com e sem `data.dur_max`; "Consertar tudo" sem ouro suficiente não cobra nada.
6. **Ilsa:** com 23 de ouro e Exposição 40, tratar tudo trata 4 pontos e cobra 20; personagem com Graça não vê a opção.
7. **Atomicidade:** em toda transação de NPC, uma falha injetada na gravação do item deixa o ouro igual (teste de integração com o store).
8. **Ouro nunca negativo** em 10 000 transações aleatórias simuladas.
9. **Telemetria:** o servidor registra por personagem e por faixa: ouro ganho por fonte, ouro gasto por sumidouro, saldo ao chegar ao nível 15 e vendas acima da cota.
10. **Retenção (simulação):** um bot com as hipóteses de 3.4 chega ao nível 15 em 9–11 h (≈ 1,25 / 3,25 / 5,5 h por faixa) com R de cada faixa em 0,25–0,45 e B_15 em 1 100–1 900.
11. **Retenção (playtest):** em ≥ 5 playtests até o nível 15, mediana de R por faixa em 0,25–0,45; se R_B > 0,45 em 3 ou mais, baixar `k_ouro_abate` para 0,65 e repetir.
12. **Ninguém trava:** em playtest, nenhum jogador fica > 10 min sem conseguir consertar a arma ou sem arma utilizável por falta de ouro.
13. **Troca:** fora da área segura da Vila a opção não aparece; mudar a oferta depois de travar zera as duas confirmações; com o inventário do receptor cheio, a troca confirmada não move nada; item de missão não pode ser posto na janela; o ouro somado dos dois é igual antes e depois.
14. **Evolução:** com 499 de ouro o Mestre de Classes recusa e mostra "Faltam 1 de ouro"; com 1 590, evoluir deixa 1 090.
