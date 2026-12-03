---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: narrative-director
fontes: docs/design/regiao-inicial.md §0.1, §0.4–0.5, §4; docs/design/sistemas-de-personagem.md D21–D26; roteiro Magicless v2.3 §1.1, §1.4.3, §1.7, §4 (Abertura: "a periferia também não o acolhe")
---

# NPCs: arquétipos, rotinas, barks e reação ao jogador

## 0. Diagnóstico: o que está duro hoje

- **Três falas em ciclo, iguais para todos.** Cada tipo tem 3 frases fixas
  (`src/entities/villager.gd:8-37`) e `next_line` só gira o índice (`:75-79`). Nenhuma fala
  depende de quem está ouvindo, da hora ou do que aconteceu.
- **Ninguém fala sozinho.** Só há fala quando o jogador aperta G (`src/client/client_main.gd:252-274`),
  e ela aparece como aviso passageiro (`hud.show_message`). A vila é muda para quem passa.
- **Rotina única, dia e noite.** Aldeão passeia num raio de 2,5 tiles da casa (`villager.gd:40`,
  `:115-122`); só o guarda tem rota. O servidor já sabe a hora (`src/shared/spawn_tables.gd:58-62`)
  e os lobos mudam à noite (`:33-38`), mas a vila não.
- **A vila congela com gente.** Qualquer jogador a 1,4 m faz o aldeão parar e virar
  (`villager.gd:91-97`); num servidor cheio, ninguém anda.
- **Não reage ao nascimento, à Queima nem à reputação.** A única reação é a Ilsa recusar quem tem
  Graça (`src/entities/player.gd:1072-1073`). A Lia diz "sem Graça não dá" (`villager.gd:35`)
  até para um mago.
- **Serviço e conversa disputam o mesmo G** numa cadeia fixa no cliente
  (`client_main.gd:253-274`): com missão pendente, não dá para consertar com o Bruno.
- **Um de cada tipo; o Mestre nem é aldeão** (fala no cliente, `client_main.gd:281-284`). Faltam os
  NPCs previstos (herbolária, pescador, lenhadores, carpinteiro, bruxa; regiao-inicial §4, §8).

## 1. Overview

Os NPCs passam a ser **dados**: um perfil (papel, voz, rotina, falas condicionadas) lido por um
único `Villager` no servidor. Cada NPC tem uma **rotina** de 4 períodos do dia, solta **barks**
(falas curtas sobre a cabeça) quando o jogador passa, e escolhe a fala de conversa por
**condições** (nascimento, Exposição, reputação, capítulo do arco, hora, eventos). O G mostra
**balão** quando o NPC só tem fala solta e abre a **caixa de papel com retrato** quando ele tem
serviço ou missão (V15, §3.3). Donos (revisão C30): aparência e
controles em ux §3.3; oferta e escolhas em missoes §3.4; este GDD decide só qual fala e em que
condições. A meta é que
Pedravale pareça uma vila de periferia cansada da guerra, que trata cada jogador pelo que ele é.

## 2. Player Fantasy

"A vila me nota." O ferreiro comenta as veias escuras no meu braço; a criança me pede para ver
uma Centelha porque eu nasci com Graça; à noite a praça esvazia e a taverna enche; o guarda fecha
o portão quando os uivos começam. Depois que eu levo o Coração de Cinza ao Mestre, a Marta me
chama pelo nome. Depois que eu devolvo às bruxas, o guarda fica desconfiado.

## 3. Detailed Rules

### 3.1 Arquétipos

