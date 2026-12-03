---
title: Cenário e mapa — leitura, variação, marcas da guerra, relevo, dia/noite e clima
status: rascunho (brainstorm rodada 1)
date: 2026-12-03
owner: level-designer
base: docs/design/regiao-inicial.md (escala e layout macro NÃO reabertos)
---

# Cenário e mapa

## 0. Diagnóstico: o que está duro hoje

1. **A zona não muda nada no visual.** `WorldVisuals` nunca chama `WorldLayout.zone()`; chão,
   capim, flores, névoa e céu são os mesmos dos 600 × 480 tiles (`src/world/world_visuals.gd:16-22`,
   `:54-55`; `src/client/atmosphere.gd:42-48`, `:116`). Resultado: o Pinheiral das Cinzas é um
   pinhal verde-vivo e saudável (`captura_pinheiral.png`), idêntico ao clima da praça.
2. **Paleta saturada contra o guia.** A grama base é `74a84a` (`src/shared/map_palette.gd:10`),
   e o único freio é `adjustment_saturation = 0.82` global (`atmosphere.gd:68`). O guia pede
   saturação 0,05–0,30 com um só acento (`docs/arte/GUIA_DE_ESTILO.md:41-42`).
3. **Distribuição uniforme = campo, não mata.** Capim 2/tile e flores 35% em todo tile livre
   (`world_visuals.gd:54-55`), pedras e tocos em 7% fixos (`:383`). A "Floresta das Bruxas" vira
   um gramado aberto (`captura_mata.png`); não há clareiras, moitas nem trechos fechados.
4. **Resto do mapa de 40 tiles.** A borda escolhe pinheiro quando `cx >= 23` (`world_visuals.gd:339`),
   limiar do mapa antigo de 40 × 18: hoje quase toda a borda é pinhal, inclusive ao lado da vila.
5. **Cerca automática em todo paredão de grama** (`world_visuals.gd:213-219`): no mato e na
   praça igual, sem motivo diegético. É a "assinatura" mecânica mais visível da praça.
6. **Nenhuma marca da guerra existe.** A paleta de objetos tem 7 tipos, nenhum de guerra
   (`map_palette.gd:18-26`); a lista de `docs/design/regiao-inicial.md` §0.3 está toda pendente.
7. **Relevo de um degrau só.** 8 níveis são possíveis (`map_palette.gd:46-47`), mas o mapa usa um
   platô e uma escada de 3 tiles (`assets/mapa/pedravale/entidades.json:4-16`); escada sempre de
   pedra, 5 caixas por tile (`world_visuals.gd:235-247`), mesmo no meio do mato.
8. **Dia/noite só recolore; não há clima.** `_apply_time_of_day` troca cores e brilho
   (`atmosphere.gd:260-283`), o fundo (`fundo_serra`, `fundo_mata`, `:17-20`) é o mesmo em todo
   lugar e a fumaça no horizonte leste (§0.3 do roteiro da região) não existe. Nenhum código de
   chuva, neblina ou vento por estado.
9. **Árvores clonadas.** Pinheiro tem um sprite só (sem `_2`, `_3` em `assets/art/props/`), sem
   escala nem espelho por tile (`world_visuals.gd:313`): fileiras de cones iguais.

## 1. Overview

O cenário passa a ser dirigido por **dados por zona** (bioma) e por um **gradiente da guerra**
(cicatriz) que cresce de oeste para leste, dentro do layout aprovado. Cada tile resolve, no
compilador do mapa, uma mistura de bioma (cores, vegetação, props, névoa) e um valor de
cicatriz (0 a 1) que liga as marcas da guerra. Uma nova camada `marcas.png` pinta pontos de
interesse e marcas da guerra; o relevo ganha trincheiras, crateras e rampas de terra; e o céu
ganha clima determinístico (todos os clientes veem o mesmo, sem rede). Tudo é visual ou
colisão simples já suportada por `WorldLayout`; o servidor continua autoritativo.

## 2. Player Fantasy

