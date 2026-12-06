---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: world-builder
fontes: roteiro Magicless v2.3 §1.2–1.7; docs/design/regiao-inicial.md §0; sistemas-de-personagem.md D17, D23–D25
---

# Bestiário e ecologia

## 0. Diagnóstico: o que está duro hoje

- **Três temperamentos e nada mais.** `src/shared/fauna.gd:10-29`: toda a vida é FOGE/REVIDA/AGRESSIVO; `src/entities/animal.gd:125-139` só escolhe entre eles. Sem fome, sono, manada nem território.
- **Os bichos só enxergam o jogador.** `animal.gd:152-163` e `src/entities/wolf.gd:147-160` procuram apenas o grupo "players". O lobo não caça o veado, o veado não teme o lobo e "os lobos evitam o urso" (`regiao-inicial.md:57`) não existe.
- **A matilha existe só no nome.** `src/world/spawn_director.gd:137-138` faz nascer 2 a 5 lobos juntos, mas cada um vaga em volta do próprio tile (`wolf.gd:197`) e escolhe o alvo sozinho. Ninguém cerca, ninguém recua.
- **Golpe sem aviso.** `animal.gd:219-223` e `wolf.gd:139-142`: o dano entra no mesmo quadro em que o cooldown zera. O Rolamento (D5) não tem o que ler.
- **Sem nível nem variação.** `wolf.gd:6-14` fixa 30 de vida e 7 de dano: o mesmo lobo na Floresta (4–10) e no Pinheiral (10–15), pois `spawn_tables.gd:27-30` usa "lobo" nas duas zonas.
- **A noite só muda a contagem.** `spawn_tables.gd:33-38` mexe nos pesos de nascimento; o comportamento é igual de dia e de noite.
- **Zonas vazias.** `spawn_tables.gd:25-31` não tem as zonas 5 (Campos) e 6 (Colinas), embora `regiao-inicial.md:156,162` peça cobras no Remanso e javalis na pedreira.
- **Coelho solta poção.** `fauna.gd:34` com `player.gd:820-821` dá 20% de poção a qualquer bicho. Em `items.gd:132-142` os drops são genéricos (a cobra solta "couro").
- **Nada da guerra nem da Corrente.** Não há criatura tocada pela compensação, autômato ou resto de guerra. O Cinzento só existe no documento (`regiao-inicial.md:55-59`).
- **Flora mínima.** `items.gd:93-104`: cinco coletáveis, sem região, sem hora e sem papel na alquimia.
- **Código duplicado.** `wolf.gd` repete `animal.gd` e tem barra de vida (`wolf.gd:229-234`) que os outros bichos não têm.

## 1. Overview

Reescrever a vida da região como **ecologia legível**: cada espécie é um conjunto de dados mais **traços de comportamento** (manada, predador, presa, horário, território, necrófago, alarme) que reagem ao jogador **e às outras espécies**. Os inimigos ganham **nível por zona**, **ataque com aviso** e **papel de combate** (enxame, controle, bruto, elite). Três famílias novas dão o tom Magicless: **contaminados do Estilhaço** em três graus evolutivos (**Quebrado → Estilhaçado → Cindido**, sendo *Quebrado* o antigo *Marcado*), **restos da guerra** (autômatos de circuito, sem diesel) e **ecos do Estilhaço** no Campo de Cinzas. Goblins, orcs e bruxas são **povos**: só aparecem como facções hostis com nome e motivo, nunca como bichos para farmar; derrotados, **se rendem** e o jogador decide matar ou poupar. Os autômatos foram feitos para caçar Graça e **miram primeiro quem a tem**. O **clima** muda o comportamento de bichos e máquinas. A densidade de vida segue o **gradiente da guerra** (cicatriz). A flora passa a ter região, hora e uso (coleta, alquimia pelas três qualidades, comida de pet).

## 2. Player Fantasy

"A floresta vive sem mim, e eu aprendo a lê-la." Um bando de pássaros que levanta voo avisa que vem lobo. Um veado ferido some e, cinco minutos depois, a matilha está comendo. À noite os lobos ousam mais e os bichos do dia dormem em clareiras, fáceis de domar. Mais a leste, os bichos carregam fissuras cianas e pele ressecada (**Quebrados**), depois cristais irrompendo da carne mumificada (**Estilhaçados**) até o corpo orgânico ceder lugar a outra coisa (**Cindidos**), e no horizonte as máquinas abandonadas do front ainda montam guarda para uma guerra que acabou. Os Quebrados não odeiam ninguém: são bichos doentes e confusos, e matar um deles pesa. Para quem nasceu sem Graça, essas criaturas são perigo e recurso: elas sentem a Carga que ele carrega. Para quem tem Graça, são as máquinas do front que viram a cabeça primeiro: foram feitas para caçá-la. Sob chuva a floresta se encolhe; na neblina, quem vê menos é quem caça com os olhos.

## 3. Detailed Rules

### 3.1 Espécie = dados + traços

`Fauna.SPECIES` passa a ser um arquivo de dados (`assets/data/fauna/*.tres` ou JSON), com `temperament`, `level_band`, `role`, `diel` e uma lista `traits`. **Decisão técnica:** `Wolf` vira `Animal` com traços (`matilha`, `predador`); `wolf.gd` fica como adaptador fino até a cena migrar. A barra de vida vai para todo bicho hostil ou ferido.

| Traço | Regra |
| --- | --- |
| `manada` | Membros do bando têm um `home` comum. Se um é atacado ou dá alarme, todos fogem para o mesmo lado. |
| `matilha` | Há um alfa (o 1º a nascer, +30% de vida). Os membros dividem o alvo e cercam: cada um mira um ângulo diferente em volta do alvo (3.4). Moral em §4. |
| `predador` | Com fome (timer), caça presas em até 10 tiles; ao matar, come por 20 s *(provisório)* e só reage a quem chegar a menos de 2 tiles. |
| `presa` | Foge também de predadores, não só do jogador. |
| `alarme` | Ao fugir, avisa as presas em até 6 tiles, que também fogem. Pássaros levantam voo: é sinal visível de perigo. |
| `territorial` | Não persegue fora do território, mas avisa antes (rosna ou bufa por 1,5 s) quando alguém entra nele. Só ataca se a pessoa continuar. |
| `necrofago` | Vai até carcaças (de bicho ou de combate recente) e fica perto delas. Corvos marcam o lugar de uma luta. |
| `evita:<espécie>` | Mantém 8 tiles de distância. O lobo evita o urso, exceto quando a matilha tem 4 ou mais. |
| `atraido_carga` | Contaminados do Estilhaço (Quebrados, Estilhaçados, Cindidos) e ecos: raio de percepção maior contra jogador sem Graça com Carga (§4). |

### 3.2 Dia e noite (`Atmosphere.day_phase`, o mesmo de `SpawnTables.is_night`)