| Arquétipo | Função | NPCs da região |
| --- | --- | --- |
| Serviço | conserto, tratamento, ferramentas, visual, treino de ofício | Bruno (forja), Ilsa (Exposição), Otávio (ferramentas e loja), Rosa (visual), herbolária, pescador, carpinteiro |
| Voz do Império | evolução, ordem, versão oficial | Mestre de Classes, guarda, sentinela do Mirante |
| Gente da vila | cor local, secundárias, memória da guerra | Marta, Lia, viúva do moleiro, coveiro do cemitério do Portão Leste |
| Passantes | rotação, notícias de fora | soldado dispensado, refugiado da fronteira, mascate (1 de cada vez, troca a cada 2 dias reais) |
| Povo das raízes | arco do Cinzento, outra lente sobre a Corrente | bruxa da Clareira da Lua (neutra); Wenna só como evento depois do 15 |
| Gente da mata | missões de campo | 2 lenhadores no posto de suprimento abandonado |
| Povos hostis | acampamentos de missão; rendição (V5: regras no bestiário §3.8, texto da caixa em `missoes.md` §3.9, reputação aqui §4) | Filhas do Espinho (bruxas); goblins e orcs depois do 15. Retrato genérico por povo |

Cada NPC tem uma **ficha de voz** de 3 linhas (o que quer, do que tem medo, como fala).
Ex.: Bruno quer a forja acesa; teme voltar a forjar ponta de lança; fala curto, de ofício.
Vocabulário: o povo e as bruxas dizem "Corrente" quando falam baixo e "Graça" diante do guarda;
Mestre e guarda só "Graça" (regiao-inicial §0.5).

### 3.2 Rotinas

- Os períodos do dia vêm da **tabela única fase → período de `cenario-e-mapa.md` §3.6**
  (madrugada, manhã, tarde, crepúsculo, noite; a noite de regra é 0,55–0,95; revisão C26). As
  rotinas usam 4 colunas: o crepúsculo do entardecer segue a coluna Noite e o do amanhecer
  segue a coluna Manhã (coluna de rotina da tabela). O ciclo inteiro dura
  20 min (`Atmosphere.DAY_LENGTH`).
- Cada NPC tem até 4 **âncoras** (ponto + raio de passeio + animação: trabalhar, sentar, andar)
  e um período para cada. Exemplo:

| NPC | Manhã | Tarde | Noite | Madrugada |
| --- | --- | --- | --- | --- |
| Bruno | forja | forja | taverna | casa (dorme) |
| Marta | campos | galinheiro | casa | casa |
| Ilsa | enfermaria | praça (visita feridos) | enfermaria | enfermaria |
| Guarda | rota do portão | rota do portão | portão fechado, no sino | rota da muralha |
| Lia | praça (pega-pega) | poço | casa | casa |
| Bruxa | (ausente) | (ausente) | Clareira da Lua | Clareira da Lua |

- Transição: ao mudar o período, o NPC anda até a nova âncora (velocidade atual, 0,9).
- **Serviço não fecha.** Bruno conserta na taverna, Ilsa trata na enfermaria; quem está
  "dormindo" acorda com G e atende com uma fala de sono. Num ciclo de 20 min, fechar loja só
  frustra.
- O minimapa mostra cada NPC de serviço onde ele está agora.
- **Não congelar:** o NPC só para quando um jogador aperta G nele (fica parado 6 s ou enquanto a
  janela estiver aberta) ou quando alguém bloqueia o caminho. Quem só passa perto faz o NPC
  virar a cabeça (facing) sem parar.

### 3.3 Barks, balão e caixa com retrato

**Decidido (Leonardo, 2026-12-03, V15):** os dois formatos, cada um com seu uso.

| Situação | Formato | Regra |
| --- | --- | --- |
| Bark (proximidade ou gatilho) | balão | sem G; não para o NPC |
| G num NPC **sem** serviço nem missão para esse jogador | balão | até 120 caracteres, 4,5 s, só esse jogador vê; G de novo dá a próxima fala; o NPC para 6 s |
| G num NPC **com** serviço, oferta, missão em andamento ou entrega | caixa de papel com retrato | serviço e missões como opções; fica aberta até o jogador fechar |
| Rendição de povo | caixa com retrato genérico do povo | `missoes.md` §3.9 |
| Sonho vazado | nenhum dos dois (texto no centro) | `historia-e-progressao.md` §3.6 |

