# Contrato de sprites (arte ↔ código)

Os sprites atuais em `assets/art/` são **placeholders** gerados por
`tools/art/sprites.py` e enviados ao canvas Paprika (workspace
"Infinity Adventure · sprites") por `tools/art/paprika_sync.py`. A arte final pode
substituí-los livremente desde que respeite este contrato; o código não precisa mudar.

## Regras gerais

- PNG RGBA, sem semitransparência, sem compressão com perdas.
- **32 px de arte = 1 unidade de mundo** (tile = 32×32). O código usa `pixel_size = 1/32`.
- Câmera isométrica fixa (de +X+Z para -X-Z, ~35° de inclinação). Personagens, árvores,
  casas e props são **billboards verticais** desenhados de frente para a câmera
  (vista 3/4). O código estica o billboard em Y por 1,2247 para os pixels ficarem quadrados.
- **Pivô nos pés**: a última linha de pixels opacos encosta no chão. Deixe 1 px livre
  embaixo, no máximo.
- Luz alto-esquerda. Filtro nearest (o código já configura).
- Spritesheets em **uma linha** (frames lado a lado, mesmo tamanho, sem padding), com um
  `.json` ao lado no formato `paprika` do `export_sprite` (`frames[].x/y/w/h/duration`,
  `tags[].name/from/to`). As animações do jogo são lidas pelos nomes das tags.

## Arquivos que o jogo carrega

| Arquivo | Tamanho do frame | Frames / tags exigidas | Observação |
| --- | --- | --- | --- |
| `tiles/grama.png`, `floresta.png`, `trilha.png`, `pedra.png`, `agua.png` | 32×32 | 1 | Precisam repetir sem emenda (são aplicados no chão em grade). |
| `personagens/vagante.png` (+ `.json`) | 24×32 | tags `walk_down`, `walk_up`, `walk_side` | `walk_side` olha para a **direita**; esquerda é espelho. Frame 0 de cada tag = parado. |
| `personagens/mestre_de_classes.png` | 24×32 | 1 | NPC da praça. |
| `monstros/lobo.png` (+ `.json`) | 32×24 | tags `walk`, `attack` | Olha para a **direita**. |
| `props/arvore_carvalho.png` | 40×56 | 1 | Vila. |
| `props/arvore_pinheiro.png` | 32×56 | 1 | Floresta. |
| `props/casa.png` | 64×64 | 1 | Ocupa 2×2 tiles. |
| `props/poco.png` | 32×40 | 1 | Centro da praça. |
| `itens/pocao_vida.png`, `pocao_mana.png`, `pocao_estamina.png` | 16×16 | 1 | Ícones do HUD (mostrados a 3×). |

Larguras e alturas podem mudar desde que a altura em px seja atualizada no código
(`SPRITE_HEIGHT_PX` em `src/entities/player.gd`, `feet_pivot` em `src/entities/wolf.gd` e
`_build_props` em `src/world/world.gd`).

## Próximos sprites esperados

- Sprites de cada classe evoluída (Guerreiro, Mago, Arqueiro, Curador, Invocador) com as
  mesmas tags do Vagante; hoje todas as classes usam o sprite do Vagante.
- Animação de ataque do personagem (`attack_down`, `attack_up`, `attack_side`).
- Morte do lobo e do personagem.
