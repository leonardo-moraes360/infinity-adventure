---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
system: Ofícios e produção (coleta, pesca, forja, alquimia, construção; qualidade de artesão; circuitos na forja)
depends_on: D10, D11, D12, D13, D20, D23, D24 (docs/design/sistemas-de-personagem.md, aprovados, não reabertos)
---

# Ofícios e produção

## 0. Diagnóstico: o que está duro hoje

- **Só existem os ofícios livres.** `crafts.gd:12` lista apenas `coleta` e `pesca`; forja, alquimia e construção não têm id, XP nem receita.
- **O limite de D10 não é aplicado.** `crafts.gd:35-47` sobe até 100 sem perguntar quantos ofícios de produção já passaram do 50.
- **Nível não muda nada.** Tempo, XP e item de cada fonte são fixos (`gathering.gd:19-24`); `Crafts.level_of` só aparece no aviso de subida (`player.gd:1147`). Nível 80 coleta igual ao nível 1.
- **Uma fonte, um item, sempre.** Sem secundário (bolota, resina de `bestiario-e-ecologia.md` §3.10), sem achado raro; pesca é ficar parado 4 s (`player.gd:1124-1132`) e só tem duas espécies (`gathering.gd:28-29`).
- **Carga gasta com o inventário cheio.** `player.gd:1136` consome a carga antes de `server_give_item` (`:1141`); se não couber, o jogador perde a carga, o item e a XP sem aviso.
- **Ferramenta não tem grau.** Basta carregar (`player.gd:1107`); o Otávio empresta de graça (`player.gd:1108`, `:1170-1174`). Ninguém fabrica ferramenta.
- **D13 não existe.** `quality.gd:1-10` é qualidade gráfica; não há rolagem, grau nem `data.crafter` (ver `itens.md` §0).
- **Circuito não sai do corpo.** Desencaixar e montar ficaram "para os ofícios de produção" (`sistemas-de-personagem.md:310-311`).

## 1. Overview

Cinco ofícios por uso (D10): **Coleta** e **Pesca** (livres, sem ramo) e **Forja**, **Alquimia** e **Construção** (produção; só dois passam do 50, cada um com ramo de D20). A coleta ganha variação leve (rendimento e tempo por nível, secundários, achados raros, fisgada opcional na pesca) sem mudar os números de D23. A produção acontece em **estações** da vila (Forja do Bruno, Oficina de circuitos, Estufa de ervas, Serraria) e na bancada de campanha; cada item feito rola a qualidade de `itens.md` 4.3 e leva o nome do artesão. A forja refunde **sucata de trincheira**, desmonta equipamento e, no ramo ferreiro de armas, desencaixa e monta circuitos (D24). Este GDD é dono das **receitas, da curva de XP de produção e das regras de estação**; preços e sumidouros de ouro são de `economia.md`.

## 2. Player Fantasy

"Isto aqui fui eu que fiz, com o que sobrou da guerra." O sem Graça transforma capacete amassado em machado; a herbolária da vila confia ao jogador as ervas que não consegue mais buscar. Coletar é um respiro entre lutas, com a chance pequena de achar algo. Fazer é ser lembrado: a lâmina Boa que outro jogador carrega diz "feito por Lia", e o Bruno comenta na taverna.

## 3. Detailed Rules

### 3.1 Ofícios e limite (D10, D20)

- Ids: `coleta`, `pesca`, `forja`, `alquimia`, `construcao`. Curva única de D23: XP para o próximo nível = 50 × nível, 1 a 100.
- **Trava do 50:** um ofício de produção no nível 50 só passa ao 51 se (a) o jogador tiver menos de 2 ofícios de produção acima do 50 e (b) tiver escolhido o ramo (D20) com o treinador: Bruno (forja: armeiro ou ferreiro de armas), herbolária da Estufa (alquimia: poções e elixires, ou venenos e óleos), carpinteiro da Serraria (construção: acampamento, ou bolsas e baús). Enquanto travado, a XP ganha é descartada e o HUD mostra "Escolha o ramo com [treinador]" ou "Já tem dois ofícios mestres".
- O ramo é definitivo (**Decidido, V37**).
- Receitas com L_rec > 50 exigem o ramo; o servidor valida ao fazer (D20).

