# Roteiro da região inicial: Pedravale e a floresta

- **Status:** aprovado em 2026-12-03; blockout no jogo desde 2026-12-03 (ADR 0003, etapa 5).
  Reambientado no universo Magicless em 2026-12-03 (seção 0, *provisória*: nomes e marcos
  aguardam o Leonardo). Onde a seção 0 e as seções 1 a 8 divergem, vale a seção 0.
- **Base:** mapa atual em `src/shared/world_layout.gd` (main, 126177b), fauna em `src/shared/fauna.gd`,
  sistemas em `docs/design/sistemas-de-personagem.md`

## 0. Reambientação Magicless *(provisória, 2026-12-03)*

Fonte: `design/game-brief.md` e o roteiro Magicless v2.3 (§1.1 Império, §1.2 Graça e Queima,
§1.5 Grande Guerra, §1.7 bruxas da floresta). Pedido do Leonardo: "a vila e a floresta são
próximas do principal campo de batalha".

### 0.1 Onde fica

- **Pedravale** é uma vila da **periferia do Império**, na última estrada antes do antigo front.
  Quase todos ali nasceram sem Graça. Na Grande Guerra a vila abastecia o front e mandou os
  próprios filhos para as trincheiras; agora, na paz armada, recebe soldados dispensados,
  feridos e quem fugiu da fronteira. A ergonomia do Império chega até aqui pela metade: o
  poço e o portão ainda têm runas que pedem Graça, e o povo se vira com manivela e corda.
- **O Campo de Cinzas** *(nome provisório)*: o principal campo de batalha da Grande Guerra,
  logo depois da borda leste da região. Não é jogável agora; é visto do Mirante e das bordas
  do Pinheiral (fumaça baixa, céu mais escuro, estacas no horizonte).
- **A floresta** entre a vila e o front é a **floresta das bruxas** (o "povo das raízes").
  Quanto mais a leste, mais perto do front e mais marcada pela guerra e pelas compensações.

### 0.2 Zonas renomeadas e faixas de nível (até a evolução no 15)

| Antes | Agora *(provisório)* | Nível | O que muda |
| --- | --- | --- | --- |
| Vila de Pedravale | Vila de Pedravale | segura | Vila de periferia; Curandeira Ilsa trata a Exposição (D22); cemitério dos que voltaram do front junto ao Portão Leste |
| Orla da Mata | **Orla das Raízes** | 1–4 | Carroças de suprimento abandonadas, estacas velhas, primeiros sinais das bruxas (amuletos de galho nas árvores) |
| Mata dos Lobos | **Floresta das Bruxas** | 4–10 | Lobos e ninhos; **Clareira da Lua** (círculo das bruxas, neutras); acampamento dos lenhadores vira **posto de suprimento abandonado** |
| Pinheiral Velho | **Pinheiral das Cinzas** | 10–15 | Pinheiros queimados, trincheiras rasas, crateras; bichos deformados pela compensação; Pedra do Uivo fica aqui |
| Campos e Rio Claro | Campos e Rio Claro | 1–5 | Campos que alimentavam o front; o moinho moía para o exército |
| Colinas do Norte | Colinas do Norte | 3–12 | O Mirante vira **posto de vigia imperial** desativado, de onde se vê o Campo de Cinzas |

### 0.3 Marcas da guerra (pedido para o mapa e para a arte)

- Carroças quebradas, estacas, cercas de espinho caídas, estandartes rasgados do Império.
- Trincheiras rasas e crateras no Pinheiral das Cinzas; árvores secas e chão escurecido.
- Cemitério simples perto do Portão Leste, com marcos de madeira sem nome (crianças de
  trincheira).
- Luz mais fria e fumaça baixa no horizonte leste.
- Nada disso muda colisão de jogo agora; entra como props quando a arte tiver as peças.

### 0.4 Fio da história: o Cinzento

Substitui "os uivos" (seção 5) mantendo os mesmos marcos:

1. Na vila, a Curandeira Ilsa e o Ferreiro Bruno falam dos feridos que ainda chegam do front e
   dos lobos que ficaram ousados.
2. Na Orla das Raízes, amuletos de galho nas árvores: as bruxas marcaram onde a floresta adoece.
3. Na Clareira da Lua, uma bruxa conta que algo veio do Campo de Cinzas e entrou num lobo: o
   **Cinzento**, deformado pela compensação, que comanda as matilhas.
4. No Pinheiral das Cinzas, os lobos andam em matilha entre crateras e evitam o urso.
5. Na Pedra do Uivo, o Cinzento (chefe opcional, pensado para grupo). Vencê-lo acalma a mata e
   rende um troféu para o Mestre de Classes, que fecha o arco com a evolução no nível 15.

### 0.5 Bruxas e falas

- As bruxas da floresta são **neutras** nesta região (falam, dão missões depois); a facção
  hostil (Filhas do Espinho, provisório) fica para quando houver missões e inimigos humanos.
