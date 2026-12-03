---
status: rascunho (brainstorm rodada 1)
date: 2026-12-03
system: Itens (armas, armaduras, consumíveis, materiais, circuitos, raridade, feitios, qualidade de artesão)
depends_on: D3, D4, D13, D15, D16, D24, D25 (docs/design/sistemas-de-personagem.md)
---

# Itens

## 0. Diagnóstico: o que está duro hoje

- **Bônus é só um número.** `items.gd:66` rola apenas `attack` 1–3 ou `defense` 1–2; o nome vira "Arco curto +2" (`items.gd:243-247`). Nenhum item muda *como* se joga.
- **O raro quase nunca é seu.** `roll_rare_gear` sorteia entre os 16 itens de tier 1 de todas as classes (`items.gd:261-272`), mas cada classe só usa 2–4 tipos de arma (`game_classes.gd:108-116`). Um Vagante sem Graça tem 2/16 = 12,5% de chance de a arma rara servir.
- **Tier 2 não tem origem.** `espada_aco`, `cota_malha` etc. existem em `items.gd:34-60`, mas nada no jogo os solta; só aparecem no modo demo (`client_main.gd:380`).
- **Bônus pesa pouco contra a classe.** Ataque de classe 8–16 + 1–2/nível (`game_classes.gd:33-100`); +1 a +3 de bônus some no nível 5.
- **Qualidade de artesão (D13) não existe.** `quality.gd` é a qualidade *gráfica* (`quality.gd:1-10`); não há rolagem, grau nem assinatura.
- **Metade dos drops não serve para nada.** `pele_lobo`, `couro`, `pele_urso`, `pena` (`items.gd:84-91`) não têm receita, venda nem missão; só pesam (2,5 kg e 6 kg). Grep em `src/`: nenhum consumidor fora do demo.
- **Poção cai demais e não se compra.** Lobo solta poção em 35% (`wolf.gd:25`), animais 20% (`fauna.gd:34`); não há loja (`villager.gd:20`, `player.gd:1163`). A poção não é decisão, é sobra.
- **Nomes de fantasia genérica.** "Orbe arcano", "Chapéu de mago", "Espada e escudo de aço" (`items.gd:35-58`) não falam do pós-guerra nem do dieselpunk; "Arcano" já é nome das entidades no roteiro (§1.4.2).
- **Circuito é um botão fixo.** Três circuitos com efeito, custo e Exposição iguais para todo mundo (`circuits.gd:12-21`, D24); não há grau, componente nem montagem.

## 1. Overview

Itens são o principal canal de resposta do mundo ao jogador: o que ele mata, coleta e faz volta como objeto com procedência, desgaste, feitios e assinatura. Este GDD define a identidade dos itens no mundo de Auralis (sucata da guerra, peças nobres com runas, peças de circuito montadas por sem Graça), uma escada de raridade para drops (Simples, Notável, Raro, Relíquia), um conjunto de **feitios** (bônus com efeito de jogo, não só número), a qualidade de artesão de D13 (Comum a Obra-prima), o destino de todo material e a regra de origem do tier 2. Mantém D15 (armas por classe) e D16 (durabilidade e conserto) como estão.

## 2. Player Fantasy

"Esta baioneta foi de alguém." O jogador sem Graça vive de restos da guerra e do que monta com as próprias mãos; o com Graça carrega peças rúnicas que funcionam sem que ele saiba por quê. Achar um item é ler a história dele: de onde veio, quem fez, quanto já apanhou. Um drop bom muda o jeito de lutar (um circuito isolado deixa o sem Graça arriscar mais), e um item feito por outro jogador leva o nome dele pela floresta.

## 3. Detailed Rules

### 3.1 Identidade e nomes

Todo equipamento tem **procedência**, que define o vocabulário do nome e o peso dos feitios (3.3):

