---
status: rascunho (brainstorm rodada 1)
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
**condições** (nascimento, Exposição, reputação, capítulo do arco, hora, eventos). O G abre a
janela de conversa com o serviço do NPC como uma das opções. Donos (revisão C30): aparência e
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

### 3.3 Barks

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

**Nascimento** *(Pergunta aberta P3: o tom com quem tem Graça)*. Padrão do rascunho:
**desconfiança educada**. Pedravale perdeu os filhos por ordem de gente com Graça (regiao-inicial
§0.1; roteiro §4: a periferia desconfia de magia).

| NPC | Sem Graça | Com Graça |
| --- | --- | --- |
| Marta | trata como vizinho | "Senhor/senhora" seco; nada de fiado |
| Bruno | conversa de ofício | educado, preço igual, fala menos |
| Guarda | "Vá preparado." | deferente: "Às suas ordens." |
| Ilsa | trata, conhece a Queima | "A Corrente não deixa marca em você. Deixa nos outros." |
| Lia | "Você também treina?" | encantada, pede magia |
| Bruxa | curiosa: "Você conduz sem teia. Ouve coisas à noite?" | cautelosa: "Sua Graça é só um nome que deram para o que nós chamamos de seiva." |

Começo de reputação Vila: sem Graça 100, com Graça 0 *(provisório)*; desconfiança some em
"Conhecido".

**Exposição** (D22): Estável sem comentário; Exposto (≥ 50) gera barks de preocupação e a Ilsa
chama de longe; Queimado (100) faz Lia e Marta recuarem, e o Bruno oferece "um isolante velho
da guerra" (gancho de missão secundária).

**Circuitos na vila** (D24): usar um circuito a até 10 m do guarda gera bark de aviso; 3 vezes
no mesmo dia de jogo → Vila −20 e o guarda passa a dizer "Isso é coisa de herege, dizem na
capital." (ecoa a tensão social do roteiro §4, Ato 2).

**Reputação** (missoes §4): faixas na §4 abaixo. Efeitos: falas novas por faixa, desconto no
conserto e no tratamento, a Lia dá um desenho (item decorativo) em "De casa", título "Filho de
Pedravale" em "Um dos nossos". Raízes: a bruxa aparece também de tarde em "Conhecido"; ensina o
amuleto em "De casa".

**Mundo (revisão C23):** o Cinzento renasce a cada 30 min (missoes §3.6), então a festa é
**por jogador**: quem tem a flag `cinzento_vencido` naquele dia real ouve falas e barks de festa.
A festa de mundo (barks de festa para todos, a taverna toca, o guarda deixa o portão aberto à
noite) dura 1 ciclo e só acontece na **primeira queda do dia real**.

## 4. Formulas

**Intervalos de bark** *(provisório)*:
- Por NPC: `cd_npc = rand(25, 40)` s entre barks de proximidade.
- Por jogador: no máximo 1 bark de proximidade a cada `cd_jog = 15` s, de qualquer NPC.
- Gatilho (período, evento, morte): ignora `cd_npc`, respeita `cd_jog`.
- Ex.: jogador cruza a praça com 4 NPCs em 20 s → ouve 1 ou 2 barks, não 4.

**Faixas de reputação** (0–1000, por facção): Estranho 0–99, Conhecido 100–299, De casa
300–599, Um dos nossos 600–1000.

**Desconto de serviço:** `preço = base × (1 − d)`, `d` = 0 / 0 / 5% / 10% pela faixa.
Ex.: tratar 40 pontos de Exposição (200 ouro, `Exposure.TREAT_PRICE_PER_POINT = 5`) em "Um dos
nossos" → 180 ouro.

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

## 7. Tuning Knobs

| Knob | Padrão | Faixa | Afeta |
| --- | --- | --- | --- |
| `cd_npc` | 25–40 s | 15–90 | vila falante × ruído |
| `cd_jog` | 15 s | 8–30 | spam percebido |
| Raio de bark / de visão | 5 / 10 m | 3–8 / 6–14 | quem ouve |
| Duração do balão | 3,5 s | 2,5–6 | leitura |
| Rep inicial (sem/com Graça) | 100 / 0 | 0–200 | tom de chegada |
| Descontos por faixa | 0/0/5/10% | 0–20% | valor da reputação |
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