### 3.2 Coleta e pesca (D11, D23 mantidos)

Mantidos de D23: fontes, ferramentas, 3 cargas compartilhadas, recarga 90 s, 2 s / 4 s no nível 1, XP 8–12, cancelamento ao andar ou levar dano. Acréscimos:
1. **Tempo e rendimento por nível** (4.2, 4.3): o tempo cai até 30% e cada carga pode dar +1.
2. **Secundários:** carvalho dá bolota, pinheiro da zona 4 dá resina (chances do bestiário §3.10, dono). Nós novos (raiz-de-bruxa, flor-da-lua, cardo-cinza, musgo-de-veio, junco, mel) seguem a mesma regra de cargas; posição em `cenario-e-mapa.md`.
3. **Achado** (4.4): no fim da ação, pequena chance de um extra fora da tabela da fonte: árvore/arbusto, **pena** (ninho caído); zona 4, **sucata de trincheira** (estilhaço preso na casca); água, **peixe graúdo** (2 peixes, XP ×2). Som e texto próprios ("Um ninho caído.").
4. **Fisgada (só pesca, opcional):** entre 1,5 s e 3,5 s após o lançamento a boia afunda (som + animação). Apertar G dentro da janela J dá XP +50% e triplica a chance de peixe graúdo. Errar ou não apertar **não perde o peixe**. O servidor sorteia o instante e julga com tolerância de latência (4.5).
5. **Ferramenta feita** de grau Bom/Fino/Obra-prima reduz o tempo em 5/10/15%. Emprestada ou comprada: grau Comum.
6. **Inventário cheio:** checado no início e no fim; se não couber, a ação é cancelada **antes** de gastar a carga ("Sem espaço."), sem XP.

### 3.3 Estações e ação de produção

| Estação | Onde | Ofício | Também serve para |
|---|---|---|---|
| Forja do Bruno | Rua do Ofício | forja | refundir, desmontar, conserto (D16, serviço do Bruno) |
| Oficina de circuitos | Rua do Ofício | forja (ramo ferreiro de armas) | desencaixar (serviço NPC para todos), montar circuitos |
| Estufa de ervas | Rua do Ofício | alquimia | — |
| Serraria | Rua do Ofício | construção | tábua, guarda-volumes (`construcoes.md` §3.6) |
| Bancada de campanha | campo (D12) | todos | receitas marcadas "de campo" |
| Fogueira | campo (D12) | nenhum | cozinhar: sem XP, sem qualidade (grau Comum fixo) |

- G na estação abre a janela de papel de ofício (V13) com as receitas que o nível permite; as acima do nível aparecem em cinza com o nível exigido.
- Fazer = canalização de `t_craft` (por receita), cancelada ao andar ou levar dano (regra de D11). **O material só sai ao concluir.** Lote: "fazer N" repete a canalização N vezes; cada unidade rola sua própria qualidade.
- Estações são compartilhadas e sem fila; dois jogadores podem usar a mesma ao mesmo tempo.

### 3.4 Receitas do slice *(números provisórios)*

| Receita | Ofício, L_rec | Estação | Insumos | t_craft | X_base |
|---|---|---|---|---|---|
| Barra de ferro | forja 1 | forja | 3 sucata | 3 s | 6 |
| Machado de lenhador, Foice | forja 1 | forja | 1 barra + 2 madeira | 4 s | 10 |
| Vara de pesca | forja 1 | forja, bancada | 3 madeira + 1 couro | 4 s | 10 |
| Porrete de trincheira | forja 3 | forja | 1 barra + 3 madeira | 5 s | 14 |
| Gibão encerado | forja 5 | forja | 3 couro + 1 pele de lobo | 6 s | 18 |
| Adagas de trincheira | forja 8 | forja | 2 barras + 1 couro | 6 s | 22 |
| Elmo de chapa | forja 10 | forja | 3 barras + 1 couro | 6 s | 24 |
| Machado de sapa | forja 12 | forja | 3 barras + 2 madeira | 8 s | 30 |
| Couraça de pele (tier 2) | forja 22 | forja | 2 pele de urso + 2 couro | 10 s | 60 |
| Cota de malha rebitada (tier 2) | forja 25 | forja | 6 barras + 2 couro | 10 s | 70 |
| Desmontar equipamento | forja 1 | forja | 1 equipamento | 3 s | 5 |
| Poção de vida | alquimia 1 | estufa, bancada | 3 erva + 1 fruta | 3 s | 8 |
| Atadura de couro | alquimia 3 | bancada | 1 couro + 2 erva | 3 s | 10 |
| Poção de estamina | alquimia 5 | estufa | 2 raiz-de-bruxa + 1 fruta | 3 s | 12 |
| Penacho de rastreio | alquimia 8 | estufa | 2 pena + 1 erva | 4 s | 14 |
| Poção de mana | alquimia 10 | estufa | 2 flor-da-lua + 1 maçã | 3 s | 16 |
| Unguento de resina | alquimia 12 | estufa | 2 resina + 1 erva | 5 s | 20 |
| Tábua | construção 1 | serraria, bancada | 2 madeira | 2 s | 4 |
| Estruturas de acampamento | construção 1–15 | no local | proposta: fogueira 6 madeira; lona 3 couro + 2 tábua; bancada 4 tábua + 2 couro; baú 5 tábua + 1 pele de urso | `construcoes.md` §3.6 | `construcoes.md` 4.3 |

