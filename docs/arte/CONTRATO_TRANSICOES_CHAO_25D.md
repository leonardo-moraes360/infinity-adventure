# Contrato de Volumetria 2.5D e Transições de Chão (Síntese 5 · 72 ppu)

Decisão arquitetural e visual adotada para os tiles de terreno de **Magicless: After Effect**
(`assets/art/tiles/`, `src/world/ground.gdshader`, `src/world/world_visuals.gd` e
`tools/art/cenario_sec3_img2tile.py`), sintetizando:

- **Arte pintada em pixel art (`image-generator`) + Image Quilting por Corte de Mínimo Erro (DP)**: riqueza pictórica de RPG 2.5D (*Octopath Traveler / Sea of Stars*) sem borrão, sem crossfade lamacento e matematicamente toroidal em X/Y e entre variações `_1/_2/_3`.
- **Relação física entre materiais**: máscara binária seguindo a estrutura real de cada material (lajes inteiras na pedra, tufos na grama), brilho direcional alto-esquerda no lábio superior e sombra projetada com atenuação de brilhos (*highlight dampening*) na camada inferior.
- **Perspectiva top-down 3/4** (*Slynyrd Pixelblog #20 — Top-Down Tiles*): extensão arredondada por distância euclidiana, face frontal Sul mais espessa (câmera frontal a 35°) e leitura figura-fundo limpa.

---

## 1. Decisão: Sistema Híbrido (Shader 8-Vizinhos + 4 Tiles Intermediários)

Em vez de manter um *blob-autotile* manual de 47 peças por par de materiais (`47 × 10 pares = 470 tiles`), adotamos uma **arquitetura híbrida** com **zero draw calls extras** (1 `MultiMesh` por textura de chão):

1. **15 tiles base volumétricos (`72×72 px` = `1×1 m` @ `72 ppu`)** — 5 tipos × 3 variações (`base`, `_2`, `_3`), gerados via `image-generator` e costurados em grade `72 ppu` por corte DP de mínimo erro (Programação Dinâmica) com moldura perimetral compartilhada de `10 px` entre `_1/_2/_3`.
2. **4 tiles intermediários de continuidade (`72×72 px` @ `72 ppu`)** — gerados via `image-generator` + corte DP toroidal:
   - `trans_margem_agua.png` (+ `_n.png`): barranco úmido, terra molhada, seixos de rio e musgo — ativado automaticamente onde **qualquer terreno sólido** encontra `AGUA`.
   - `trans_borda_pedra.png` (+ `_n.png`): lajes soltas afundadas em terra/cascalho com tufos entre juntas — usado na faixa de transição de `PEDRA`.
   - `trans_borda_trilha.png` (+ `_n.png`): terra arenosa com cascalho fino e tufos esparsos — usado na faixa de transição de `TRILHA`.
   - `trans_borda_grama.png` (+ `_n.png`): turfa musgosa mista com humus e folhas secas — usado na transição entre `GRAMA` e `FLORESTA`.
3. **Shader espacial 2.5D (`src/world/ground.gdshader`)** com leitura completa dos **8 vizinhos** (`W, E, N, S` + `NW, NE, SW, SE`), máscara binária guiada pelo material, espessura frontal Sul em 3/4, catch-light alto-esquerda e sombra projetada na camada inferior.

---

## 2. Hierarquia Física de Camadas (`WorldVisuals.GROUND_PRIORITY`)

| Prioridade | Material | Relação física nas transições |
|---|---|---|
| `0` | **Água (`AGUA`)** | Bacia mais baixa. Recebe sombra projetada dos barrancos ao Norte/Oeste/Noroeste, faixa rasa turquesa (`#6f8aa6`) e espuma animada em pixel art (`#a8b4bc`). |
| `1` | **Floresta (`FLORESTA`)** | Humus profundo com musgo e folhas caídas. Fica abaixo da grama de clareira e da trilha; projeta barranco úmido (`trans_margem_agua`) sobre a água. |
| `2` | **Trilha (`TRILHA`)** | Terra batida **levemente rebaixada** pelo pisoteio/carroças. Fica abaixo da grama que cresce sobre suas margens, e acima do humus/água. |
| `3` | **Grama (`GRAMA`)** | Turfa temperada que **cresce por cima** das bordas da trilha rebaixada e da floresta, projetando tufos serrilhados com catch-light alto-esquerda e sombra sobre a terra/humus. |
| `4` | **Calçamento (`PEDRA`)** | Lajes irregulares elevadas de Pedravale. Fica acima de todos os solos; a máscara guiada pela luminância faz **lajes inteiras** avançarem enquanto juntas escuras recuam primeiro. |

---

## 3. Codificação dos 8 Vizinhos (`WorldVisuals` → `ground.gdshader`)

Cada instância do `MultiMesh` carrega `INSTANCE_CUSTOM = Color(W, E, N, S)` e `COLOR = Color(NW, NE, SW, SE)`:

| Valor | Em terreno sólido (`1..4`) | Em água (`0`) |
|---|---|---|
| `0.00` | Mesma prioridade (ou desnível/escada) | Vizinho de água |
| `0.25` | Vizinho **superior** → ativa **sombra projetada** (`cast_shadow_from_nw`) e **atenuação de brilhos** no material inferior | — |
| `0.50` | Vizinho de **terra inferior** → ativa avanço orgânico com `trans_*`, máscara de material, catch-light e chanfro 2.5D | — |
| `1.00` | Vizinho de **água** → ativa `trans_margem_agua`, barranco úmido (`roughness=0.68`) e face vertical Sul mais espessa | Vizinho de **terra** → ativa água rasa, espuma animada e sombra do barranco |

---

## 4. Pipeline e Validação Obrigatória

- **Produção:** [cenario_sec3_img2tile.py](file:///home/leonardo/workspace/pessoal/infinity-adventure/tools/art/cenario_sec3_img2tile.py) (downscale core-median → quantização estrita `paleta_itens.gpl` → costura DP toroidal + enxerto perimetral `_2`/`_3` → limpeza de órfãos → normal map OpenGL `_n.png`).
- **`pixely v0.4.0`:** 19/19 tiles aprovados em `pixely checar --tipo tile --realismo realista --paleta docs/arte/itens_v2/paleta_itens.gpl --normal-map` (`fails=[]`, `fora_cores=0`, `normal_map.valido=true`) e `pixely revisar --realismo realista` (`0 defeitos confirmados`).
- **Godot 4.7.2:** [test_cenario_sec3.gd](file:///home/leonardo/workspace/pessoal/infinity-adventure/tests/test_cenario_sec3.gd) valida os 19 pares (`72×72`, alfa 255, `_n` volumétrico), hierarquia `GROUND_PRIORITY`, `GROUND_TRANSITIONS`, `SHORE_TEXTURE` e compilação limpa de `ground.gdshader` com `MultiMesh` de 8 vizinhos.
- **Pranchas:** [prancha_sec3_chao.png](file:///home/leonardo/workspace/pessoal/infinity-adventure/docs/arte/cenario/sec3/prancha_sec3_chao.png) e [prancha_sec3_transicoes.png](file:///home/leonardo/workspace/pessoal/infinity-adventure/docs/arte/cenario/sec3/prancha_sec3_transicoes.png).


## 7. Extensão 2.5D de Relevo (Seção 4 — `paredao`, `beirada` e Sombra de Pé de Paredão)

Para que o chão 2.5D se conecte volumetricamente aos desníveis do terreno (`WorldLayout.LEVEL_HEIGHT`), a Seção 4 estende o mesmo contrato de 8 vizinhos com **3 camadas integradas em `72 ppu`**:

1. **Materiais Triplanares `144×144` (`2×2 m @ 72 ppu` + `_n.png` OpenGL):**
   - `assets/art/cenario/paredao.{png,_n.png}`: barranco estratificado de terra úmida, raízes pendentes, pedras incrustadas e musgo em fendas (costura toroidal DP sem emenda).
   - `assets/art/cenario/beirada.{png,_n.png}`: tufos salientes de grama e musgo com raízes e sombra inferior.
   - Registrados em `PixelTextures.ART_PPU_OVERRIDES` (`"paredao": 72.0`, `"beirada": 72.0` → `uv1_scale = 0.5`).
2. **Coroamento 3D Saliente com Sombra Real (`WorldVisuals._build_cliffs_and_stairs`):**
   - `Beirada` usa `BoxMesh(1.0, 0.12, 0.18)` avançado `+0.045` sobre a face do paredão com `SHADOW_CASTING_SETTING_ON`, projetando sombra real sobre a faixa superior do `Paredao`.
3. **Sombra de Pé de Paredão + AO 360° (`_edge_code = 0.35` em `ground.gdshader`):**
   - Quando `WorldLayout.level(nx, nz) > WorldLayout.level(x, z)` (vizinho elevado sem escada), `_edge_code` retorna `0.35` em terra (ou `1.0` em água).
   - No shader `ground.gdshader`:
     - Bordas `W / N / NW` com código `0.35` projetam **sombra longa direcional 2.5D** (`reach = 0.40`, atenuação `0.58`) no pé do paredão;
     - Todas as 8 direções com código `0.35` aplicam **oclusão ambiental de contato** (`reach = 0.15`, atenuação `0.72`), ancorando a parede vertical ao piso em qualquer orientação.
- **Prancha 2.5D:** [prancha_sec4_relevo_25d.png](file:///home/leonardo/workspace/pessoal/infinity-adventure/docs/arte/cenario/sec4/prancha_sec4_relevo_25d.png).
