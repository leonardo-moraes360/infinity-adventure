---
status: rascunho (brainstorm rodada 1)
date: 2026-12-03
owner: narrative-director
fontes: design/game-brief.md; docs/design/regiao-inicial.md §0, §6; docs/design/sistemas-de-personagem.md D21–D26; roteiro Magicless v2.3 §1.2, §1.4.1, §1.4.3, §1.5–1.7, §4
---

# História e progressão narrativa (nível 1 ao 15 e além)

## 0. Diagnóstico: o que está duro hoje

- **O arco acaba na 5ª missão.** O fio do Cinzento (regiao-inicial §0.4, 5 passos) existe só até
  "Rastros do Cinzento" (`src/shared/quests.gd:45-51`). Não há bruxa, Clareira, Cinzento nem chefe
  no código (busca por "cinzento|bruxa|clareira" em `src/` só acha textos). Do nível 5 ao 15 a
  história some.
- **A revelação vem pronta.** O guarda já conta, no nível 5, que "algo veio do Campo de Cinzas e
  as comanda" (`quests.gd:49`) e a missão termina com "O Cinzento existe" (`quests.gd:50`). O
  jogador não descobre nada: mata 8 lobos quaisquer e lê a conclusão.
- **Missões pesam quase nada na subida.** Chegar ao 15 custa 10.500 XP
  (`src/shared/progression.gd:18`, 50 × 15 × 14). As 5 missões dão 630 XP (6%); a meta do
  roteiro da região é ~50% (regiao-inicial §6, linha 198).
- **O ritmo de nível e de lugar não bate.** A Marta (nível 2) manda abater lobos "na Floresta das
  Bruxas" (`quests.gd:39-42`), mas lobo só nasce nas zonas 3 e 4 (`src/shared/spawn_tables.gd:26-30`),
  faixa 4–15. A primeira missão de caça empurra o novato para fora da faixa dele.
- **A evolução no 15 não fecha nada.** O Mestre só diz "Volte quando chegar ao nível 15"
  (`src/client/client_main.gd:284`) ou "Siga firme" (`:281`). O rito mais importante da região não
  conversa com o arco.
- **Nascer com ou sem Graça não muda a história.** A única diferença narrativa é a recusa da
  curandeira (`src/entities/player.gd:1072-1073`). A Exposição é só penalidade numérica
  (`src/shared/exposure.gd`), sem o que o roteiro dá a ela: quem conduz sem teia ouve os sonhos
  da cria (roteiro §1.4.1).

## 1. Overview

O jogador não é o herói do roteiro: é um dos muitos Vagantes que chegam a Pedravale na paz armada.
A história da região inicial é **o arco do Cinzento**, em quatro capítulos presos às faixas de
nível e aos marcos do mapa, que fecha no **rito de evolução no nível 15**. O arco é contado por
falas, pistas no mundo, missões e escolhas de diálogo (sem cutscenes), e é lido por **duas
lentes**: quem nasceu com Graça recebe a versão do Império ("castigo, arma da Confederação");
quem nasceu sem Graça, conforme a Exposição sobe, começa a **ouvir os sonhos** do que está por
trás do Cinzento, e entende outra coisa. Depois do 15, a borda do Campo de Cinzas abre o
segundo arco e liga a região ao enredo maior do roteiro (a cria, as bruxas, a paz armada).

## 2. Player Fantasy

"Eu cheguei a um lugar que a guerra esqueceu, e fui eu que percebi o que está errado na mata."
A sensação é de investigação no chão (rastros, amuletos, cinza no pelo), não de recado de
mural. O jogador sem Graça sente que a Queima custa caro, mas também abre uma janela que os
nobres não têm; o com Graça sente o peso de ser respeitado e temido numa vila que perdeu os
filhos por ordem de gente como ele. Na Pedra do Uivo, a escolha final (o que fazer com o que
restou do Cinzento) é dele, e a vila e as bruxas lembram.

## 3. Detailed Rules