- `diel`: **diurno**, **noturno**, **crepuscular** (ativo nas bordas da noite, fase 0,50–0,60 e 0,90–1,00) ou **sempre**.
- As fases de cada período (madrugada, manhã, tarde, crepúsculo, noite) vêm da tabela única de `cenario-e-mapa.md` §3.6 (revisão C26); a noite de regra continua 0,55–0,95.
- Fora do horário, o bicho **dorme** perto do `home`: não vaga, o raio de medo cai a 40% e o primeiro golpe acerta com +50% (caça furtiva). Bicho dormindo é mais fácil de domar (D25). Dormir vale para urso, veado e bichos do dia; o **lobo é `sempre`** e não dorme (revisão C28).
- Noturno à noite: raio de alerta ×1,3. Os pesos de nascimento atuais continuam. O lobo, embora `sempre`, fica **mais ousado à noite** com o mesmo raio ×1,3 e o peso de nascimento noturno 1,6 de hoje.

### 3.2.1 Clima e comportamento (V12)

**Decidido (Leonardo, 2026-12-03):** o clima também afeta o combate. Este GDD é dono só do efeito do clima **sobre fauna e inimigos**; o efeito sobre o jogador (visão, estamina) é de `cenario-e-mapa.md` §3.7 e de `habilidades-e-efeitos.md`. O estado vem de `cenario-e-mapa.md` §3.7/§4.4 (determinístico; vale o estado da zona do **mob**). Os multiplicadores estão em §4.

| Estado | Fauna | Contaminados do Estilhaço, ecos e autômatos |
| --- | --- | --- |
| `limpo`, `nublado` | sem mudança | sem mudança |
| `garoa` | raio de alarme ×0,75 (o barulho da água cobre) | autômatos: preparo +0,1 s |
| `chuva` | bichos diurnos e crepusculares **se abrigam**: ficam no `home` como se dormissem, mas sem o bônus de golpe furtivo; pássaros e corvos pousam (não voam nem dão alarme); cobra não sai da toca; raio de alarme ×0,5; predador perde o rastro após 15 s sem visão (em vez de 30 s) | autômatos: preparo +0,2 s e faíscas no corpo (a Corrente vaza na água); Quebrados/Estilhaçados/Cindidos sem mudança |
| `neblina` | percepção ×0,75 para todos, faro incluído (valor de `habilidades-e-efeitos.md` §3.8/F6, dono; fechado em 2026-12-03); coruja ativa também de dia | autômatos: percepção ×0,75 (mesma regra); ecos: +50% de chance de aparecer |
| `vento` | presas: raio de medo ×1,2 (ficam nervosas); pássaros não pousam | sem mudança |
| `cinza` (cicatriz ≥ 0,55) | presas: peso de nascimento ×0,5; corvos ×1,5 | Quebrados, Estilhaçados e Cindidos: raio de percepção ×1,2; enxame de estilhaços: peso ×1,5 |

Regra de legibilidade: **o clima nunca encurta o preparo de um inimigo** nem esconde o aviso sonoro de início do preparo (§3.3). Só pode alongá-lo ou mudar quem percebe quem.

### 3.3 Ataque com aviso e papéis de combate

- Todo golpe tem **preparação** (`windup`): o bicho para, vira para o alvo e a animação "atacar" começa. O dano só entra se o alvo ainda estiver ao alcance (×1,15) no fim. Isso dá ao Rolamento e à mira livre (D7) algo para ler.
- **Este GDD é o dono dos tempos de preparo de inimigo** (§4). A preparação publica o evento `windup_until`: a animação segura o quadro de preparo ("agacha" no lobo) até esse instante, e o som de aviso toca no início da preparação. Habilidades, personagens e som citam este GDD em vez de repetir números (revisão C1, C2).
- **Papéis**: **enxame** (pouca vida, muitos, cercam), **bruto** (preparação longa, dano alto), **controle** (prende ou deixa lento, fica longe), **elite** (janela de fraqueza depois de um golpe forte), **chefe**.

### 3.4 Nível e variantes — Escada de contaminação do Estilhaço

- Cada zona tem uma faixa de nível. O mob nasce com nível sorteado na faixa (§4), e vida, dano e XP escalam a partir do nível base da espécie. O nome mostra o nível.
- **Escada evolutiva da contaminação (decidido por Leonardo, 2026-12-05):** a contaminação deixada pela arma Estilhaço detonada na Grande Guerra evolui em **3 graus progressivos** — **Quebrado → Estilhaçado → Cindido** — nos quais a matéria orgânica seca, mumifica e cede lugar à Corrente ciana. A decomposição é **estritamente seca / mumificada / esquelética** (zero sangue, zero gore úmido, mantendo o tom estranho e triste de V4):
  1. **Grau 1 · Quebrado** *(substitui o termo antigo "Marcado pela Corrente")*: o bicho ainda é orgânico, porém esquálido e ressecado — pelo/plumagem falhada, costelas marcadas sob a pele seca, fissuras finas de Corrente ciana e andar travado. Fica mais forte, é `atraido_carga` e solta mais cristal.
  2. **Grau 2 · Estilhaçado** *(mais a leste, perto do Campo de Cinzas)*: aspecto **semi-mumificado** — carne seca retraída expondo costelas, escápula e mandíbula secas, com lascas geométricas de cristal ciano irrompendo do dorso e ombros. Ao morrer **estoura**, com aviso de 0,8 s e dano em área de 1,5 tiles.
  3. **Grau 3 · Cindido** *(núcleo da cicatriz / Campo de Cinzas e focos profundos do Estilhaço)*: o corpo orgânico cedeu de vez — carcaça esquelética/mumificada literalmente partida em segmentos, mantida unida por um **núcleo de Corrente ciana** suspenso dentro da caixa torácica oca e filamentos atravessando fendas abertas. Mantém o estouro na morte e representa o ápice da família *(números finais de combate/drop a calibrar com o Campo de Cinzas; provisório em §4)*.
- **Espécies com escada completa na Região Inicial / Campo de Cinzas:** **Lobo, Javali e Corvo** (conceitos aprovados em `docs/arte/fauna/sintese5/` · Síntese 5 · 72 ppu).
- **Decidido (Leonardo, 2026-12-03), V4:** o tom dos contaminados (especialmente os **Quebrados**) é **estranho e triste**: bichos doentes e confusos, que fazem mal sem ódio, como a cria. Isso vira comportamento legível:
  - entre dois golpes, o Quebrado **para 0,6 s** e olha em volta (como se esquecesse o que fazia); é a janela de ataque dele;
  - abaixo de 25% de vida ele **não foge nem enfurece**: deita e fica parado até ser atingido de novo ou até 10 s passarem, e então volta a lutar;
  - na morte, som baixo e sem grito; o corpo fica com as fissuras cianas apagando em 3 s. Zero sangue extra ou gore úmido (a deterioração seca/mumificada/esquelética preserva a melancolia sem virar horror visceral);
  - Quebrados, Estilhaçados e Cindidos **não se domam** nesta versão.

