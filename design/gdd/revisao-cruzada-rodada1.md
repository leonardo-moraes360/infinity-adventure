---
status: revisão (brainstorm rodada 1)
date: 2026-12-03
owner: creative-director
escopo: 13 GDDs-rascunho da rodada 1 (12 em design/gdd/ + design/ux/interface-e-componentes.md)
base não reaberta: docs/design/sistemas-de-personagem.md (D1–D26), docs/design/regiao-inicial.md, design/game-brief.md, docs/arte/GUIA_DE_ESTILO.md
---

# Revisão cruzada: rodada 1 dos GDDs

Revisão no espírito de `/review-all-gdds`, feita à mão. Nenhum GDD foi editado. As resoluções
abaixo são **recomendações**; onde mexem numa decisão aprovada (D1–D26) ou dependem de gosto,
isso está marcado.

Legenda de gravidade: **A** = bloqueia implementação ou contradiz decisão aprovada; **B** = dois
GDDs dão números/regras diferentes para a mesma coisa; **C** = atrito menor, de redação ou
de borda.

## 1. Veredito por GDD

| GDD | Veredito | Motivo principal |
| --- | --- | --- |
| `systems-index.md` | AJUSTAR | Economia supõe ~4 h até o 15 (historia supõe ~10 h); números de poção do bestiário divergem; donos de Exposição/Carga/circuito repartidos em 3 GDDs. |
| `historia-e-progressao.md` | AJUSTAR | Cap. 3 em 8–12 cai abaixo da faixa do Pinheiral (10–15); recompensa do Cinzento com nome próprio ("Coração de Cinza") diferente do bestiário e da regiao; muda a missão da Marta (D26). |
| `missoes.md` | CONFLITO | Muda a Marta aprovada em D26; contrato de doma para o curral esbarra em "um pet por personagem" (D25); até 10 missões rastreadas contra 3 da UX; Cinzento renasce a cada 30 min, o que quebra a festa da vila (npcs). |
| `npcs.md` | AJUSTAR | Festa "quando o Cinzento cai" com chefe que renasce em 30 min; usa os 4 períodos do `DayClock`, que não batem com a noite de `SpawnTables`; dono da janela de conversa disputado com missoes e UX. |
| `classes.md` | AJUSTAR | "Básico sem Graça sem preparo" contra 140 ms de antecipação em personagens; "fôlego" (mecânica) colide com Fôlego (skill D5); assinaturas só existem depois do 15, fora do slice. |
| `habilidades-e-efeitos.md` | CONFLITO | Hit-stop 40–140 ms contra 50–90 ms em personagens; "Estilhaço" (combo do Mago) colide com o Estilhaço do roteiro e com bichos Estilhaçados; F1 de dano não inclui cadência (classes F2) nem assinaturas. |
| `itens.md` | CONFLITO | Raridade "Marcado" colide com Marcados (bestiário) e Marca (Invocador); drop de poção 12%/6% contra 10%/0% do bestiário; Relíquia em vermelho como "único acento" contra a UX (ciano é o único acento); "Tosco" abaixo do piso "comum" de D13; materiais do bestiário sem saída. |
| `bestiario-e-ecologia.md` | CONFLITO | Tira cristal e circuito dos animais comuns (contradiz D24); lobo "noturno" dorme o dia todo (inimigo central fora do jogo 55% do ciclo); critério 1 inverte o horário do urso; telegrafia do lobo (0,35 s) contra a animação de 160 ms. |
| `cenario-e-mapa.md` | AJUSTAR | Bom alinhamento com pilares. Precisa ser o dono único do relógio (noite/períodos); trincheira com colisão antecipa o que regiao §0.3 deixou para depois (aceitável se aprovado). |
| `construcoes.md` | AJUSTAR | Custos em pedra, lona, vara, tábua e ferro, que não existem em itens nem em D23; depende de um ofício de construção sem GDD; escopo de arte muito alto (kit modular + 10 prédios-marco). |
| `personagens-e-animacao.md` | CONFLITO | Fórmula de hit-stop própria; ataque do lobo com "agacha" de 160 ms contra preparo de 0,35–0,5 s; antecipação obrigatória contra o básico instantâneo do sem Graça. |
| `som.md` | AJUSTAR | Lista de armas com "maça" (não existe em D15) e sem lança, adagas, besta, livro, porrete; aviso do urso/javali em 0,4 s contra preparo de 0,8–1,0 s; "crítico" que o combate não tem; vida baixa em 30% contra 25% da UX. |
| `ux/interface-e-componentes.md` | CONFLITO | Barra de peso com marca em 150% contra 120% aprovado em D9; "crítico" no texto flutuante; rastreador limitado a 3 contra até 10 missões. |

## 2. Conflitos

### 2.1 Combate: preparo do inimigo, esquiva e impacto

