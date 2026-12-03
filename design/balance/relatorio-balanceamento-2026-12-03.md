---
status: proposta aplicada aos GDDs (números provisórios), aguarda playtest
date: 2026-12-03
simulador: tools/balance/simular.py (Python 3 puro, semente 20261203)
---

# Relatório de balanceamento — região inicial, níveis 1–15

> **Isto é simulação de papel, não teste no jogo.** O simulador lê os números dos GDDs e de
> `src/shared/*.gd`, joga lutas inteiras em passos de 25 ms com sorteio de semente fixa e soma
> tempo, XP e ouro. Ele não tem mapa, pathfinding, rede de verdade, inteligência de matilha nem
> jogador humano. Os resultados mostram **onde os números brigam entre si**; quanto tempo o 15
> leva de fato só o playtest e a telemetria (`economia.md` §8.9) dizem.

Como rodar: `python3 tools/balance/simular.py` (com os ajustes), `--antes` (números anteriores),
`--saida arquivo.md`, `--set caminho=valor` para explorar um knob.

## 1. Alvos

| Alvo | Valor | Origem |
|---|---|---|
| Tempo até o 15 | 10 h, tolerância ±15% (8,5–11,5 h) | V19 corrigida; pedido do dono |
| Horas por faixa (referência) | 1,25 / 3,25 / 5,5 h (1–5 / 5–10 / 10–15) | `economia.md` §3.4 (modelo, não decisão) |
| XP de missões | ~metade das 10 500 até o 15 | `historia-e-progressao.md` §4 |
| Retenção R = 1 − S/F | 0,25–0,45 por faixa | `economia.md` §4.7 (o pedido escreveu "sumidouro/fonte"; usei a definição do GDD dono) |
| Saldo no 15 (B_15) | 1 100–1 900; evolução 500 | `economia.md` §4.7–4.8 |
| TTK entre classes | nenhuma a mais de ±20% da média na mesma zona | pedido do dono |
| Rolamento | viável contra o preparo de 0,45 s do lobo com 100 ms de latência | pedido do dono; bestiário §4 |
| Coleta, pet | coleta pura não rende mais ouro que caçar; pet não carrega o dono | pedido do dono |

Não mudou: D1–D26 (inclusive o ouro e a XP das 5 missões do D26), curva `100 × nível`, V18
(Otávio compra a 25%), D16 (conserto 0,2), D22 (Ilsa 5 por ponto, queda de 60/h), evolução 500.

## 2. O modelo em uma página

- **Jogador:** Vagante sem Graça (porrete, cadeia de 3 golpes, estamina 14/s com atraso 0,6 s,
  Golpe firme, Fôlego, Lâmina carregada a partir do nível 8) e Vagante com Graça (cajado,
  projétil com preparo 0,18 s, mana 3/s e Calma 9/s, Centelha, Alento). Pontos de skill 1 por
  nível. Equipamento: kit do código; corpo + cabeça no nível 6; +2 de ataque e defesa 6 na faixa C.
- **Inimigos:** `fauna.gd`, `wolf.gd` e bestiário §3.5/§4 (nível por zona com peso 2× embaixo,
  matilhas, alfa +30%, Marcados 12% na zona 4, preparo por espécie, acerto no fim do preparo
  com tolerância 1,15). Raposa e corvo, sem atributos no GDD, entraram como bichos pequenos que fogem.
- **Esquiva:** reação humana ~ Normal(0,24 s; 0,05), 100 ms de ida, tick de 60 Hz, 35% dos avisos
  chegam durante uma trava de até 0,15 s; o atirador recua (kite) com chance que cai com o tamanho
  do bando; o corpo a corpo às vezes só dá um passo para trás.
- **Ritmo (a hipótese que mais pesa):** 12/16/20 s andando até o próximo alvo nas zonas da faixa
  A/B/C, 2 s de saque, metade dos jogadores bebe poção em vez de descansar abaixo de 50% de vida,
  descanso até 70%. Isso dá ~200 abates/h de caça ("jogador típico"; o farmador ótimo faz ~260).
- **Missões:** D26 (fixas), 7 passos de história nos níveis 7–14 e 8 secundárias nos níveis 2–6
  pela fórmula de `missoes.md` §4, 2 contratos por sessão de 2 h; 5–12 min fora de combate por
  missão e 5 min de vila por hora de caça.