### 3.5 Região inicial (níveis 1–15)

Zonas: 2 Orla 1–4, 3 Floresta das Bruxas 4–10, 4 Pinheiral das Cinzas 10–15, 5 Campos 1–5, 6 Colinas 3–12.

| Espécie | Zonas | Nível | Traços / horário | Papel | Drops novos *(provisório)* |
| --- | --- | --- | --- | --- | --- |
| Coelho | 2, 5 | 1–2 | presa, manada (2–3), alarme; crepuscular | — | carne 60%, pele de coelho 40% |
| Esquilo | 2, 3 | 1–2 | presa, alarme; diurno | — | carne 30%, bolota 30% |
| Pássaro | 2, 3, 5 | 1 | presa, alarme, voa; diurno | — | pena 80% |
| Corvo *(novo)* | 4, 6 | 2 | necrófago, voa; diurno | — | pena 80%, pena negra 10% |
| Coruja *(nova)* | 3 | 3 | foge, voa; noturna | — | pena 60%, olho de coruja 15% (alquimia) |
| Raposa *(nova)* | 2, 3, 5 | 3–5 | predador de coelho, foge do jogador; crepuscular | — | pele de raposa 70% |
| Veado | 2, 3 | 3–6 | presa, manada (2–4), alarme; diurno | — | couro 80%, carne 80%, galhada 25% |
| Cobra | 3, 5 (Remanso) | 4–7 | revida, territorial; diurna | controle (veneno: lento 3 s) | glândula de veneno 40% |
| Javali | 3, 4, 6 (pedreira) | 5–10 | revida, manada (1–3); sempre | bruto (investida em linha, preparação de 0,8 s) | couro 80%, carne 90%, presa de javali 30%, cristal 10% (D24), circuito 4% (D24) |
| Lobo jovem *(V21)* | 2 (só bordas com a zona 3) | 2–3 | o lobo (L_base 5) em nível baixo: sozinho ou em dupla, **sem matilha nem alfa**; foge com < 30% de vida; densidade baixa (peso 5% da `SpawnTable` da zona 2, no máximo 2 vivos por âncora de borda); mais visto ao anoitecer; nunca Quebrado | enxame fraco (preparação de 0,45 s, como o lobo) | os do lobo (D24 inalterado); `GOLD_DROP` 2–5 |
| Lobo | 3, 4 | 5–12 | predador, matilha (2–5), evita urso; sempre, mais ousado à noite (§3.2) | enxame (preparação de 0,45 s) | pele de lobo 70%, carne 50%, cristal 15% (D24), circuito 4% (D24) |
| Urso | 4, 6 | 11–15 | territorial; diurno, dorme à noite | bruto (patada de 1,0 s) | pele de urso, carne 3, livro 10%, cristal 50% (D24), circuito 25% (D24) |
| Lobo Quebrado *(Grau 1; antigo Marcado)* | 4 (em 3 só como alvo de passo, §4) | 10–15 | matilha, atraido_carga; sempre | elite de matilha | drops do lobo **mais** um adicional: cristal +40%, veia de Corrente 20% |
| **O Cinzento** | Pedra do Uivo | 15 (chefe) | matilha (chama 3 lobos em 70% e 35% da vida) | chefe de grupo | Coração de Cinza 100% (o "troféu" de `regiao-inicial.md` §0.4; recompensa definida em `historia-e-progressao.md`) |

Os Campos ganham galinhas (neutras, vila e galinheiro, sem XP), que entram na missão do galinheiro como presa do lobo.

**Gradiente da guerra (V2, decidido 2026-12-03).** A vida segue a `cicatriz` do tile (`cenario-e-mapa.md` §3.2/§4.2), de oeste para leste: perto da vila a fauna é inteira; rumo ao leste há menos presas, mais corvos e, só onde a guerra deixou marca funda, contaminados do Estilhaço (Quebrados → Estilhaçados → Cindidos) e restos da guerra. Regras (fórmulas em §4): o peso de nascimento das **presas** cai com a cicatriz; o dos **necrófagos** sobe; Quebrados só nascem em tile com cicatriz ≥ 0,55; restos da guerra (§3.6) só em tile com cicatriz ≥ 0,75 (trincheiras, arame, casamatas). Na zona 4 isso põe os autômatos raros nas manchas de trincheira, não no pinheiral todo.

### 3.6 Restos da guerra (Pinheiral 12–15 raro; Campo de Cinzas 15–22)

Máquinas de circuito do exército imperial, com runas que pedem Graça. Sem diesel: o que fumega é a Corrente vazando.

| Nome *(provisório)* | Comportamento | Papel | Drops |
| --- | --- | --- | --- |
| Caixa de suprimento | Objeto quebrável perto de carroças | — | poções, ataduras, ouro |
| Mula de carga | Neutra, anda em rota fixa de estrada antiga. Atacada, foge e larga carga. | — | sucata de trincheira, cristal rachado |
| Rastejante de arame | Sai das cercas de espinho em grupos de 3–5; corte rápido | enxame (deixa lento) | arame, sucata de trincheira |
| Sentinela de trincheira | Fixa; acorda num raio de 7; arpão em linha reta com aviso de 1 s; fraca pelas costas | controle | engrenagem, circuito 5% |
| Andador de cerco | Grande e lento; investida em linha; depois dela, o cristal-núcleo fica exposto 3 s (dano ×2) | elite de grupo | núcleo de andador, circuito 20% |

Os autômatos seguem **ordens velhas**.

**Decidido (Leonardo, 2026-12-03), V6: os autômatos atacam primeiro quem tem Graça.**

*Justificativa no mundo* (Canon: **Provisional**; Visível: **Discoverable**; fonte: esta decisão; cruza com `regiao-inicial.md` §0 e `construcoes.md` §3.2). O Império construiu essas máquinas para **caçar os portadores de Graça do inimigo** do outro lado do front (o nome do inimigo fica com o narrative-director; "Teruvia" é só proposta). A tropa de linha do Império era quase toda sem Graça, gente de vilas como Pedravale, e as máquinas foram feitas para **passar por ela**. Os oficiais imperiais, que têm Graça, eram poupados por um **selo de passe** gravado nas runas de comando (as "runas que pedem Graça"). No Estilhaço a Corrente vazou pelos núcleos e **apagou a tabela de selos**: hoje toda Graça é inimiga. É a ironia que o jogador pode descobrir: a arma feita para proteger a elite agora caça a elite, e deixa passar o soldado sem Graça que ela sempre ignorou. *Verificação de contradição:* compatível com "runas que pedem Graça" (são runas de comando, que pedem Graça a quem comanda) e com a desconfiança educada da vila diante da Graça (V3). Nenhum texto existente diz que os autômatos atacavam sem Graça.