| # | Lado A | Lado B | Resolução recomendada | Grav. |
| --- | --- | --- | --- | --- |
| C1 | `habilidades-e-efeitos.md` §3.4: preparo mínimo de inimigo 0,35 s; ataques ≥ 20% da vida, ≥ 0,6 s + marcador. | `bestiario-e-ecologia.md` §4: enxame 0,35, padrão 0,5, bruto 0,8–1,0; o lobo é "enxame" (§3.5). `personagens-e-animacao.md` §3.4: ataque do lobo = agacha **160 ms**, bote 60, morde 100. | **Dono dos tempos: bestiário.** Lobo passa a **0,45 s** (com latência de 75 ms de ida, 0,35 s deixa ~0,25 s de reação: o critério "esquivar metade das mordidas" de habilidades §8 não fecha). A animação **segura o quadro "agacha" até `windup_until`** em vez de ter duração fixa; personagens deixa de dar tempo de ataque para inimigos e só define as poses. | A |
| C2 | `som.md` §3.5: urso e javali com aviso sonoro **0,4 s** antes do ataque. | `bestiario-e-ecologia.md` §3.5/§4: patada do urso 1,0 s, investida do javali 0,8 s. | O som de aviso toca **no início do preparo** (evento `windup_until`), não num tempo fixo. | B |
| C3 | `habilidades-e-efeitos.md` §3.3/F2: hit-stop 40/70/100 ms, teto 140, por multiplicador da skill; metade com RTT > 150 ms. | `personagens-e-animacao.md` §4: `h = 50 + 40·clamp(dano/vida·4)`, teto 90, +20 com atordoar. | **Uma fórmula só, em habilidades F2** (peso por classe leve/médio/pesado). Personagens aplica o valor recebido em `hit_seq`. O teto final depende da resposta do Leonardo sobre "peso do impacto" (já enviada). | B |
| C4 | `habilidades-e-efeitos.md` §3.3: piscar branco 0,06 s. | `personagens-e-animacao.md` §4: flash 90 ms, `#fff1d6`. | Fica a de personagens (90 ms, branco quente): é apresentação, e o dono é personagens. Habilidades só diz "piscar branco". | C |
| C5 | `classes.md` §3.1 regra 3: o básico do sem Graça **não tem preparo** (sai no quadro do comando). | `personagens-e-animacao.md` §3.1 princípio 2 e §3.4: todo golpe tem antecipação (corpo a corpo: 140 ms antes do golpe). `habilidades-e-efeitos.md` §3.1: campo `windup` por ação. | Separar **antecipação visual** de **preparo de regra**. O servidor aplica o dano no comando (classes vence: é a assinatura do sem Graça); o cliente comprime a antecipação para ≤ 40 ms nos 1º e 2º elos e só usa antecipação longa no fecho e em skills com `windup` > 0. Personagens §3.4 ganha essa exceção. | B |
| C6 | `habilidades-e-efeitos.md` F1: dano = A × m × e × v × Brecha × Estilhaço. | `classes.md` F2 (cadência: ×(0,6 + 0,4c)), F4 Ímpeto, F5 Pé firme, §3.1 "transbordar" +25%. | **Dono: habilidades F1**, com todos os multiplicadores numa ordem fixa: `A × arma(c) × m × elo × assinatura × v × Brecha × combo`. Classes só define o valor de cada multiplicador. | B |
| C7 | `classes.md` §5: sem fôlego não sai Rolamento ("de propósito"). | `habilidades-e-efeitos.md` §3.1/§5: Rolamento é "a única fuga universal", custa 15 e tem recarga 6 s; F1 de classes esvazia a estamina em 6 s de rajada. | Rolamento **sai em Sem fôlego com custo zero e recarga cheia** (a alternativa que o próprio classes §5 oferece). Contra matilha com preparo curto, travar a fuga vira frustração, não decisão. | B |
| C8 | `ux/interface-e-componentes.md` §3.3 (texto flutuante "crítico, maior, com !") e `som.md` §4 ("ou crítico"). | `habilidades-e-efeitos.md` §3.3 item 7: **não há crítico aleatório**; o "crítico" é a Brecha (e o Estilhaço). | UX e som trocam "crítico" por **Brecha** (e o combo do Mago). | C |

### 2.2 Exposição, Carga e circuitos

| # | Lado A | Lado B | Resolução recomendada | Grav. |
| --- | --- | --- | --- | --- |
| C9 | `itens.md` §3.9: o unguento **não trata** Exposição; "a cura em ouro de D22 continua só na Curandeira Ilsa". | `bestiario-e-ecologia.md` §3.10: musgo-de-veio vira unguento que **tira 3 de Exposição**. `historia-e-progressao.md` §3.8: pântano é a "única forma de reduzir sem ouro". D26: missão da Ilsa dá −10. | Regra única, dona **classes.md**: Exposição cai por tempo (D22), pela Ilsa (D22) e por recompensa de missão (D26); itens só **reduzem o ganho** (Isolada, unguento de resina). O musgo-de-veio vira ingrediente do unguento de resina, não um remédio. Aguarda a resposta "cura da Queima" (já enviada). | B |
| C10 | D24 (aprovado): cristal cai de lobo 15%, javali 10%, urso 50%; circuitos de lobo 4%, urso 25%, javali 4%. | `bestiario-e-ecologia.md` §3.5 (javali e urso sem cristal; nenhum animal com circuito) e §3.11 ("cristal e circuito ficam com Marcados, autômatos e ecos"). | **Manter D24.** A tabela do bestiário volta a listar cristal e circuito nos animais comuns; Marcados ganham um **adicional**. Migrar as fontes é emenda de D24 e precisa de aprovação. | A |
| C11 | `classes.md` §3.1: Carga em 100 dá "transbordar" +25%. | `itens.md` §4.4 e D24: o freio do circuito é a Exposição por uso. `som.md` §3.6: cliques de Carga só em 20/35/100. | Sem conflito numérico, mas é mais uma regra para o sem Graça. **Adiar o transbordar** (ver §5). Se ficar, o som ganha o cue no 100 (já existe). | C |

