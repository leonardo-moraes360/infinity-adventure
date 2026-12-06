# Roteiro da região inicial: Pedravale e a floresta

- **Status:** aprovado em 2026-12-03; blockout no jogo desde 2026-12-03 (ADR 0003, etapa 5).
  Reambientado no universo Magicless em 2026-12-03 (seção 0, *provisória*: nomes e marcos
  aguardam o Leonardo). **Revisado em 2026-12-06** (PR #205): escala compactada para
  **320 × 240 tiles**, vila coesa (`66 × 62`), estradas em circuito, fauna em Campos/Colinas,
  sinalização de quests (`!`/`?`, rastreador e Diário) e Mapa da Região (`M`). Onde a seção 0
  e as seções 1 a 8 divergem, vale a seção 0.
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

## 2. Escala (revisada em 2026-12-06; antes 600 × 480)

- Região inicial compacta de **320 × 240 tiles** (76,8 mil tiles; ~27% da área do blockout
  anterior de 600 × 480, ainda ~106× a área original de 40 × 18).
- A 4 tiles/s: cruzar de leste a oeste leva ~75 s; da praça (`44, 114`) ao Portão Leste
  (`82, 112`), ~9 s; à Clareira da Lua (`202, 112`), ~39 s; à Pedra do Uivo (`282, 116`), ~59 s.
- Divisão aproximada (X = oeste→leste, Z = norte→sul):

| Zona | Área aprox. | Faixa |
| --- | --- | --- |
| Vila de Pedravale (cerca viva, 3 portões) | 66 × 62 | x 18–84, z 82–144 (CORE em 32, 105) |
| Campos, Galinheiro e Rio Claro (sul e oeste da vila) | 320 × 64 + oeste | z 176–240 e x 0–84 (fora da vila) |
| Orla das Raízes (níveis 1–4) | 72 × 128 | x 84–156, z 48–176 |
| Floresta das Bruxas (níveis 4–10) | 78 × 128 | x 156–234, z 48–176 |
| Pinheiral das Cinzas (níveis 10–15) | 86 × 128 | x 234–320, z 48–176 |
| Colinas do Norte (pedreira, mirante, mina rasa) | 320 × 48 | z 0–48 |

- Com essa área, cada marco fica a ~25–40 tiles (6–10 s de caminhada) e **todas as zonas fora
  da vila** (inclusive Campos e Colinas) têm fauna própria em `SpawnTables`.
- Implicações técnicas (ADR 0003):
  - Mapa compilado em camadas PNG (`320 × 240`) e carregado em chunks de `32 × 32` (`10 × 8`).
  - O servidor replica só a área de interesse em volta de cada jogador.
  - Mapa da Região acessível pela tecla `M` (`WorldMapWindow`) exibindo zonas, marcos, aldeões
    com `!`/`?` e objetivos de missão.

## 3. Esboço macro (320 × 240)

A floresta segue em **três faixas de dificuldade** de oeste para leste, mas todas as zonas
são ligadas por **estradas em circuito** (sem becos sem saída), com trilhas transversais N–S
e pontes de pedra sobre o Rio Claro (`x = 62` e `x = 208`) e sobre o riacho (`x ≈ 224`):

```
x:  0       84          156          234        320
z:0 +---------------------------------------------+
    | Colinas do Norte: Pedreira — Mirante — Mina |
 48 |-------+-----------+------------+------------|
    |       | Orla 1–4  | Floresta   | Pinheiral  |
    | Vila  |  Bosque ------ (trilha N) --- Toca  |
 82 | de    |     |     |       |         |       |
    | Pedra-|   Toco -- Posto - Clareira - Pedra  |
144 | vale [P]----|-----|-------|---------|-------|
    | Campos|     |     |  (trilha S) ----+       |
176 |-------+-----+-----+-------+-----------------|
    | Campos/Galinheiro    ponte     Cais         |
240 | ~~~~~~~~~~~~~~ Rio Claro (2 pontes) ~~~~~~~ |
    +---------------------------------------------+
    [P] = Portão Leste (também há Portão Norte e Portão Sul)
```

## 4. Zonas e marcos

### Vila de Pedravale (zona segura, 66 × 62)

| Zona | Marcos | NPCs e funções |
| --- | --- | --- |
| Praça do Poço (`CORE`) | Poço, nascimento (`44, 114`), quadro de avisos (`47, 111`) | Mestre de Classes, Mercador Otávio, Barbeira Rosa, Lia, Passante |
| Rua do Ofício (nordeste) | Forja (`60, 101`), Oficina (`65, 101`), Estufa (`70, 101`), Serraria (`64, 104`) | Bruno (forja e conserto), Joana (alquimia), Abel (construção) |
| Bairro Oeste / Enfermaria | Enfermaria (`28, 112`) | Curandeira Ilsa (Exposição) |
| Bairro do Mercado (sul-leste) | Casas em anel pavimentado | Viúva do moleiro, Pescador Tomé (lagoa/rio) |
| Portão Leste (`80, 112`) | Paliçada, guarita, sino, cemitério | Guarda (patrulha e arco principal), Coveiro |

### Campos e Rio Claro (sul e oeste da vila, níveis 1–5)

| Marco | Conteúdo |
| --- | --- |
| Campos da Marta, galinheiro (`50, 150`) e curral (`34, 154`) | Logo ao sul do Portão Sul; trigo, missão de história `galinheiro_marta` e secundária `curral_javali` |
| Margem do Rio Claro e circuito sul (pontes em `x = 62` e `x = 208`) | Pesca, coelhos, pássaros, veados e cobras |
| Cais do Pescador (`208, 204`) | Ligação sul–norte com a Clareira da Lua e a Floresta das Bruxas |

### Colinas do Norte (320 × 48, níveis 3–12)

| Marco | Conteúdo |
| --- | --- |
| Pedreira abandonada (`50, 28`) | Acesso direto pelo Portão Norte; javalis e raposas |
| Mirante (`160, 26`) | Posto de vigia imperial desativado (`o_despacho`, `o_eco_do_campo`); desce para o Bosque das Frutíferas |
| Mina rasa (`258, 30`) | Liga a crista das Colinas à Toca do Urso e ao Pinheiral |

### Floresta (três faixas, conectadas por trilhas L–O e transversais N–S)

| Faixa | Nível | Fauna | Marcos |
| --- | --- | --- | --- |
| Orla das Raízes (`x 84–156`) | 1–4 | coelho, esquilo, pássaro, veado, raposa, lobo jovem | Toco Grande (`114, 114`); Bosque das Frutíferas (`126, 74`); sulcos da corrente do portão |
| Floresta das Bruxas (`x 156–234`) | 4–10 | lobos (matilhas), cobra, javali, veado, raposa, coruja | Posto de suprimento abandonado (`172, 122`); amuletos de galho; Clareira da Lua (`202, 112`, Bruxa à noite); riacho com pontes |
| Pinheiral das Cinzas (`x 234–320`) | 10–15 | urso, javali, lobos em matilha, corvo, restos da guerra | Toca do Urso (`268, 76`); trincheiras e crateras; Pedra do Uivo (`282, 116`, Cinzento e rito) |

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

1. Escala: 600 × 480 tiles (2026-12-03), **revisada para 320 × 240 tiles** com vila compacta `66 × 62` e estradas em circuito (2026-12-06, PR #205).
2. Mapa em chunks e área de interesse no servidor: aceito, ADR 0003 (2026-12-03).
3. Marcos conectados por circuitos com Mapa da Região (`M`) e fauna em todas as zonas fora da vila (2026-12-06).
4. Floresta em três faixas de dificuldade com trilhas transversais N–S (2026-12-06).
5. Fio leve da história: o Cinzento na Pedra do Uivo, com `galinheiro_marta` na linha de história e sinalização `!`/`?` + Diário de missões (2026-12-06).

## 8. Próximos passos

1. ADR do mapa em chunks e da área de interesse no servidor.
2. Ferramenta ou formato de edição do mapa grande.
3. Bloquear a vila e a Orla primeiro; Mata dos Lobos, Pinheiral, rio e colinas em seguida.
4. Missões e NPCs novos (herbolária, carpinteiro, pescador, barbeiro, lenhadores).