- Personagens do roteiro (Lucien, Helvra, Wenna, a cria) só aparecem como menções e eventos.
- Texto do jogo: nobres e o Mestre dizem "Graça"; o povo da periferia e as bruxas podem dizer
  "Corrente". Sem termos modernos (roteiro §1).

### 0.6 O que já entrou no jogo (PR desta etapa)

- Nomes das zonas (`MapPalette.ZONE_NAMES`) e falas dos aldeões, do guarda e do Mestre.
- O resto (props de guerra, Clareira da Lua, Cinzento, missões) depende de arte, de missões
  (passo 4 do brief) ou de edição do mapa, e fica registrado aqui.

## 1. Ponto de partida (o que existe hoje)

| Item | Hoje |
| --- | --- |
| Tamanho | 40 × 18 tiles (1 tile = 1 unidade). Vila em x 0–23, mata em x 23–39 |
| Travessia | Jogador anda ~4 tiles/s: o mapa inteiro se cruza em ~10 s |
| Vila | Praça com poço e Mestre de Classes, 6 casas, vila de cima num platô (escada ao norte), lago ao sul |
| Mata | Trilha a leste com escada para o platô, 9 ninhos de lobo e 16 animais (esquilo a urso) num só bloco |
| NPCs | Bruno (ferreiro), Marta (camponesa), Otávio (mercador), Lia (criança), guarda |
| Progressão | XP até o 10 = 4.500 (100×nível). Lobo dá 40 XP: ~110 lobos sem missões |

Problemas: tudo cabe em uma tela e meia, não há faixas de dificuldade (o urso fica a 15 tiles do
spawn), e os sistemas aprovados (ofícios, pesca, treinadores, missões, pets) não têm lugar no mapa.

## 2. Escala (decidida em 2026-12-03)

- Região inicial de **600 × 480 tiles** (15× em X, ~27× em Z; ~400× a área atual de 40 × 18).
- A 4 tiles/s: cruzar de leste a oeste leva ~2,5 min; do spawn à Pedra do Uivo, ~2 min.
- Divisão aproximada (X = oeste→leste, Z = norte→sul):

| Zona | Área aprox. | Faixa |
| --- | --- | --- |
| Vila de Pedravale (muralha/paliçada) | 140 × 120 | x 20–160, z 160–280 |
| Campos, moinho e Rio Claro (sul, rio cruza o mapa) | 600 × 120 | z 360–480 |
| Orla da Mata (níveis 1–3) | 160 × 360 | x 160–320 |
| Mata dos Lobos (3–7) | 150 × 360 | x 320–470 |
| Pinheiral Velho (7–10) | 130 × 360 | x 470–600 |
| Colinas do norte (pedreira, mina rasa, mirante) | 600 × 100 | z 0–100 |

- Com essa área, cada faixa precisa de **subzonas e marcos a cada ~40–60 tiles** (10–15 s de
  caminhada) para não haver espaço vazio. Proposta: 3 a 4 marcos por faixa (seção 4).
- Implicações técnicas (decidir em ADR, fora deste roteiro):
  - O mapa em strings ASCII deixa de ser viável (288 mil tiles): precisa de chunks
    (ex.: 32 × 32) em arquivo, carregados sob demanda no cliente.
  - O servidor passa a replicar só o que está perto de cada jogador (área de interesse).
  - Altura, colisão e spawns de fauna passam a ser por chunk.
  - Viagem rápida ou montaria podem ser necessárias mais adiante.

## 3. Esboço macro (600 × 480)

A floresta é feita de **faixas em sequência** de oeste para leste,
cada uma atravessada por **três trilhas** que saem do Portão Leste (norte, central e do rio). A
dificuldade cresce para leste; a trilha escolhida muda o caminho e os marcos, não o nível.

```
x:  0        160          320          470        600
z:0 +--------------------------------------------------+
    |  Colinas do Norte: pedreira, mina rasa, mirante  |
100 |--------+------------+------------+---------------|
    |        | Orla 1–3   | Mata dos   | Pinheiral     |
    | Vila   |  trilha N ---- Lobos -------- Velho     |
    | de     |            |  3–7       |  7–10         |
160 | Pedra- |  trilha C ---- (acamp.) ----- Toca  ->  |
    | vale  [P]----------- |            |  Pedra do Uivo|
280 |        |  trilha R ---- riacho -------            |
360 |--------+------------+------------+---------------|
    | Campos, moinho, galinheiro      ponte    cais    |
480 | ~~~~~~~~~~~~~~~~~~~ Rio Claro ~~~~~~~~~~~~~~~~~~~ |
    +--------------------------------------------------+
    [P] = Portão Leste
```

## 4. Zonas e marcos

### Vila de Pedravale (zona segura, ~140 × 120)