### 2.3 Drops, itens e economia

| # | Lado A | Lado B | Resolução recomendada | Grav. |
| --- | --- | --- | --- | --- |
| C12 | `itens.md` §3.9 e `systems-index.md` §4.3: poção cai de lobo 12%, de animais 6%. | `bestiario-e-ecologia.md` §3.11 e §7: animais 0%, lobo 10% até a alquimia. | **Dono: bestiário** (tabela por criatura). Valor recomendado: lobo 10%, animais 0%, caixas de suprimento como fonte. Itens e índice citam o bestiário em vez de repetir números. | B |
| C13 | `itens.md` §3.8 ("todo material tem saída"; critério 6). | `bestiario-e-ecologia.md` §3.5–3.7: ~15 materiais novos (pele de coelho, bolota, galhada, glândula de veneno, presa de javali, pena negra, olho de coruja, veia de Corrente, arame, engrenagem, núcleo de andador, pó de eco, cristal rachado...). | **Dono do catálogo de materiais: itens.** Bestiário só pode soltar o que está em itens §3.8. Corte para o slice: um material próprio por espécie **jogável até o 15**, todos com venda ao mercador; os de autômatos e ecos ficam para a região 15–22. | B |
| C14 | `itens.md` §3.8: resina de pinheiro na coleta com 25%. | `bestiario-e-ecologia.md` §3.10: resina do pinheiro, 30%, zona 4. | Dono: **bestiário §3.10 (flora)** para onde e quanto; itens só o uso. 30%, zona 4. | C |
| C15 | `itens.md` §3.8: "sucata de trincheira" (drop na zona 4). | `bestiario-e-ecologia.md` §3.6: "sucata", "sucata de cobre-claro" (autômatos). | Um item só: **sucata de trincheira**. | C |
| C16 | `construcoes.md` §4.4: custos em pedra, lona, vara, tábua, ferro, "cristal carregado". | `itens.md` §3.8 (madeira, couro, pele...) e D23 ("pedra e minério esperam objetos novos"). Nenhum dos 5 existe. | Construções usa só materiais existentes (madeira, couro, pele de urso, cristal) até haver o GDD de ofícios, que define tábua/ferro como **produtos** da forja/serraria. | B |
| C17 | `itens.md` §3.5: grau **Tosco** abaixo de Comum. | D13: "qualidade de **comum** a obra-prima". | Pequena extensão de D13. Recomendação: **cortar o Tosco**; o piso passa a ser Comum, como em D13 (o próprio itens §4.3 diz que o Tosco só sai com material ruim). | C |
| C18 | `systems-index.md` §4.2: ~4 h até o 15, ~1.300 de ouro. | `historia-e-progressao.md` §4: ~10 h até o 15 (5 h 30 de missões). | **Decisão de produto (nova, para o Leonardo):** duração-alvo até o 15. Com 90 abates/h e XP de 40–70 por lobo, a caça sozinha leva ~3 h; 10 h exige baixar a XP de abate. A economia (R de 0,25–0,45) é recalculada depois. | A |
| C19 | `systems-index.md` §4.3: missões do quadro como fonte ≈ 50/h. | `missoes.md` §3.5: 3 contratos **por dia real**, ouro 5 × L. | O índice usa por sessão, não por hora: ~150 de ouro por dia no nível 10. | C |

### 2.4 Missões, NPCs, história e o Cinzento

