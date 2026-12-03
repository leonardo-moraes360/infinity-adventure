---
status: aprovado em visão (2026-12-03), números provisórios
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

Regras: no texto do mundo, peças da Academia dizem "Graça"; peças de oficina e circuitos dizem "Corrente". Nenhum nome usa "arcano" (reservado às entidades). **Decidido (Leonardo, 2026-12-03, V16):** itens têm nome sóbrio pela procedência ("Machado de sapa"), como na tabela acima; o mundo entra na descrição do tooltip, não no nome. Skills mantêm os nomes de D5 (fora deste GDD).

**Decidido (Leonardo, 2026-12-03; V20; revisão 5.2, armas de fogo):** armas de fogo são raras, só de oficiais e do front, e o jogador não as usa. "Baioneta" fica: é a lâmina avulsa de um fuzil de oficial, montada em cabo de trincheira (a descrição diz isso), aqui e na Relíquia de 3.7. Nenhum item jogável dispara.

**Vocabulário (revisão N1, N5):** "Marcados" é termo do bestiário (bichos tocados pela Corrente). Por isso a raridade usa **Simples/Notável** (não Comum/Marcado) e os bônus de item se chamam **feitios** (não marcas); "Comum" fica só para o grau de artesão (D13). Nomes provisórios; os finais entram nas perguntas "nomes" e "raridade" já enviadas.

### 3.2 Raridade de drop

Quando um abate solta equipamento (chance por criatura, 3.6), a raridade é sorteada:

| Raridade | Feitios | Cor do nome | Chance base |
|---|---|---|---|
| Simples | 0 | texto claro | 55% |
| Notável | 1 | ocre apagado | 35% |
| Raro | 2 | aço azulado | 9% |
| Relíquia | 2 + traço único | token `rar_reliquia` (vermelho lacre; valor de cor em `ux/interface-e-componentes.md`), sempre com selo/ícone próprio | 1% |

**Decidido (Leonardo, 2026-12-03, V17):** raridade em tons apagados; **só a Relíquia é vermelha**. Isso substitui a solução `latao_300` da revisão C32. Para não ler como "hostil" (`carimbo` é perigo na UI), a Relíquia usa um vermelho de **lacre** (mais escuro e menos saturado que `carimbo`; token a criar em `ux`) e **nunca aparece sem o selo** ao lado do nome; o vermelho sozinho, sem selo, continua significando perigo. Ciano (`corrente`) segue fora da raridade. Relíquias são uma lista curta escrita à mão (3.7), não geradas.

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
| Encerada | proteção de clima p = 0,25 contra `garoa` e `chuva` (4.6) | cabeça, corpo | 2 / 1 |
| Velada | o portador com Graça perde metade da prioridade de alvo dos autômatos (4.7) | cabeça, corpo | 0 / 2 |

Feitios que não servem ao nascimento do portador (Bento e Velada para sem Graça; Isolada e Absorvente para com Graça) ficam visíveis mas inertes, mostradas em cinza no tooltip.

**Velada (V6):** **Decidido (Leonardo, 2026-12-03, V6):** autômatos da guerra atacam primeiro quem tem Graça. A regra de alvo é do bestiário; daqui sai só a válvula de item, para não punir em excesso quem tem Graça: Velada (peças da Academia) corta pela metade o peso extra que a Graça dá na escolha de alvo. Não existe item que **aumente** o interesse dos autômatos pelo sem Graça; nenhum feitio novo pesa contra ele.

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
| Mercador (Otávio, loja em 3.12) | Simples, sem feitio, grau Comum, preço 4.5 | não vende |
| Espólio de povos (rendição, 3.13) | pela tabela da criatura (bestiário) | idem |
| Forja (ofício) | receitas nível 1–19 | receitas nível 20+ |
| Missões | itens fixos nomeados | arco do Cinzento (recompensa final) |