*Regra de alvo* (servidor, a cada fim de ciclo de ataque; números em §4):

1. **Percepção.** Alvo com Graça é percebido a `aggro_base`; com **núcleo quente** (usou habilidade de Graça nos últimos 5 s) a `aggro_base + 3`. Alvo sem Graça é percebido só a `aggro_base × 0,7`, e a **Carga não aumenta** a percepção das máquinas (elas leem Graça, não Corrente conduzida).
2. **Prioridade.** (a) com Graça dentro da percepção, o mais próximo; (b) sem Graça que causou dano ao autômato nos últimos 4 s; (c) sem Graça mais próximo dentro da percepção.
3. **Troca de alvo** só no fim de um ciclo de ataque, nunca durante a preparação (o aviso que o jogador leu continua valendo).
4. **Aviso de mira:** antes de travar num alvo com Graça, as runas do autômato acendem voltadas para ele por 0,5 s. É a leitura que o jogador com Graça ganha em troca de ser o alvo.
5. **Teto de travamento:** no máximo **2** autômatos de **controle** (sentinela, rastejante) miram o mesmo alvo ao mesmo tempo; o 3º passa para o próximo da lista. Isso impede que quem tem Graça fique preso em cadeia.

*Equilíbrio (por que não pune demais nenhum dos dois):* quem tem Graça vira o alvo, mas ganha o aviso de mira e pode **velar a Graça** (ficar 5 s sem usá-la tira o +3). Quem não tem Graça **não recebe pressão nova**: contra as máquinas ele é mais furtivo (×0,7) e a Carga não o denuncia, o que compensa os Marcados, que o sentem pela Carga (§4). Num grupo misto nasce um papel: quem tem Graça puxa a máquina, quem não tem bate pelas costas (sentinela e andador são fracos por trás e no núcleo).

A **Mula de carga** continua neutra para todos: era transporte, não arma.

### 3.7 Ecos do Estilhaço (Campo de Cinzas, 15–22)

- **Eco de trincheira**: o resto de um soldado que **repete** o último movimento num padrão fixo e legível (a Corrente é repetível, roteiro §1.2). Ninguém o mata para sempre: dispersa e volta 60 s depois. Solta "pó de eco" (Fixidez).
- **Enxame de estilhaços**: cristais que flutuam juntos; `atraido_carga` forte. Solta cristal.
- **Bichos contaminados pelo Estilhaço**: variantes de **corvo, lobo e javali** nos três graus evolutivos — **Quebrado (Grau 1)**, **Estilhaçado (Grau 2)** e **Cindido (Grau 3)** (§3.4).
- **Mistério (oculto ao jogador):** à noite, alguns Quebrados andam em fila para leste, sem atacar, a menos que alguém bloqueie o caminho. A verdade (nível narrativo, não mostrar): os sonhos da cria os puxam para o campo onde ela dorme (roteiro §1.4.1). Pista visível: as pegadas apontam todas para o mesmo lugar.

### 3.8 Povos não são bestas

- Bruxas, goblins e orcs **nunca** entram em `SpawnTables` como espécie. Só existem como **NPCs de facção**: acampamentos ligados a missões (D26), com nome, motivo e fala.
- **Decidido (Leonardo, 2026-12-03), V5: o humanoide de um povo se rende e o jogador decide se mata ou poupa.**
  - Ao chegar a 0 de vida, ele **se rende**: ajoelha, larga a arma, sai de "targets" e fica imune a dano. Aparece a escolha **Poupar / Executar** para quem causou dano a ele; vale a primeira confirmação processada (§5) (G abre a caixa de rendição; "Poupar" confirma com um toque; "Executar" exige **segurar 0,8 s** na caixa (`t_segurar` de `ux/interface-e-componentes.md`), para não executar sem querer; golpe comum ou pesado não executa).
  - **Sem escolha em 20 s**, ou se quem deu o golpe se afastar mais de 12 tiles, conta como **poupar** (com o ganho de reputação e o tributo de poupar). Ninguém mata por omissão.
  - **Dono (rodada 2):** este GDD é dono das **regras** da rendição (quem rende, janela, omissão, como executar). Reputação: `npcs.md` §4. Espólio (tributo × drop do corpo): `itens.md` §3.13/§4.8. Aparência e controles: `ux/interface-e-componentes.md` (cartão de rendição).
  - **A XP é a mesma** nos dois casos, e o espólio principal vem do acampamento (baú), não do corpo. A escolha mexe em reputação e no que acontece depois, não na força do jogador:

  | | Poupar | Executar |
  | --- | --- | --- |
  | Dá | +reputação com aquele povo (valor: `npcs.md` §4); tributo (`itens.md` §3.13, sem equipamento); o rendido foge para o acampamento; 25% de chance de ele voltar mais tarde como contato (troca, pista ou aviso; conteúdo de `missoes.md`) | drop do corpo (`itens.md` §3.13) + 1 objeto pessoal (amuleto, presa, insígnia: material de missão ou de troca, sem valor de combate) |
  | Custa | o rendido avisa o acampamento: o próximo encontro **naquele** acampamento começa em alerta (raio de percepção ×1,3) | −reputação com aquele povo (valor: `npcs.md` §4); depois de 3 execuções no mesmo acampamento, os membros dele **param de se render** (lutam até a morte, sem objeto pessoal); a reputação na vila só muda se houver NPC da vila a até 15 tiles |

  - Valores de reputação ficam em `missoes.md` (ganho) e `npcs.md` (faixas); os daqui são proporções *(provisório)*.
  - Soldados desertores e saqueadores humanos seguem a regra normal de morte (não se rendem).
- Hostis previstos: **Filhas do Espinho** (bruxas; como inimigo, só **depois do nível 15**, seguindo `historia-e-progressao.md`; na Floresta 8–10 aparecem apenas rastros e sinais: teias de espinho, amuletos, marcas), goblins rancorosos (pântano), orcs que vendem rotas a contrabandistas (montanha). Os nomes de goblins e orcs ficam com o narrative-director.

### 3.9 Próximas regiões (esboço)

| Região | Nível *(provisório)* | Fauna | Inimigos | Flora-chave |
| --- | --- | --- | --- | --- |
| Campo de Cinzas | 15–22 | corvos, cães de trincheira ferais (matilha) | §3.6, §3.7, saqueadores humanos | cogumelo-de-trincheira, cardo-cinza |
| Pântano dos goblins | 22–30 | sapo-boi (controle: língua puxa), enguia-de-lodo (emboscada na água), garça (alarme) | lodo vivo (Corrente podre, divide-se ao apanhar), goblins hostis (§3.8) | nenúfar-azedo, musgo-de-decantar |
| Montanha dos orcs | 30–40 | cabra-das-pedras (manada em escarpa), águia (mergulho com aviso) | pedra-eco (rocha que repete um golpe antigo), contrabandistas, orcs hostis (§3.8) | líquen-de-memória, flor-de-geada |