"Saio de uma vila que ainda é quente e viva e ando para o leste sentindo o mundo **esfriar e
se calar**: o verde perde cor, aparecem carroças, estacas, a primeira cratera, e no horizonte
a fumaça do Campo de Cinzas. Nunca me perco: sempre há uma silhueta (torre, pinheiro gigante,
chaminé) que me puxa adiante." A guerra é contada pelo chão, não por texto.

## 3. Detailed Rules

### 3.1 Bioma por zona (dados, não código)

- Arquivo `data/cenario/biomas.tres` (Resource com um registro por id de `MapPalette.ZONAS`):
  `tinta_chao`, `densidade_capim`, `chance_flor`, `mistura_arvores` (pesos carvalho/pinheiro/
  frutífera/seca/queimada), `conjunto_espalhados` (pedra, toco, galho, osso, lata), `nevoa_cor`,
  `nevoa_inicio/fim`, `ceu` (gradiente), `fundo` (camadas de parallax), `particulas` (pólen,
  cinza, folhas, vaga-lume), `cicatriz_min`.
- Valores iniciais *(provisório)*:

| Zona | Tinta do chão | Capim/tile | Flor | Árvores | Partículas | Clima base |
| --- | --- | --- | --- | --- | --- | --- |
| 1 Vila | ocre quente, sat. 0,30 | 1,5 | 0,25 | frutífera, carvalho | poeira, pólen | limpo |
| 2 Orla das Raízes | oliva, sat. 0,25 | 2,5 | 0,15 | carvalho 70, pinheiro 30 | pólen, folhas | limpo/nublado |
| 3 Floresta das Bruxas | verde-musgo escuro, sat. 0,20 | 3 em moitas | 0,05 | carvalho 50, pinheiro 40, seca 10 | folhas, vaga-lume à noite | neblina |
| 4 Pinheiral das Cinzas | cáqui-cinza, sat. 0,08 | 1 | 0 | pinheiro 40, seco 35, queimado 25 | cinza caindo | cinza |
| 5 Campos e Rio Claro | palha/trigo, sat. 0,28 | 2 | 0,20 | frutífera, salgueiro | pólen | limpo/garoa |
| 6 Colinas do Norte | lona/pedra, sat. 0,15 | 1 | 0,05 | pinheiro 60, seco 40 | poeira de pedra | vento |

- **Mistura na fronteira:** o compilador (`tools/mapa/compilar.gd`) faz um desfoque de caixa
  de raio `R_MISTURA` sobre as zonas e grava, só para o cliente, `tinta` (RGB8 por tile) e
  `cicatriz` (8 bits) no `MapData`. O cliente aplica a tinta no `MultiMesh` do chão via cor da
  instância (`use_colors`), sem nova textura.

### 3.2 Gradiente da guerra (cicatriz)

- Cada tile tem `cicatriz` 0–1 (fórmula 4.2). Ela liga, por faixas:
  - ≥ 0,15: estacas soltas, cercas de espinho caídas, latas e trapos no espalhamento.
  - ≥ 0,35: carroças quebradas, estandartes rasgados, árvores secas na mistura.
  - ≥ 0,55: crateras rasas, troncos queimados, chão escurecido (decalque), sem flores.
  - ≥ 0,75: trincheiras, casamatas, arame, chuva de cinza constante, céu mais baixo.
- A cicatriz também tira saturação do chão e do capim e desloca a névoa para cinza-frio.
- Exceção pintada à mão: `marcas.png` pode forçar cicatriz local (ex.: o cemitério junto ao
  Portão Leste fica em 0,4 dentro da vila; a Clareira da Lua fica em 0, um bolsão intacto
  protegido pelas bruxas).

### 3.3 Camada nova `marcas.png` (pontos de interesse e marcas)

- 1 pixel = 1 tile, transparente = nada; cores documentadas em `assets/mapa/PALETA.md`. Tipos
  iniciais: carroça (bloqueia, 2×1), estaca (não bloqueia), cerca de espinho (bloqueia), cratera
  (não bloqueia, baixa 0,3 de altura visual), estandarte, amuleto de galho (nas árvores),
  marco de cemitério, pinheiro gigante (bloqueia, 2×2, silhueta), trincheira (ver 3.5).
