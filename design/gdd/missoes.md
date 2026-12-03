---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: narrative-director
fontes: docs/design/sistemas-de-personagem.md D23–D26; docs/design/regiao-inicial.md §0.4, §4, §6; design/gdd/historia-e-progressao.md
---

# Missões: tipos, estrutura, objetivos, escolhas, quadro e repetitivas

## 0. Diagnóstico: o que está duro hoje

- **Só dois verbos.** Objetivo é "matar" ou "entregar" (`src/shared/quests.gd:7-8`, `:87`,
  `:102`). Não existe ir a um lugar, investigar, escoltar, defender, pescar para alguém, domar.
- **Um passo por missão, um pré-requisito.** O campo `after` é uma string
  (`quests.gd:15`, `:70`): sem cadeia de passos, sem flags, sem "ou", sem condição de hora,
  nascimento ou reputação.
- **Aceite automático, sem escolha.** O G aceita a primeira oferta (`src/entities/player.gd:1026-1031`);
  o texto da missão aparece como aviso passageiro (`notify`). Não dá para ler antes, recusar ou
  responder.
- **Abate genérico.** Qualquer lobo em qualquer lugar conta (`quests.gd:102`); "Rastros do
  Cinzento" pede 8 lobos e não tem rastro nenhum (`quests.gd:45-51`).
- **Nada se repete.** `quests.has(id)` bloqueia para sempre (`quests.gd:68`); não há quadro de
  missões, apesar de previsto na Praça do Poço (regiao-inicial §4).
- **Recompensa ignora o nascimento.** "Rastros" dá Cristais de Corrente a todos
  (`quests.gd:47`), mas quem tem Graça não absorve (D24); "Ervas" tira Exposição de quem nunca
  tem (`quests.gd:27`).
- **Uma missão ativa por aldeão** (`quests.gd:77-81`) e lista de doadores fixa no código
  (`player.gd:380`); o rótulo do rastreador só sabe dizer "Lobos" (`quests.gd:112`).
- **Faixa errada:** Marta (nível 2) manda caçar lobos onde só há faixa 4+ (`quests.gd:39-42`,
  `src/shared/spawn_tables.gd:26-30`).

## 1. Overview

Missões passam a ser **cadeias de passos** com objetivos variados, condições e escolhas,
definidas em dados. Há quatro tipos: **história** (o arco do Cinzento, uma vez por personagem),
**secundárias** (pequenas histórias dos aldeões, uma vez), **contratos** do quadro de avisos
(repetitivos, sorteados por dia) e **eventos de área** (públicos, abertos a quem estiver perto).
Falar com quem dá a missão abre um **diálogo** com o texto inteiro e respostas; algumas respostas
são escolhas que mudam flags, reputação ou a recompensa. O rastreador mostra o passo atual com
uma pista de onde ir.

## 2. Player Fantasy

"Cada missão me põe num lugar com um problema que dá para ver." Seguir pegadas até um ninho,
amarrar um amuleto numa árvore doente, defender a carroça dos lenhadores enquanto eles carregam,
pescar à noite para a Ilsa porque a truta só sobe no escuro. Escolhas pequenas que a vila
lembra. E um quadro de avisos onde sempre há alguma coisa útil para os 20 minutos que sobram.

## 3. Detailed Rules

### 3.1 Tipos

| Tipo | Quem dá | Repete | Rastreador | Exemplo |
| --- | --- | --- | --- | --- |
| História | NPC do arco | não | sempre fixo no topo | "As raízes" (cap. 2) |
| Secundária | qualquer aldeão | não | se escolhida (ver abaixo) | "A carta do filho da Marta" |
| Contrato | Quadro de avisos | sim, por dia | se escolhido (ver abaixo) | "Patrulha da Orla" |
| Evento de área | o mundo | sim, por ciclo | aparece ao entrar na área | "Matilha no galinheiro" |

Rastreador (revisão C25; aparência em ux §3.3): **no máximo 3 visíveis**, a de história sempre + 2 escolhidas pelo jogador entre secundárias e contratos ativos.

Limites: 1 de história + 4 secundárias ativas + 3 contratos *(provisório)*. Mais de uma missão
ativa do mesmo aldeão é permitida; o diálogo lista todas.

### 3.2 Estrutura em dados

Cada missão vira uma entrada (fora do código, em `assets/data/missoes/*.tres` ou `.json`):

