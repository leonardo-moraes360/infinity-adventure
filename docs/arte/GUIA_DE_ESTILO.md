# Guia de estilo da arte

## Pseudo pixel art detalhada (aprovada pelo Leonardo em 2026-12-03)

Decisão do brief (`design/game-brief.md`, Look): **2.5D com pseudo pixel art detalhada**.
A arte se lê como pixel art (pixel visível, contorno, rampas com degrau, textura feita de
pixels), mas em alta resolução e rica em detalhe, sem a grade e a paleta fechadas da pixel
art estrita. Cenário 3D (`CONTRATO_CENARIO_3D.md`), personagens em sprite (billboard) no
corpo esguio de ~7,5 cabeças já aprovado. Esta seção vale para a arte nova; as tabelas
abaixo dela descrevem a arte de 96 px e a v2, que continuam no jogo até serem trocadas.

Teste em `docs/arte/pseudo_px/` (gerador `tools/art/pseudo_px.py teste`, passada à mão no
Paprika em `pseudo_px.paprika.json`).

| | Personagens (sprite) | Arte de 96 px (atual) |
| --- | --- | --- |
| Densidade | **128 px por unidade de mundo** (2×) | 64 px por unidade |
| Frame / pivô | 128×224, pivô (64, 208) | 64×112, pivô (32, 104) |
| Altura | homem ~172 px, cabeça ~23 px | ~86 px, cabeça ~11,5 px |
| Tons por material | **7**: as 4 da rampa de `paleta.py` interpoladas em gama 2,2, mais 1 brilho quente e 1 sombra funda puxada para o contorno | 7 |
| Paleta | aberta: matizes e hue-shift das rampas mestre; sem limite fixo de cores por sprite | fechada |
| Luz pintada | luz de forma forte (85 %) do alto-esquerda, em planos grandes de luz e sombra (refs. 5 e 6) | só oclusão |
| Contorno | seletivo: lado da luz no tom mais escuro do material, lado da sombra e base quase preto quente `#17100f` | 1 px uniforme `#1a1420` |
| Textura | sem dithering e sem ruído fino: só dobras grandes do capote, fios de cabelo, faixas das perneiras e tinta lascada | textura do modelo |
| Detalhe à mão | rosto (pálpebra, esclera, íris, brilho, nariz, boca), mechas, brilho de metal, costuras: camada `detalhes` no Paprika | nenhum |
| Alfa | binário (0 ou 255) | binário |

### Diretriz de mundo: medieval + dieselpunk (Leonardo, 2026-12-03)

Base medieval feudal (Império, nobreza, Academia, vilas de pedra e madeira) atravessada pela
tecnologia da Grande Guerra: trincheira da 1ª Guerra Mundial misturada a armadura de placas.
No universo Magicless a "máquina" não queima diesel: é circuito alimentado pela Corrente,
guardada em acumuladores de cristal. No texto do jogo continuam proibidos termos modernos
(diretriz de escrita do roteiro); a regra aqui é só visual.

Ficha das referências (`docs/arte/referencias/dieselpunk/`, só o generalizável; não copiar
personagens nem insígnias delas):

| | Regra |
| --- | --- |
| Paleta | muito dessaturada (saturação 0,05–0,30 medida nas referências): oliva, cáqui, lona, ferro fosco, couro gasto, latão sem brilho. Rampas `oliva`, `caqui`, `lona`, `ferro`, `latao`, `couro_escuro`, `tinta_vermelha` em `tools/art/paleta.py`. |
| Acento | um só ponto saturado por personagem: a Corrente (`cristal`, ciano) ou uma placa pintada (`tinta_vermelha`, lascada). |
| Formas | silhueta de soldado de trincheira: capote longo aberto, ombreira em lâminas num ombro, peitoral/couraça, perneiras enroladas, botas pesadas; capacete de aba (Brodie/Stahlhelm) e máscara de gás como peças de cabeça. |
| Materiais | placas de ferro rebitadas sobre lona e lã; cota de malha à mostra em braços e colo; couro com fivelas de latão; cartucheiras, cantil, respirador e filtro pendurados no cinto. |
| Acabamento | pixel art de jogo (refs. 5 e 6): planos de cor limpos, valores escuros (metade da figura abaixo de L 0,25), luz forte só nos planos virados para a luz, silhueta pesada de capote. |
| Desgaste | barro subindo das botas até o joelho, tinta lascada, metal fosco (brilho só em rebite e aro). Gerador: `LAMA_ATE` e textura `lasca`. |
| Classe social | sem Graça (Vagante, Guerreiro, Arqueiro) = equipamento de trincheira e circuitos; com Graça (Mago, Curador, Invocador) e nobreza = medieval ornamentado, com corte de sobrecasaca de oficial do séc. XIX (ref. 4), runas gravadas e menos sujeira. |