Ramos (> 50), fora do slice: armeiro (peças de couro e chapa tier 3), ferreiro de armas (armas tier 3 e circuitos, 3.6), poções e elixires (elixir de duas qualidades, 3.5), venenos e óleos (óleo de lâmina com cardo-cinza), acampamento (braseiro, lona de grupo), bolsas e baús (bolsa de couro, +slots de D4).

**Produtos intermediários novos:** barra de ferro e tábua. Entram no catálogo de `itens.md` §3.8 (dono) antes de existirem no jogo.

### 3.5 Alquimia e as três qualidades

Toda planta tem a qualidade dominante do bestiário §3.10 (Fluidez, Fixidez, Ardor) e uma **potência** P: 1 (erva, raiz-de-bruxa, resina), 2 (flor-da-lua, cardo-cinza), 3 (musgo-de-veio, cogumelo-de-trincheira). Cada poção tem um núcleo de qualidade: Ardor → vida; Fluidez → estamina e mana; Fixidez → Exposição e conservar. No núcleo vale **qualquer planta da mesma qualidade**; a potência média alimenta B_mat (4.6). Planta de outra qualidade não entra. Elixires (ramo, > 50) pedem dois núcleos e aplicam cada efeito a 60%.

### 3.6 Circuitos na forja (D24)

- **Desencaixar:** serviço da Oficina de circuitos para todos (custo em ouro de `economia.md`), ou feito pelo próprio jogador ferreiro de armas (> 50) sem custo. Devolve o circuito ao inventário com chance p_quebra (4.7) de partir; partido vira 1 sucata. Os encaixes de D24 (1, e 2 no nível 15) não mudam.
- **Estudar:** o ferreiro de armas desmonta um circuito caído (consumido) e aprende o molde daquele tipo para sempre.
- **Montar:** molde aprendido + acumulador (1 cristal de Corrente) + condutor (2 sucata) + isolante (1 resina), na Oficina, L_rec 52 (Vaso), 55 (Lâmina), 60 (Descarga). Rola qualidade; o grau reduz a Exposição por uso (`itens.md` 4.4).

### 3.7 Qualidade e nome do artesão (D13)

- Fórmula, graus e efeitos: `itens.md` 3.5 e 4.3 (dono). Aqui só se define B_mat por ofício (4.6).
- Todo item feito guarda `data.crafter` (id e nome do personagem no momento). Tooltip: "Gibão encerado, Bom — feito por Lia". Estruturas de acampamento rolam o mesmo grau: o multiplicador do grau vale para a duração, e o nome aparece ao passar o cursor.
- A primeira Obra-prima de cada receita no servidor vira bark do treinador por 24 h ("Vi a lâmina que a Lia fez. Coisa fina."), só na vila.

### 3.8 Produção na economia