O tier 2 fica possível por caça (urso, zona 4) e por ofício, nunca por compra.

### 3.7 Relíquias (exemplos, *provisório*)

Cada uma: base tier 2, 2 feitios fixos e um traço. Caem só de urso (dentro do 1% de Relíquia) ou de missão.
- **Baioneta do 3º Batalhão** (espada e broquel): Afiada, Durável; *traço:* golpe que mata devolve 5 de estamina.
- **Lanterna de patrulha apagada** (orbe): Bento, Leve; *traço:* à noite, +15% dano de magias.
- **Couraça de quem voltou** (corpo): Robusta, Isolada; *traço:* ao morrer, perde 5% de durabilidade em vez de 10%.

### 3.8 Materiais: todo material tem saída

| Material | Saídas (ofício dono no GDD indicado) | V *(provisório)* | Venda por unidade |
|---|---|---|---|
| Pele de lobo | Forja/armeiro: forro de gibão (2), Capuz de pele de lobo (3.14) | 6 | 1,5 |
| Couro | Forja: gibão encerado (3), Capa encerada (3.14), bainha; construção: bolsa (+slots) | 6 | 1,5 |
| Pele de urso | Forja: couraça de pele (tier 2); construção: saco de dormir | 16 | 4 |
| Pele de raposa (*novo*; raposa, zonas 2/3/5) | Forja: forro do Capuz de pele de lobo (alternativa à pele de lobo); entrega da missão da Marta (V21) | 5 | 1,25 |
| Presa de javali (*novo*; javali 30%) | Forja: Porrete cravejado e cabo cravejado (tier 1) | 5 | 1,25 |
| Pena | Alquimia: penacho de rastreio (consumível); flechas se houver munição (fora de escopo) | 2 | 0,5 |
| Carne, peixe | Pet (D25), cozinha na fogueira (construções.md) | 3 | 0,75 |
| Frutas, bolota (*bolota nova*; carvalho 30%) | Pet; bolota também isca de javali | 2 | 0,5 |
| Erva | Alquimia (poção de vida) | 4 | 1 |
| Raiz-de-bruxa (*novo*; zona 3, perto de amuletos) | Alquimia (poção de estamina) | 4 | 1 |
| Flor-da-lua (*novo*; Clareira da Lua, noite) | Alquimia (poção de mana) | 6 | 1,5 |
| Madeira | Forja (cabos), construção (fogueira, bancada) | 2 | 0,5 |
| Resina de pinheiro (*novo*; onde e quanto: `bestiario-e-ecologia.md` §3.10, pinheiro da zona 4, 30%) | Isolante de circuito, Unguento de resina, cera da Capa encerada | 8 | 2 |
| Musgo-de-veio (*novo*; nó raro onde a Corrente aflora, bestiário §3.10) | Ingrediente do Unguento de resina, no lugar da resina (3.9); **não** trata Exposição | 8 | 2 |
| Cristal de Corrente | Carga (D24); acumulador de circuito | 12 | 3 |
| Sucata de trincheira (*novo*, drop na zona 4, de autômatos e dos restos de guerra do mapa; nome único, revisão C15) | Condutor e nó de circuito; conserto feito por jogador | 4 | 1 |

A coluna "Venda por unidade" é 0,25·V; o Otávio paga **por lote**, com `floor` uma vez por transação e saturação diária por material (`economia.md` §3.6 e §4.2, dono do fator de venda).

**Este GDD é o dono do catálogo de materiais** (revisão C13): o bestiário só pode soltar o que está nesta tabela, e construções só pode custar o que está nela (revisão C16).

