# Contrato de sprites (arte ↔ código)

Versão 2, aprovada pelo Leonardo em 2026-12-02 a partir dos pins no canvas.

A arte final é feita no canvas Paprika pela thread de artes, em `feat/arte-v1`. Os sprites
que estão hoje em `assets/art/` são **placeholders** da v1 (4 direções, 24×32), gerados por
`tools/art/sprites.py`. O código aceita os dois formatos: quando um arquivo da v2 existe, ele
é usado; quando não existe, o jogo cai no placeholder. Por isso a arte pode chegar aos poucos.

## Regras gerais

- PNG RGBA, alfa só 0 ou 255 (sem semitransparência), sem compressão com perdas.
- **32 px de arte = 1 unidade de mundo.** Tile de chão = 32×32.
- Câmera frontal em perspectiva (estilo HD-2D): olha para o norte (-Z), inclinada 35° para
  baixo, FOV 30°, sem giro. O zoom é um número só, `Iso.CAMERA_VIEW_HEIGHT` em
  `src/shared/iso.gd` (altura de mundo visível no plano do jogador). Personagens, árvores e
  props são **billboards verticais** desenhados de frente para a câmera (vista 3/4).
  O código estica o billboard em Y por 1/cos(35°) = 1,2208 para os pixels ficarem quadrados.
- Casas, poço e o resto do cenário construído viram **geometria 3D** com texturas de pixel
  art: ver `docs/arte/CONTRATO_CENARIO_3D.md`. Os PNGs `props/casa_*.png` não são mais usados.
- **Pivô nos pés:** o código põe a base do frame no chão. Deixe no máximo 1 px livre embaixo.
- Luz principal alto-esquerda. Filtro nearest (o código configura).
- **Spritesheets em uma linha** (frames lado a lado, mesmo tamanho, sem padding), com um
  `.json` ao lado no formato `paprika` do `export_sprite` (`frameSize`, `frames[].x/y/w/h/duration`,
  `tags[].name/from/to`). O código lê a altura do frame do `frameSize`; não há tamanho fixo no código.

## Direções

Oito direções **relativas à tela**, sem espelhamento (cada uma desenhada):

| Tag | Direção na tela |
| --- | --- |
| `s` | para baixo |
| `sl` | baixo-direita |
| `l` | direita |
| `nl` | cima-direita |
| `n` | para cima |
| `no` | cima-esquerda |
| `o` | esquerda |
| `so` | baixo-esquerda |

Personagens e monstros têm as tags `andar_<dir>` (frame 0 = parado, em loop) e
`atacar_<dir>` (toca uma vez a cada ataque). Sem `atacar_*`, o código usa `andar_*` com um
avanço curto como efeito.

## Arquivos que o jogo carrega

| Arquivo | Frame | Conteúdo | Observação |
| --- | --- | --- | --- |
| `tiles/{grama,floresta,trilha,pedra,agua}.png` | 32×32 | 1 frame | Repetem sem emenda. Variações em `<nome>_2.png`, `<nome>_3.png`... são sorteadas por tile. |
| `personagens/vagante.png` + `.json` | 32×48 | `andar_*`, `atacar_*` | Chibi. |
| `personagens/<classe>.png` + `.json` | 32×48 | idem | Futuro: guerreiro, mago, arqueiro, curador, invocador. |
| `personagens/mestre_de_classes.png` | 32×48 | 1 frame (ou `andar_s`) | NPC parado olhando para `s`. |
| `monstros/lobo.png` + `.json` | 48×32 | `andar_*`, `atacar_*` | |
| `props/casa_{s,l,n,o}.png` | 64×64 (ou maior) | 1 frame | Ocupa 2×2 tiles. Lado = para onde a fachada está virada. O mapa define o lado de cada casa (`HOUSE_FACING` em `src/shared/world_layout.gd`). |
| `props/arvore_carvalho.png`, `arvore_pinheiro.png` | livre (hoje 40×56, 32×56) | 1 frame | Árvores comuns. Variações `_2`, `_3`... |
| `props/arvore_frutifera.png` | livre | 1 frame | Bloqueia passagem (`F` no mapa). |
| `props/arbusto.png`, `arbusto_frutifero.png` | livre (sugestão 32×32) | 1 frame | Não bloqueiam (`b`, `B` no mapa). Sem o arquivo, não são desenhados. |
| `props/poco.png` | 32×40 | 1 frame | Centro da praça. |
| `itens/pocao_{vida,mana,estamina}.png` | 16×16 | 1 frame | Ícones do HUD (mostrados a 3×). |
| `fundo/fundo_serra.png` | livre (sugestão 320×120) | 1 imagem | Camada distante do parallax, repete na horizontal, fundo transparente acima do recorte. |
| `fundo/fundo_mata.png` | livre (sugestão 256×64) | 1 imagem | Camada próxima do parallax, idem. |
| `fx/sombra.png` | sugestão 16×8 | 1 imagem | Sombra de contato sob personagens e monstros. Alfa parcial permitido só aqui. |

## Normal maps

- `<nome>_n.png` ao lado de qualquer PNG acima (sheet, prop ou tile), **mesmo tamanho e mesmo
  layout** da imagem colorida, com o mesmo alfa.
- Convenção **OpenGL** (verde = Y para cima), a mesma do Godot. Se vier em DirectX, avisar.
- Como a luz usa o normal map (`src/client/sprite_lit.gdshader`): "wrap" de 0,5 (a luz dá a
  volta no volume) e terminador suave e quente. Para a transição luz → sombra ficar bonita,
  o normal map precisa de **volume arredondado**: normais girando suavemente até a borda da
  silhueta (quase horizontais no contorno), sem áreas grandes chapadas em (0, 0, 1). Braços,
  pernas, cabeça e dobras de roupa como volumes separados. Não pintar sombra na cor além da
  oclusão de junções; a sombra vem da luz.
- Com normal map, o sprite passa a ser iluminado pelo sol e pelas lanternas das casas e do
  poço. Sem normal map, é desenhado sem sombreamento.

## O que o código faz com isso

- 8 direções, fallback para placeholder: `src/client/dir_anim.gd`, `src/shared/dir8.gd`.
- Carregamento de sheets, pivô, sombra e normal maps: `src/client/sprite_sheet.gd`.
- Chão com variações, props, casas por lado e lanternas: `src/world/world.gd`.
- Parallax, névoa, DoF e luz do sol: `src/client/atmosphere.gd`.