| # | Lado A | Lado B | Resolução recomendada | Grav. |
| --- | --- | --- | --- | --- |
| C20 | D26 (aprovado): Marta, nível 2, **3 lobos**. | `missoes.md` §3.8 e `historia-e-progressao.md` §3.4: raposas + "lobo solitário na Orla". `bestiario-e-ecologia.md` §3.5: não há lobo na zona 2. | O diagnóstico está certo (lobo só nasce em 4+). **Emenda de D26 para aprovação**: Marta pede raposas na Orla + 1 lobo solitário nascido para o passo (o alvo único de missoes §3.6). O bestiário registra esse lobo como exceção de missão (nível 3). | A |
| C21 | `historia-e-progressao.md` §3.4: cap. 3 no Pinheiral, níveis **8–12**. | `docs/design/regiao-inicial.md` §0.2 e bestiário §3.5: Pinheiral 10–15. | Cap. 3 **começa no Mirante** (Colinas, 3–12) com o despacho imperial, nos níveis 8–10, e entra no Pinheiral a partir do 10. | B |
| C22 | `bestiario-e-ecologia.md` §3.5: Cinzento nível 15, chama 3 lobos em 70% e 35%; solta "troféu do Cinzento" 100% e circuito 50%. | `missoes.md` §3.6: chefe de mundo, renasce a cada 30 min, chama 2 matilhas ao ser atacado, 3–5 jogadores de 13–15. `historia-e-progressao.md` §3.5: "Coração de Cinza" por jogador, com escolha. `regiao-inicial.md` §0.4: troféu para o Mestre. | Donos: **bestiário** (luta: chamados em 70%/35%), **missoes** (nascimento e renascimento), **historia** (recompensa). O item é o **Coração de Cinza**, que é o "troféu" da regiao (mesmo objeto, um nome). Circuito 50% sai, ou vira par por nascimento (missoes §3.7). | B |
| C23 | `npcs.md` §3.5 "Mundo": quando o Cinzento cai, a vila comemora por 1 ciclo (20 min). | `missoes.md` §7: renasce a cada 30 min. | A vila comemorando quase o tempo todo esvazia o momento. Festa **por jogador** (falas para quem tem a flag `cinzento_vencido` naquele dia), mais a festa de mundo só na **primeira queda do dia real**. | B |
| C24 | `missoes.md` §3.5 e §3.8: contrato e secundária de **domar** para o curral do Bruno. | D25: um pet por personagem; soltar o pet "fica para depois". | Sem "soltar", quem já tem pet não cumpre. Trocar por **"atrair/guiar"** um javali até o curral (usar isca da dieta, D25), sem virar pet. | B |
| C25 | `missoes.md` §3.1: 1 de história + 6 secundárias + 3 contratos ativos; história fixa, secundárias até 3 fixadas, contratos até 3 no rastreador. | `ux/interface-e-componentes.md` §3.3: "Máx. 3 visíveis". | Rastreador mostra **no máximo 3**: história sempre + 2 escolhidas pelo jogador. Ativas: 1 + 4 + 3. | B |
| C26 | Relógio: `SpawnTables.is_night` = fase 0,55–0,95 (código); `historia-e-progressao.md` §3.6 usa essa noite. | `npcs.md` §3.2: 4 períodos do `DayClock` (Noite = fase 0,50–0,75, Madrugada 0,75–1,00). `som.md` §3.2: noite [0,56–0,94). `bestiario-e-ecologia.md` §3.2: crepúsculo 0,50–0,60 e 0,90–1,00. `construcoes.md` §3.5: horas de relógio. | **Dono: cenario-e-mapa §3.6**, com uma tabela única de fase → período (madrugada, manhã, tarde, crepúsculo, noite) usada por todos. A noite de regra continua 0,55–0,95. | B |
| C27 | `bestiario-e-ecologia.md` §8 critério 1: com `--hora=0.3` o urso **dorme**. | Mesmo GDD §3.5: urso "diurno, dorme à noite"; fase 0,3 = 13 h. | Erro interno: inverter o critério (`0.7` dorme, `0.3` vaga). | C |
| C28 | `bestiario-e-ecologia.md` §3.2: fora do horário o bicho **dorme**; lobo é **noturno** (§3.5). | Core loop (brief), missões de lobo (D26, missoes) e o arco inteiro giram em torno do lobo. | Lobo vira **"sempre"** (mais ousado à noite: raio ×1,3 e peso de spawn 1,6 como hoje). "Dormir" fica para urso, veado e bichos do dia. | A |
| C29 | `historia-e-progressao.md` §3.2: "nenhuma camada é dita antes de ser vista"; o lobo marcado do cap. 3 é a pista. | `bestiario-e-ecologia.md` §4: Lobo Marcado nasce em 3% na zona 3 (nível 4+) e 12% na zona 4. `missoes.md` §3.6: "Lobo chamuscado" como alvo de passo. | Marcados na zona 3 só **depois do cap. 2** para quem tem o passo (ou 0% na zona 3). O "lobo marcado" da história e o "Lobo chamuscado" de missoes são **o mesmo alvo de passo**, com um nome só (ver N1). | B |
| C30 | `npcs.md` §1, `missoes.md` §3.4 e `ux/interface-e-componentes.md` §3.3 descrevem a janela de conversa (G abre, respostas, serviço, tempo de texto). | idem | Donos: **UX** (aparência e controles), **npcs** (qual fala e condições), **missoes** (oferta, aceitar/recusar, escolhas). Os três já estão quase alinhados; só falta remover a descrição repetida de dois deles. | C |

### 2.5 Interface, arte e som

| # | Lado A | Lado B | Resolução recomendada | Grav. |
| --- | --- | --- | --- | --- |
| C31 | `ux/interface-e-componentes.md` §3.3: barra de peso com marcas em **100% e 150%**. | D9 (aprovado): lento de 100% a 120%, **travado acima de 120%**. | Marcas em 100% e **120%**, lidas de `Inventory.LOAD_*`. | A |
| C32 | `ux/interface-e-componentes.md` §3.1: `corrente` (ciano) é o **único acento** da interface. | `itens.md` §3.2: Relíquia em "vermelho de capa (o único acento saturado)". `ux` usa `carimbo` (vermelho) para perigo e hostil. GUIA §42: um acento por personagem, ciano **ou** vermelho. | Na UI: ciano = Corrente/foco/pronto; vermelho = perigo. Relíquia **não usa nenhum dos dois**: `latao_300` com selo/ícone próprio, para não ler como "hostil". | B |
| C33 | `ux/interface-e-componentes.md` F6: vida baixa abaixo de 25% (desliga em 30%). | `som.md` §3.8/§4: passa-baixa e batimento abaixo de 30%. | Um limiar só: entra em **25%**, sai em 30% (UX). | C |
| C34 | `som.md` §3.5: `ataque_<arma>` para espada, machado, **maça**, arco, cajado, orbe. | D15: porrete, adagas, espada e escudo, machado, lança, arco, besta, cajado, cajado de folha, orbe, livro. | Ids por tipo de arma de D15 (11), agrupados por família de som (lâmina leve, lâmina pesada, contundente, haste, corda, foco) para não gerar 11 sons. | C |
| C35 | `personagens-e-animacao.md` §3.5: com Graça tem o acumulador recolorido para latão; sem Graça, acumulador ciano no quadril desde o Vagante. | D24: circuito só depois de encaixado; `construcoes.md` §3.2: runa do Império também em ciano. | Sem conflito de regra. Cuidado de leitura: o ciano no **personagem** indica Corrente conduzida (sem Graça); o ciano em **runa** é a Graça institucional. O GUIA precisa dizer isso numa linha (pedido à arte). | C |