- **Economia:** moedas `round(U(min,max) × k)`, venda de 60% dos materiais com cota diária, conserto
  por golpe dado e recebido, loja finita, Ilsa só pelo excesso de Exposição sobre a queda de 60/h,
  taxas de ofício e comida de pet como os orçamentos de `economia.md`.

## 3. Resultados antes → depois

### 3.1 Progressão 1→15 (média dos dois nascimentos)

| Faixa | Alvo (h) | Antes (h) | Depois (h) | Abates/h de caça antes → depois | XP/abate antes → depois | Mortes |
|---|---|---|---|---|---|---|
| A 1–5 | 1,25 | 1,4 | 1,35 | 192 → 200 | 1,1 → 1,2 | 0 → 0 |
| B 5–10 | 3,25 | 3,0 | 4,15 | 220 → 209 | 4,6 → 3,0 | 0 → 0 |
| C 10–15 | 5,5 | 3,1 | 4,85 | 243 → 212 | 7,3 → 4,4 | 0 → 0 |
| **Total** | **10** | **7,55** (−25%, fora) | **10,35** (+3,5%, dentro) | | | |

Sensibilidade ao ritmo (depois): jogador 40% mais rápido entre lutas → 8,7 h; 50% mais lento → 12,4 h.
Antes: 6,3 / 7,6 / 9,1 h.

Missões dão ≈ 5 780 XP (55%) e ocupam ≈ 4,1 h; a faixa A é quase só missão (930 de 1 000 XP).

### 3.2 Economia (média da população, q = 0,5)

| Faixa | F/h antes → depois | S/h antes → depois | R antes → depois | Saldo antes → depois |
|---|---|---|---|---|
| A | 216 → 146 | 39 → 40 | 0,82 → **0,73** (tutorial, ver §5) | 249 → 145 |
| B | 807 → 310 | 139 → 179 | 0,83 → **0,42** | 2 269 → 687 |
| C | 1 072 → 417 | 247 → 298 | 0,77 → **0,29** | 4 844 → **1 265** |

B_15 antes ≈ 4 840 (2,5× o teto); depois ≈ 1 265 (sem Graça 1 166, com Graça 1 365), 765 depois de evoluir.
Composição da faixa C depois: moedas 147/h, materiais 156/h, missões 94/h, caixas 20/h; conserto 250/h,
taxas 40/h, Ilsa 8/h (17/h para quem é sem Graça).

### 3.3 Combate

**TTK por abate em luta hostil (s) e dano por luta, Vagantes:**

| Zona (nível) | Sem Graça antes → depois | Com Graça antes → depois | Desvio da média antes → depois | Dano/luta sem G / com G (depois) |
|---|---|---|---|---|
| 5 Campos (3) | 0,9 → 1,0 | 1,5 → 1,9 | ±28% → ±29%* | 2 / 1 |
| 2 Orla (3) | 1,3 → 1,7 | 1,4 → 1,9 | ±3% → ±5% | 10 / 3 |
| 3 Floresta (7) | 1,5 → 2,4 | 2,2 → 3,0 | ±18% → ±12% | 15 / 16 |
| 6 Colinas (8) | 2,1 → 3,2 | 3,3 → 4,3 | ±21% → ±15% | 11 / 6 |
| 4 Pinheiral (12) | 1,7 → 2,5 | 2,6 → 3,5 | ±20% → ±17% | 37 / 42 |

\* Nos Campos o único hostil é a cobra e o TTK é ~1 s; o desvio relativo é ruído de luta de um golpe.

**Evoluções no nível 15, Pinheiral:**

| Classe | TTK antes (desvio) | TTK depois (desvio) |
|---|---|---|
| Guerreiro | 1,0 s (−34%, fora) | 1,7 s (−15%) |
| Arqueiro | 1,7 s (+13%) | 2,1 s (+10%) |
| Mago | 1,3 s (−12%) | 2,0 s (+2%) |
| Curador | 2,5 s (+64%, fora) | 2,3 s (+17%) |
| Invocador | 1,1 s (−30%, fora) | 1,7 s (−13%) |

**Rolamento × preparo (100 ms de ida, reação média 0,24 s):**