```
id, tipo, nome, doador, nivel, faixa_sugerida
condicoes: {nivel_min, missoes_feitas[], flags[], sem_flags[], nascimento, rep_min{}, hora}
passos: [ {objetivo, alvo, quantidade, onde?, texto_rastreador, fala_ao_concluir?} ... ]
escolhas: { passo_n: [ {texto, define_flags[], rep{}, recompensa_extra?} ] }
recompensa: {xp_fator, ouro_fator, itens[], por_nascimento: {graca: {...}, sem_graca: {...}}}
textos: {oferta, em_andamento, entrega}  # podem ter variantes por flag/nascimento
```

Estado por personagem: `{id: {state, passo, count, escolhas{}}}` mais `flags`, `rep`, `codex`,
`dreams` (historia-e-progressao §3.9). O estado atual (`state`, `count`) migra como `passo = 0`.

### 3.3 Objetivos

| Objetivo | Como cumpre | Regra |
| --- | --- | --- |
| `matar` | abate de espécie | opcional `onde` (zona ou raio de marco) e `variante` (ex.: Marcado, do bestiário §3.4) |
| `matar_alvo_de_passo` | abate de um **alvo de passo**: alvo especial que só nasce para quem tem o passo | ver §3.6 |
| `entregar` | item no inventário, tirado na entrega | igual hoje |
| `coletar_pista` | G num objeto de pista visível só com o passo (rastro, amuleto, carroça) | some para quem já coletou |
| `ir` | chegar a até R de um marco | R padrão 6 tiles |
| `seguir_rastro` | sequência de 3–6 marcas no chão, cada uma revela a próxima | refaz do ponto onde parou |
| `usar_em` | usar item do inventário perto de um alvo (amarrar amuleto, acender fogueira) | |
| `falar` | falar com outro NPC | |
| `escoltar` | NPC anda uma rota; falha se morrer ou ficar a > 25 tiles do jogador por 20 s | refaz do início do passo |
| `defender` | resistir a N ondas ou T segundos num raio | falha ao sair do raio por 10 s |
| `oficio` | pescar ou coletar algo específico (D23) | ex.: "truta à noite" |
| `guiar` | atrair um animal com isca da dieta dele (D25) até um marco, sem domá-lo nem virar pet | não exige pet livre (D25: um pet por personagem; revisão C24) |
| `estar_a_noite` | estar no marco entre fases da noite | |
| `escolher` | responder no diálogo | o passo é a própria escolha |

Crédito em grupo: abate e passos de `defender` contam para todo jogador com o passo ativo que
causou dano ao alvo ou estava no raio (mesma regra de dano da reserva de loot, D3). Dano de pet e
espírito conta para o dono (D25).

### 3.4 Diálogo com escolha

- **Decidido (Leonardo, 2026-12-03, V15):** G num NPC com missão (oferta, em andamento ou
  entrega) abre a **caixa de papel com retrato** (não mais aviso passageiro); fala solta sem
  missão nem serviço vai em balão (`npcs.md` §3.3). Aparência e controles são de
  `ux/interface-e-componentes.md` §3.3; qual fala aparece é de `npcs.md`; este GDD define só
  oferta, aceitar/recusar e escolhas (revisão C30).
- A **rendição** de um humanoide de povo (V5, §3.9) também usa a caixa, com o retrato genérico
  do povo.
- Toda oferta tem "Aceitar" e "Agora não". Recusar não apaga a oferta.
- Respostas de sabor (perguntar sobre a guerra, sobre a Graça) mostram uma fala extra e voltam.
- Respostas de **escolha** gravam flags e reputação e não podem ser desfeitas; a janela avisa
  com uma linha em cor de destaque ("Isso não tem volta").
- Regra de escolhas: nunca bloqueiam a evolução nem o arco principal; mudam recompensa,
  reputação, falas e qual de duas variantes de passo seguinte aparece.
- Falas podem ter variantes por nascimento, Exposição, reputação e flag (ver npcs.md §3.4).

Exemplo (cap. 2, passo "o amuleto"):
> **Guarda:** Achou outro desses galhos amarrados? Me dê. O capitão quer saber quem anda
> marcando as árvores do Império.
> 1. "Tome." → flag `amuleto_guarda`, Vila +50.
> 2. "Isso não é do Império. Vou devolver a quem fez." → flag `amuleto_bruxa`, Raízes +50, o
>    guarda fica frio por 1 dia de jogo.
> 3. "O que acontece com quem marca as árvores?" → fala extra, volta.

### 3.5 Quadro de avisos (contratos)

- Fica na Praça do Poço; um segundo quadro no posto de suprimento abandonado depois do cap. 2.
- Cada personagem vê **3 contratos** sorteados de um conjunto pela faixa de nível; o sorteio
  troca no **dia real** (06:00 do servidor). Até **3 entregas por dia**; trocar um contrato
  custa ouro (1 troca grátis por dia).