### 3.10 Flora

Cada planta tem uma **qualidade dominante** (roteiro §1.3.1): **Fluidez** (estamina, velocidade), **Fixidez** (defesa, Exposição, conservar) e **Ardor** (vida, dano). A alquimia combina as qualidades; as receitas ficam em `oficios-e-producao.md` §3.4–3.5.

| Planta | Onde / quando | Fonte | Qualidade | Uso |
| --- | --- | --- | --- | --- |
| Erva (existe) | 2, 5; dia | arbusto | Ardor | poção de vida; pet herbívoro +10 |
| Fruta silvestre, maçã (existem) | 2, 5 | arbustos e árvores | — | pet herbívoro e onívoro |
| Bolota | 3; sempre | carvalho (coleta junto da madeira, 30%) | — | pet onívoro +15; isca de javali |
| Raiz-de-bruxa | 3, perto de amuletos | nó novo | Fluidez | poção de estamina |
| Flor-da-lua | Clareira da Lua; só à noite | nó novo | Fluidez | poção de mana; troca com as bruxas |
| Resina | 4 | pinheiro (30%) | Fixidez | tocha, isolante (forja) |
| Musgo-de-veio | onde a Corrente aflora (ciano) | nó raro | Fixidez | ingrediente do Unguento de resina, no lugar da resina (`itens.md` §3.9); **não** tira Exposição (decidido na rodada 3, ver Perguntas abertas) |
| Cardo-cinza | crateras do 4 e do Campo | nó novo | Ardor | óleo de lâmina |
| Mel | colmeias do 4 | nó novo (picadas: 3 de dano se não usar fumaça) | — | pet onívoro +35; alquimia |
| Junco | Remanso | nó novo | — | corda (construção) |
| Cogumelo-de-trincheira | Campo de Cinzas; noite | madeira podre | Ardor (venenoso cru) | alquimia avançada |

### 3.11 Regras de drop

- **Este GDD é o dono da tabela de drops por criatura**, inclusive poção; itens e o índice citam esta seção em vez de repetir números (revisão C12).
- Animais **não soltam poção** (`POTION_DROP_CHANCE = 0` para fauna). Poção vem de caixas de suprimento, acampamentos, missões e alquimia. O lobo fica com 10% até a alquimia existir *(provisório)*.
- Cada espécie solta **um material próprio** com uso declarado (alquimia, forja ou missão), além de carne ou couro. **O catálogo de materiais é de `itens.md` §3.8**: este GDD só pode soltar o que está lá. Materiais citados aqui que ainda não estão no catálogo são provisórios até entrarem em itens (revisão C13).
- **Corte do slice (revisão C13, fechado na rodada 3, economy-designer; lista em `itens.md` §3.8).** Até o nível 15 as tabelas de §3.5–§3.6 soltam só o catálogo; as chances ficam as mesmas, com estas substituições: coelho perde a pele de coelho (só carne); corvo perde a pena negra; coruja solta pena no lugar do olho de coruja; veado perde a galhada; cobra solta **couro 40%** no lugar da glândula de veneno; Lobo Quebrado *(antigo Marcado)* troca a veia de Corrente por **cristal +20%** (somado ao +40%); autômatos raros da zona 4 soltam **sucata de trincheira** no lugar de arame, engrenagem e núcleo de andador, e **cristal** no lugar do cristal rachado (circuitos inalterados). Cardo-cinza, mel, junco e cogumelo-de-trincheira não nascem no slice. Pele de raposa, presa de javali, bolota, raiz-de-bruxa, flor-da-lua, resina e musgo-de-veio ficam.
- **Ouro:** `GOLD_DROP` e o multiplicador `k_ouro_abate` = 0,16 (balanceamento 2026-12-03; era 0,65) são de `economia.md` §4.1; caixas de suprimento e baús de acampamento cabem no orçamento de `economia.md` §3.7 (≤ 40 ouro/h na faixa 10–15).
- **Cristal e circuito seguem D24** nos animais comuns (lobo, javali, urso; tabela §3.5). Quebrados, Estilhaçados, Cindidos, autômatos e ecos ganham chances **adicionais**; migrar as fontes para fora dos animais seria emenda de D24 (revisão C10).

## 4. Formulas

- Nível: `L = randi_range(zmin, zmax)`, com peso 2× nos dois terços de baixo da faixa.
- `d = L − L_base(espécie)`. Vida `= hp_base × k_vida × (1 + 0,12·d)`; dano `= dmg_base × k_dano × (1 + 0,08·d)`; XP `= max(1, round(xp_base × (1 + 0,08·d) × k_xp_abate))`, com `k_xp_abate` = **0,075** e coeficiente de XP por nível **0,08** *(balanceamento 2026-12-03, `design/balance/relatorio-balanceamento-2026-12-03.md`; eram 0,10 e 0,15)*. `k_vida` = `k_dano` = **1,5** para espécies que revidam ou atacam (REVIDA, AGRESSIVO; inclui lobo jovem e Quebrados) e 1,0 para as que só fogem *(novo, mesmo balanceamento: com os `hp_base`/`dmg_base` de `fauna.gd`/`wolf.gd` a luta durava 1–2 s e tirava 3–7% da vida, sem nenhuma morte em 10 h simuladas)*. Os `hp_base`, `dmg_base` e `xp_base` do código ficam como estão; os multiplicadores são os knobs. Mínimo de 1 XP por abate (com k baixo, coelho, pássaro e esquilo davam 0). Com isso a XP média por abate fica ≈ 1,2 / 3,0 / 4,4 nas faixas 1–5 / 5–10 / 10–15 e o 15 chega em ≈ 10,4 h no ritmo de jogador típico (`economia.md` §3.4), já que a curva `100 × nível` é fixa e metade da XP até o 15 vem de missões.
- Exemplo: lobo (base nível 5, 30 de vida, 7 de dano, 40 de XP) no nível 10: d = 5, vida 30 × 1,5 × 1,6 = 72, dano 7 × 1,5 × 1,4 ≈ 15, XP round(40 × 1,4 × 0,075) = 4. Se for Quebrado: 108 de vida, 18 de dano, 8 de XP. Lobo jovem nível 2: d = −3, vida 30 × 1,5 × 0,64 ≈ 29, dano 7 × 1,5 × 0,76 ≈ 8, XP max(1, round(40 × 0,76 × 0,075)) = 2.
- **Escada do Estilhaço (multiplicadores):**
  - **Quebrado (Grau 1; antigo Marcado):** vida ×1,5, dano ×1,2, XP ×2. Chance de nascer Quebrado: zona 2: 0, zona 3: 0 (o lobo quebrado da história nasce ali só como alvo de passo, para quem tem o passo depois do cap. 2; revisão C29), zona 4: 12%, Campo de Cinzas: 35%.
  - **Estilhaçado (Grau 2):** estouro na morte (aviso 0,8 s, raio 1,5 tiles); escala acima do Quebrado *(números finais de vida/dano/XP a fechar com o Campo de Cinzas)*.
  - **Cindido (Grau 3):** ápice da contaminação no núcleo da cicatriz / Campo de Cinzas; mantém estouro na morte *(multiplicadores a calibrar junto com o Campo de Cinzas)*.