Pose: nada de manequim em sentido. Parado em contraposto (peso numa perna, a outra solta
com o joelho à frente), tronco girado ~7° e inclinado contra o quadril, cabeça virada
~10°, cotovelos dobrados e uma mão apoiada no cinto; roupa longa com barra irregular.
No gerador: `PARADO` e `relaxar()` em `tools/art/pseudo_px.py` (metade da torção na caminhada).

### Conceito visual adotado (Leonardo, 2026-12-04): Síntese — Front, Graça e Motor (2 + 3 + 4)

A partir da rodada 3 no canvas Paprika (workspace `Magicless: After Effect · Art Board`, página
`concepts`, coluna `x = 3680`, frame `v3ft2cgaxd`), a prancha **5 · Síntese: Front, Graça e
Motor (2 + 3 + 4)** foi adotada como **conceito visual de referência** do jogo. Ela unifica no
mesmo enquadramento:

- **Sem Graça (Front + Motor):** armadura de trincheira rebitada, ombreira vermelha lascada,
  capote ao vento, barro nas botas e núcleo circular de Corrente ciano;
- **Com Graça (Império + Seiva):** sobrecasaca imperial estruturada (azul-ardósia e carmim
  bordado), postura ereta sem lama, orbe ciano e cajado-lanterna;
- **Arquitetura e cenário híbridos:** pedra lavrada imperial com vitral ciano fortificada por
  sacos de areia e chapas rebitadas, acoplada a maquinário verde-pinho/latão da Corrente
  (turbina ciano, locomotiva sob arcos de ferro, `Mula de carga`) na borda direta da Floresta
  das Bruxas e da Clareira da Lua (carvalhos com amuletos de galho, pedra rúnica, cachoeira ao
  luar e lobo `FAU-05`).

Referência completa, PNGs nativos, IDs no Paprika e auditoria `pixely` (0 defeitos
confirmados): [docs/arte/CONCEITO_ADOTADO.md](CONCEITO_ADOTADO.md) e `docs/arte/conceito/`.

### Personagens jogáveis no jogo (camadas, 2026-12-03)

`python3 tools/art/pseudo_px.py camadas [nome|tipo ...]` gera as camadas que o cliente
empilha (corpo → arma → cabeça), com os mesmos nomes de arquivo da arte de 96 px, que elas
substituem em `assets/art/personagens/{corpo,cabeca,arma}/`:

| Camada | Arquivos | Renderizada em |
| --- | --- | --- |
| corpo | `vagante`, `guerreiro`, `mago`, `arqueiro`, `curador`, `invocador` × `m`/`f` | a classe, sem as peças de cabeça e arma; rosto pintado pela regra `rosto()` |
| cabeça | `cabelo_curto`, `cabelo_longo` (Vagante), `elmo` (capacete de aba + máscara de gás, Guerreiro), `chapeu_mago` (cartola, Mago), `capuz_verde` (capuz oliva + cachecol, Arqueiro), `capuz_roxo` (cabelo + meia-máscara de porcelana, Invocador) | classe de origem; fica só o visível + contorno |
| arma | `porrete` (clava), `espada_escudo`, `cajado` (gaiola de cristal), `arco` (composto), `cajado_folha` (bastão com lanterna), `livro` (orbe com anel; o livro fica acorrentado no corpo) | classe de origem |
| arma extra | `machado`, `lanca`, `besta`, `adagas`, `orbe` (`tools/art/armas_diesel.py`) | Vagante, na mão direita |

