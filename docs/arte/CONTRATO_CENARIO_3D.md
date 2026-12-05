# Contrato do cenário em 3D (arte ↔ código)

Com a câmera frontal em perspectiva, o cenário construído é geometria simples coberta por
texturas de pixel art. Sprites continuam para personagens, animais, NPCs, árvores e arbustos.

## O que é geometria

| Elemento | Código | Material(is) |
| --- | --- | --- |
| Casas (2×2 tiles): base, paredes com enxaimel, porta, janelas, telhado, chaminé | `src/world/house3d.gd` | `pedra`, `reboco`, `madeira`, `telha` |
| Estações interativas e Portão Leste (híbrido 3D + props 2.5D) | `src/world/stations3d.gd` | `pedra_lavrada`, `pedra_seca`, `reboco`, `madeira`, `telha`, `ardosia`, `chapa_ferro`, `metal_pinho`, `lona`, `vidro_estufa` + `props/*` |
| Paredões entre níveis e beirada de grama | `src/world/world_visuals.gd` | `paredao`, `beirada` (hoje usa `tiles/grama.png`) |
| Escadas | `world_visuals.gd` | `pedra` |
| Cercas na beira dos paredões | `world_visuals.gd` + `props3d.gd` | `madeira` |
| Barril, caixote, lenha, varal, toco, pedra solta | `src/world/props3d.gd` | `madeira` (+ cores lisas) |

## Texturas

- Pasta `assets/art/cenario/`, um PNG por material: `reboco`, `madeira`, `telha`, `pedra`,
  `paredao`, `beirada`.
- **64 px = 1 unidade de mundo** para terreno/relevo legado (`paredao`, `beirada`).
- **72 px = 1 unidade de mundo** (Síntese 5 — `PixelTextures.ART_PPU_OVERRIDES`) para arquitetura e flora (`reboco`, `madeira`, `telha`, `pedra`, `pedra_lavrada`, `pedra_seca`, `ardosia`, `chapa_ferro`, `metal_pinho`, `lona`, `vidro_estufa`, `capim`, `flores`): `144×144` cobre exatamente `2×2` unidades de mundo em projeção triplanar, alinhado aos billboards 2.5D de `72 ppu`.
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