- Atração pela Carga (só contra jogador sem Graça): `aggro = aggro_base + Carga / 25` tiles, até +4.
- Moral da matilha: recua para o `home` quando `vivos / iniciais < 0,5` **e** o alfa está morto, ou quando um membro sozinho fica com menos de 25% de vida.
- Fome do predador: caça a cada `rand(120, 240)` s; se não acha presa em 30 s, volta ao normal.
- Preparação do golpe (s) (**fonte única**; revisão C1): lobo 0,45; demais enxames **0,40** *(era 0,35; balanceamento 2026-12-03: com 100 ms de latência de ida, mesmo com a compensação de `habilidades-e-efeitos.md` §3.1 regra 5, 0,35 s deixava o Rolamento a tempo em só ~31–45% das vezes; 0,40 sobe para ~62–81%, e o lobo, 0,45, fica em ~86–97%)*; padrão 0,5; bruto 0,8–1,0; estouro 0,8; arpão 1,0.
- Acerto no fim da preparação: `dist(alvo) ≤ attack_range × 1,15`.
- **Gradiente da guerra (V2).** `c` = cicatriz do tile de nascimento (0–1). Peso de presa `× (1 − 0,6·c)`; peso de necrófago `× (1 + c)`; Quebrado só se `c ≥ 0,55`; resto da guerra só se `c ≥ 0,75`. Exceção: o alvo de passo da zona 3 (lobo quebrado da história) ignora o limiar. Exemplo: coelho num tile com c = 0,5 nasce com peso ×0,7; corvo ×1,5.
- **Percepção dos autômatos (V6).** `p_graca = aggro_base + 3·[núcleo quente]`, núcleo quente = habilidade de Graça usada há ≤ 5 s; `p_sem = aggro_base × 0,7` (sem termo de Carga). Exemplo, sentinela (`aggro_base` 7): com Graça 7 tiles, ou 10 com núcleo quente; sem Graça 4,9 tiles. Teto de travamento: 2 autômatos de controle por alvo.
- **Ordem de cálculo autômato × Graça (rodada 2; única descrição, os outros GDDs citam esta).** Cada modificador atua em **uma** etapa e nenhum multiplica outro: (1) **Percepção** — `p_graca` acima; o núcleo quente só soma +3 tiles aqui; Velada não mexe na percepção. (2) **Escolha de alvo** — `W_alvo = W_base · (1 + v · b_G)` (`itens.md` §4.7; `v` = 1, 0,5 com Velada, 0 sem Graça); o núcleo quente **não** entra em `W_alvo` (já pesou na etapa 1). (3) **Aviso** — runas acendem 0,8 s antes do ataque. (4) **Dano** — fórmula de `habilidades-e-efeitos.md` F1 → × 0,85 da Runa hesitante (`classes.md` F8, só com Graça, só autômatos) → mínimo 1. Flanco (`classes.md`) é bônus de dano **do** jogador, fora desta cadeia. Ex.: Mago com Velada, núcleo quente, sentinela: percebido a 10 tiles; `W_alvo` ×1,5 com `b_G` = 1,0; golpe de 40 → 34.
- **Clima (V12)**, multiplicadores sobre o mob, aplicados depois dos de dia e noite: alarme garoa ×0,75, chuva ×0,5; percepção na neblina ×0,75 para todos (habilidades F6, dono); medo das presas no vento ×1,2; percepção de Quebrados, Estilhaçados e Cindidos na cinza ×1,2; preparo de autômato garoa +0,1 s, chuva +0,2 s. Exemplo: Lobo Quebrado de noite na cinza, contra jogador sem Graça com Carga 100: `(aggro_base + 4) × 1,3 × 1,2`.
- **Rendição (V5).** Janela de escolha 20 s (omissão = poupar); executar = segurar 0,8 s na caixa; reputação e espólio: ver `npcs.md` §4 e `itens.md` §3.13 (não repetidos aqui); volta como contato: 25%; acampamento para de se render após 3 execuções.
- **Quebrado (V4; antigo Marcado).** Pausa entre golpes 0,6 s; abaixo de 25% de vida, prostrado por até 10 s.

## 5. Edge Cases

- **Presa morta por predador:** não conta para a pressão de caça (`spawn_director.gd:203`) nem dá XP ou drop a ninguém. A carcaça fica 20 s e atrai necrófagos.
- **Jogador ataca lobo comendo:** larga a comida e a matilha entra em combate. Se o jogador fugir, a matilha volta à carcaça.
- **Pet x fauna:** o pet não dispara alarme sozinho; dispara se atacar.
- **Alfa sai da coleira:** a matilha volta junto (coleira do alfa vale para o bando).
- **Latência e preparação:** o servidor decide no fim da preparação; o cliente mostra o início pelo `attack_seq` mais um campo `windup_until` replicado.
- **Bicho dormindo atacado:** acorda já fugindo ou revidando; o bônus de +50% vale só no primeiro golpe.
- **Chunk dorme com caça em curso:** o predador perde a fome e a presa volta ao `home` (sem simular fora da vista).
- **Domar a presa de um lobo em caçada:** permitido; a matilha desiste se a presa sumir.
- **Grupo misto (com e sem Graça) e Quebrado/Estilhaçado/Cindido:** a atração usa a maior Carga do grupo em alcance.
- **Rendição de povo (V5):** o humanoide rendido não é alvo (sai de "targets") e fica imune; só "Executar" o mata. Nada de golpe extra nem drop duplicado. **Escolha simultânea (fechado em 2026-12-03; este GDD é o dono, missões e itens citam):** a caixa aparece para todo jogador que causou dano ao rendido; **vale a primeira confirmação que o servidor processa** (Poupar no toque, Executar ao fim dos 0,8 s); as caixas dos outros fecham com "Já decidido". Sem confirmação em 20 s, ou se todos caírem ou desconectarem, conta como poupar. Pet e efeitos de área não executam.
- **Rendido no meio da luta do acampamento:** os companheiros dele continuam lutando; a escolha fica aberta pelos 20 s mesmo em combate.
- **Autômato sem alvo com Graça e jogador sem Graça parado fora de `p_sem`:** o autômato não o vê, mesmo com Carga 100.
- **Jogador com Graça que também carrega circuito (Carga):** conta como "com Graça" para os autômatos e como "com Carga" para os contaminados do Estilhaço (as duas regras valem; nenhuma soma com a outra).
- **Três autômatos de controle e um só alvo com Graça:** dois miram nele, o terceiro vai para o próximo da prioridade; sem outro alvo, ele espera (patrulha) em vez de mirar o mesmo.
- **Troca de clima durante uma caçada ou preparo:** o preparo já iniciado mantém a duração em que começou; o novo multiplicador vale a partir do próximo ciclo.
- **Bicho abrigado da chuva atacado:** acorda como o dormindo, mas **sem** o +50% de golpe furtivo (abrigado não é dormindo).
- **Quebrado prostrado (abaixo de 25%):** não é domável nem rende; um golpe o tira do estado. Não conta como "rendido".