| Preparo | Sem compensação de latência | Com compensação (aplicada) |
|---|---|---|
| Enxame 0,35 s (antes) | 1% | 31–45% |
| Enxame 0,40 s (depois) | 9–13% | 62–81% |
| Lobo 0,45 s | **31–45%** | **86–97%** |
| Padrão 0,5 s | 62–81% | 97–100% |
| Javali 0,8 s, urso 1,0 s | 100% | 100% |

Faixas = média com travas … sem trava. O GDD dizia "≥ 0,22 s de reação" contando só a ida; o
comando também precisa voltar ao servidor, o que come mais 100 ms.

### 3.4 Clima (efeito médio ponderado pela frequência da zona, depois)

| Zona | TTK vs limpo (sem G / com G) | Dano tomado vs limpo | Estado que mais mexe |
|---|---|---|---|
| 2 Orla | −0,5% / +0,2% | ~0 / +13%† | chuva −9% (percepção menor = pulls mais curtos) |
| 5 Campos | 0% / 0% | 0 / +1% | — |
| 3 Floresta | −1,0% / −1,5% | +3% / +2% | neblina −4 a −6% |
| 6 Colinas | −0,2% / −2,4% | 0 / +10% | vento −5% |
| 4 Pinheiral | −3,5% / +0,3% | +8% / −8% | cinza −5% (sem G, Lâmina ×1,1) |

† Amostra pequena (160 encontros por estado, poucos hostis na Orla).
O clima move o TTK em no máximo ~5% por estado e ~3,5% na média: as lutas são curtas e o recurso
quase nunca acaba no meio de uma. Não empilha castigo num nascimento só (a cinza ajuda o sem Graça e
pesa pouco na Calma do com Graça).

### 3.5 Exposição (sem Graça) × Ilsa (depois)

| Faixa | Mortes/h | Usos de circuito/h | Exposição/h | Queda/h | Custo Ilsa/h |
|---|---|---|---|---|---|
| A | 0 | 0 | 0 | 60 | 0 |
| B | 0 | 36 | 36 | 60 | 0 |
| C | 0 | 63 | 63 | 60 | ≈ 17 (≈ 4% do F do sem Graça) |

A Carga (5 por abate + cristais) limita a Lâmina a ~40–65 usos/h, perto da queda natural de 60/h:
quem usa circuito sem morrer fica estável. Cada morte custa 50 de ouro na Ilsa (10 pontos × 5) se
não decair. O sem Graça termina o 15 com ≈ 200 de ouro a menos que o com Graça.

### 3.6 Pets (lobo, depois)

| Dono / pet | DPS do pet / DPS básico do dono | TTK com pet | Dano tomado com pet |
|---|---|---|---|
| 7 / 1 | 16% | −18% | −33% |
| 12 / 4 | 18% | −14% | −25% |
| 15 / 10 | 28% | −27% | −46% |
| 15 / 20 (teto) | 48% | −32% | −62% |

Domado no 6, o pet chega ao nível ~8 quando o dono chega ao 15 (metade da XP de abate, D25). Fome
200/h = 5 carnes/h; a caça solta ~135 carnes/h, então comida não custa ouro (custo de oportunidade
≈ 4 ouro/h). O pet **não carrega o dono** até o 15; o efeito maior é tanque (absorve ~30% dos golpes).

### 3.7 Estratégias degeneradas

| Estratégia | Antes | Depois |
|---|---|---|
| Coleta pura, 4 h/dia (ouro/h) | 190 (> 177–825 líquidos de caça) | 108 (< 119–131 líquidos de caça) |
| Coleta, 1ª hora do dia | 236 | 168 (bônus da cota cheia, ≈ 100/dia) |
| Pet carregando o dono | não (≤ 28% do DPS no 15) | não |
| Farmar missão: ouro de únicas | ≈ 1 050 (2,6× o orçamento) | ≈ 470 (orçamento 500) |

## 4. Ajustes feitos