| Procedência | Quem usa mais | Vocabulário | Exemplos (renomeia o tier 1/2 atual) |
|---|---|---|---|
| **Trincheira** (excedente militar) | sem Graça | ferro, aço de fundição, rebite, lona, couro encerado | Porrete de trincheira / Porrete cravejado; Baioneta e escudo de chapa / Espada e broquel de aço; Machado de sapa; Lança de patrulha; Besta de parapeito; Adagas de trincheira; Elmo de chapa; Gibão encerado; Cota de malha rebitada |
| **Academia** (rúnica, nobre) | com Graça | carvalho, teixo, prata, runa, selo | Cajado rúnico de carvalho / de teixo; Orbe de cristal / Orbe selado; Grimório de estudante / Grimório anotado; Chapéu de aula; Cajado de folha / de folha antiga |
| **Oficina** (feita por jogador) | todos | nome do artesão + grau | "Gibão encerado, bom — feito por Lia" |

Regras: no texto do mundo, peças da Academia dizem "Graça"; peças de oficina e circuitos dizem "Corrente". Nenhum nome usa "arcano" (reservado às entidades). **Pergunta aberta P1** (registro dos nomes): padrão deste rascunho é o sóbrio de procedência acima.

**Pergunta aberta (revisão 5.2, armas de fogo):** "Baioneta" supõe arma de fogo, que o mundo não definiu. Se não houver fuzil no canon, o nome muda (aqui e na Relíquia de 3.7). Decisão do Leonardo; o rascunho não muda o nome até lá.

**Vocabulário (revisão N1, N5):** "Marcados" é termo do bestiário (bichos tocados pela Corrente). Por isso a raridade usa **Simples/Notável** (não Comum/Marcado) e os bônus de item se chamam **feitios** (não marcas); "Comum" fica só para o grau de artesão (D13). Nomes provisórios; os finais entram nas perguntas "nomes" e "raridade" já enviadas.

### 3.2 Raridade de drop

Quando um abate solta equipamento (chance por criatura, 3.6), a raridade é sorteada:

| Raridade | Feitios | Cor do nome | Chance base |
|---|---|---|---|
| Simples | 0 | texto claro | 55% |
| Notável | 1 | ocre apagado | 35% |
| Raro | 2 | aço azulado | 9% |
| Relíquia | 2 + traço único | `latao_300` com selo/ícone próprio | 1% |

A cor segue a paleta dessaturada (GUIA_DE_ESTILO). Na UI, ciano (`corrente`) é o único acento e vermelho (`carimbo`) é perigo/hostil; a Relíquia **não usa nenhum dos dois**, para não ler como "hostil", e se distingue pelo selo (revisão C32; ux §3.1). Relíquias são uma lista curta escrita à mão (3.7), não geradas.

### 3.3 Feitios (bônus com efeito)

Substituem `BONUS_ROLLS`. Um feitio = atributo + nome curto que entra no nome do item ("Machado de sapa, afiado e isolado"). Sem repetir feitio no mesmo item.

| Feitio | Efeito por tier T | Slots | Peso Trincheira / Academia |
|---|---|---|---|
| Afiada | +ataque 2–3 × T | arma | 3 / 1 |
| Reforçada | +defesa 1–2 × T | cabeça, corpo, arma com escudo | 3 / 1 |
| Robusta | +vida máx 6–10 × T | corpo, cabeça | 2 / 1 |
| Incansável | +estamina máx 6–10 × T | todos | 2 / 0 |
| Bento | +mana máx 6–10 × T | todos | 0 / 3 |
| Ligeira | −6 a −10% recarga do ataque básico | arma | 1 / 2 |
| Leve | −40% peso | todos | 2 / 2 |
| Durável | +30 a +50% durabilidade máx | todos | 2 / 1 |
| Isolada | −15 a −25% Exposição ganha (morte e circuito) | cabeça, corpo | 1 / 0 |
| Absorvente | +1 a +2 de Carga por abate | arma | 1 / 0 |
| Rúnica | +8 a +12% dano de magias | arma | 0 / 2 |