**Decidido (economy-designer, rodada 3, 2026-12-03; revisão C13, corte do slice):** entram no slice (níveis 1–15) só os materiais acima, cada um com receita ou entrega declarada e venda. **Ficam fora do slice** (sem receita até o 15; entram com a região 15–22 ou com o GDD de alquimia avançada): pele de coelho, pena negra, olho de coruja, galhada, glândula de veneno (não há antídoto no slice), veia de Corrente, cardo-cinza, mel, junco, cogumelo-de-trincheira, arame, engrenagem, núcleo de andador e cristal rachado. No slice, essas fontes soltam o material de catálogo mais próximo (substituições em `bestiario-e-ecologia.md` §3.11). Livro de skill não é material e não entra nesta regra.

**Decidido (Leonardo, 2026-12-03, V18):** o Otávio compra **todo material** a 25% do valor (fórmula por lote em `economia.md` §4.2); é a válvula para o jogador travado por peso. Ele **não compra** equipamento, circuito nem consumível: equipamento que não serve vai para troca entre jogadores ou para o desmonte na forja (devolve material; retorno em `oficios-e-producao.md` §4.8). Assim o drop de equipamento não vira fonte direta de ouro.

### 3.9 Consumíveis

- Poções continuam (vida 50, mana 40, estamina 40, recarga 1 s). As chances de drop são do bestiário (`bestiario-e-ecologia.md` §3.11, dono; revisão C12); passam a ser vendidas e feitas na alquimia.
- **Unguento de resina** (novo): por 10 min, −30% de Exposição ganha. Receita (alquimia, `oficios-e-producao.md`): erva + **resina ou musgo-de-veio** (ambos Fixidez; o musgo deixa fazer o unguento antes da zona 4). **Decidido (economy-designer, rodada 3):** o musgo-de-veio é só ingrediente; o "tira 3 de Exposição" do bestiário foi cortado, porque a Ilsa é o único tratamento (D22) e é um sumidouro de `economia.md` §4.4. Não trata Exposição (o roteiro diz: controlável, sem cura; a cura em ouro de D22 continua só na Curandeira Ilsa).
- **Carne assada / peixe na brasa** (novos, fogueira): +2 vida/s por 20 s fora de combate; o pet come com +25% de fome.
- **Atadura de couro** (nova): canalizada 3 s, cura 30; interrompida por dano.

### 3.10 Circuitos

- Circuitos que caem são **"de trincheira"**: grau Comum fixo, Exposição por uso 1,0 (igual a D24).
- Circuitos montados na forja (ramo ferreiro de armas, D20) levam componentes: **acumulador** (cristal), **condutor** (sucata), **isolante** (resina). O grau reduz a Exposição por uso (4.4) e pode somar um feitio de circuito: *Econômico* (−20% Carga), *Potente* (+20% dano), *Isolado* (−0,25 Exposição por uso).
- Desencaixar na forja custa ouro (sumidouro) e devolve o circuito com 10% de chance de se partir ("vasos que se partem", roteiro §1.3.1).

### 3.11 Desgaste visível

Estados pelo percentual de durabilidade: Novo (≥80%), Gasto (40–79%), Avariado (1–39%), Quebrado (0, sem atributos, D16). O estado aparece no nome do tooltip e escurece a rampa `metal` da camada (sem arte nova).

### 3.12 Loja do Otávio (V18)

**Decidido (Leonardo, 2026-12-03, V18):** o Otávio vende poções, ferramentas e itens de tier 1, e compra materiais a 25%. **Dono dos preços, do desconto e da venda: `economia.md` §3.3 e §4.5** (a tabela abaixo é cópia de leitura; em conflito vale economia). Estoque infinito; sem flutuação de preço nesta rodada.

| Grupo | Itens | Preço (V) |
|---|---|---|
| Poções | vida, mana, estamina | 15 cada |
| Ferramentas | Foice / Vara de pesca / Machado de lenhador (`items.gd:105-109`) | 10 / 15 / 20 |
| Armas tier 1 | todas as de `GameClasses.WEAPONS`, Simples, grau Comum, sem feitio | 40 |
| Corpo tier 1 | Gibão encerado, Capa encerada, equivalentes da Academia | 35 |
| Cabeça tier 1 | Elmo de chapa, Chapéu de aula, Capuz de pele de lobo | 25 |

