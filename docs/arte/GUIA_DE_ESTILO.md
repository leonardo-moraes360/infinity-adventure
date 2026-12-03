# Guia de estilo da arte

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
| Vista | 3/4 quase frontal (16°) | 28° | isométrica de verdade (35,26°), grade na diagonal | de cima (tiles) |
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