### 3.1 Quando o MORPG se passa *(Pergunta aberta P1)*

Padrão do rascunho: **durante o Ato 2 do roteiro** ("A fachada"). Motivos: os circuitos já
circulam no Fosso (roteiro §4, Ato 2 beat 3), o que explica por que Vagantes sem Graça encaixam
circuitos (D24); a cria já se espalha pelos veios e os incidentes da fronteira são atribuídos à
Confederação (roteiro §1.6, paz armada). O herói e Helvra são boatos e cartazes, nunca NPCs aqui.

Regra de canon: nada na região inicial revela segredos do Ato 2 do roteiro (origem do Estilhaço
na Academia, papel de Helvra). O jogador pode achar **efeitos** (cristal partido, chão
deformado), nunca a **autoria**.

### 3.2 Quatro camadas de revelação

Cada capítulo descasca uma camada. Nenhuma camada é dita antes de ser vista.

| Camada | Quem conta | O que o jogador entende |
| --- | --- | --- |
| 1. O que a vila acha | Bruno, Marta, guarda | "Os lobos ficaram ousados." |
| 2. O que a mata mostra | rastros, amuletos, cinza | "Um lobo diferente lidera os outros." |
| 3. O que as bruxas sabem | bruxa da Clareira | "Algo do Campo de Cinzas entrou num lobo; a floresta adoece." |
| 4. O que os sonhos mostram | sonhos vazados (só sem Graça) e a bruxa | "O que está dentro dele não odeia: está perdido." |

O Império oferece uma camada falsa em paralelo: o despacho do Mirante (cap. 3) chama o Cinzento
de "fera solta pela Confederação". Os dois relatos ficam lado a lado; o jogo não diz qual é
verdade, o jogador junta as peças.

### 3.3 Os nomes do Cinzento (o códex)

Aplicação direta do roteiro §1.4.3: cada um nomeia a coisa do próprio jeito. O códex do jogador
ganha uma entrada por nome ouvido; juntar todos dá um título ("Quem ouviu todos os nomes").

| Quem | Nome |
| --- | --- |
| Povo de Pedravale | o Cinzento |
| Guarda e despacho imperial | a fera da Confederação |
| Bruxas | o galho que secou por dentro |
| Sonho vazado (sem Graça) | sem nome: "onde estou?" |
| Mestre de Classes | um castigo da Graça sobre a mata |

### 3.4 Capítulos

| Cap. | Nível | Lugar | Beats (missões em `design/gdd/missoes.md`) | Fecha com |
| --- | --- | --- | --- | --- |
| 1. Os que voltam | 1–4 | Vila, Campos, Orla das Raízes | Feridos de veias escuras na enfermaria da Ilsa; lenha, ervas, peixe; o galinheiro da Marta atacado **por raposas e um lobo solitário na Orla**; o lobo tem cinza queimada no pelo | Item de pista "Pelo chamuscado", entregue ao guarda |
| 2. As raízes | 4–8 | Orla → Floresta das Bruxas | Seguir rastros; achar 3 amuletos de galho; posto de suprimento abandonado; à noite, a Clareira da Lua: a bruxa conta a camada 3. **Escolha:** entregar um amuleto ao guarda ou devolvê-lo à bruxa | Reputação inicial com a Vila ou as Raízes; o nome "galho que secou" |
| 3. Cinza nos pinheiros | 8–12 (começa no Mirante, nas Colinas, nos níveis 8–10; entra no Pinheiral a partir do 10; revisão C21) | Mirante, depois Pinheiral das Cinzas | O despacho imperial no Mirante abre o capítulo (camada falsa); trincheiras rasas e cristal partido; escoltar lenhadores; o "Lobo chamuscado" (elite, alvo de passo `matar_alvo_de_passo`, o mesmo de `missoes.md` §3.6; revisões C22/C29) que foge para leste; primeiro sonho obrigatório da bruxa para os com Graça | Localização da Pedra do Uivo |
| 4. A Pedra do Uivo | 12–15 | Pedra do Uivo | Preparar o rito com a bruxa (coleta); o Cinzento (chefe de grupo, opcional); **Escolha final** *(Pergunta aberta P2)* | Resolução + volta ao Mestre |