## 6. Dependencies

- Código: `src/shared/fauna.gd`, `src/entities/animal.gd`, `src/entities/wolf.gd` (fundir), `src/shared/spawn_tables.gd` (zonas 5 e 6, níveis, Quebrados), `src/world/spawn_director.gd` (bando com `home` comum e alfa), `src/shared/items.gd` (DROPS e itens novos), `src/entities/player.gd:820` (poção), `src/shared/pets.gd` (dietas novas), `src/shared/gathering.gd` (nós novos), `Atmosphere.day_phase`, `StatusEffects` (veneno = LENTO no MVP).
- Sistemas: D5 (Rolamento), D7, D17/D25 (doma de bicho dormindo), D22 (musgo-de-veio), D24 (Carga, cristais), D26 (missões e facções).
- Mapa: objetos novos de coleta, colmeias, cercas de espinho, carroças e caixas (props de `regiao-inicial.md` §0.3).
- Arte (outra frente): sprites para fauna Síntese 5 (72 ppu), escada do Estilhaço (`Quebrado → Estilhaçado → Cindido` para lobo, javali e corvo — conceitos aprovados em `docs/arte/fauna/sintese5/`) e autômatos.
- `cenario-e-mapa.md` §3.2/§4.2 (cicatriz, para o gradiente V2) e §3.7/§4.4 (estado do clima, V12). O efeito do clima **no jogador** é dele e de `habilidades-e-efeitos.md`; este GDD só cobre mobs.
- `missoes.md` (ganho de reputação e conteúdo do rendido que volta como contato) e `npcs.md` (faixas de reputação, testemunhas) para V5. `ux` para o prompt Poupar/Executar.
- `som.md` e `personagens-e-animacao.md`: aviso de mira das runas (0,8 s, valor deste GDD §7), faíscas na chuva, pausa e morte silenciosa do Quebrado.
- Para avisar o **game-designer**: atração pela Carga, rendição com escolha, prioridade de alvo por Graça e clima no comportamento são regras com efeito mecânico.
- `classes.md` §3.2b: Graça diante dos autômatos (V6) e Flanco; este GDD é dono do alvo e expõe o alvo atual do autômato.
- `economia.md`: `k_ouro_abate` e orçamento de caixas e baús (3.7); este GDD fornece a mistura de spawn por zona, `GOLD_DROP` por criatura, rendição (§3.8), caixas e baús (§3.6).
- `historia-e-progressao.md` §3.5: investida de aviso do rito (rota B) e rendição dos povos com escolha.
- `itens.md`: catálogo de materiais (§3.8) consumido pelos drops, `b_G` da Velada (§4.7) e espólio do rendido (§3.13); chances de drop e flora são deste GDD.
- `oficios-e-producao.md`: flora, qualidades, secundários e drops (§3.10–3.11) usados na alquimia e na produção.
- `pets.md`: o pet conta como **sem Graça** para a escolha de alvo dos autômatos; Quebrados/Estilhaçados/Cindidos não são domáveis; percepção por clima vale para o pet.

## 7. Tuning Knobs

| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| coeficientes de vida, dano e XP por nível | 0,12 / 0,08 / 0,08 (XP era 0,15) | 0,05–0,20 | curva de dificuldade dentro da faixa; XP acima de ~0,12 encurta a faixa 10–15 |
| `k_vida` / `k_dano` (quem revida ou ataca) | 1,5 / 1,5 | 1,2–1,8 / 1,2–1,8 | tensão da luta; `k_dano` 2,0 já cria um penhasco no Pinheiral para quem tem Graça (≈ 3,6 mortes na faixa 10–15 simulada) |
| `k_xp_abate` (multiplicador global de XP de abate) | 0,075 (era 0,10) | 0,06–0,09 | tempo até o 15 (V19: 10 h); depende do ritmo de abates/h, que só o playtest mede: no simulador, ritmo ×0,6 dá ≈ 8,7 h e ×1,5 dá ≈ 12,4 h; recalibrar com a telemetria de `economia.md` §8.9 |
| chance de Quebrado (zona 4) | 12% | 5–20% | raridade e farm de cristal |
| `CARGA_DIV` e teto | 25, +4 | 15–40, +2 a +6 | risco de andar carregado |
| `windup` padrão | 0,5 s | 0,3–0,8 | legibilidade do combate |
| tolerância de alcance | 1,15 | 1,0–1,3 | quanto o recuo salva |
| raio de alarme | 6 | 4–10 | caça furtiva e fuga em cadeia |
| fome do predador | 120–240 s | 60–600 | frequência de caçadas visíveis |
| moral da matilha | 0,5 e 25% | 0,3–0,7 | duração da luta contra a matilha |
| raio de medo dormindo; golpe furtivo | 40%; +50% | 25–70%; +25 a +100% | recompensa por caçar à noite |
| poção do lobo (até a alquimia) | 10% | 0–20% | economia inicial de poções |
| autômato: bônus de núcleo quente; janela | +3 tiles; 5 s | +1 a +5; 3–10 s | pressão sobre quem usa Graça |
| autômato: percepção do sem Graça | ×0,7 | ×0,5–1,0 | furtividade do sem Graça contra máquinas |
| teto de travamento (controle por alvo) | 2 | 1–3 | risco de prisão em cadeia |
| aviso de mira das runas (dono deste valor; som e animação citam) | 0,8 s | 0,5–1,0 | leitura de quem tem Graça |
| rendição: janela; volta como contato; execuções até parar de render (reputação: `npcs.md` §4) | 20 s; 25%; 3 | 10–30 s; 0–50%; 1–5 | peso moral da escolha |
| clima: alarme (garoa; chuva); preparo de autômato na chuva | ×0,75; ×0,5; +0,2 s | ×0,4–1,0; ×0,4–1,0; +0–0,4 s | quanto o clima muda a caça (a percepção na neblina é knob de habilidades F6) |
| gradiente: queda de presa; alta de necrófago | 0,6; 1,0 | 0–0,9; 0–2 | vazio a leste |
| Quebrado: pausa entre golpes; tempo prostrado | 0,6 s; 10 s | 0,3–1,0; 5–20 s | tristeza legível e janela de ataque |