- Regra de marcos de `regiao-inicial.md` §2 (um a cada 40–60 tiles): todo marco tem **um
  elemento alto** (≥ 3 unidades) visível de ≥ 20 tiles: torre de vigia, pinheiro gigante,
  chaminé com fumaça, mastro de estandarte. O compilador emite aviso se um ponto andável fica
  a mais de `DIST_MARCO` de qualquer elemento alto.
- **Trilhas de condução:** amuletos de galho a cada 8–12 tiles da trilha central até a
  Clareira da Lua; postes de lanterna saindo do Portão Leste até 40 tiles, depois só estacas.

### 3.4 Composição dentro da zona

- Vegetação e espalhados seguem um **ruído de manchas** de baixa frequência (fórmula 4.3): há
  clareiras (sem árvore, capim curto), moitas fechadas e transições. O pintor do mapa continua
  mandando: árvore pintada em `objetos.png` nunca é removida; o ruído só decide decoração.
- Árvores: escala 0,85–1,2, espelho horizontal e deslocamento de até 0,3 tile, fixos por tile
  (hash). Pedido para a arte: 3 variações por espécie e as espécies **seca** e **queimada**.
- Cerca na beira do paredão só onde o tile está na zona 1 ou marcado em `marcas.png`
  (substitui a regra de `world_visuals.gd:213`). No mato, a beira ganha raízes e pedras.
- Correção: a borda externa usa a `mistura_arvores` da zona do tile de borda mais próximo
  (substitui `cx >= 23`).

### 3.5 Verticalidade em 2.5D

- Ler a altura de baixo para cima: o chão "padrão" da floresta passa a nível 1 (não 0), para
  que **trincheiras e crateras fundas** sejam nível 0, cavadas no chão, com paredão de terra e
  tábuas (material `paredao` + revestimento de madeira quando cicatriz ≥ 0,75).
- Trincheira: 2 tiles de largura, zigue-zague a cada 6–8 tiles, entradas por rampa a cada
  ≤ 20 tiles (nunca beco sem saída maior que 20 tiles; combate dentro dela é possível).
- Rampas de terra: nova entrada `"rampa"` em `entidades.json` (mesma conta de `height_at` das
  escadas), desenhadas como terra batida. Escada de pedra só na vila e em ruínas imperiais.
- Platôs com propósito: Mirante (nível 3–4) com vista do Campo de Cinzas; Vila de Cima (nível
  1–2); bordas de colina com paredão alto (2+ níveis) como parede natural do mapa.
- Câmera: a câmera é frontal; paredão virado para o sul (+Z) esconde o jogador. Regra: paredão
  de 2+ níveis só com a face para o norte ou para os lados; para o sul, no máximo 1 nível.

### 3.6 Dia e noite

- Mantém `DAY_LENGTH = 1200 s` e o relógio do sistema (`atmosphere.gd:26`, `:238-247`).
- **Tabela única fase → período** (revisão C26). Este GDD é o dono; `npcs.md`, `som.md` e
  `bestiario-e-ecologia.md` citam esta tabela e não definem fases próprias.
  Fase = `Atmosphere.day_phase()` em [0, 1); fase 0,3 ≈ 13 h. A **noite de regra**
  (`SpawnTables.is_night`) continua 0,55–0,95 = Noite + Madrugada.

| Período | Fase | Hora aprox. | Noite de regra? | Coluna de rotina (`npcs.md` §3.2) |
| --- | --- | --- | --- | --- |
| Manhã | [0,00–0,25) | 6 h–12 h | não | Manhã |
| Tarde | [0,25–0,50) | 12 h–18 h | não | Tarde |
| Crepúsculo (entardecer) | [0,50–0,55) | 18 h–19 h | não | Noite |
| Noite | [0,55–0,75) | 19 h–0 h | sim | Noite |
| Madrugada | [0,75–0,95) | 0 h–5 h | sim | Madrugada |
| Crepúsculo (amanhecer) | [0,95–1,00) | 5 h–6 h | não | Manhã |

- Cada bioma multiplica a névoa e a luz ambiente à noite (floresta mais fechada, vila mais
  clara pelas janelas). Janelas acendem e apagam por casa (ver `construcoes.md` 3.5).