- **Fontes de material:** coleta, pesca, drops (bestiário, dono), desmonte. **Fonte de ouro:** só a venda de materiais ao Otávio a 25% (V18); item feito não se vende a NPC.
- **Sumidouros:** consumo de poções e ataduras, desgaste (D16), desencaixe, estruturas que expiram, circuitos que se partem.
- **Taxa de estação da vila** *(novo, balanceamento 2026-12-03; `design/balance/relatorio-balanceamento-2026-12-03.md`)*: cada produção na forja, estufa, serraria ou bancada **da vila** cobra **3 de ouro** (desmontar também); estação de acampamento do próprio jogador (`construcoes.md`) não cobra. É o que torna real o orçamento de 20–40 ouro/h de `economia.md` §3.7 (≈ 7–13 produções por hora de quem produz); sem ela o R da faixa 5–10 sobe de 0,42 para 0,49, acima do teto de 0,45. Knob: 2–5 de ouro.
- **Sem arbitragem:** o V de um intermediário é a soma dos V dos insumos (barra = 3 × V da sucata; tábua = 2 × V da madeira), para refundir nunca render ouro no Otávio.
- O Otávio continua emprestando ferramentas (D23) até a loja abrir; depois as vende em Comum. Preços, descontos e metas de ouro por hora: `economia.md`.

## 4. Formulas

### 4.1 XP de produção

`xp = round(X_base · (1 + 0,02 · L_rec) · f_dif)`, com `f_dif = clamp(1 − 0,05 · (L_of − L_rec − 10), 0, 1)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| X_base | int | 4–70 (slice) | XP base da receita (3.4) |
| L_rec | int | 1–100 | nível da receita |
| L_of | int | L_rec–100 | nível do artesão no ofício |
| f_dif | float | 0–1 | perda de XP de receita fácil demais |
| xp | int | 0–~210 | XP por unidade feita |

f_dif = 1 até 10 níveis acima da receita e 0 a partir de 30 acima. Máximo do slice: Cota (70 · 1,5 · 1) = 105; teto teórico com X_base 70 e L_rec 100: 210. Exemplo: Machado de sapa (30, L_rec 12) feito no nível 30: f_dif = 1 − 0,05 · 8 = 0,6 → 30 · 1,24 · 0,6 = 22,3 → **22**. Vale também para `construcoes.md` 4.3 (proposta).

### 4.2 Tempo de coleta e pesca

`t = t_base · (1 − 0,3 · L / 100) · (1 − r_ferr)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| t_base | float | 2,0 / 4,0 s | D23 (coleta / pesca) |
| L | int | 1–100 | nível do ofício livre |
| r_ferr | float | 0; 0,05; 0,10; 0,15 | grau da ferramenta (Comum…Obra-prima) |
| t | float | 1,19–3,99 s | duração da ação |

Mínimo: coleta no 100 com Obra-prima, 2 · 0,7 · 0,85 = 1,19 s; máximo: pesca no 1, Comum, 3,99 s. Exemplo: pesca 40, vara Boa: 4 · 0,88 · 0,95 = 3,34 s.

### 4.3 Rendimento extra

`p_extra = L / 200`; itens por carga = 1 + Bernoulli(p_extra). Faixa 0,005–0,5. Exemplo: coleta 60 → 30% de dar 2; média de 1,3 por carga, 3,9 por ponto cheio.

### 4.4 Achado

`p_ach = 0,02 + 0,0003 · L` (pesca com fisgada acertada: `3 · p_ach` só para o peixe graúdo)

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| L | int | 1–100 | nível do ofício livre |
| p_ach | float | 0,0203–0,05 | chance por ação concluída |

Com fisgada: 0,061–0,15. Exemplo: pesca 50, fisgada certa: 3 · 0,035 = 10,5% de peixe graúdo.

### 4.5 Janela da fisgada

`aceita se t_f ≤ t_g ≤ t_f + J + min(RTT/2, 0,25)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| t_f | float | 1,5–3,5 s | instante sorteado no servidor |
| t_g | float | 0–4 s | instante em que o G chega ao servidor |
| J | float | 0,6 s | janela base |
| RTT | float | 0–∞ ms | latência medida; a tolerância trava em 0,25 s |

Janela total 0,6–0,85 s. Exemplo: RTT 180 ms → aceita até t_f + 0,69 s.

### 4.6 B_mat por ofício (entra em `itens.md` 4.3)

`B_mat = clamp(5 · (P_med − 1) + b_esp − 10 · n_avar, −10, 15)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| P_med | float | 1–3 | potência média das plantas do núcleo (alquimia); 1 para forja e construção |
| b_esp | int | 0 ou 15 | insumo especial: pele de urso, peça de Relíquia desmontada |
| n_avar | int | 0–1 | algum insumo vem de desmonte Avariado |
| B_mat | int | −10–15 | bônus de material |