Layout de cada sheet: 72 quadros de 128×224, tags `parado_<dir>` (1 quadro, contraposto),
`andar_<dir>` (4) e `atacar_<dir>` (4) nas 8 direções; JSON com `pivot` (64, 208) e
`pixelsPerUnit` 128. O cliente usa `parado_<dir>` quando o personagem está quieto
(`Player.anim_action`). Pele e cabelo usam as rampas de 7 tons de `paleta.rampas_hd()`
(sem o brilho quente e a sombra funda) para a troca de cor da aparência continuar valendo;
íris no tom `EYE_SOURCE`. Limite conhecido: no quadro parado, Vagante, Mago e Curador
apoiam a mão esquerda no cinto, então arco, escudo e orbe roxo (mão esquerda) ficam
afastados da mão se uma dessas classes os equipar.

Regras que continuam: luz única do alto-esquerda; 8 direções desenhadas (sem espelho);
normal map OpenGL no mesmo layout; íris no tom `EYE_SOURCE` (`#2a1e3a`) para a customização
trocar a cor; pele e cabelo nas rampas remapeáveis; branco puro só em brilho pontual.

O código não precisa mudar para a densidade nova: `sprite_sheet.gd` lê `pixelsPerUnit` do
JSON e o tamanho do frame de `frameSize`. Decidido em 2026-12-03: a luz
pintada fica em 85 % junto com a luz do jogo. A passada à mão do rosto vira regra do gerador
(ancorada nos olhos de cada quadro), para valer em todas as direções e animações.

### Fauna definitiva (2026-12-04): corvo, coruja e raposa

`python3 tools/art/fauna_px.py [corvo coruja raposa]` gera as sheets em
`assets/art/animais/` com o mesmo acabamento dos personagens (`pseudo_px.compor`: 7 tons,
luz pintada 85 %, contorno seletivo, sem dithering, alfa binário, normal map), a
**128 px por unidade**. O tamanho no mundo é o mesmo da arte de 96 px; só a densidade dobra.
`arte_96.py animais` pula essas três espécies para não sobrescrevê-las.

| | Corvo | Coruja (bufo) | Raposa |
| --- | --- | --- | --- |
| Frame / pivô | 144×208, (72, 175) | 144×208, (72, 175) | 192×192, (96, 151) |
| Tags | `andar_*` (4, saltos), `voar_*` (4) | `andar_*` (4, balanço de pé em pé), `voar_*` (4) | `andar_*` (4, trote) |
| Rampas (`paleta.py`) | `corvo` (luz azul-violeta), `corvo_bico`, `olho_corvo` | `coruja`, `coruja_peito`, `coruja_listra`, `coruja_disco`, `olho_coruja` | `raposa_pelo`, `raposa_meia`, `pelo_claro` |
| Leitura | bico pesado com cerdas, garganta eriçada, cauda em cunha, "dedos" na ponta da asa em voo | disco facial com aro escuro, tufos, estrias no peito, asa redonda | orelhas de dorso preto, bochecha e peito brancos, meias pretas, cauda de ponta branca |

Acento saturado: só o olho laranja da coruja; corvo e raposa ficam nos tons naturais um
pouco dessaturados. Quadro 0 de `andar_*` é o parado (o motor faz a respiração, V28).
Checks: `python3 tools/art/checar_sprite.py <sheet.png>` (furos, alfa, cantos em L,
paleta mestre, alfa do normal map); painel de revisão: `python3 tools/art/painel_fauna.py`.
Prévia no jogo (build de debug): `--screenshot=x.png --fauna-demo=corvo,coruja,raposa`.

### Ícones definitivos de item (40×40 px, 2026-12-04)