| # | Valor antigo → novo | Arquivo § | Motivo |
|---|---|---|---|
| 1 | `k_vida` e `k_dano` de quem revida ou ataca: — → **1,5 / 1,5** (novos) | `bestiario-e-ecologia.md` §4, §7 | Luta de 1–2 s tirando 3–7% da vida, nenhuma morte em 10 h; com 2,0 de dano o com Graça leva um penhasco no Pinheiral (3,6 mortes na faixa C) |
| 2 | `k_xp_abate` 0,10 → **0,075** | bestiário §4, §7 | ~200 abates/h davam o 15 em 7,5 h |
| 3 | XP por nível do bicho 0,15 → **0,08** | bestiário §4, §7 | A XP por abate crescia 1,6× de B para C e encurtava a faixa C |
| 4 | Piso de XP: 0 → **1** | bestiário §4 | Com k baixo coelho, pássaro e esquilo davam 0 |
| 5 | Preparo dos "demais enxames" 0,35 → **0,40 s** | bestiário §4 | Rolamento a tempo em ≤ 45% mesmo com compensação |
| 6 | `k_ouro_abate` 0,65 → **0,16** (faixa segura 0,6–0,68 → 0,14–0,17) | `economia.md` §1, §4.1, §4.8, §7, §8 | Moedas eram ~60% do F; R 0,75–0,85 |
| 7 | `GOLD_DROP` javali 5–12 → **3–8** | economia §4.1 | Maior fonte da faixa B (50% das Colinas), que tem poucos sumidouros |
| 8 | `s_sat` 0,10 → **0,05** | economia §3.6, §4.2, §7, §8 | Coleta pura rendia mais que caçar |
| 9 | Comida de pet comprada 10–20/h → **0** | economia §3.3, §3.7; `pets.md` §6 | Ninguém vende comida (V18); era sumidouro fantasma |
| 10 | Orçamento de missões únicas ≤ 400 → **≤ 500** | economia §3.7 | D26 165 + história ≈ 210 + secundárias ≈ 100 |
| 11 | Alvo de R vale em todas as faixas → **só B e C**; A = saldo 100–250 | economia §1, §4.7, §8.10 | A é tutorial: o ouro vem do D26 aprovado e não há o que comprar |
| 12 | Tabelas de faixas (§3.4) e de fontes/sumidouros (§4.7) → valores simulados | economia §3.4, §4.7, §4.8 | O modelo de 90/90/70 abates/h e 2–5 poções/h não sai dos números dos GDDs |
| 13 | `g` de missão: história 12 → **4**, secundária 8 → **3** | `missoes.md` §4, §7 | Únicas pela fórmula davam ≈ 1 050 de ouro, 2,6× o orçamento |
| 14 | Taxa de estação da vila: — → **3 de ouro por produção** | `oficios-e-producao.md` §3.8, §7 | O orçamento de 20–40/h de economia não tinha preço; sem ele R_B = 0,49 |
| 15 | Guerreiro ataque 14 + 2/nível → **12 + 1,5/nível** | `classes.md` F9 (nova), §7 | TTK −34% da média no 15 |
| 16 | Arqueiro ataque por nível 1 → **1,25** | classes F9 | +13–17% depois dos outros ajustes |
| 17 | Curador ataque 8 + 1/nível → **16 + 1,5/nível** | classes F9 | TTK +64% no 15 (ver pergunta 1) |
| 18 | Vagante com Graça recarga 0,8 → **0,75 s** | classes F9 | 18–28% mais lento que o sem Graça nas mesmas zonas |
| 19 | Evolução em classes §3.5: 300 → **500** | classes §3.5 | Estava desatualizado frente a economia §4.8 (dono) |
| 20 | Exemplo de garoa ×0,85 → **×0,9** | classes F1b | Valor dono é de habilidades §3.8 |
| 21 | Espírito lobo 60% → **35% do ataque** por mordida | `habilidades-e-efeitos.md` §3.7 | Invocador −30% da média |
| 22 | Compensação de latência da esquiva: — → **aceita até 150 ms** (regra 5 d) | habilidades §3.1 | Sem ela o Rolamento contra o lobo sai a tempo em 31–45% |
| 23 | Teto dos multiplicadores de clima na tabela de knobs 0,8 → **0,75** | habilidades §7 | Igualar à regra 2 de §3.8 |
| — | Referências atualizadas | `historia-e-progressao.md` §4, `systems-index.md` §4.3 e tabela de decisões | Citavam `k_xp_abate` 0,10 e `k_ouro_abate` 0,65 |

O código (`fauna.gd`, `wolf.gd`, `game_classes.gd`, `skills.gd`, `items.gd` GOLD_DROP) **não foi
alterado**; os GDDs passam a pedir esses valores. `attack_per_level` fracionário pede `round` no código.

## 5. O que não fecha e por quê

