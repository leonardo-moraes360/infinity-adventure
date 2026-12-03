# Contrato do cenário em 3D (arte ↔ código)

Com a câmera frontal em perspectiva, o cenário construído é geometria simples coberta por
texturas de pixel art. Sprites continuam para personagens, animais, NPCs, árvores e arbustos.

## O que é geometria

| Elemento | Código | Material(is) |
| --- | --- | --- |
| Casas (2×2 tiles): base, paredes com enxaimel, porta, janelas, telhado, chaminé | `src/world/house3d.gd` | `pedra`, `reboco`, `madeira`, `telha` |
| Paredões entre níveis e beirada de grama | `src/world/world_visuals.gd` | `paredao`, `beirada` (hoje usa `tiles/grama.png`) |
| Escadas | `world_visuals.gd` | `pedra` |
| Cercas na beira dos paredões | `world_visuals.gd` + `props3d.gd` | `madeira` |
| Barril, caixote, lenha, varal, toco, pedra solta | `src/world/props3d.gd` | `madeira` (+ cores lisas) |

## Texturas

- Pasta `assets/art/cenario/`, um PNG por material: `reboco`, `madeira`, `telha`, `pedra`,
  `paredao`, `beirada`.
- **64 px = 1 unidade de mundo** (mesma densidade dos sprites de 96 px, `Iso.PIXEL_SIZE = 1/64`).
  A textura é projetada no mundo (triplanar), então 64×64 cobre 1×1 e 128×128 cobre 2×2.
- Sem emenda nas quatro bordas. Alfa só 0 ou 255.
- Normal map em `<nome>_n.png` (OpenGL, Y+ para cima), mesmo tamanho.
- Luz do jogo: sol baixo e quente vindo da esquerda, ambiente frio. Não pintar sombra
  projetada nem luz direcional forte na textura; o volume vem do normal map.
- Enquanto o PNG não existe, `src/world/pixel_textures.gd` gera uma provisória (32 px por
  unidade). Quando o arquivo existir, é usado sem mexer no código
  (`PixelTextures.ART_PX_PER_UNIT`).

## Capim e flores

Tufos `capim.png` e `flores.png` (base na última linha, fundo transparente) também podem
vir em `assets/art/cenario/`; sem eles, o jogo gera os provisórios (24×16 a 32 px/unidade).
Com arte a 64 px/unidade, mandar 48×32.

## Árvores e arbustos

Continuam billboards (`props/arvore_*.png`, `props/arbusto*.png`), mas o ângulo certo
agora é **de frente, a 35°** (a câmera não gira mais 45°): tronco e base vistos de frente,
sem grade diagonal. Pivô no pé do tronco.