Exemplo: Poção de mana com 1 flor-da-lua (2) e 1 musgo-de-veio (3) no núcleo: P_med 2,5 → B_mat 7,5 → 7 (arredonda para baixo).

### 4.7 Quebra ao desencaixar

`p_quebra = 0,10` (serviço) ou `0,10 − 0,001 · (L − 50)` (ferreiro de armas, L 51–100). Faixa 0,05–0,10. Exemplo: L 80 → 7%.

### 4.8 Retorno do desmonte

`n_ret = max(1, floor(r_d · n_ins))`, `r_d = 0,5` se durabilidade ≥ 40% (Novo, Gasto), senão 0,25. n_ins = insumos da receita (drop sem receita: tabela por slot, 3 sucata arma, 2 cabeça/corpo, × tier). Exemplo: Elmo de chapa Gasto (3 barras + 1 couro = 4) → 2 itens, a começar pelos de maior V.

## 5. Edge Cases

- **Terceiro ofício de produção chega ao 50:** fica no 50 com XP 0; a XP extra se perde e o aviso aparece a cada ganho, com limite de um por minuto.
- **Ramo não escolhido ao chegar ao 50:** o mesmo; escolher com o treinador destrava na hora, sem XP retroativa.
- **Inventário cheio no fim da coleta:** cancela sem gastar carga (3.2.6). No fim de um craft: o item cai no chão com reserva de D3 para o artesão, e o material já foi gasto (a ação concluiu).
- **Dois jogadores esgotam o ponto ao mesmo tempo:** mantém `player.gd:1137` ("Alguém chegou antes"), sem carga gasta para o segundo.
- **Fisgada sem pressionar ou antes da boia:** G antes de t_f não conta e não cancela; o peixe sai normal aos 4 s.
- **Desconectar no meio de um craft ou lote:** cancela a unidade atual sem gastar material; as já feitas ficam.
- **Artesão renomeado ou apagado:** o item mostra o nome gravado no momento; o id serve só para estatística.
- **Desencaixar com o circuito na barra rápida:** o slot da barra esvazia; o circuito partido vira 1 sucata, avisado antes ("10% de partir").
- **Desmontar item com feitio ou de Relíquia:** feitio se perde; Relíquia dá b_esp = 15 no próximo craft com aquela peça e pede confirmação dupla.
- **Item feito vendido ao Otávio:** recusado (V18); a janela já mostra a opção em cinza.
- **Planta de qualidade errada no núcleo:** não aparece como opção na janela; o servidor recusa se vier.

## 6. Dependencies

| Sistema | Este GDD usa | Precisa citar este GDD |
|---|---|---|
| `sistemas-de-personagem.md` D10–D13, D20, D23, D24 | regras aprovadas | D10/D20/D24 apontam para cá na implementação (desencaixe, trava do 50) |
| `itens.md` | catálogo de materiais (§3.8), Q e graus (3.5, 4.3), V (4.5), circuitos (3.10) | §3.8 troca "futuro `oficios.md`" por este arquivo; recebe barra de ferro e tábua; 4.3 cita B_mat de 4.6 |
| `construcoes.md` | estruturas, estações na vila (§3.3, §3.6) | 4.3 adota f_dif e a curva daqui; 4.4 adota custos com tábua (3.4) |
| `bestiario-e-ecologia.md` | flora, qualidades, secundários, drops (§3.10–3.11) | §3.10 troca "GDD de alquimia" por este arquivo |
| `economia.md` | preços, custo do desencaixe, ouro/hora | dono dos preços; cita 3.8 (fontes, sumidouros, regra sem arbitragem) |
| `npcs.md` | Bruno, herbolária, carpinteiro, Otávio como treinadores | serviço "treino de ofício" e escolha de ramo |
| `cenario-e-mapa.md` | posição dos nós novos e de pedra/minério | lista de nós por zona |
| `som.md`, `ux/` | cue da fisgada e do achado; janela de ofício | idem |
| `missoes.md` | entregas de material (lenha do Bruno, `quests.gd:21`) | missões de ofício |

