# Contrato do cenário em 3D (arte ↔ código)

Com a câmera frontal em perspectiva (fase 2 do plano visual HD-2D), o cenário construído
deixa de ser sprite e vira geometria simples coberta por texturas de pixel art. Sprites
continuam para personagens, animais, NPCs, árvores, arbustos e props pequenos.

## O que é geometria

| Elemento | Hoje | Código |
| --- | --- | --- |
| Casas (2×2 tiles) | Geometria provisória: base de pedra, reboco com enxaimel, telhado de duas águas | `src/world/house3d.gd` |
| Paredões, plataformas, escadas, muros | Fase 3 | — |
| Cercas, kit modular de casas | Fase 4 | — |

## Texturas

- Pasta `assets/art/cenario/`, um PNG por material: `reboco`, `madeira`, `telha`, `pedra`
  (mais os que a fase 3 e 4 pedirem: `paredao`, `calcamento`, `cerca`).
- Sem emenda nas quatro bordas. **32 px = 1 unidade de mundo** (a textura é projetada no
  mundo, então uma de 32×32 cobre 1×1 e uma de 64×64 cobre 2×2).
- Alfa só 0 ou 255. Normal map opcional em `<nome>_n.png` (OpenGL), mesmo tamanho.
- Enquanto o PNG não existe, `src/world/pixel_textures.gd` gera uma versão provisória por
  código. Quando o arquivo existir, ele é usado sem mexer no código.

## Capim e flores

Tufos `capim` e `flores` (24×16, base na última linha) também podem vir em
`assets/art/cenario/`; sem eles, o jogo gera os provisórios.