NPC sem retrato pronto usa a silhueta carimbada de fallback (pedido de arte). Aparência e
controles de ambos: UX §3.3.

- Bark = fala de até 70 caracteres num balão sobre o NPC, visível a quem estiver a até 10 m,
  3,5 s na tela.
- Dispara quando um jogador entra a até 5 m, respeitando os intervalos (§4). O servidor escolhe
  a fala para **aquele jogador** e só ele vê as que dependem dele; barks de mundo (hora, evento)
  todos veem.
- Também disparam por gatilho: mudança de período, início de evento de área, jogador voltando
  da mata ferido, morte recente.
- Exemplos:
  - Bruno, manhã: "Fogo baixo, ferro frio. Alguém traz lenha?"
  - Guarda, noite: "Portão fechado até o sino. Quem sai, sai por conta própria."
  - Marta, para Exposto: "Esse roxo no braço... vai ver a Ilsa, menino."
  - Lia, para quem tem Graça: "Faz uma Centelha? Só uma!"
  - Lia, para Queimado: (se afasta) "Mamãe disse pra não chegar perto de quem tem a Queima."
  - Qualquer um, perto de espírito lobo do Invocador (`src/entities/spirit.gd:3`): "Tira esse
    bicho daqui! Já basta o Cinzento."
  - Coveiro, depois do cap. 1: "Mais três marcos sem nome esta semana."

### 3.4 Seleção de fala

Cada fala (bark ou conversa) tem: texto, condições, peso e prioridade.

Condições disponíveis: `nascimento` (graca/sem_graca), `exposicao` (estavel/exposto/queimado),
`classe`, `nivel_min/max`, `capitulo`, `flags`/`sem_flags`, `rep_faixa{vila, raizes}`,
`periodo`, `evento_ativo`, `morte_recente` (< 5 min), `usou_circuito_perto` (< 30 s, a até 10 m).

Regra: filtra as falas cujas condições batem; fica com a maior prioridade presente; sorteia pelo
peso, excluindo as 3 últimas que **esse jogador** ouviu desse NPC. Sem fala válida, usa a
genérica do NPC.

Prioridades: 3 = arco do Cinzento e flags; 2 = estado do jogador (Queima, nascimento, morte); 1 =
hora e eventos; 0 = genéricas.

### 3.5 Reação a nascimento, Exposição e reputação

**Nascimento.** **Decidido (Leonardo, 2026-12-03, V3):** **desconfiança educada**, que **some
com a reputação**. Pedravale perdeu os filhos por ordem de gente com Graça (regiao-inicial
§0.1; roteiro §4: a periferia desconfia de magia).

Regras:
- A coluna "Com Graça" abaixo vale enquanto Vila < 100 ("Estranho"). Em Vila ≥ 100 o NPC usa
  as falas da coluna "Sem Graça" mais uma variante de reconhecimento por NPC (ex.: Marta:
  "Você não é como os lá de cima."). Guarda e Mestre não mudam: são voz do Império.
- A desconfiança é **só fala**: nunca muda preço, serviço, missão oferecida nem recompensa.

| NPC | Sem Graça | Com Graça |
| --- | --- | --- |
| Marta | trata como vizinho | "Senhor/senhora" seco, sem conversa |
| Bruno | conversa de ofício | educado, preço igual, fala menos |
| Guarda | "Vá preparado." | deferente: "Às suas ordens." |
| Ilsa | trata, conhece a Queima | "A Corrente não deixa marca em você. Deixa nos outros." |
| Lia | "Você também treina?" | encantada, pede magia |
| Bruxa | curiosa: "Você conduz sem teia. Ouve coisas à noite?" | cautelosa: "Sua Graça é só um nome que deram para o que nós chamamos de seiva." |

Começo de reputação *(provisório)*: Vila sem Graça 100, com Graça 0; Raízes 0 para os dois;
povos hostis 0. A desconfiança some em "Conhecido" (Vila 100), que um com Graça alcança com duas
secundárias e dois contratos (40 + 40 + 10 + 10; missoes §4), em geral ainda no cap. 1–2.