- **Primeira ferramenta de cada tipo é de graça** (hoje todas são, `player.gd:1163-1176`); a partir da segunda (perdeu, quebrou, vendeu a outro jogador) paga. Mantém o tutorial de coleta sem custo.
- Não vende: tier 2, circuitos, Relíquias, materiais, Unguento (alquimia de jogador). Tier 2 fora da loja fecha o ciclo "ouro → arma melhor" (systems-index §4.4).

### 3.13 Espólio de povos rendidos (V5)

**Decidido (Leonardo, 2026-12-03, V5):** goblin, orc ou bruxa hostil que chega a 0 de vida **se rende**, e o jogador decide **matar ou poupar** (efeito na reputação: dono `npcs.md` §4; a rendição e a janela de escolha: dono `bestiario-e-ecologia.md`). Este GDD define o que cada escolha rende em itens:

| Escolha | O que cai | Quando |
|---|---|---|
| **Matar** | drop do corpo pela tabela da criatura (equipamento, raridade 4.1, material do povo) | na hora, com reserva de loot (D3) |
| **Poupar** | **tributo**: 1 material do povo garantido + ouro, valor esperado τ × o do drop do corpo (4.8); sem equipamento | na hora, entregue pelo rendido |

- O baú do acampamento (espólio de lugar, bestiário P3) existe nas duas escolhas e não muda.
- Padrão τ = 0,8: matar rende um pouco mais **agora**; poupar rende reputação. A diferença é pequena de propósito, para que a escolha seja de quem o jogador quer ser, não de cálculo. Decidido em G1 (V22).
- Relíquia só cai do corpo (matar) ou de missão; tributo nunca tem Relíquia.

### 3.14 Proteção contra clima (V12)

**Decidido (Leonardo, 2026-12-03, V12):** o clima também afeta o combate. **O quanto** cada estado pesa (visão, estamina etc.) é de `cenario-e-mapa.md` (P2 de lá). Daqui sai só a proteção de item, que **reduz a penalidade, nunca a zera** (teto 0,75, fórmula 4.6):

| Item / feitio | Slot | Proteção p | Contra | Troca |
|---|---|---|---|---|
| **Capa encerada** (nova, tier 1; couro + resina) | corpo | 0,50 | garoa, chuva | defesa de corpo −30% em relação ao Gibão encerado |
| Gibão encerado | corpo | 0,25 | garoa, chuva | — |
| **Capuz de pele de lobo** (novo, tier 1; pele de lobo) | cabeça | 0,40 vento; 0,15 garoa | vento, garoa | defesa de cabeça −30% em relação ao Elmo de chapa |
| Feitio Encerada | cabeça, corpo | +0,25 | garoa, chuva | ocupa um feitio |

- **Neblina e cinza não têm proteção de item** nesta rodada: neblina é leitura do mundo (visão), e o penacho de rastreio (3.8) é a resposta; cinza só existe na cicatriz ≥ 0,55 (região 15–22).
- Proteções de peças diferentes somam; o mesmo feitio não repete no mesmo item (3.3), mas pode estar em cabeça e corpo.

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

`V = round(V_base · T · g · (1 + 0,4·M))`; compra no Otávio = `round(V · (1 − d))`; venda ao Otávio (só materiais, V18) por lote: `floor(Σ V_m · (s·a_m + s_sat·b_m))`. **Compra e venda são de `economia.md` §4.2 e §4.5** (a venda por unidade `max(1, round(0,25·V))` foi substituída na rodada 3: pagava 50% em materiais de V 2). Este GDD fica dono só de V.

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| V_base | int | arma 40, corpo 35, cabeça 25, circuito 60, poção 15, ferramenta 10–20, material 2–16 (tabela 3.8) | valor de referência |
| T | int | 1–2 | tier (materiais, poções, ferramentas: 1) |
| g | float | 1,00–1,30 | grau (drops e loja: 1,0) |
| M | int | 0–3 | feitios (o traço de Relíquia conta 1) |
| d | float | 0–0,10 | desconto de reputação (`npcs.md`) |
| V | int | 2–176 | valor de referência do item |