1. **Horas por faixa:** total dentro (10,35 h), mas B sai ~28% acima do modelo antigo (4,15 h vs
   3,25) e C ~12% abaixo (4,85 vs 5,5). Com a curva `100 × nível` fixa e metade da XP em missões, só
   uma XP por abate quase igual entre B e C deixaria C mais longa; isso tiraria o motivo de caçar
   bicho de nível mais alto. Aceitei e troquei a tabela de referência da economia pela simulada.
2. **R da faixa A = 0,73:** o ouro dela é quase todo do D26 (aprovado) e não há o que comprar. Não
   dá para fechar sem mexer no D26 ou criar um sumidouro artificial no tutorial; mudei o alvo de A
   para saldo (100–250).
3. **R de B depende das taxas de ofício** (0,42 com, 0,49 sem). Se a taxa de estação não entrar,
   baixar `k_ouro_abate` para 0,14.
4. **Poções e mortes não aparecem** na simulação, nem com os inimigos 50% mais fortes: a vida volta
   1/s andando entre lutas. O modelo antigo contava 30–75 ouro/h de poções e 2 mortes/h na faixa C.
   Se o playtest mostrar mortes e poções, o R cai (lado seguro), mas o "sumidouro de risco" que a
   economia imaginava não existe nos números atuais.

## 6. Riscos e o que o modelo não captura

- **Ritmo entre lutas** é hipótese e move o total de 8,7 a 12,4 h. `k_xp_abate` e `k_ouro_abate`
  devem ser recalibrados com abates/h medidos (o simulador aceita `--set fator_ritmo=…`).
- **Jogador competente:** o simulado escolhe bem o alvo, recua, rola e bebe poção na hora certa.
  Jogador novo toma mais dano; o penhasco da entrada do Pinheiral (matilhas de 3–5, urso 11–15) para
  quem tem Graça e 171 de vida no nível 10 é o lugar mais provável de mortes reais.
- Não modelado: grupo e divisão de XP/loot, competição por spawn e pressão de caça entre jogadores,
  alarme e fuga em cadeia, autômatos e Marcados com regra de alvo (V6), rendição (só depois do 15),
  Giro/área, Brecha de flanco, controle (atordoar, prender), terreno, tier 2 feito por jogador,
  respec, troca entre jogadores, sonhos e reputação.
- Raposa e corvo não têm atributos no GDD; usei valores de bicho pequeno.
- `cenario-e-mapa.md` §3.7 diz que a garoa não mexe no combate e `habilidades-e-efeitos.md` §3.8
  diz estamina ×0,9: o simulador seguiu o dono (habilidades); o cenário precisa ser corrigido pelo dono dele.
- Código × GDD: estamina 10/s no código e 14/s no GDD; poção do lobo 35% (`wolf.gd`) e 10% no
  bestiário; pet sem vida no código. O simulador usa os GDDs.

## 7. Perguntas para o dono (dependem de gosto)

1. **Curador:** "dano baixo" é identidade ou só um número? (a) **Curador a +17% da média, como
   aplicado (recomendado):** joga sozinho até o 15 e além; (b) voltar a 8 + 1/nível e aceitar que ele
   leve ~1,6× mais tempo para matar sozinho, compensando com bônus de XP em grupo; (c) meio-termo 12 + 1,25/nível (≈ +35%).
2. **Moedas de bicho quase simbólicas** (lobo paga 0 ou 1, urso 2–5): (a) **manter (recomendado)**,
   a vila é pobre e o ouro vem do couro e das missões; (b) moedas maiores com um sumidouro recorrente
   novo na faixa B (ex.: taxa de estábulo do pet, ração no Otávio, que mexe em V18).
3. **Esquiva contra o lobo:** (a) **compensação de latência no servidor (aplicado, recomendado):**
   o lobo continua rápido e expressivo; (b) sem compensação, preparo do lobo 0,45 → 0,55 s (mais fácil
   de ler, menos ameaçador).
4. **Clima:** hoje muda o TTK em ≤ 5%. Se a intenção de V12 é o jogador **sentir** o clima, dá para
   subir até o teto de 0,75 (ex.: neblina reduzindo o alcance de mira assistida a ×0,75); se é sabor, fica.
5. **Dureza:** mesmo com os inimigos 50% mais fortes ninguém morre na simulação. Mais dano (×2)
   cria mortes, mas concentra todas no com Graça na entrada do Pinheiral. Vale suavizar essa entrada
   (matilhas de 2–4 no nível 10–11) antes de endurecer o resto.