## 3. Colisões de nomes (carga cognitiva)

| # | Termo | Usos que colidem | Recomendação |
| --- | --- | --- | --- |
| N1 | **Marca / Marcado** | Marca do Invocador (classes §3.3, habilidades §3.5); marcas de item e raridade "Marcado" (itens §3.2–3.3); Marcados, bichos tocados pela Corrente (bestiário §3.4); "alvo marcado" e `matar_marcado` (missoes §3.3, §3.6); marcas do Curador na Graça guardada (classes §3.3); `marcas.png` (cenário §3.3). | **Marcados** fica com o bestiário (é o termo do mundo). Os outros trocam: Invocador → "Presa"; Curador → "Graça guardada" com cargas; marcas de item → outro nome (ex.: "feitios"); raridade "Marcado" → outro nome; missão → "alvo de passo"; `marcas.png` é interno, pode ficar. Os nomes finais entram na pergunta "nomes" já enviada. |
| N2 | **Estilhaço** | Combo do Mago (classes §3.3, habilidades §3.3); o Estilhaço do roteiro, os Ecos do Estilhaço e os bichos Estilhaçados (bestiário §3.4, §3.7; historia §3.1). | O termo é do roteiro. Combo do Mago renomeado (ex.: "Trinca"). |
| N3 | **Fôlego** | Skill básica Fôlego (D5); "fôlego" como nome da regeneração da estamina e o estado "Sem fôlego" (classes §3.1). | A mecânica volta a se chamar **estamina**; o estado vira "Exausto". A skill Fôlego (D5) fica. |
| N4 | **Chamuscado** | Estado de dano no tempo da Bola de fogo (habilidades §3.5); item "Pelo chamuscado" e "Lobo chamuscado" (historia §3.4, missoes §3.6). | O estado vira "Em brasa"; "chamuscado" fica com a pista da história. |
| N5 | **Comum** | Raridade Comum (itens §3.2) e grau de artesão Comum (itens §3.5, D13). | Cada eixo com vocabulário próprio; a raridade muda de nome (ver N1). |
| N6 | **Lento** | Estado Lento (habilidades §3.5) e "Lento = 60% da velocidade" do peso (D4/D9). | O peso usa "Pesado" (como a UX já faz). |
| N7 | **crítico** | ux §3.3 e som §4. | Ver C8. |

## 4. Dono único por conceito

| Conceito | Dono | Quem só consome (não redefine) |
| --- | --- | --- |
| Tempos de preparo de inimigo, papéis, nível por zona, tabela de drops por criatura | bestiario-e-ecologia | habilidades (contrato mínimo), personagens (poses), som (cue no início), itens |
| Estrutura de ação (preparo/ativo/recuperação), buffer, cancelamento, estados, rendimento decrescente | habilidades-e-efeitos | classes, personagens, ux |
| Fórmula de dano e de hit-stop (peso do acerto) | habilidades-e-efeitos | personagens (aplica), som e ux (volume e tamanho usam `dano/vida`, sem redefinir hit-stop) |
| Ritmo de recurso por nascimento, assinaturas, cadência de arma | classes | habilidades, ux |
| Exposição (ganho, perda, estados) e Carga | classes | itens (modificadores), historia (sonhos), npcs (falas), personagens, som, ux |
| Circuito como ação (tempos, custos) | habilidades-e-efeitos | — |
| Circuito como objeto (grau, montagem, desencaixe) | itens | oficios (futuro) |
| Catálogo de itens e materiais, raridade, valor, qualidade de artesão | itens | bestiário, construções, missões |
| Flora (onde, quando, chance) | bestiario-e-ecologia | itens (uso), cenário (nós no mapa) |
| Relógio do dia, períodos, clima, cicatriz, biomas | cenario-e-mapa | bestiário, npcs, som, construções, historia |
| Arquitetura e estruturas de acampamento | construcoes | cenário (posição), itens (custos) |
| Arco do Cinzento, capítulos, sonhos, recompensa final | historia-e-progressao | missoes, npcs |
| Estrutura de missão, objetivos, quadro, renascimento do chefe, XP/ouro de missão | missoes | historia, npcs, ux |
| Falas, rotinas, barks, faixas de reputação | npcs | missoes (ganho de reputação), ux |
| Janela de conversa, rastreador, HUD, tokens de cor | ux/interface-e-componentes | npcs, missoes, itens |
| Animação, silhueta, leitura do nascimento no corpo | personagens-e-animacao | — |
| Som, música, mix | som | — |
| Economia (fontes e sumidouros) | systems-index §4 até existir `economia.md` | itens, npcs, missoes |
| Ofícios (coleta, pesca, produção) e pets | **sem dono** (próxima rodada: `oficios.md`, `pets.md`) | construcoes, itens, bestiário |

