# Paleta do mapa (camadas PNG)

Cada região fica em `assets/mapa/<regiao>/` com as camadas abaixo, todas do mesmo tamanho:
**1 pixel = 1 tile**, X para a direita (leste) e Z para baixo (sul). Use só as cores desta
tabela, sem antisserrilhado nem transparência parcial (alfa 0 ou 255). A pasta tem
`.gdignore`: a Godot não importa esses PNGs; quem lê é o compilador.

Depois de pintar:

```
godot --headless --path . -s tools/mapa/compilar.gd
```

Isso valida as camadas e grava `data/mapa/<regiao>.res` (versionar junto). O CI roda com
`-- --check` e falha se houver erro ou se o `.res` estiver desatualizado. A fonte da verdade
das cores é `src/shared/map_palette.gd`.

## chao.png (obrigatória, opaca)

| Cor | Chão |
| --- | --- |
| `#74a84a` | grama |
| `#3e6630` | chão da floresta |
| `#c8a064` | trilha de terra |
| `#b8b4a8` | calçamento |
| `#4a86c8` | água (bloqueia) |

## objetos.png (obrigatória; transparente = sem objeto)

| Cor | Objeto |
| --- | --- |
| `#2e5a2a` | carvalho (bloqueia) |
| `#1e4a2a` | pinheiro (bloqueia) |
| `#8a5a2a` | árvore frutífera (bloqueia) |
| `#6a9a3a` | arbusto |
| `#a04a7a` | arbusto frutífero |
| `#2a4a8a` | poço (bloqueia) |
| `#b04a36` | casa: pinte o bloco 2×2 inteiro, no mesmo nível |

Nada de objeto sobre água.

## altura.png (obrigatória)

Cinza puro (R = G = B) em degraus de 32: `#000000` nível 0, `#202020` nível 1,
`#404040` nível 2... até `#e0e0e0` nível 7. Entre níveis diferentes o jogo levanta um
paredão; só se passa por escada (ver `entidades.json`).

## zonas.png (opcional)

| Cor | Zona |
| --- | --- |
| `#000000` | nenhuma |
| `#e0c060` | Vila de Pedravale (zona segura) |
| `#90d070` | Orla das Raízes |
| `#407030` | Floresta das Bruxas |
| `#204030` | Pinheiral das Cinzas |
| `#d0b070` | Campos e Rio Claro |
| `#a09080` | Colinas do Norte |

## densidade.png (opcional)

Canal vermelho de 0 a 255: máscara pintada à mão para o diretor de spawn (0 = nada nasce).
O compilador sorteia as âncoras de spawn (Poisson disk por categoria) só onde há zona com
tabela em `SpawnTables.ZONES` (Orla das Raízes, Floresta das Bruxas, Pinheiral das Cinzas) e densidade acima de 0;
quanto maior o valor, mais âncoras ficam. Ninhos e animais grandes ficam a 4+ tiles de
trilha. Em Pedravale a vila, os campos e as colinas estão em 0 (nada nasce ali).

## entidades.json

O que não é tile, com coordenadas `[x, z]`:

- `nascimento` e `mestre`: em tile de calçamento sem objeto.
- `escadas`: `{"tile": [x, z], "sobe": "n" | "s" | "l" | "o"}`. O tile fica no nível de
  baixo; o vizinho para onde sobe está 1 nível acima e o oposto no mesmo nível.
- `casas`: `{"tile": [x, z], "fachada": "n" | "s" | "l" | "o"}` (canto superior esquerdo).
- `aldeoes`: `{"tipo": "...", "casa": [x, z], "rota": [[x, z], ...]}` em tiles andáveis.
- `ninhos_lobo`: lobo de ponto fixo, em chão da floresta sem objeto. Pedravale não usa (os
  lobos vêm do diretor de spawn); fica para o mapa de teste e para chefes.
- `animais`: `{"especie": "...", "tile": [x, z]}`, animal de ponto fixo em tile andável. Mesmo
  uso dos ninhos.

## Pedravale (600 × 480)

O primeiro blockout saiu de `tools/mapa/gerar_pedravale.py` (roteiro em
`docs/design/regiao-inicial.md`); daqui em diante as camadas se editam à mão. Rodar o gerador
de novo sobrescreve essas edições. O centro da vila (praça, casas, platô, lago) é o mapa
antigo, que continua inteiro em `tests/fixtures/mapas/antigo/` como mapa dos testes de jogo.

## O que o compilador recusa

Cor fora da paleta, camadas de tamanhos diferentes, casa que não é um bloco 2×2 no mesmo
nível, objeto sobre água, escada sem o desnível certo, entidade fora do chão exigido ou em
tile bloqueado, e ninho, aldeão ou Mestre inalcançáveis a pé a partir do nascimento.
Bolsões andáveis isolados (grama cercada de árvores) só geram aviso.