`round` arredonda meio para cima. V mínimo 2 (frutas, madeira, pena), máximo 176 (Relíquia T2, M = 3: 40·2·1,0·2,2). Venda por unidade de 0,5 (V 2) a 4 (pele de urso), paga por lote (`economia.md` §4.2). Topo feito por jogador: circuito Obra-prima com feitio 60·1·1,3·1,4 ≈ 109; arma tier 2 Obra-prima com 1 feitio 40·2·1,3·1,4 ≈ 146 (V aqui só ordena a troca entre jogadores; o Otávio não compra). Exemplos: Gibão encerado Simples na loja, reputação "De casa" → 35 · 0,95 = 33,25 → 33; pele de urso vendida → round(4,0) = 4.

### 4.6 Proteção de clima

`Pen_ef(e) = Pen(e) · (1 − min(P_max, Σ_i p_i(e)))`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| e | enum | estados de `cenario-e-mapa.md` §3.7 | clima da zona |
| Pen(e) | float | definido em `cenario-e-mapa.md` | penalidade de combate do estado (ex.: −% de visão ou de regeneração de estamina) |
| p_i(e) | float | 0–0,50 por peça | proteção da peça/feitio i contra e (3.14) |
| P_max | float | 0,75 | teto da proteção somada |
| Pen_ef | float | 0,25·Pen – Pen | penalidade aplicada |

Mínimo 0,25·Pen (proteção no teto), máximo Pen (sem proteção). Nunca zero: o clima sempre pesa. Exemplo (Pen de garoa hipotética = −20% de regeneração de estamina): Capa encerada 0,5 + Capuz de pele de lobo 0,15 → 0,65 → −20 · 0,35 = −7%. Com Encerada no capuz: 0,9 → teto 0,75 → −5%.

### 4.7 Feitio Velada (alvo dos autômatos)