Decisão adotada sobre o BOM §19.3: todos os **100 ícones de item** (`ICI-01` a `ICI-16`)
passam para **40×40 px nativos**, exibidos em **1:1** dentro do slot de 52×52 px do UX
(`InventoryWindow.SlotView` e barra rápida do HUD), seguindo o conceito aprovado **Síntese 5:
Front, Graça e Motor**.

- **Biblioteca de produção e catálogo:** `tools/art/itens_catalogo.json`,
  `tools/art/itens_lib.py` e receitas por grupo (`itens_piloto.py`, `itens_armas.py`,
  `itens_armaduras.py`, `itens_consumiveis.py`, `itens_materiais.py`, `itens_mundo.py`).
- **Acabamento:** volumes 3D quantizados na paleta mestre (`docs/arte/itens_v2/paleta_itens.gpl`,
  derivada de `paleta.py`), luz única do alto-esquerda, oclusão de contato, contorno seletivo
  (`#17100f` na sombra e base), alfa binário (0 ou 255), zero furos internos, zero cantos em L
  e zero defeitos confirmados no `pixely revisar --realismo realista` (100/100 aprovados).
- **Biblioteca reutilizável no Paprika:** `Magicless · Biblioteca de Itens` (`jysbht3scc`,
  publicada v2) com **101 componentes** (os 100 itens 40×40 em `Item / <Categoria> / <Nome>`
  + componente variante `Slot de Item · 52px` para `simples`/`notavel`/`raro`/`reliquia`),
  miniaturas 1:1 de inventário (`docs/arte/itens_v2/miniaturas/` e `prancha_inventario.png`)
  e pranchas de revisão por categoria (`docs/arte/itens_v2/prancha_*.png`).
- **Integração no cliente:** `Items.icon(def, data)` prioriza o ícone próprio de Relíquias
  (`data.reliquia`); `GroundItem` replica `relic_id`, usa `item_chao.png` como fallback e
  normaliza `pixel_size = Iso.PIXEL_SIZE * 24.0 / tex_w` para preservar a altura no mundo.
- **Animações de loot (`LootFx` + `GroundItem`, 2026-12-04):** seguem *cartum de trincheira*
  (`personagens-e-animacao.md` §3.1) e UX V17 com 7 spritesheets em `assets/art/fx/loot_*.png`
  (gerados e auditados em `tools/art/loot_fx.py`, publicados na página `08 · Animações de Loot`
  da biblioteca Paprika `jysbht3scc` v3, 110 componentes):
  - **Drop (520 ms):** arco parabólico de `drop_origin` até o pouso (stretch ≤ 9%, sem rotação,
    snap em px inteiro) → pouso pesado (squash 15% + `loot_poeira.png`, flash quente em Raro/Relíquia)
    → 1 rebote curto (4 px) + sombra viva.
  - **Idle no chão (~2,4 s, dessincronizado):** flutuação ±2 px + respiração ≤ 3% + sombra viva
    + cintilação periódica (`loot_brilho.png` / `_notavel` / `_raro`) + marcadores V17
    (`loot_marcador_raridade.png`: 1 rebite Notável, 2 rebites Raro, selo de cera estático Relíquia)
    + pisca binário nos últimos 10 s antes da expiração.
  - **Coleta (355 ms, 100% cliente-side):** servidor continua atômico; `LootFx.PickupGhost` (fora de
    `world.loot`) faz antecipação squash 8% → arco magnético seguindo o coletor → estalo
    `loot_coleta.png` (Corrente ciano) ou `loot_coleta_ouro.png` (moedas) + `SpriteMotion.pickup_pulse()`.
    Coleta parcial dispara recuo de 140 ms no item restante.