Feitios que não servem ao nascimento do portador (Bento para sem Graça; Isolada e Absorvente para com Graça) ficam visíveis mas inertes, mostradas em cinza no tooltip.

### 3.4 Viés de classe no drop

O item sorteado para um drop de equipamento sai, com probabilidade β, do conjunto que a classe de quem abateu pode usar (armas de `GameClasses.WEAPONS` + toda cabeça e corpo); senão, do conjunto inteiro do tier. Mantém a troca entre jogadores sem frustrar o solo.

### 3.5 Qualidade de artesão (D13)

Todo equipamento, circuito e consumível feito por ofício rola uma **qualidade** Q (fórmula 4.3) no servidor e guarda `data.crafter` (nome do personagem). Graus:

| Q | Grau | Mult. de atributo e durabilidade | Extra |
|---|---|---|---|
| 0–59 | Comum | ×1,00 | — |
| 60–84 | Bom | ×1,10 | — |
| 85–97 | Fino | ×1,20 | 1 feitio escolhido pelo artesão entre 2 sorteados |
| 98–100 | Obra-prima | ×1,30 | 1 feitio escolhido + nome inscrito na lâmina/forro (texto livre curto, filtrado) |

Consumíveis feitos: o grau multiplica o efeito (poção Boa cura 55 em vez de 50). Circuitos: o grau reduz a Exposição por uso (4.4). O piso é **Comum**, como em D13 ("de comum a obra-prima"); o grau Tosco foi cortado (revisão C17).

### 3.6 Origem de cada tier

| Fonte | Tier 1 | Tier 2 |
|---|---|---|
| Lobo / javali (zona 3) | 4% / 5% de equipamento | 0 |
| Lobo / javali (zona 4) | 5% / 6% | 20% dos equipamentos que caem são tier 2 |
| Urso | 15% | 40% dos equipamentos que caem são tier 2 |
| Mercador (Otávio, quando abrir a loja) | Simples, sem feitio, preço 4.5 | não vende |
| Forja (ofício) | receitas nível 1–19 | receitas nível 20+ |
| Missões | itens fixos nomeados | arco do Cinzento (recompensa final) |

O tier 2 fica possível por caça (urso, zona 4) e por ofício, nunca por compra.

### 3.7 Relíquias (exemplos, *provisório*)

Cada uma: base tier 2, 2 feitios fixos e um traço. Caem só de urso (dentro do 1% de Relíquia) ou de missão.
- **Baioneta do 3º Batalhão** (espada e broquel): Afiada, Durável; *traço:* golpe que mata devolve 5 de estamina.
- **Lanterna de patrulha apagada** (orbe): Bento, Leve; *traço:* à noite, +15% dano de magias.
- **Couraça de quem voltou** (corpo): Robusta, Isolada; *traço:* ao morrer, perde 5% de durabilidade em vez de 10%.

### 3.8 Materiais: todo material tem saída

| Material | Saídas (ofício dono no GDD indicado) |
|---|---|
| Pele de lobo | Forja/armeiro: forro de gibão (2), capuz; mercador compra |
| Couro | Forja: gibão encerado (3), bainha; construção: bolsa (+slots) |
| Pele de urso | Forja: couraça de pele (tier 2); construção: saco de dormir |
| Pena | Alquimia: penacho de rastreio (consumível); flechas se houver munição (fora de escopo) |
| Carne, peixe, frutas, erva | Pet (D25), cozinha na fogueira (construções.md), alquimia |
| Madeira | Forja (cabos), construção (fogueira, bancada) |
| Resina de pinheiro (*novo*; onde e quanto: `bestiario-e-ecologia.md` §3.10, pinheiro da zona 4, 30%) | Isolante de circuito, Unguento de resina |
| Cristal de Corrente | Carga (D24); acumulador de circuito |
| Sucata de trincheira (*novo*, drop na zona 4, de autômatos e dos restos de guerra do mapa; nome único, revisão C15) | Condutor e nó de circuito; conserto feito por jogador |