## 5. Carga cognitiva e pilares

### 5.1 Carga cognitiva

Somando os rascunhos, o jogador de 1 a 15 teria de aprender: estamina com atraso e Exausto,
Calma, cadeia de 3 golpes com fecho, Brecha, Desequilibrado, Resistência, Em brasa, escolha no
rank 3 (10 variantes), Carga, transbordar, Exposição em 3 estados, Marcados, raridade (4),
marcas (11), graus (5), procedência (3), desgaste (4), Fluidez/Fixidez/Ardor, reputação
(4 faixas × 2 facções), códex e sonhos. É demais para a primeira sessão.

Recomendação: **até o nível 15 entram só**: ritmo de recurso por nascimento, Carga, Exposição,
cadeia do básico com **um** termo de combate (Brecha), telegrafia, raridade com no máximo
3 graus e o desgaste visível. Assinaturas de classe, Afinidade, Ímpeto, Pé firme, Resistência
e marcas de item com efeito chegam **depois do 15**, que é onde as classes existem.

A carga é também **desigual**: o sem Graça acumula estamina + Exaustão + Carga + Exposição +
circuito + transbordar; o com Graça, mana + Calma. Isso combina com o tema (o corpo paga), mas
o HUD do sem Graça precisa caber (ux §3.3 já resolve com os dois mostradores).

### 5.2 Pilares

- **Graça × sem Graça como classe social:** bem servido em classes, npcs, itens (procedência),
  construções (sotaques), som e personagens. Risco: os rascunhos empilham **punições** sobre o
  sem Graça (Exposição, Marcados atraídos pela Carga, autômatos que atacam primeiro quem não tem
  Graça (bestiário P2), guarda que tira reputação por circuito, Lia que se afasta), enquanto a
  morte quase não custa nada para quem tem Graça (systems-index §4.4). O sem Graça é o personagem
  da primeira cena do brief. Ele deve ser o **azarão com força própria**, não o lado pior.
  Recomendo que cada nova pressão sobre o sem Graça venha com uma vantagem equivalente (ex.: os
  Marcados que sentem a Carga soltam mais cristal; o com Graça paga a morte em mana ou em
  durabilidade extra).
- **Medieval + dieselpunk:** coerente (procedência de trincheira, chapa rebitada, gradiente de
  som e de cicatriz). Atenção de canon: "Baioneta" (itens §3.1) supõe arma de fogo, que o mundo
  não definiu. Confirmar com o roteiro ou trocar o nome.
- **Só PvE:** nenhum GDD introduz PvP. O Estilhaço em grupo (classes §5) e o crédito por dano
  (missoes §3.3) reforçam a cooperação.

## 6. Cortes e adiamentos sugeridos (escopo de dev solo)

Critério: proximidade dos pilares e do objetivo do slice ("chegar ao 15 e evoluir").

**Fica no slice (fazer agora)**
1. Telegrafia de inimigo e preparo com acerto no fim (bestiário §3.3, habilidades §3.4): base de
   todo o combate.
2. Ritmo de recurso por nascimento (classes §3.1) e cadeia do básico (habilidades §3.2).
3. Impacto mínimo: acerto confirmado pelo servidor, hit-stop de uma fórmula, flash, som de acerto
   só na confirmação (habilidades §3.3, som §3.5, personagens camada A parcial).
4. Arco do Cinzento em 4 capítulos com a escolha final, janela de conversa e os objetivos `ir`,
   `coletar_pista`, `falar`, `usar_em` (missoes §3.3, historia §3.4).
5. Falas condicionadas por nascimento e Exposição (npcs §3.4–3.5), **sem** rotinas.
6. Bioma por zona e gradiente de cicatriz (cenário §3.1–3.2) com os props de guerra já pedidos.
7. HUD: tokens, mostradores de Exposição e Carga, criação com o nascimento em primeira página,
   rastreador (ux §3.1, §3.3).
8. Itens: viés de classe (itens §3.4), destino de materiais e loja do Otávio (se aprovada).

**Adiar (depois do slice ou depois do 15)**
- Assinaturas das 5 classes (classes §3.3) e o transbordar: só valem depois do 15.
- Marcas de item com efeito, qualidade de artesão, Relíquias, montagem de circuito (itens
  §3.3, §3.5, §3.7, §3.10): dependem de ofícios sem GDD.
- Ecologia completa (predador/presa, necrófago, alarme em cadeia), autômatos, ecos, flora além
  de 3 plantas, regiões 15–40 e rendição de povos (bestiário §3.1, §3.6–3.9). No slice: matilha
  com alfa e moral, territorial com aviso, nível por zona, Marcado como tinta.
- Contratos diários, eventos de área, escolta e defesa, códex e títulos (missoes §3.5–3.6). Os
  sonhos ficam com 3 fragmentos em vez de 6.
- Rotinas de 4 períodos, passantes e barks por proximidade (npcs §3.2–3.3); fica só um bark por
  gatilho (morte recente, Exposto).