## 7. Tuning Knobs

| Knob | Valor | Faixa segura | Afeta |
|---|---|---|---|
| Redução de tempo por nível | 0,30 | 0,15–0,40 | ritmo da coleta no fim; acima de 0,4, a ação fica mais curta que a animação |
| Divisor do p_extra | 200 | 150–300 | oferta de material; 150 dá até 67% de extra |
| p_ach base / por nível | 0,02 / 0,0003 | 0,01–0,04 / 0–0,0005 | raridade da surpresa |
| Mult. da fisgada | 3 | 2–4 | valor do minigame |
| J | 0,6 s | 0,4–1,0 | dificuldade da fisgada (acessibilidade: ≥ 0,6) |
| Corte e queda de f_dif | 10 / 0,05 | 5–15 / 0,03–0,1 | quanto receita fácil ainda dá XP |
| X_base | 3.4 | ±30% | horas até o 50 (61 250 XP) |
| Redução por grau de ferramenta | 5/10/15% | 0–20% | valor da ferramenta feita |
| p_quebra | 0,10 | 0,05–0,20 | risco de mexer em circuito |
| Taxa de estação da vila (3.8) | 3 de ouro | 2–5 | sumidouro de quem produz; < 2 deixa o R da faixa 5–10 acima de 0,45 (`economia.md` §4.7) |
| r_d do desmonte | 0,5 / 0,25 | 0,25–0,6 | reciclagem; acima de 0,6 desmontar e refazer vira lucro |

## 8. Acceptance Criteria

1. Com 2 ofícios de produção acima do 50, ganhar XP num terceiro no nível 50 não muda o nível nem a XP, e o aviso aparece.
2. Sem ramo escolhido, forja 50 não passa ao 51; depois da escolha com o Bruno, passa.
3. Receita com L_rec 55 é recusada pelo servidor para quem não tem o ramo, mesmo com pedido forjado pelo cliente.
4. Coleta nível 1 dura 2,0 s e pesca 4,0 s (D23); coleta 100 com foice Obra-prima dura 1,19 s ± 0,05.
5. Em 10 000 coletas simuladas no nível 60, a média de itens por carga fica em 1,30 ± 0,02.
6. Com inventário cheio, G na fonte não gasta carga e mostra "Sem espaço."
7. Fisgada: G 0,5 s após t_f com RTT 0 conta; 0,7 s não conta; com RTT 200 ms, 0,7 s conta.
8. Errar a fisgada sempre entrega o peixe ao fim da ação.
9. Andar ou levar dano durante um craft cancela a unidade e não consome material.
10. Todo item feito tem `data.crafter` e o tooltip mostra "feito por [nome]".
11. Machado de sapa feito no nível 30 dá 22 XP; no nível 42 ou acima, 0 XP.
12. Desencaixe pelo serviço: em 10 000 tentativas simuladas, 10% ± 1% partem; ferreiro 100: 5% ± 1%.
13. Com s = 0,25 e dentro da cota diária (`economia.md` §4.2), vender 1 barra de ferro (V 12) rende 3 de ouro e 1 sucata (V 4) rende 1; um lote de N barras rende o mesmo ouro que um lote de 3N sucatas (testar N = 1, 4 e 10: 3, 12 e 30 de ouro). Refundir nunca rende ouro.
14. Desmontar um Elmo de chapa Gasto devolve 2 itens; Avariado, 1.

## Perguntas abertas

- **P1 Pesca:** **Decidido (Leonardo, 2026-12-03; V36):** fisgada opcional; acertar o tempo dá bônus, errar não perde o peixe (a captura sai como sem minigame).
- **P2 Ramo:** **Decidido (Leonardo, 2026-12-03; V37):** o ramo escolhido no 50 é definitivo; o treinador não troca.
- **Troca entre jogadores:** **Decidido (Leonardo, 2026-12-03; V32):** itens produzidos por ofício podem ser trocados direto entre dois jogadores (regras em `economia.md`); não há casa de leilão. A produção não muda.
- Escopo: quais nós novos (raiz-de-bruxa, flor-da-lua) entram no slice; sem eles, estamina e mana só vêm de drop e loja.