`W_alvo = W_base · (1 + b_G · v)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| W_base | float | > 0 | peso de alvo do jogador (distância, ameaça; dono: bestiário) |
| b_G | float | ≥ 0 (dono: bestiário) | bônus de prioridade por ter Graça (V6) |
| v | float | 1 com Graça; 0,5 com Graça e Velada; 0 sem Graça | fator do portador |
| W_alvo | float | W_base – W_base·(1 + b_G) | peso usado na escolha de alvo |

Velada não empilha (uma peça basta; duas não dão v = 0). Exemplo com b_G = 1,0 (hipotético): com Graça ×2,0; com Velada ×1,5; sem Graça ×1,0. O sem Graça nunca ganha peso por causa de item.

### 4.8 Tributo de povo poupado

**Dono: `economia.md` §4.6** (τ e a fórmula; cópia de leitura abaixo, em conflito vale economia). Este GDD fica dono só do que o tributo entrega (3.13: material do povo, sem equipamento, sem Relíquia).

`EV_corpo = ḡ + c_eq · V̄_eq + Σ_m p_m · V_m`; `G_trib = max(0, round(τ · EV_corpo) − V_mat)`

| Símbolo | Tipo | Faixa | Descrição |
|---|---|---|---|
| ḡ | float | ≥ 0 | ouro médio do corpo (tabela do bestiário) |
| c_eq | float | 0–0,2 | chance de equipamento da criatura |
| V̄_eq | float | 25–45 | V médio do equipamento sorteável (tier 1) |
| p_m, V_m | float, int | 0–1, 2–16 | chance e V de cada material do corpo |
| τ | float | 0,6–1,2 (padrão 0,8) | fração do valor do corpo que o tributo paga |
| V_mat | int | 2–16 | V do material do povo garantido no tributo |
| G_trib | int | ≥ 0 | ouro do tributo |

Saída com piso 0 (se o material garantido já cobre τ·EV, o tributo é só o material). Exemplo (orc hipotético): ḡ 12, c_eq 0,10 · V̄_eq 45 = 4,5, material do povo V 8 com p 0,6 = 4,8 → EV_corpo = 21,3; τ 0,8 → 17; menos o material garantido (8) → **9 de ouro + 1 material**.

## 5. Edge Cases

- **Item antigo no banco** com `data.bonus = {attack: 2}`: migra para feitio Afiada com o mesmo valor; nome passa a "…, afiada". Itens de tier 2 dados no demo continuam válidos.
- **Feitio inerte** (Bento em sem Graça): fica no item, não soma; o tooltip avisa "sem efeito para quem nasceu sem Graça".
- **Viés de classe com grupo** (quando existir): usa a classe de quem tem a reserva de loot (D3); com reserva de grupo, sorteia um membro.
- **Artesão renomeado ou apagado:** `crafter` grava o nome no momento da criação; não segue renomeação.
- **Obra-prima com texto inscrito ofensivo:** filtro de palavras no servidor; recusado → sem inscrição, grau mantido.
- **Durabilidade máxima mudou pelo feitio Durável:** conserto usa a máxima da instância, não a do slot (`items.gd:228` passa a ler `data.dur_max` se houver).
- **Circuito se parte ao desencaixar:** o ouro é cobrado mesmo assim; o servidor grava ouro e item na mesma transação.
- **Unguento e Curandeira juntos:** o unguento só afeta ganho futuro; o tratamento continua por ponto.
- **Venda de material de objetivo "entregar" em andamento:** recusada; o servidor exige que o material não esteja reservado por missão ativa. Venda de equipamento, circuito ou consumível: recusada sempre (V18; o Otávio só compra material).
- **Ouro do Otávio:** infinito; o limite é o preço baixo (25%).
- **Compra sem ouro ou sem espaço/peso:** recusada inteira; nenhum ouro sai. Ouro e item gravam na mesma transação.
- **Primeira ferramenta grátis já usada e ferramenta vendida a outro jogador:** a próxima paga; o servidor guarda por personagem quais tipos já recebeu de graça.
- **Rendido sem escolha:** se o jogador não decide em 20 s (janela do bestiário) ou sai de alcance, conta como **poupar** (tributo cai no chão com reserva). Ninguém mata por omissão.
- **Grupo diverge (um poupa, outro mata):** vale a primeira escolha registrada no servidor; o tributo ou drop vai para a reserva de loot (D3) como de costume.
- **Proteção de clima acima do teto:** soma truncada em 0,75; o tooltip mostra o valor bruto e "(teto)".
- **Clima muda no meio do combate:** `Pen_ef` é recalculada no tick em que o estado muda (transição de `cenario-e-mapa.md`); não há acúmulo.
- **Velada em sem Graça:** inerte, em cinza; `v` fica 0.

## 6. Dependencies

- `classes.md` (armas por classe, D15) — viés 3.4.
- `habilidades-e-efeitos.md` — feitios Ligeira, Rúnica, efeitos dos consumíveis, Exposição por circuito.
- `bestiario-e-ecologia.md` — dono das chances de drop por criatura (poção incluída) e da flora (onde e quanto); consome o catálogo de 3.8. Dono da rendição dos povos (V5, janela de escolha) e da escolha de alvo dos autômatos (V6, `b_G` de 4.7).
- `cenario-e-mapa.md` — estados de clima e `Pen(e)` de combate (V12); itens só define a proteção (3.14, 4.6).
- `construcoes.md` — fogueira (comida), bolsas; `npcs.md` — loja do Otávio (3.12: lista e preços são daqui; diálogo e horário são de lá), desconto de reputação, efeito de reputação de poupar/matar, ferreiro, desencaixe.
- `missoes.md` — recompensas nomeadas e Relíquias de missão.
- `personagens-e-animacao.md` — escurecer rampa `metal` por desgaste; camada por tipo de arma.
- `design/ux/interface-e-componentes.md` — tooltip com procedência, feitios, grau, artesão, estado.
- `oficios-e-producao.md` (forja, alquimia, desmonte) — receitas citadas aqui (3.8, 3.9, 3.10) são o contrato mínimo; lá vivem as receitas e a qualidade em uso.
- `economia.md` — dono dos preços da loja do Otávio, da venda de materiais (por lote, saturação), do conserto (D16), do tratamento da Ilsa (D22) e do tributo (τ); usa daqui o catálogo de materiais, os V e a lista da loja.
- `pets.md` — comida de pet (carne, peixe, frutas, bolota de 3.8).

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
| Fator de venda, preços da loja, τ, `k_ouro_abate` | — | — | movidos para `economia.md` §7 (dono) |
| Chance de partir ao desencaixar | 10% | 0–25% | risco de mexer no circuito |
| V dos materiais | tabela 3.8 | 2–20 | fonte de ouro pela venda (o fator é de `economia.md`) |
| P_max (teto de proteção de clima) | 0,75 | 0,5–0,9 | quanto o equipamento apaga o clima |
| p da Capa encerada | 0,50 | 0,3–0,6 | valor da capa contra a defesa perdida |
| v com Velada | 0,5 | 0,25–0,75 | alívio do com Graça contra autômatos |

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
10. Nome de Relíquia em vermelho de lacre aparece sempre com o selo; nenhuma outra raridade usa vermelho (screenshot).
11. O Otávio aceita venda de todo material de 3.8 pela fórmula por lote de `economia.md` §4.2 e recusa equipamento, circuito e consumível (teste por tabela).
12. A loja lista exatamente os itens de 3.12; nenhum tier 2, circuito ou Relíquia está à venda; preço com desconto bate com 4.5 para as 4 faixas de reputação.
13. `Pen_ef` ≥ 0,25·Pen para qualquer combinação de peças e feitios (teste com todas as combinações de 3.14).
14. Com b_G fixo, `W_alvo` de um com Graça com Velada = W_base·(1 + 0,5·b_G); duas peças Veladas dão o mesmo valor; sem Graça com Velada = W_base.
15. Em 10 000 rendições simuladas, o valor médio do tributo fica a ±5% de τ·EV_corpo (com ouro e material somados por V), e nenhum tributo contém equipamento.

## Perguntas abertas (rodada 2)

- **G1. Poupar ou matar rende mais?** **Decidido (Leonardo, 2026-12-03; V22):** matar rende um pouco mais agora (tributo do poupado τ = 0,8) e dá Vila +5 (`npcs.md` §4); poupar dá reputação com o povo.
- **G2. Capa é peça de corpo ou slot próprio?** **Decidido (Leonardo, 2026-12-03; V30):** a Capa encerada é peça de corpo e troca defesa por proteção; não há slot "capa".
- Armas de fogo: **Decidido (Leonardo, 2026-12-03; V20)**, ver 3.1.
- Corte de materiais para o slice (revisão C13): **fechado** na rodada 3, ver 3.8.
- **Troca entre jogadores:** **Decidido (Leonardo, 2026-12-03; V32):** troca direta entre dois jogadores, sem casa de leilão (regras em `economia.md` §3.8). **Não há item vinculado** no slice: equipamento (com a durabilidade atual), circuitos, Relíquias, materiais, consumíveis e livros de skill (D14, negociáveis) trocam; só itens de missão e unidades reservadas por missão ativa ficam de fora.
- **Rendição simultânea:** a regra é do bestiário (§3.8, dono): vale a primeira escolha confirmada que o servidor processa; este documento só cita.