- Clima (cenário §3.7), trincheiras com relevo (§3.5), kit modular de casas e os 10 prédios-marco
  (construções §3.1, §3.3): no slice, 3 prédios (forja, casa de cura, portão) e janelas com
  horário próprio.
- Estruturas de acampamento (construções §3.6): esperam o ofício de construção. Exceção possível:
  fogueira sem nível de ofício.
- Animação camadas B e C, ondulação de capote com máscara, gestos (personagens §3.3–3.4).
- Música: 5 faixas (vila, floresta, pinheiral, combate, chefe) em vez de 17; 3 superfícies de
  passo em vez de 5 (som §3.7, §3.10).
- Animações de UI além de abrir/fechar, barra fantasma e varredura de recarga (ux §3.1 tempos).

## 7. Decisões pendentes

### 7.1 Já enviadas ao Leonardo (cobrem conflitos deste documento)

Momento do roteiro, gradiente da guerra, contraste Graça × sem Graça, tom dos Marcados, povos
se rendem, Cinzento com escolha, cura da Queima (C9), amplitude da animação, peso do impacto
(C3), música com silêncio, clima, material/tipografia da UI, fala de NPC, nomes (N1–N5),
raridade (N1, C32), Otávio compra.

### 7.2 Novas, não cobertas pela lista

1. **Duração-alvo até o nível 15** (C18): ~4 h ou ~10 h. Decide a XP de abate, o peso das
   missões e a economia. Decisão de produto.
2. **A quem os autômatos atacam** (bestiário P2): primeiro quem não tem Graça, todos, ou primeiro
   quem tem Graça. É gosto e canon e mexe no equilíbrio do item 5.2.
3. **Emenda de D26** (C20): Marta passa a pedir raposas e um lobo solitário. Não é gosto, mas
   mexe numa decisão aprovada.
4. **Emenda ou manutenção de D24** (C10): recomendo manter; se o bestiário insistir em migrar
   cristais e circuitos para os Marcados, é emenda.
5. **Canon das armas de fogo** (5.2): existe fuzil no mundo? Decide "Baioneta" e o vocabulário
   da procedência de trincheira.

## 8. Próximo passo

Depois das respostas de 7.1 e 7.2, cada dono atualiza o seu GDD com as resoluções desta tabela,
e roda-se `/review-all-gdds` de verdade sobre o conjunto revisado.

## Aplicado em 2026-12-03

Edições mínimas feitas pelo game-designer. Só entraram resoluções técnicas ou de consistência.

### Resolvidos (id → arquivos alterados)

- C1 → bestiario-e-ecologia (dono dos tempos; lobo 0,45 s; evento `windup_until`), habilidades-e-efeitos (§3.4 e knob citam o bestiário), personagens-e-animacao (só poses; "agacha" segurado até `windup_until`).
- C2 → som (aviso no início do preparo), bestiario-e-ecologia.
- C3 → habilidades-e-efeitos (F2 é a fonte única), personagens-e-animacao (só aplica `hit_seq`). O teto continua em aberto (P2 "peso do impacto").
- C4 → habilidades-e-efeitos (o piscar segue personagens §4).
- C5 → classes, habilidades-e-efeitos §3.2, personagens-e-animacao §3.4 (antecipação de no máximo 40 ms no 1º e 2º elos).
- C6 → habilidades-e-efeitos F1 (ordem fixa dos multiplicadores), classes F2.
- C7 → habilidades-e-efeitos, classes (em Exausto, o Rolamento custa zero e a recarga é cheia).
- C8 / N7 → ux/interface-e-componentes, som ("crítico" vira Brecha/Trinca).
- C10 (D24 mantido) → bestiario-e-ecologia (cristal e circuito voltam a lobo, javali e urso; os Marcados ganham um adicional).
- C12 → bestiario-e-ecologia (dono dos drops), itens.
- C13 (só a regra de dono) → itens §3.8, bestiario-e-ecologia §3.11.
- C14, C15 → itens, bestiario-e-ecologia.
- C17 → itens (Tosco cortado; o piso é Comum, como em D13).
- C22 (parcial) → bestiario-e-ecologia (recompensa: Coração de Cinza; o circuito de 50% saiu), missoes (donos por aspecto).
- C23 → npcs (festa por jogador; festa de mundo só na 1ª queda do dia real).
- C24 → missoes (objetivo `guiar` com isca no lugar de domar).
- C25 → missoes, ux (rastreador: história + 2; ativas: 1 + 4 + 3).
- C26 (parcial) → npcs, som, bestiario-e-ecologia passam a citar a tabela de cenario-e-mapa §3.6.
- C27, C28 → bestiario-e-ecologia (critério do urso invertido; lobo `sempre`, mais ousado à noite).
- C29 → bestiario-e-ecologia (0% de Marcado na zona 3), missoes ("Lobo chamuscado" é o alvo de passo).
- C30 (parcial) → missoes, npcs.
- C31 → ux (marca de 120%).
- C32 → itens, ux (Relíquia em `latao_300` com selo).
- C33 → som (entra em 25%, sai em 30%).
- C34 → som (11 armas de D15 em 6 famílias de som).
- N1 → classes, habilidades-e-efeitos (Presa; cargas de Graça guardada), itens (raridade Simples/Notável; feitios), missoes (`matar_alvo_de_passo`). Todos os nomes são provisórios até a pergunta "nomes".
- N2 → Trinca em classes, habilidades-e-efeitos, som e ux.
- N3 → classes ("estamina" e "Exausto"; a skill Fôlego fica), habilidades-e-efeitos, itens (feitio "Incansável").
- N4 → classes, habilidades-e-efeitos ("Em brasa").
- N5 → itens.