**Este GDD é o dono do catálogo de materiais** (revisão C13): o bestiário só pode soltar o que está nesta tabela, e construções só pode custar o que está nela (revisão C16). Os materiais novos citados no bestiário (§3.5–3.7) entram aqui, com saída, antes de poderem cair. **Pergunta aberta (escopo, revisão C13):** quais entram no slice; a recomendação é um material próprio por espécie jogável até o 15, todos vendáveis, e os de autômatos e ecos só na região 15–22.

Mercador compra todo material a preço baixo (4.5); é a válvula para o jogador travado por peso. **Pergunta aberta P2** (o mercador compra materiais?).

### 3.9 Consumíveis

- Poções continuam (vida 50, mana 40, estamina 40, recarga 1 s). As chances de drop são do bestiário (`bestiario-e-ecologia.md` §3.11, dono; revisão C12); passam a ser vendidas e feitas na alquimia.
- **Unguento de resina** (novo): por 10 min, −30% de Exposição ganha. Não trata Exposição (o roteiro diz: controlável, sem cura; a cura em ouro de D22 continua só na Curandeira Ilsa).
- **Carne assada / peixe na brasa** (novos, fogueira): +2 vida/s por 20 s fora de combate; o pet come com +25% de fome.
- **Atadura de couro** (nova): canalizada 3 s, cura 30; interrompida por dano.

### 3.10 Circuitos

- Circuitos que caem são **"de trincheira"**: grau Comum fixo, Exposição por uso 1,0 (igual a D24).
- Circuitos montados na forja (ramo ferreiro de armas, D20) levam componentes: **acumulador** (cristal), **condutor** (sucata), **isolante** (resina). O grau reduz a Exposição por uso (4.4) e pode somar um feitio de circuito: *Econômico* (−20% Carga), *Potente* (+20% dano), *Isolado* (−0,25 Exposição por uso).
- Desencaixar na forja custa ouro (sumidouro) e devolve o circuito com 10% de chance de se partir ("vasos que se partem", roteiro §1.3.1).

### 3.11 Desgaste visível

Estados pelo percentual de durabilidade: Novo (≥80%), Gasto (40–79%), Avariado (1–39%), Quebrado (0, sem atributos, D16). O estado aparece no nome do tooltip e escurece a rampa `metal` da camada (sem arte nova).

## 4. Formulas

### 4.1 Raridade sorteada

`P(r) = w_r · k_r(criatura) / Σ_j (w_j · k_j(criatura))`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| w_r | float | Simples 55, Notável 35, Raro 9, Relíquia 1 | peso base |
| k_r | float | 1,0–3,0 | multiplicador da criatura; urso: Raro ×2, Relíquia ×3 |
| P(r) | float | 0–1 | chance da raridade r |

Saída limitada a [0,1] e soma 1. Exemplo urso: pesos 55, 35, 18, 3 → Σ 111; Relíquia = 3/111 ≈ 2,7%, Raro ≈ 16,2%.

### 4.2 Viés de classe

`P_própria = β + (1 − β) · n_própria / n_pool`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| β | float | 0–1 (padrão 0,6) | viés para a classe de quem abateu |
| n_própria | int | 1–n_pool | itens do tier que a classe usa |
| n_pool | int | ≥1 | itens do tier |
| P_própria | float | β–1 | chance de o item servir |

Mínimo β (classe sem item no pool, impossível hoje), máximo 1. Exemplo: Vagante sem Graça, tier 1, n_própria = 2 armas + 5 cabeça/corpo = 7, n_pool = 16 → 0,6 + 0,4·7/16 = 0,775 (hoje 0,44; só arma hoje 0,125, com viés ≈ 0,6·2/7 + 0,4·2/16 = 0,22).