> **Atualização (96 px, 64 px por tile):** personagens em 64×96 e em camadas (corpo por
> classe e sexo, arma, cabeça), lobo, animais, árvores, arbustos e tiles no dobro de pixels.
> Gerador: `python3 tools/art/arte_96.py [personagens npcs lobo animais props tiles]`
> (paralelo; JSON com `pivot` e `pixelsPerUnit: 64`). Camadas:
> `personagens/corpo/<classe>_<m|f>.png`, `personagens/arma/<arma>_<m|f>.png`,
> `personagens/cabeca/<cabeça>_<m|f>.png`, empilhadas nessa ordem pelo cliente
> (`SpriteSheet.apply_layers`). Rampas remapeáveis: metal e capa_vermelha (tier), pele e
> cabelo (customização). Casas e poço em billboard isométrico deixam de ser o formato
> final com a câmera frontal e o cenário 3D. As tabelas abaixo são da v2 (48 px).

Fonte única: `tools/art/arte_v2.py` gera todos os PNGs de `assets/art/` (cor, normal map
`_n.png` e JSON) e, com `--canvas`, envia cada um ao workspace Paprika
"Infinity Adventure · sprites" como `v2 · <nome>` para revisão e retoque.

```bash
# precisa de numpy e Pillow
python3 tools/art/arte_v2.py                  # tudo
python3 tools/art/arte_v2.py lobo casa grama  # só alguns
python3 tools/art/arte_v2.py --canvas mago    # e manda para o canvas
python3 tools/art/folha_previa.py assets/art/personagens/mago.png docs/arte/previas/mago 4
```

## Parâmetros

| | Personagens | Lobo | Cenário (casa, poço, árvores) | Chão e fundos |
| --- | --- | --- | --- | --- |
| Realismo | chibi estilizado, ~3 cabeças | estilizado | estilizado | estilizado |
| Tamanho | 32×48, cabeça ~16 px | 48×48 | casa 104×120, árvores 48–64 × 64–80 | tile 32×32; serra 320×120, mata 256×64 |
| Vista | 3/4 quase frontal (16°) | 28° | frontal a 35° (casas agora são geometria 3D) | de cima (tiles) |
| Direções | 8 (`s sl l nl n no o so`, relativas à tela) | 8 | casa em 4 (`casa_s/l/n/o` = porta para +z/+x/−z/−x do mundo) | — |
| Contorno | completo `#1a1420` | completo | completo | sem contorno |

- Luz única do alto-esquerda, um pouco de frente. Sombra com oclusão nas junções
  (pescoço, axilas, base das paredes) e borda interna escura onde uma peça cobre outra.
- Rampas de 4 tons por material em `tools/art/paleta.py` (luz, base, sombra, sombra
  profunda), com hue-shift leve: luz para o quente, sombra para o frio. Cor nova só
  entrando numa rampa de lá.
- Alfa binário em tudo, menos `fx/sombra.png`.
- Pivô: todo JSON traz `pivot` = ponto do frame que fica no chão, na posição do objeto
  no mundo. Personagens: (16, 44). Lobo: (24, 37), centro do corpo, não as patas.
- Normal maps na convenção OpenGL (Y+ para cima), mesmo layout da sheet.

## Como os sprites são feitos

Personagens, lobo e props são bonecos 3D simples (esferas, elipsoides, cones arredondados
e caixas em `tools/art/rig3d.py`) vistos pela câmera do jogo e quantizados na paleta, pixel
a pixel. Isso garante 8 direções coerentes e animações (andar, atacar) sem desenhar cada
frame. Detalhes como olhos, cinto, alça, telhas, pedras e folhagem são materiais ou
texturas do próprio modelo, não pintura por cima. Tiles e fundos são gerados por ruído
periódico (repetem sem emenda) com carimbos desenhados à mão (`tools/art/chao.py`).
Poções e HUD são desenhados em `tools/art/ui.py`.

## Profundidade (pins do Leonardo: desfoque, parallax, sombras e volume)

- Parallax: `fundo/fundo_serra.png` (longe) e `fundo/fundo_mata.png` (perto).
- Desfoque: em pixel art a distância vem da perspectiva atmosférica (menos contraste e
  saturação, cor puxada para o céu), já aplicada nos fundos. O DoF da câmera fica a
  critério do código, só nos fundos.
- Sombras e volume: `fx/sombra.png` sob personagens e monstros, normal maps para a luz
  real da engine e sombreamento em volume em todos os sprites.