### 3.5 Escolha final do Cinzento *(Pergunta aberta P2)*

Padrão do rascunho: a luta sempre acontece (o Cinzento é um chefe de grupo). Ao cair, ele deixa
o **Coração de Cinza**, um item por jogador que participou. Cada jogador decide sozinho:

- **Levar ao Mestre** (troféu): título "Caçador do Cinzento", +reputação Vila, fala do Mestre
  sobre "a Graça que corrige".
- **Devolver às raízes** (bruxa queima o coração na Clareira): título "Quem devolveu à terra",
  +reputação Raízes, a bruxa ensina um amuleto (cosmético ou consumível leve), e o jogador vê um
  último sonho em que a coisa "dorme de novo".

A escolha não bloqueia a evolução nem conteúdo futuro; muda falas, títulos e a porta de entrada
do arco seguinte (§3.8). É o tema do roteiro em miniatura: destruir ou tentar entender.

### 3.6 A Exposição como janela: sonhos vazados

Só para quem nasceu sem Graça (roteiro §1.4.1: quem conduz sem teia ouve a cria).

- Um **sonho vazado** é um fragmento curto (1 a 3 linhas, texto em itálico no centro da tela,
  som abafado, 4 s) que dispara uma vez por fragmento.
- Condições: Exposição ≥ limiar do fragmento, estar numa zona ligada ao arco, ser noite (fase
  0,55–0,95, `SpawnTables.is_night`) e o capítulo correspondente já iniciado.
- São **sabor e pista, nunca requisito**: toda informação necessária para avançar também chega
  pela bruxa. Quem nasceu com Graça recebe da bruxa, no cap. 3, um "sonho emprestado" (um
  fragmento lido por ela) para não ficar sem a camada 4.
- Para não premiar morrer: o limiar usa a Exposição **atual**, que cai com o tempo e com a
  Ilsa, e cada fragmento só toca uma vez. Morrer de propósito dá no máximo 6 fragmentos curtos.

### 3.7 O rito de evolução (nível 15)

- O Mestre de Classes continua sendo quem evolui (D21). A evolução **não exige** o Cinzento
  (chefe opcional, regiao-inicial §0.4.5).
- A fala do rito muda conforme: capítulo alcançado, escolha final, nascimento. Ex.: sem Graça e
  coração devolvido às bruxas → o Mestre evolui o jogador e comenta, frio, que "a mata não é
  lugar de quem não nasceu para a Graça".
- Ao evoluir, o jogador recebe a missão-ponte do segundo arco (§3.8).

### 3.8 Depois do 15

| Faixa | Lugar | Arco | Liga ao roteiro |
| --- | --- | --- | --- |
| 15–20 | Borda do Campo de Cinzas (próxima expansão de mapa) | "O eco do campo": chão deformado, criaturas de compensação, patrulhas imperiais; as Filhas do Espinho (bruxas hostis) atacam quem levou o coração ao Mestre | §1.2 compensação, §1.7 facções hostis |
| 20–30 | Pântano dos goblins | Vertente da decomposição: única forma de **reduzir a Exposição sem ouro** (aliviar, nunca curar) | §1.7, Ato 2 |
| 30+ | Montanha e capital (Fosso) | Eventos do mundo seguem a tensão social do roteiro (cartazes da Igreja, repressão aos circuitos) | §4 tensão social |

Cada arco segue a mesma forma: 3–4 capítulos, 4 camadas de revelação, 1 escolha que mexe em
reputação, 1 chefe de grupo opcional. Wenna (roteiro §2.8) pode aparecer como NPC de evento no
arco 15–20; o herói do roteiro nunca aparece como NPC.

### 3.9 Estado narrativo por personagem