- **Horizonte leste:** com cicatriz ≥ 0,55 no tile do jogador, uma camada de fundo de fumaça
  baixa e, à noite, clarões frios ciano raros no horizonte (a Corrente ainda vazando no Campo
  de Cinzas). *Pergunta aberta P1 (tom da guerra).*
- Vaga-lumes só em zonas 2, 3 e 5 (hoje aparecem em todo lugar, `atmosphere.gd:280-283`); no
  Pinheiral, a noite tem cinza e nenhum vaga-lume.

### 3.7 Clima

- Estados: `limpo`, `nublado`, `neblina`, `garoa`, `chuva`, `vento`, `cinza` (só cicatriz ≥ 0,55).
- **Determinístico, sem rede:** o estado de cada zona vem de `hash(janela, zona, SEMENTE)` (4.4),
  como a hora do dia. Servidor e cliente calculam igual; o servidor pode consultar o estado para
  regras futuras (fogueira na chuva, `construcoes.md`).
- Efeito visual: partículas, névoa, escurecimento do sol, brilho molhado no chão (parâmetro do
  `ground.gdshader`), som. Transição de `T_TRANSICAO` segundos.
- Efeito de jogo nesta rodada: só nas estruturas de acampamento (`construcoes.md` 3.6). Nada de
  penalidade de combate. *Pergunta aberta P2 (peso do clima).*

## 4. Formulas

**4.1 Mistura de bioma (compilador).** Para o tile *t*, com `R_MISTURA` = 6 *(provisório)*:
`peso_z(t) = (nº de tiles da zona z no quadrado de lado 2R+1 em volta de t) / (2R+1)²`;
`tinta(t) = Σ_z peso_z(t) · tinta_z`. Mesmo cálculo para densidade de capim e chance de flor.

**4.2 Cicatriz.** Com `x` em tiles, `X0` = 300, `X1` = 580, `GAMA` = 1,5 *(provisório)*:
`base(t) = clamp((x − X0) / (X1 − X0), 0, 1) ^ GAMA`;
`cicatriz(t) = max(base(t), Σ_z peso_z(t) · cicatriz_min_z)`, e se `marcas.png` força valor
`m`, `cicatriz(t) = m`. `cicatriz_min`: vila 0, orla 0, bruxas 0,1, pinheiral 0,55, campos 0,
colinas 0,05 (o lado leste das colinas recebe `base`).

**4.3 Manchas.** `n(t)` = ruído de valor com período `P_MANCHA` = 24 tiles, 0–1, semente fixa
por região. `fator(t) = smoothstep(LIMIAR_CLAREIRA, 1, n)` com `LIMIAR_CLAREIRA` = 0,3.
Capim do tile = `round(densidade_capim · (0,3 + 1,2 · fator) · Quality.grass_density())`;
chance de espalhado = `0,07 · (0,5 + fator)`; flores só onde `n < 0,5` (flor em clareira).

**4.4 Clima.** `janela = floor(unix / JANELA_CLIMA)`, `JANELA_CLIMA` = 900 s *(provisório)*.
`r = (hash(janela, zona, SEMENTE) % 1000) / 1000`; estado = primeiro da tabela cumulativa da
zona com `peso_acumulado > r`. Exemplo Floresta das Bruxas: limpo 0,30, nublado 0,25,
neblina 0,25, garoa 0,15, chuva 0,05. Pinheiral: cinza 0,5, nublado 0,3, neblina 0,2.
Com cicatriz entre zonas, vale o estado da zona de maior peso no tile do jogador.

**4.5 Distância a marco.** Aviso do compilador se `min_dist(t, marco_alto) > DIST_MARCO` = 30
para algum tile andável fora da vila.

## 5. Edge Cases

- **Jogador parado na fronteira de duas zonas com climas diferentes:** usa a zona de maior peso;
  empate fica com o estado anterior (histerese de 4 tiles) para não piscar.
- **Trincheira cortando trilha:** a trilha sempre atravessa por rampa ou ponte de tábuas
  (o compilador falha se uma trilha `=` termina em paredão).