### Ficou para depois → feito (2ª passada, level-designer)

- C26 → feito: tabela única fase → período escrita em cenario-e-mapa §3.6 (manhã, tarde, crepúsculo do entardecer 0,50–0,55, noite 0,55–0,75, madrugada 0,75–0,95, crepúsculo do amanhecer 0,95–1,00; noite de regra 0,55–0,95). npcs corrigido: o crepúsculo do entardecer segue a coluna Noite e o do amanhecer segue a coluna Manhã. construcoes §3.5 ainda usa horas de relógio e não cita a tabela.
- C21, C22/C29 → feito em historia-e-progressao §3.4 (cap. 3 começa no Mirante; alvo de passo "Lobo chamuscado", `matar_alvo_de_passo`).
- C16 → feito em construcoes §4.4 (só madeira, couro, pele de urso, cristal).
- C12, C19 → feito em systems-index §4.3. A conta F ≈ 396 + 55 + 50 (§4.3) ainda usa os 50/h antigos.
- C30 → feito na UX §3.3 (donos por aspecto).
- N6 → feito na UX §3.3 ("Pesado"); nenhum outro GDD usava "Lento" para o peso.

### Pendentes de decisão do Leonardo (não aplicados)

C18 (tempo até o nível 15), P2 do bestiário (a quem os autômatos atacam), C20 (emenda de D26; Pergunta aberta em missoes e bestiario-e-ecologia), armas de fogo / "Baioneta" (Pergunta aberta em itens), C9 (cura da Queima; Pergunta aberta em bestiario-e-ecologia), C11 (adiar o transbordar), corte de materiais do C13 para o slice (Pergunta aberta em itens), teto do hit-stop (C3, P2), nomes finais (N1–N5) e as Pn já existentes.

## Rodada 2 — reconciliação

Regra: um dono por conceito; os outros GDDs citam o dono em vez de repetir números.

| Item | Decisão | Dono | Arquivos alterados |
|---|---|---|---|
| 1. Rendição (V5) | janela 20 s; omissão = poupar; executar = segurar 0,8 s na caixa; reputação poupar +15 (teto 60/dia), executar −30 povo / +5 Vila (teto 20); poupar = tributo τ 0,8 sem equipamento, matar = drop do corpo; XP igual | regras: `bestiario-e-ecologia.md` §3.8; reputação: `npcs.md` §4; espólio: `itens.md` §3.13; UI: `ux/interface-e-componentes.md` | bestiario-e-ecologia, missoes (§3.9, §4, §5, §7, §8 sem números), npcs (§3, §4 com tabela), itens, ux/interface-e-componentes |
| 2. Autômatos × Graça (V6) | aviso de mira 0,8 s; Runa hesitante ×0,85 e Velada `v`=0,5 mantidos; ordem de cálculo em 4 etapas (percepção → alvo → aviso → dano), cada modificador numa etapa só; núcleo quente só na percepção | `bestiario-e-ecologia.md` §4 (ordem de cálculo) | bestiario-e-ecologia |
| 3. Clima (V12) | aviso 60 s; chuva passa a **abafar o som** (percepção/alerta ×0,8, jogador e inimigos), não toca estamina nem mana; vento nas Colinas 35% (já estava); clima vale para todos; telegrafia nunca muda | sistema: `cenario-e-mapa.md`; números de efeito: `habilidades-e-efeitos.md` | cenario-e-mapa, habilidades-e-efeitos, classes, som |
| 4. Filhas do Espinho | inimigo só depois do 15; antes, só rastros e sinais na Floresta 8–10 | `historia-e-progressao.md` | bestiario-e-ecologia |
| 5. Raridade Relíquia | token único `rar_reliquia`, vermelho lacre + selo | `ux/interface-e-componentes.md` | itens |
| 6. Tempos de animação | conferido: Graça 0,18 s, fecho sem Graça 0,12 s, lobo 0,45 s (dono bestiário), ofegar 25%/volta 40% já batem entre classes e personagens-e-animacao; recuperação 0,22 s não é repetida nesses dois | `classes.md` (jogador), `bestiario-e-ecologia.md` (inimigos) | nenhum |
| 7. Economia | alavanca: moedas de abate ×0,7 (`k_ouro_abate`, 0,6–0,8) → F ≈ 401,5, R ≈ 0,25–0,44, dentro do alvo | `systems-index.md` (conta), knob em `itens.md` §7 | systems-index |

Pendências da rodada 2: incluir o knob `k_ouro_abate` na tabela de `itens.md` §7; conferir se `habilidades-e-efeitos.md` §3.8/F6 e `cenario-e-mapa.md` §8 (critério 13) ainda citam chuva → estamina e trocar pela redução de percepção; `itens.md` (capuz de pele de lobo, proteção contra chuva) precisa de novo sentido para a chuva.