Guardado junto das missões (`quests_json`): `chapter` (0–4), `flags` (lista de strings, ex.
`amuleto_bruxa`, `coracao_mestre`), `codex` (nomes ouvidos), `dreams` (fragmentos vistos),
`rep` ({vila, raizes}). Ver `design/gdd/missoes.md` §3.2.

## 4. Formulas

- **Meta de XP por missões até o 15:** `XP_missões ≈ 0,5 × total_xp_for_level(15) = 5.250`
  *(provisório)*. Divisão: arco principal 3.800, secundárias 1.100, quadro ~350 no ritmo de 1
  contrato por sessão.
- **Ritmo-alvo** *(provisório)*: cap. 1 = 45 min, cap. 2 = 1 h 30, cap. 3 = 2 h, cap. 4 = 1 h 30
  (≈ 5 h 30 de missões dentro de ~10 h até o 15).
- **Limiar de sonho:** fragmento `i` (1..6) exige `Exposição ≥ 15 + 10 × i` *(provisório)*:
  25, 35, 45, 55, 65, 75.

## 5. Edge Cases

- **Jogador chega ao 15 sem fazer o arco:** evolui normalmente; o arco continua disponível e as
  recompensas de XP passam a seguir a fórmula de nível do jogador (missoes §4), sem sobra.
- **Jogador nunca vê sonhos** (sem Graça que não morre nem usa circuito): recebe o sonho
  emprestado da bruxa, igual ao com Graça.
- **Personagem antigo** com `rastros_cinzento` feita: entra direto no cap. 2 com o "Pelo
  chamuscado" já entregue.
- **Grupo misto no Cinzento:** cada um escolhe o destino do próprio Coração; não há voto.
- **Cinzento morto por outro grupo:** ele renasce (chefe de mundo, missoes §3.6); o passo conta
  para todos que causaram dano.
- **Exposição cai abaixo do limiar no meio do fragmento:** o fragmento termina; não é cortado.

## 6. Dependencies

- `design/gdd/missoes.md` (passos, escolhas, flags, recompensas).
- `design/gdd/npcs.md` (bruxa, falas reativas, rotinas noturnas da Clareira).
- D21 nascimento, D22 Exposição, D24 circuitos e cristais, D25 doma (a bruxa reage a lobo
  domado), D26 missões.
- Mapa (regiao-inicial §0.2–0.3, §4): Clareira da Lua, posto abandonado, Pedra do Uivo, Mirante
  precisam de marcos e props.
- Combate: chefe Cinzento (fera deformada, matilha invocada) a desenhar com o game-designer.
- HUD: códex e janela de sonho.

## 7. Tuning Knobs

| Knob | Padrão | Faixa |
| --- | --- | --- |
| Fração de XP vinda de missões até o 15 | 0,5 | 0,35–0,6 |
| Limiar do 1º sonho / passo | 25 / 10 | 15–40 / 5–15 |
| Duração do fragmento de sonho | 4 s | 3–6 s |
| Níveis de início de capítulo | 1 / 4 / 8 / 12 | ±1 |
| Reputação da escolha final | +150 | 50–300 |

## 8. Acceptance Criteria

1. Um personagem novo consegue ir do nível 1 ao 15 só com conteúdo da região, e o arco do
   Cinzento tem pelo menos um passo em cada faixa (1–4, 4–8, 8–12, 12–15).
2. Nenhum texto de missão revela uma camada antes do passo que a mostra (revisão por roteiro).
3. Em teste com um sem Graça a Exposição 40 à noite na Floresta das Bruxas com o cap. 2 ativo,
   aparece o fragmento 1 e não aparece de novo depois.
4. Um com Graça termina o arco e recebe as mesmas informações (sonho emprestado).
5. A fala do Mestre no rito muda para pelo menos 3 combinações (sem arco, troféu, raízes).
6. Missões somam 45–55% da XP de um personagem que faz todo o conteúdo até o 15 (medido em
   playtest).
7. Nenhum texto usa "engenharia", "física" ou "ciência".