## 8. Acceptance Criteria

1. Com `--hora=0.7`, um urso fica parado no `home` (dormindo) e só reage a golpe ou a quem chegar a menos de 40% do raio. Com `--hora=0.3`, ele vaga. Em qualquer hora, lobos vagam (não dormem).
2. Um lobo com fome a menos de 10 tiles de um veado o persegue sem nenhum jogador perto. O veado e os veados a até 6 tiles fogem.
3. Numa matilha de 4 que vê o jogador, os lobos chegam por ângulos diferentes (no mínimo 60° entre dois deles). Morto o alfa e com 2 de 4 vivos, os restantes voltam ao `home`.
4. O jogador que sai do alcance durante a preparação não leva dano (teste unitário do acerto no fim da preparação).
5. Lobos jovens na zona 2 nascem só em âncoras de borda com a zona 3, com nível 2–3, em grupos de 1–2, no máximo 2 vivos por âncora, e nunca Quebrados (V21). Lobos na zona 3 nascem com nível entre 5 e 10 e na zona 4 entre 10 e 12; vida e XP seguem §4 (teste unitário com RNG semeado). A preparação do lobo dura 0,45 s.
6. As zonas 5 e 6 têm âncoras e mobs (Campos: coelho, pássaro, raposa, cobra no Remanso; Colinas: javali, corvo, urso).
7. Matar 100 coelhos não solta nenhuma poção.
8. Um Lobo Quebrado percebe um jogador sem Graça com Carga 100 a `aggro_base + 4` tiles e um jogador com Graça só a `aggro_base`.
9. Nenhuma espécie de povo (bruxa, goblin, orc) aparece em `SpawnTables.SPECIES_CAT`.
10. A flor-da-lua só pode ser coletada à noite; a bolota cai do carvalho e alimenta um javali domado.
11. **(V6)** Com um jogador com Graça a 6 tiles e um sem Graça a 3 tiles de uma sentinela (`aggro_base` 7), ela mira o com Graça; as runas acendem para ele 0,8 s antes do arpão. Um sem Graça sozinho a 6 tiles com Carga 100 não a acorda; a 4 tiles, acorda. Com 3 sentinelas e um só alvo, no máximo 2 miram nele (teste unitário da função de alvo).
12. **(V5)** Um goblin hostil a 0 de vida fica ajoelhado, não recebe dano de golpe comum, e some de "targets". Sem input por 20 s, foge (poupado: reputação e tributo de poupar, valores em `npcs.md` §4 e `itens.md` §3.13); com "Executar" (segurar 0,8 s na caixa), morre, solta o drop do corpo + 1 objeto pessoal e a reputação cai (valor em `npcs.md` §4). Um golpe pesado no rendido não o mata. Após 3 execuções no mesmo acampamento, o 4º membro luta até a morte.
13. **(V12)** Com `--clima=chuva --hora=0.3`, veados ficam parados no `home`, pássaros não voam e um coelho atacado faz fugir só as presas a até 3 tiles. Com `--clima=neblina`, um veado, um lobo e um autômato percebem o jogador a 75% do raio normal. Nenhum estado encurta um preparo (teste unitário: preparo com clima ≥ preparo sem clima).
14. **(V2)** Com RNG semeado, 1.000 nascimentos de presa num tile com cicatriz 0,5 dão ~70% (±5%) dos de um tile com cicatriz 0; nenhum Quebrado nasce em tile com cicatriz < 0,55 (exceto o alvo de passo) e nenhum autômato em tile com cicatriz < 0,75.
15. **(V4)** Um Quebrado para 0,6 s entre dois golpes; com menos de 25% de vida fica prostrado e, sem novo golpe, volta a lutar em 10 s.

## Perguntas abertas

- **P1. Tom e escada evolutiva da contaminação.** **Decidido (Leonardo, 2026-12-03 / 2026-12-05):** estranhos e tristes, doentes sem ódio (§3.4), evoluindo em 3 graus progressivos (**Quebrado → Estilhaçado → Cindido**, substituindo *Marcado*) com decomposição estritamente seca/mumificada/esquelética (zero sangue/gore) em **Lobo, Javali e Corvo**.
- **P2. A quem os autômatos atacam.** **Decidido (Leonardo, 2026-12-03):** primeiro quem tem Graça; justificativa no mundo e regra de alvo em §3.6. O nome do inimigo do front fica com o narrative-director.
- **P3. Derrota de humanoides dos povos.** **Decidido (Leonardo, 2026-12-03):** rendição, e o jogador escolhe poupar ou executar, com reputação (§3.8).
- **P4. O selo de passe pode ser achado?** **Decidido (Leonardo, 2026-12-03; V26):** não. O selo de passe é só lore, descoberto em documentos; nenhum item, Relíquia ou missão muda a regra de alvo dos autômatos (§3.6).
- **P5. Executar diante de testemunha da vila.** **Decidido (Leonardo, 2026-12-03; V23):** a vila só reage se houver NPC da vila a até 15 tiles (como §3.8); sem testemunha, só a reputação com o povo muda. O som da execução (aguda e alta, depois silêncio sepulcral) está em `som.md` §3.5.
- **Marta (revisão C20).** **Decidido (Leonardo, 2026-12-03; V21, corrigido às 14:54Z):** **pôr lobos na Orla**; a missão da Marta (D26: 3 lobos, nível 2) fica como está, **sem emenda de D26**. A zona 2 ganha o **lobo jovem** na `SpawnTable` (§3.5: nível 2–3, 1–2 por grupo, só nas bordas com a Floresta, peso 5%, nunca Quebrado). Não há mais exceção de missão nem lobo solitário nascido para o passo. Em ecologia, são lobos novos expulsos das matilhas da Floresta, que descem até onde há galinha e coelho. **Ponto a vigiar:** o lobo jovem herda as chances de cristal 15% e circuito 4% do lobo (D24 sem mudança); se o circuito no nível 2–3 pesar demais no playtest, cortá-lo no lobo jovem seria emenda de D24.
- **Cura da Queima (revisão C9).** **Decidido (Leonardo, 2026-12-03; V8):** D22 continua valendo sem mudança. O ajuste do musgo-de-veio (§3.10, "tira 3 de Exposição" contra a regra de classes/itens; recomendação: virar ingrediente do unguento de resina) não foi coberto por V8. **Fechado (economy-designer, rodada 3, 2026-12-03):** o musgo-de-veio vira ingrediente do Unguento de resina (substitui a resina; −30% de Exposição ganha por 10 min) e não trata Exposição. Motivo: D22 deixa a Ilsa como único tratamento, que é também sumidouro de ouro (`economia.md` §4.4); um item que tirasse Exposição furaria os dois.