| Zona | Marcos | NPCs e funções |
| --- | --- | --- |
| Praça do Poço | Poço, ponto de nascimento, quadro de avisos | Mestre de Classes (evolução no 10, refazer pontos), quadro de missões |
| Rua do Ofício | Forja com bigorna, estufa de ervas, serraria | Bruno: forja, conserto (D16), treinador de forja. Nova: herbolária/alquimista, treinadora de alquimia. Novo: carpinteiro, treinador de construção |
| Mercado | Bancas, loja do Otávio (a fala dele vira verdade) | Otávio: poções e ferramentas básicas. Novo: barbeiro/espelho (troca de sexo e aparência, D2/D18) |
| Vila de Cima (platô) | Capela, torre baixa, salão do Mestre | Treinadores das classes evoluídas (livros de skill especial, D5/D14) |
| Portão Leste | Paliçada, guarita, sino de alerta | Guarda: aviso das faixas de perigo, missão de patrulha |

### Campos e Rio Claro (sul, 600 × 120, níveis 1–4)

| Marco | Conteúdo |
| --- | --- |
| Campos da Marta, moinho e galinheiro | Missões de entrega e de lobos no galinheiro; coleta de trigo e ervas comuns |
| Ponte de Pedra | Ligação entre a vila e a margem leste; pesca fácil |
| Cais do Pescador | Pescador (novo), treinador de pesca (D11); barcos parados |
| Remanso dos Juncos (leste) | Pesca melhor, cobras; fim do rio dentro da região |

### Colinas do Norte (600 × 100, níveis 2–8)

| Marco | Conteúdo |
| --- | --- |
| Pedreira abandonada | Coleta de pedra (construção); javalis |
| Mina rasa | Minério de ferro e cobre para a forja; túnel curto, sem chefe |
| Mirante | Vista da região inteira; ponto de descanso e, no futuro, viagem rápida |

### Floresta (três faixas, cada uma com 3–4 marcos)

| Faixa | Nível | Fauna | Marcos |
| --- | --- | --- | --- |
| Orla da Mata (x 160–320) | 1–3 | coelho, esquilo, pássaro, veado | Clareira do Toco Grande (encontro de jogadores); Bosque das Frutíferas (coleta); cerca caída da antiga fazenda; primeiros pegadas grandes no chão (início da história) |
| Mata dos Lobos (x 320–470) | 3–7 | lobos (ninhos), cobra, javali | Acampamento dos Lenhadores (bancada, fogueira, missões); riacho com pesca; ninhos de lobo; carroça destruída com marcas de garras |
| Pinheiral Velho (x 470–600) | 7–10 | urso, javali, lobos em matilha | Toca do Urso; colmeias (mel); pinheiros gigantes (madeira nobre); Pedra do Uivo (lobo alfa, chefe opcional) |

## 5. Fio da história: os uivos

Leve e opcional, contado por falas e missões, sem cutscenes:

1. Na vila, Bruno comenta que ouviu uivos; Marta perdeu galinhas.
2. Na Orla, o jogador acha pegadas grandes demais para um lobo comum.
3. No Acampamento dos Lenhadores, os lenhadores contam que a matilha ficou ousada desde que "um
   cinzento" apareceu; a carroça destruída confirma.
4. No Pinheiral, os lobos andam em matilha e evitam o urso: algo os comanda.
5. Na Pedra do Uivo, o lobo alfa (chefe opcional, pensado para grupo). Vencê-lo acalma a mata (os
   lobos voltam ao normal) e rende um troféu para mostrar ao Mestre de Classes, que fecha o arco
   junto com a evolução no nível 10.

## 6. Fluxo do jogador (nível 1 a 10)

1. **Nível 1–2, vila:** nasce na praça; o Mestre manda conhecer a vila. Missões curtas de entrega
   (Marta → Bruno, Lia e o pega-pega), primeira ferramenta e primeira poção.
2. **Nível 2–3, orla e campos:** o guarda libera o portão; caçar e coletar na orla; pesca no cais
   ensinada pelo pescador. Primeira receita de alquimia com ervas.
3. **Nível 3–6, Mata dos Lobos e colinas:** missões do galinheiro e dos lenhadores; minério na
   mina; primeiro drop no chão e primeiro conserto na forja. Possível primeira doma (D17).
4. **Nível 6–9, Pinheiral Velho:** urso e matilhas; missão dos uivos avança.
5. **Nível 9–10, Pedra do Uivo:** lobo alfa opcional em grupo; volta ao Mestre para evoluir.

Meta de ritmo (a balancear): missões entregam ~50% da XP até o 10; caça e ofícios o resto.

## 7. Decisões

1. Escala: 600 × 480 tiles (2026-12-03).
2. Mapa em chunks e área de interesse no servidor: aceito, ADR à parte (2026-12-03).
3. Marcos a cada ~40–60 tiles em cada faixa: aceito (2026-12-03).
4. Floresta em faixas em sequência, cada uma com três trilhas (norte, central, rio) (2026-12-03).
5. Fio leve da história: os uivos e o lobo alfa (2026-12-03).

## 8. Próximos passos

1. ADR do mapa em chunks e da área de interesse no servidor.
2. Ferramenta ou formato de edição do mapa grande.
3. Bloquear a vila e a Orla primeiro; Mata dos Lobos, Pinheiral, rio e colinas em seguida.
4. Missões e NPCs novos (herbolária, carpinteiro, pescador, barbeiro, lenhadores).