### 4.3 Qualidade de artesão

`Q = clamp(50 + 2·(L_of − L_rec) + B_mat + U(−15, +15), 0, 100)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| L_of | int | 1–100 | nível do ofício do artesão |
| L_rec | int | 1–100 | nível da receita (só pode fazer se L_of ≥ L_rec) |
| B_mat | int | −10 a +15 | material: Avariado/gasto −10, comum 0, de urso/Relíquia desmontada +15 |
| U | int | −15–15 | sorteio uniforme no servidor |
| Q | int | 0–100 | qualidade (grau em 3.5) |

A diferença de nível conta até +20 (corte em L_of − L_rec = 10), para não garantir Obra-prima só por nível alto. Como L_of ≥ L_rec, o mínimo real é 50 + 0 − 10 − 15 = 25 e o máximo 50 + 20 + 15 + 15 = 100; o clamp só protege dados ruins. Abaixo de 60 o grau é sempre Comum (piso de D13); material ruim só baixa a chance de grau melhor. Exemplo: forja 32, receita 25, pele de urso: 50 + 14 + 15 + U; com U = +8 → 87 = **Fino**. Chance de Obra-prima nesse caso: Q ≥ 98 exige U ≥ 19 → 0%; com diferença ≥ 10 e +15 de material, 85 + U ≥ 98 exige U ≥ 13 → 3/31 ≈ 10%. Fino ou melhor nesse caso: U ≥ 0 → 52%. *Ajuste:* se Obra-prima ficar comum demais em teste, o corte de nível baixa para +16.

### 4.4 Exposição por uso de circuito

`E_uso = E_base · g_c − m_iso`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| E_base | float | 1,0 | D24 |
| g_c | float | Comum 1,0; Bom 0,85; Fino 0,7; Obra-prima 0,5 | fator do grau |
| m_iso | float | 0 ou 0,25 | feitio Isolado |
| E_uso | float | 0,25–1,0 | Exposição somada por uso |

Mínimo 0,25 (Obra-prima Isolado), máximo 1,0 (Comum, igual a D24). Nunca zero: o corpo sempre paga. Exemplo: circuito Fino Isolado → 1,0·0,7 − 0,25 = 0,45.

### 4.5 Valor de item (compra e venda)

`V = V_base · T · g · (1 + 0,4·M)`; compra no mercador = V; venda ao mercador = floor(0,25·V)

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| V_base | int | arma 40, corpo 35, cabeça 25, circuito 60, poção 15, material 1–8 | valor de referência |
| T | int | 1–2 | tier (materiais e poções: 1) |
| g | float | 1,00–1,30 | grau (drops: 1,0) |
| M | int | 0–3 | feitios |
| V | int | 1–176 | preço |

Mínimo 1 (material barato, venda arredonda para 0 → piso de 1). Referências de topo: circuito Obra-prima com feitio 60·1·1,3·1,4 ≈ 109; arma tier 2 Obra-prima com 1 feitio 40·2·1,3·1,4 ≈ 146; Relíquia (T2, M = 3 contando o traço) 40·2·1,0·2,2 = 176. O mercador compra Relíquias pelo valor de venda, mas nunca as revende. Exemplo: Gibão encerado Bom, Robusto → 35·1·1,1·1,4 = 53,9 → 54; venda 13.

## 5. Edge Cases

- **Item antigo no banco** com `data.bonus = {attack: 2}`: migra para feitio Afiada com o mesmo valor; nome passa a "…, afiada". Itens de tier 2 dados no demo continuam válidos.
- **Feitio inerte** (Bento em sem Graça): fica no item, não soma; o tooltip avisa "sem efeito para quem nasceu sem Graça".
- **Viés de classe com grupo** (quando existir): usa a classe de quem tem a reserva de loot (D3); com reserva de grupo, sorteia um membro.
- **Artesão renomeado ou apagado:** `crafter` grava o nome no momento da criação; não segue renomeação.
- **Obra-prima com texto inscrito ofensivo:** filtro de palavras no servidor; recusado → sem inscrição, grau mantido.
- **Durabilidade máxima mudou pelo feitio Durável:** conserto usa a máxima da instância, não a do slot (`items.gd:228` passa a ler `data.dur_max` se houver).
- **Circuito se parte ao desencaixar:** o ouro é cobrado mesmo assim; o servidor grava ouro e item na mesma transação.
- **Unguento e Curandeira juntos:** o unguento só afeta ganho futuro; o tratamento continua por ponto.
- **Venda de item equipado ou da missão ativa:** recusada; o servidor exige o item no inventário e fora de objetivo "entregar" em andamento.
- **Mercador sem ouro infinito?** Mercador NPC tem ouro infinito; o limite é o preço baixo (25%).

## 6. Dependencies

- `classes.md` (armas por classe, D15) — viés 3.4.
- `habilidades-e-efeitos.md` — feitios Ligeira, Rúnica, efeitos dos consumíveis, Exposição por circuito.
- `bestiario-e-ecologia.md` — dono das chances de drop por criatura (poção incluída) e da flora (onde e quanto); consome o catálogo de 3.8.
- `construcoes.md` — fogueira (comida), bolsas; `npcs.md` — loja do Otávio, ferreiro, desencaixe.
- `missoes.md` — recompensas nomeadas e Relíquias de missão.
- `personagens-e-animacao.md` — escurecer rampa `metal` por desgaste; camada por tipo de arma.
- `design/ux/interface-e-componentes.md` — tooltip com procedência, feitios, grau, artesão, estado.
- Ofícios de produção (forja, alquimia) — ainda sem GDD; receitas citadas aqui são o contrato mínimo.

## 7. Tuning Knobs

| Knob | Padrão | Faixa segura | Efeito |
|---|---|---|---|
| Pesos de raridade | 55/35/9/1 | Relíquia 0,5–2 | frequência de "momento" |
| β viés de classe | 0,6 | 0,4–0,8 | alto = menos troca, mais satisfação solo |
| Faixas dos feitios | tabela 3.3 | ±50% | relevância do drop contra a classe |
| Chance de equipamento por criatura | 4/5/15% | 3–20% | volume de itens |
| Drop de poção | ver `bestiario-e-ecologia.md` §7 (dono) | — | demanda na loja e alquimia |
| Mult. dos graus | 1,00–1,30 | 1,0–1,4 | quanto o artesão importa |
| Corte de nível em Q | +20 | 10–30 | nível vs sorte |
| Fator de venda | 0,25 | 0,15–0,35 | fonte de ouro pela venda |
| Chance de partir ao desencaixar | 10% | 0–25% | risco de mexer no circuito |

Todos ficam em dados (`Items`/recurso externo), não no código.

## 8. Acceptance Criteria

1. Em 10 000 drops simulados de lobo na zona 3, as raridades ficam a ±1 ponto de 55/35/9/1.
2. Para um Vagante sem Graça, ≥ 75% dos equipamentos sorteados podem ser equipados (teste unitário com β = 0,6).
3. Urso e zona 4 soltam tier 2; nenhuma outra fonte de drop solta tier 2 (teste por tabela).
4. `Q` fica em [0,100] para todas as entradas extremas; nenhum item feito sai abaixo do grau Comum.
5. Exposição por circuito nunca é < 0,25 nem > 1,0.
6. Cada material de 3.8 tem ao menos uma receita ou o preço de venda > 0 (teste que percorre `DEFS`).
7. Nenhum `name` em `Items.DEFS` contém "arcano", "engenharia", "física" ou "ciência".
8. Item antigo com `bonus` carrega e mostra o feitio equivalente, sem perder valor.
9. Tooltip mostra procedência, raridade, feitios (inertes em cinza), grau, artesão e estado de desgaste (screenshot em `production/qa/evidence/`).