**Povos hostis e rendição (V5).** Cada povo hostil (`espinho`, `goblins`, `orcs`) tem
reputação própria, começando em 0, que sobe ao poupar e cai ao executar (**dono dos valores:
este GDD, §4 "Reputação de rendição"**; regras da rendição: bestiário §3.8).
Faixas próprias (§4): **Hostil** (ataca à vista), **Tolerado** (a sentinela dá um bark de aviso e
só ataca se o jogador chegar a 6 m do acampamento ou atacar), **Trégua** (não ataca o jogador; um
membro do acampamento passa a ter fala em caixa, e passos `matar` desse povo ganham variante
`falar`). A agressão é **por jogador**: num grupo misto, o povo ataca quem está em Hostil e quem
o atacou. O desfecho do Cinzento põe Espinho em 100 para `coracao_raizes` e `cinzento_acalmado`
(historia §3.8). Executar também dá Vila +5 (teto diário): o guarda aprova com um bark ("Um a
menos."); a bruxa da Clareira, se o jogador executou uma Filha do Espinho no mesmo dia, comenta
com frieza.

**Exposição** (D22): Estável sem comentário; Exposto (≥ 50) gera barks de preocupação e a Ilsa
chama de longe; Queimado (100) faz Lia e Marta recuarem, e o Bruno oferece "um isolante velho
da guerra" (gancho de missão secundária).

**Circuitos na vila** (D24): usar um circuito a até 10 m do guarda gera bark de aviso; 3 vezes
no mesmo dia de jogo → Vila −20 e o guarda passa a dizer "Isso é coisa de herege, dizem na
capital." (ecoa a tensão social do roteiro §4, Ato 2).

**Reputação** (missoes §4): faixas na §4 abaixo. Efeitos: falas novas por faixa, desconto na
compra da loja do Otávio (só ali: conserto, D16, e tratamento da Ilsa, D22, têm preço fixo; fechado em 2026-12-03, `economia.md` é o dono), a Lia dá um desenho (item decorativo) em "De casa", título "Filho de
Pedravale" em "Um dos nossos". Raízes: a bruxa aparece também de tarde em "Conhecido"; ensina o
amuleto em "De casa".

**Mundo (revisão C23):** o Cinzento renasce a cada 30 min (missoes §3.6), então a festa é
**por jogador**: quem tem a flag `cinzento_vencido` naquele dia real ouve falas e barks de festa.
Quem tem `cinzento_acalmado` (rota B, historia §3.5) não ganha festa: a vila não viu troféu;
ouve falas de estranhamento ("Os uivos pararam esta noite... ninguém sabe por quê.").
A festa de mundo (barks de festa para todos, a taverna toca, o guarda deixa o portão aberto à
noite) dura 1 ciclo e só acontece na **primeira queda do dia real**.

## 4. Formulas

**Intervalos de bark** *(provisório)*:
- Por NPC: `cd_npc = rand(25, 40)` s entre barks de proximidade.
- Por jogador: no máximo 1 bark de proximidade a cada `cd_jog = 15` s, de qualquer NPC.
- Gatilho (período, evento, morte): ignora `cd_npc`, respeita `cd_jog`.
- Ex.: jogador cruza a praça com 4 NPCs em 20 s → ouve 1 ou 2 barks, não 4.

**Faixas de reputação** (0–1000, por povo): Vila e Raízes: Estranho 0–99, Conhecido 100–299,
De casa 300–599, Um dos nossos 600–1000. Povos hostis (`espinho`, `goblins`, `orcs`): Hostil
0–99, Tolerado 100–299, Trégua 300–1000. Ex.: poupar 4 Filhas do Espinho por dia (teto +60) leva
de 0 a Trégua em 5 dias reais; começando em 100 (rota das raízes), em 4.

**Reputação de rendição (V5; dono deste valor desde a rodada 2)** *(provisório)*:
`Δpovo = +p` ao poupar (omissão conta como poupar), limitado a `teto_p` por povo por dia real;
`Δpovo = −e` ao executar (sem teto); `Δvila = +v` ao executar, limitado a `teto_v` por dia real.

| Símbolo | Tipo | Padrão | Faixa | Descrição |
|---|---|---|---|---|
| p | int | 15 | 5–30 | ganho com o povo ao poupar (se `espinho`, também `raizes` +5 dentro do teto) |
| teto_p | int | 60 | 30–150 | teto diário de ganho por poupar, por povo |
| e | int | 30 | 10–60 | perda com o povo ao executar |
| v | int | 5 | 0–10 | ganho com a Vila ao executar (o Império paga por cabeça) |
| teto_v | int | 20 | 0–50 | teto diário do ganho de Vila por execução |

Saída: reputação limitada a 0–1000 por povo (clamp). Ex.: poupar 5 goblins num dia → +60 (o 5º
não conta); executar 2 → goblins −60, Vila +10.

**Desconto de compra (Vila):** este GDD fornece `d` = 0 / 0 / 5% / 10% pela faixa (Estranho,
Conhecido, De casa, Um dos nossos); a fórmula e o arredondamento são de `economia.md` §4.5 (dono):
`P = round(V · (1 − d))`. Vale **só na compra** na loja do Otávio; conserto (D16) e tratamento da
Ilsa (D22) não têm desconto. Ex.: poção (15) em "Um dos nossos" → round(13,5) = 14; tratar 40
pontos de Exposição custa 200 em qualquer faixa.

**Carga de barks no servidor:** avaliação só para jogadores a ≤ 5 m de um NPC, a 2 Hz (mesmo
`TICK_HZ` do diretor de spawn); custo por tick ∝ pares jogador-NPC próximos.

## 5. Edge Cases

- **Dois jogadores falam com o mesmo NPC:** os dois abrem a janela; o NPC olha para o último que
  apertou G e fica parado enquanto houver janela aberta (máximo 60 s, depois volta à rotina; a
  janela continua).
- **Missão pendente e serviço no mesmo NPC:** a janela mostra as duas opções; o serviço nunca
  fica escondido atrás da missão.
- **NPC no meio da transição de âncora quando o jogador aperta G:** para, atende, depois segue.
- **Jogador entra na vila à noite procurando a bruxa de dia:** a bruxa não está; o guarda tem
  bark "As bruxas só aparecem depois do sol." quando o jogador tem o passo da Clareira.
- **Bark condicionado a nascimento num grupo misto:** cada jogador vê a sua; o balão é por
  cliente.
- **Personagem antigo sem reputação:** recebe o valor inicial do nascimento.
- **Com Graça cruza Vila 100 no meio de uma conversa:** a caixa aberta não muda; a próxima fala
  já usa a coluna de vizinho. Se a Vila cair abaixo de 100 de novo (execuções não tiram Vila;
  só circuitos perto do guarda tiram), a desconfiança volta.
- **Jogador em Trégua com um povo ataca um membro dele:** −50 (missoes §4) e o povo passa a
  tratá-lo pela nova faixa no mesmo instante.
- **Fala aponta para algo que não existe ainda no mapa** (taverna, enfermaria): a âncora cai para
  a casa do NPC até o marco existir; a fala é filtrada por flag de conteúdo.
- **NPC preso (caminho bloqueado):** depois de 5 s sem andar, vai direto (teleporte curto,
  fora da vista de jogadores, ou espera) para a âncora.

## 6. Dependencies

- `design/gdd/missoes.md` (janela de conversa, reputação, flags) e
  `design/gdd/historia-e-progressao.md` (capítulos, bruxa, sonhos, evento do Cinzento).
- D21 nascimento, D22 Exposição, D24 circuitos, D25 pets, `Spirit` (Invocador).
- Servidor: `SpawnTables.current_phase` (hora), interest (replicar balão só a quem vê).
- Mapa e arte: âncoras (taverna, enfermaria, Clareira, posto), sprites dos NPCs novos (frente de
  arte; enquanto não houver, usa o fallback de `villager.gd:133-136`).
- HUD: balão de bark nas nameplates (`src/client/nameplates.gd`).
- `bestiario-e-ecologia.md` §3.8: rendição dos povos (V5); este GDD fornece faixas de reputação e testemunhas.
- `classes.md`: desconfiança da vila com quem tem Graça (V3).
- `economia.md`: dono dos preços (3.3) e das mensagens de saturação e de falta de ouro (§5); este GDD fornece o desconto de reputação `d` e o diálogo e horário de Otávio, Bruno e Ilsa.
- `itens.md` §3.12: loja do Otávio (lista lá; diálogo e horário aqui), efeito de reputação de poupar/matar, ferreiro, desencaixe.
- `oficios-e-producao.md`: Bruno, herbolária, carpinteiro e Otávio como treinadores (serviço "treino de ofício" e escolha de ramo).
- `personagens-e-animacao.md`: consome o limiar de reputação da desconfiança com quem tem Graça (V3).

## 7. Tuning Knobs

| Knob | Padrão | Faixa | Afeta |
| --- | --- | --- | --- |
| `cd_npc` | 25–40 s | 15–90 | vila falante × ruído |
| `cd_jog` | 15 s | 8–30 | spam percebido |
| Raio de bark / de visão | 5 / 10 m | 3–8 / 6–14 | quem ouve |
| Duração do balão | 3,5 s | 2,5–6 | leitura |
| Rep inicial Vila (sem/com Graça) | 100 / 0 | 0–200 | tom de chegada; quanto dura a desconfiança |
| Limiar que apaga a desconfiança | 100 | 50–300 | V3 |
| Faixas dos povos hostis (Tolerado / Trégua) | 100 / 300 | 50–200 / 200–500 | ritmo da trégua (V5) |
| Distância de aviso em Tolerado | 6 m | 4–10 | tensão perto do acampamento |
| Balão de G: caracteres / duração | 120 / 4,5 s | 80–160 / 3–7 s | leitura (V15) |
| Descontos por faixa (só compra no Otávio) | 0/0/5/10% | 0–15% no topo (faixa de `economia.md` §7, dono) | valor da reputação com a Vila |
| Tempo parado após G | 6 s | 3–15 | fluidez da praça |

## 8. Acceptance Criteria

1. Com o relógio forçado (`--hora=`), Bruno está na forja de manhã e na taverna à noite, e o
   conserto funciona nos dois lugares.
2. Dez jogadores parados na praça não impedem os aldeões de seguir a rotina.
3. Um sem Graça com Exposição 60 e um com Graça, lado a lado perto da Marta, recebem barks
   diferentes no mesmo minuto.
4. O mesmo jogador não ouve a mesma fala de conversa de um NPC duas vezes em 3 conversas
   seguidas (com ≥ 4 falas válidas).
5. Com missão pendente no Bruno, a janela mostra missão e conserto.
6. Uma fala nova com condição `flags: [coracao_mestre]` entra só por dados e aparece só para
   quem tem a flag.
7. Cruzando a praça com 4 NPCs em 20 s, o jogador recebe no máximo 2 barks de proximidade.
8. Nenhuma fala usa "engenharia", "física" ou "ciência".
9. Um com Graça com Vila 0 recebe da Marta a fala seca; com Vila forçada a 100, recebe a fala de
   vizinho com a variante de reconhecimento. O preço do Bruno é o mesmo nos dois casos e igual
   ao de um sem Graça na mesma faixa.
10. G na Lia (sem serviço nem missão) mostra balão e não abre caixa; G no Bruno abre a caixa com
    retrato e a opção de conserto.
11. Com `goblins` = 150 (Tolerado), um goblin de acampamento dá bark de aviso e não ataca até o
    jogador chegar a 6 m; com `goblins` = 50, ataca à vista. Num grupo com um jogador em cada
    faixa, só o jogador em Hostil é atacado primeiro.