- Famílias de contrato (todas usam objetivos de §3.3): caça com `onde` (javalis na pedreira),
  coleta para um NPC (ervas para a Ilsa), pesca, patrulha (`ir` a 3 marcos), entrega ao posto,
  guiar um javali com isca até o curral do Bruno (`guiar`, sem doma).
- Recompensa: XP, ouro, reputação Vila. Sem itens raros (não competir com caça e ofícios).
- O aviso tem um remetente e uma frase com cor local ("A viúva do moleiro pede..."); 3 variantes
  de texto por família.

### 3.6 Eventos de área e alvos de passo

- **Evento de área**: começa sozinho num marco, a cada 2–3 ciclos de dia, preferindo a noite.
  Ex.: "Matilha no galinheiro" (defender, 3 ondas), "Carroça dos lenhadores" (defender 90 s),
  "Cinza no vento" (Pinheiral, matar os Lobos Marcados que aparecem). Todos na área entram
  automaticamente; recompensa por contribuição.
- **Alvo de passo** (revisão N1, C29): lobo com cinza no pelo (contorno mais claro, nome "Lobo
  chamuscado"). É o mesmo alvo que `historia-e-progressao.md` chama de pista do cap. 3; um nome
  só. Nasce perto do jogador que tem o passo, só ele e o grupo dele veem e acertam (instância
  leve). Some em 3 min sem combate e volta a nascer em 30 s.
- **O Cinzento** é chefe de mundo na Pedra do Uivo. Donos (revisão C22): este GDD decide
  **nascimento e renascimento** (renasce a cada 30 min); a luta (chamados de lobos em 70% e 35%
  da vida) é de `bestiario-e-ecologia.md` §3.5; a recompensa (Coração de Cinza) é de
  `historia-e-progressao.md`. Pensado para 3–5 jogadores do nível 13–15. A festa da vila é por
  jogador (npcs §3.5; revisão C23). O Coração de Cinza só cai para quem ainda não tem desfecho.
- **Rito da Pedra** (V7, rota B de `historia-e-progressao.md` §3.5): usa a mesma instância leve do
  alvo de passo; objetivos `usar_em` (amuleto na Pedra, depois 3 pedras de vigília) com
  condição `hora` = noite. Não depende do renascimento do Cinzento de mundo e não o afeta.

### 3.7 Recompensas por nascimento

Item de recompensa com efeito só para um nascimento tem par equivalente:

| Recompensa | Sem Graça | Com Graça |
| --- | --- | --- |
| Cristal de Corrente | Cristal (Carga, D24) | Poção de mana do mesmo valor em ouro |
| -N de Exposição | igual | +N × 5 de ouro (o preço da Ilsa) |
| Circuito | circuito | livro ou reagente de magia básica *(a definir com o game-designer)* |

### 3.8 Lista de missões da região (esboço)

História (cap. 1–4, historia-e-progressao §3.4): 12 passos em 6 missões. Secundárias (8): a
carta do filho da Marta (`falar` + `ir` ao cemitério), o pega-pega da Lia (`seguir_rastro` na
vila), a enfermaria da Ilsa (`oficio`: truta à noite), a manivela do portão (`usar_em`, Bruno),
o ex-soldado no posto (`escoltar`), a viúva do moleiro (`entregar` trigo), o curral (`guiar`
um javali com isca), a colmeia (`matar` urso em `onde`). As 5 atuais entram como passos: "Lenha",
"Ervas" e "Peixe" no cap. 1; "Galinheiro" fica como no D26 (3 lobos, nível 2), agora caçados
nas bordas da Orla; "Rastros do Cinzento" vira o início do cap. 2.

**Decidido (Leonardo, 2026-12-03; V21, corrigido às 14:54Z; revisão C20):** **sem emenda de
D26.** O "Galinheiro" da Marta pede os **3 lobos** do D26 (missão nível 2). O conflito de faixa
(lobo só nascia em 4+) se resolve no mundo: a Orla ganha **lobos jovens** (nível 2–3, sozinhos ou
em dupla, só nas bordas com a Floresta; `bestiario-e-ecologia.md` §3.5). O objetivo `matar`
aceita lobo jovem e lobo comum. Não há alvo de passo nem exceção de missão para isso.

### 3.9 Rendição de povos: poupar ou executar

**Decidido (Leonardo, 2026-12-03, V5):** goblin, orc ou bruxa hostil (Filhas do Espinho)
derrotado **se rende** e o jogador **decide** se mata ou poupa, com efeito na reputação.
**Donos (rodada 2):** regras (janela, omissão, como executar): `bestiario-e-ecologia.md` §3.8;
reputação: `npcs.md` §4; espólio: `itens.md` §3.13; cartão/controles: `ux/interface-e-componentes.md`.
Este GDD define só o texto da caixa, a fala de sabor e como a rendição conta nos objetivos.

- O rendido fica ajoelhado pela janela do bestiário. Quem causou dano a ele pode apertar G:
  abre a caixa com retrato do povo, uma fala de rendição e duas respostas: **"Vá embora."**
  (poupar, um toque) e **"Não."** (executar, segurado `t_segurar` da UX; a janela avisa "Isso não
  tem volta").
- Decide **o primeiro** que confirmar; para os outros a caixa fecha com "Outro decidiu.". A
  reputação muda **só para quem decidiu**.
- Sem decisão na janela, conta como **poupar** (regra do bestiário, dono).
- XP é a mesma nas duas escolhas; o espólio difere (tributo ao poupar, drop do corpo ao matar:
  `itens.md` §3.13). O poupado solta uma fala de sabor (rumor, rota, nome; entra no códex quando
  for nome novo).
- Para objetivos, **rendição conta como derrota**: um `matar` contra um povo se cumpre com
  qualquer das duas escolhas e também com a fuga.

## 4. Formulas

**XP da missão**: `XP = round(f_tipo × xp_to_next(L))`, onde `L` é o nível da missão (não o do
jogador) e `xp_to_next(L) = 100 × L` (`progression.gd:12`).
- `f_tipo`: história 0,6; secundária 0,35; contrato 0,1; evento 0,15 *(provisório)*.
- Ex.: passo de história nível 6 → 0,6 × 600 = 360 XP. Contrato nível 10 → 100 XP; 3 por dia = 300.
- Missão de vários passos divide `XP` entre os passos (50% no último).

**Ouro**: `ouro = round(g_tipo × L)`, `g`: história **4**, secundária **3**, contrato 5, evento 4 *(balanceamento
2026-12-03, `design/balance/relatorio-balanceamento-2026-12-03.md`; eram 12 e 8: com elas as únicas até o 15 davam
≈ 1 050 de ouro, 2,6× o orçamento de `economia.md` §3.7, e o R passava de 0,75)*. As cinco do D26 mantêm o ouro
aprovado (165). Ex.: secundária nível 3 → 9 ouro; passo de história nível 12 → round(4 × 12 / 1,5) = 32.

**Recompensa fora de faixa**: jogador com nível `P > L + 4` recebe `XP × max(0,2; 1 − 0,15 × (P − L − 4))`.
Ex.: L = 5, P = 12 → 1 − 0,45 = 0,55.

**Reputação** (0 a 1000 por povo: `vila`, `raizes`, `espinho`, `goblins`, `orcs`): contrato
+10, secundária +40, escolha +50, desfecho do Cinzento +150 (qualquer rota). Faixas em npcs.md §4.

**Reputação de rendição** (§3.9): dono `npcs.md` §4 (rodada 2); não repetida aqui.
- Atacar primeiro um povo em faixa Trégua: −50 nesse povo, uma vez por ocorrência.

Checagem: história ≈ 12 passos de nível médio 8 → 12 × 0,6 × 800 / 1,5 (divisão por passos)
≈ 3.800; secundárias 8 × 0,35 × 400 ≈ 1.100. Total ≈ 4.900 + contratos → ~50% de 10.500
(historia-e-progressao §4).

## 5. Edge Cases

- **Item de entrega some do inventário depois de completo:** o passo volta a "em andamento"; nada
  se perde.
- **NPC de escolta morre:** o passo falha, o NPC volta ao ponto de partida em 30 s, sem custo.
- **Jogador desconecta no meio de `defender` ou `escoltar`:** o passo volta ao início ao entrar.
- **Duas missões pedem o mesmo abate:** o abate conta para as duas (igual hoje, `on_kill`).
- **Duas missões pedem o mesmo item para entregar:** a entrega tira só da que foi entregue; o
  rastreador da outra mostra a contagem real.
- **Contrato do dia não entregue na virada:** some; o progresso não passa para o novo.
- **Missão removida dos dados:** `sanitize` descarta (igual hoje); flags e reputação ficam.
- **Escolha numa missão em grupo:** é individual; cada um responde ao próprio NPC.
- **Pista já coletada por outro jogador:** pistas são por personagem; não somem para os demais.
- **Dois jogadores confirmam a rendição no mesmo tick:** vale o primeiro processado pelo
  servidor; o outro recebe "Outro decidiu." e nenhuma mudança (regra do bestiário §5, dono; este documento só cita).
- **Rendido atingido por área (AoE) durante a janela:** não sofre dano (não é alvo); não há
  execução acidental.
- **Quem decidiu morre ou desconecta antes de confirmar:** a caixa fecha; o rendido segue a janela (bestiário).
- **Passo `matar` de povo com o jogador em Trégua com esse povo:** o passo oferece a variante
  `falar` com o chefe do acampamento (cumpre o passo sem combate). Até haver chefes com fala
  (depois do 15), nenhuma missão até o 15 pede abate de povo.

## 6. Dependencies

- `design/gdd/historia-e-progressao.md` (capítulos, flags, sonhos) e `design/gdd/npcs.md`
  (diálogo, variantes de fala, reputação).
- D3 (crédito por dano), D23 (ofícios), D24 (Carga), D25 (doma, pet), D26 (substituído por
  este doc na parte de objetivos; aceite por G continua).
- Servidor: `SpawnTables.current_phase` para condições de hora; spawn por jogador para alvos
  de passo e pistas (interest).
- HUD: janela de conversa, rastreador com pista de direção, quadro de avisos.
- Persistência: `quests_json` passa a guardar `passo`, `escolhas`, `flags`, `rep`.
- `bestiario-e-ecologia.md` §3.8: rendição dos povos (V5) com janela poupar/executar; este GDD fornece o ganho de reputação via `npcs.md` e o rendido que volta como contato.
- `cenario-e-mapa.md` §3.8: arena e Círculo do Rito; as regras das duas rotas do Cinzento ficam aqui e em `historia-e-progressao.md`.
- `economia.md` §3.7: orçamento de ouro de missão (únicas e quadro); este GDD fornece o ouro das recompensas (§4).
- `itens.md`: recompensas nomeadas e Relíquias de missão.
- `oficios-e-producao.md`: entregas de material (lenha do Bruno, `quests.gd:21`) e missões de ofício.
- `pets.md`: crédito de dano do pet, objetivo `guiar` e soltar o pet (resolve C24).

## 7. Tuning Knobs

| Knob | Padrão | Faixa | Afeta |
| --- | --- | --- | --- |
| `f_tipo` história/secundária/contrato | 0,6 / 0,35 / 0,1 | 0,3–0,8 / 0,2–0,5 / 0,05–0,2 | ritmo até o 15 |
| Contratos por dia | 3 | 2–5 | sessões curtas |
| Missões ativas (sec./contrato) | 4 / 3 | 3–6 / 2–5 | carga no diário (rastreador fixo em 3) |
| Respawn do Cinzento | 30 min | 15–60 | fila e espera |
| Vida do alvo de passo sem combate | 3 min | 1–5 | frustração |
| Período de evento de área | 2–3 ciclos | 1–5 | vida do mundo |
| Corte de XP fora de faixa | 4 níveis, 15%/nível | 3–6, 10–25% | farm de missão baixa |
| `g_tipo` história/secundária/contrato | 4 / 3 / 5 | 3–6 / 2–4 / 4–6 | ouro de missão (orçamento de `economia.md` §3.7: únicas ≤ 500 até o 15) |

Rendição (rodada 2): janela no bestiário §7, reputação em `npcs.md` §4/§7, tributo τ em `economia.md` §7 (dono desde a rodada 3).

## 8. Acceptance Criteria

1. Uma missão de 3 passos com objetivos `seguir_rastro`, `usar_em` e `escolher` é definida só em
   dados e pode ser concluída sem mudar código.
2. G num NPC com oferta abre a janela com "Aceitar" e "Agora não"; recusar mantém a oferta.
3. Uma escolha grava a flag e a reputação no banco e sobrevive a relogar.
4. "Rastros do Cinzento" migrada: personagem que já tinha feito continua com ela feita.
5. Com Graça, a recompensa da missão que dava Cristal entrega poção de mana; sem Graça, cristal.
6. O quadro mostra 3 contratos, troca às 06:00 do servidor e recusa a 4ª entrega no mesmo dia.
7. Dois jogadores em grupo com o mesmo passo `matar` contam o mesmo abate.
8. Nenhuma missão de nível ≤ 3 exige ir a uma zona de faixa acima de 4.
9. Com um goblin rendido, G abre a caixa com "Vá embora." (um toque) e "Não." (segurado); a
   reputação muda só para quem decidiu, com os valores de `npcs.md` §4; sem resposta na janela
   do bestiário, conta como poupar. A XP é igual nos três casos; o espólio segue `itens.md` §3.13.
10. Um `matar` contra goblins se cumpre com poupar, executar ou omissão.
11. G num NPC com missão abre a caixa com retrato; G num NPC sem missão nem serviço mostra balão.