- **Chunk recarregado:** manchas, escalas e espelhos vêm de hash/semente: voltam iguais.
- **`marcas.png` ausente** (mapa de teste em `tests/fixtures/mapas`): cicatriz só pela fórmula,
  sem props de marca; nenhum erro.
- **Qualidade baixa:** partículas de clima caem para 30%; trincheira mantém colisão e paredão.
- **`--hora=` fixo nas capturas:** ganha `--clima=` equivalente, para capturas reproduzíveis.
- **Cratera em cima de ninho de lobo ou ponto de coleta:** o compilador move o decalque, nunca a
  âncora de spawn.
- **Cemitério na vila (zona segura) com cicatriz 0,4:** liga só marcos e estacas; nunca
  crateras nem cinza dentro da zona 1.

## 6. Dependencies

- `docs/design/regiao-inicial.md` §0 e §2–4 (zonas, marcos, escala): fonte do layout.
- ADR 0003 (mapa em chunks, camadas PNG): ganha a camada `marcas.png` e os campos `tinta` e
  `cicatriz` no `MapData` (só cliente) e rampas em `entidades.json`.
- `src/world/world_visuals.gd`, `src/world/ground.gdshader`, `src/client/atmosphere.gd`:
  consumidores.
- `docs/arte/CONTRATO_CENARIO_3D.md` e `GUIA_DE_ESTILO.md`: pedidos de arte (árvores seca e
  queimada, 3 variações por espécie, props de guerra, fundo de fumaça).
- `design/gdd/construcoes.md`: ruínas, casamatas, torres e o clima nas estruturas de acampamento.
- Spawn director (`src/world/spawn_director.gd`): trincheiras e crateras não podem cobrir âncoras.

## 7. Tuning Knobs

| Knob | Padrão | Faixa segura | Onde |
| --- | --- | --- | --- |
| `R_MISTURA` | 6 | 3–12 | compilador |
| `X0`, `X1`, `GAMA` | 300, 580, 1,5 | X0 260–340 | `biomas.tres` |
| `cicatriz_min` por zona | ver 4.2 | 0–1 | `biomas.tres` |
| `P_MANCHA`, `LIMIAR_CLAREIRA` | 24, 0,3 | 12–48, 0,1–0,5 | `biomas.tres` |
| `densidade_capim`, `chance_flor` | tabela 3.1 | 0–4, 0–0,4 | `biomas.tres` |
| `JANELA_CLIMA`, `T_TRANSICAO` | 900 s, 60 s | 300–1800, 20–120 | `biomas.tres` |
| pesos de clima por zona | ver 4.4 | soma 1 | `biomas.tres` |
| `DIST_MARCO` | 30 | 20–45 | compilador |
| espaçamento de amuletos | 8–12 tiles | 6–16 | `marcas.png` (pintado) |

## 8. Acceptance Criteria

1. Capturas com `--hora=0.3` na praça, na Floresta das Bruxas e no Pinheiral mostram paletas
   distintas: saturação média dos pixels de chão do Pinheiral ≤ 0,15 e da vila ≥ 0,22
   (medida por script em `production/qa/evidence/`).
2. Andando da vila (x 80) até x 580 pela trilha central, a cicatriz aumenta de forma
   monotônica e aparecem, nessa ordem, estacas, carroças, crateras e trincheiras.
3. Nenhum tile andável fora da vila fica a mais de 30 tiles de um elemento alto (relatório do
   compilador sem avisos).
4. Na captura da Floresta das Bruxas há ao menos uma clareira e uma moita fechada no quadro.
5. A borda externa ao lado da vila tem carvalhos/frutíferas; a do Pinheiral, pinheiros secos.
6. Cerca de paredão aparece só na vila ou onde `marcas.png` pede.
7. Dois clientes no mesmo instante mostram o mesmo clima na mesma zona, sem mensagem de rede.
8. Toda trincheira tem rampa a cada ≤ 20 tiles e nenhuma trilha termina em paredão
   (teste unitário sobre o mapa compilado em `tests/unit/mapa/`).
9. Paredão de 2+ níveis não tem face para o sul (teste unitário).
