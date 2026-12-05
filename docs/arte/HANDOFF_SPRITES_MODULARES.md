# Handoff — Avaliação de Padrões de Pixel Art Modular (Vagantes / Personagens)

- **Data:** 2026-12-05
- **Base analisada:** `main` (`6877957`), cobrindo o histórico de arte modular dos Vagantes (`98f6cf0`, `2b8956b`, `2e47b29`)
- **Documentos relacionados:** [CONCEITO_ADOTADO.md](CONCEITO_ADOTADO.md) · [CONTRATO_DE_SPRITES.md](CONTRATO_DE_SPRITES.md) · [BOM_DE_ARTE.md](BOM_DE_ARTE.md) · [GUIA_DE_ESTILO.md](GUIA_DE_ESTILO.md)

---

## 1. Contexto e objetivo

Avaliação técnica de dois tópicos de referência do Reddit sobre pixel art modular em jogos/Godot, cruzando os padrões discutidos com os problemas enfrentados na implementação inicial do sistema modular dos Vagantes (Síntese 5):

1. **r/gamedev (`1lrcttb`)** — [*How modular can you make pixel art to reduce re-work?*](https://www.reddit.com/r/gamedev/comments/1lrcttb/how_modular_can_you_make_pixel_art_to_reduce/)
   - **Padrões discutidos:**
     - **Camadas alinhadas (*paperdoll* / estilo LPC):** spritesheet completa para corpo-base (M/F) + spritesheets perfeitamente alinhadas por roupa/equipamento.
     - **Partes modulares do corpo:** sheets separadas para cabeça, tronco+braços, pernas e armas.
     - **Palette swaps:** reutilização de forma/animação trocando rampas de cor.
     - **Redução de direções e quadros:** poucas animações e espelhamento horizontal (ex.: 2 diagonais isométricas espelhadas para 4 direções).
     - **Alerta contra rig esquelético 2D em pixel art:** o principal comentário técnico (`u/3tt07kjt`) destaca que anexar partes modulares de pixel art em um rig 2D é extremamente trabalhoso na prática (*"an utter pain in the ass"*) e sugere **rig esquelético 3D** (mesmo estilizado ou pré-renderizado) quando há muitas combinações de classes e equipamentos.
2. **r/godot (`1lovb3i`)** — [*Finally figured out how to add clothing and moving toys to my kittens game!*](https://www.reddit.com/r/godot/comments/1lovb3i/finally_figured_out_how_to_add_clothing_and/) (`u/mellowminx_`)
   - **Padrões discutidos:**
     - **Um nó `AnimatedSprite` separado por slot** (camisa, chapéu etc.), com todas as sheets compartilhando layout, quantidade e tamanho de frames, sincronizando o índice do frame quando o corpo-base muda.
     - **Instanciação independente no Godot:** duplicar `SpriteFrames` **e** cada `AtlasTexture` internamente ao trocar a textura do atlas, evitando vazar roupa entre instâncias.
     - **Base em escala de cinza + tint em runtime** (balão) e **highlight em sprite separado** que não rotaciona com o objeto (balão / Magic 8 Ball).
     - **Frame com margem folgada centralizada** (novelo + fio em sheets alinhadas) para não cortar anexos na borda nem deslocar ao espelhar.

---

## 2. Veredito resumido

**Na maior parte, os padrões dos dois posts NÃO evitam os problemas que tivemos inicialmente:**
- Nós **já usamos** o padrão central dos dois posts (*camadas alinhadas em spritesheets do mesmo grid*: `88×128`, 51 quadros em `assets/art/personagens/vagantes/modulares/{m,f}/`).
- Adotar o padrão de **múltiplos nós `AnimatedSprite3D` empilhados** (Post 2) **criaria problemas novos** no nosso renderer 3D HD-2D com `sprite_lit.gdshader` (`depth_draw_opaque`, `shadow_push`, câmera inclinada a 35°).

Por outro lado, **3 lições práticas** dos posts atacam diretamente dores reais do pipeline atual e orientam a escala para 6 classes × 8 direções × equipamentos.

---

## 3. Arquitetura atual e problemas iniciais mapeados

### Arquivos-chave no estado atual
- **Composição de camadas no cliente:** `src/client/sprite_sheet.gd` (`compose_layers`, `_recolor`, `apply_layers`)
- **Seleção de camadas e empunhadura:** `src/entities/player.gd` (`vagante_modular_layers`, `layers_for`, `_apply_class_sprite`)
- **Shader de billboard iluminado:** `src/client/sprite_lit.gdshader` (`depth_draw_opaque`, `shadow_push`, `normal_tex`)
- **Rig 2D por recorte de conceito (cutout FK + normal volumétrico):** `tools/art/vagante_rig.py`, `tools/art/vagante_anims.py`
- **Pipeline 3D SDF anterior (8 direções + normal OpenGL):** `tools/art/rig3d.py`
- **Testes de regressão da arte modular:** `tests/test_vagantes_art.gd`

### Matriz: Problema inicial × Padrões dos posts

| Problema enfrentado (`98f6cf0`, `2b8956b`, `2e47b29`) | Padrão nos posts | Evita? | Análise técnica |
| --- | --- | --- | --- |
| **Furos ao desequipar, vazamento de capote em `calcas` e empunhaduras incompatíveis** (`bracos_academia` alto vs `bracos_trincheira` baixo → obrigou `arma_porrete_alto.png`, `arma_cajado_baixo.png`, `_inpaint_staff_behind_hand`, `_inpaint_leg_behind_coat` e polígonos manuais em `_classify_pixel`) | Camadas alinhadas (Posts 1 e 2) / Rig 3D (Post 1) | **Camadas 2D: NÃO**<br>**Rig 3D: SIM** | Camadas alinhadas só evitam duplicação de armas se todos os sets obedecerem estritamente à **mesma pose e posição de mão canônica**. Em rig 3D, a arma vai em socket da mão, malhas são independentes (zero furos/inpainting) e o Z-buffer resolve oclusão. |
| **Z-order incorreto entre camadas e FX visível desarmado** (`2b8956b`) | Nós `AnimatedSprite` separados por slot (Post 2) | **Não serve para o nosso 3D HD-2D** | Em 2D puro facilita `visible = false` e `z_index` por direção. Em 3D com `AnimatedSprite3D` + `sprite_lit.gdshader` (`depth_draw_opaque` + `shadow_push`), empilhar 6–7 billboards causa z-fighting, parallax em câmera 35°, sombra projetada duplicada e auto-sombreamento. Nossa composição em textura única (`compose_layers`) já evita isso e não sofre do bug de `SpriteFrames.duplicate(true)`. |
| **Normal maps com tamanho incompatível (`4488×128`) ou volume chapado** (`2b8956b`, `2e47b29`) | Highlight separado (Post 2) / Pipeline 3D (Post 1) | **Post 2: NÃO**<br>**Pipeline 3D: SIM** | Highlight separado só funciona em 2D *unshaded*; não substitui normal map OpenGL (+Y up) com sol + lanternas. Pipeline 3D gera normais volumétricas corretas por membro em 8 direções automaticamente. |
| **Cortes na borda `88×128`** em `club_arc` e `dodge_dust` (`2e47b29`, `test_nenhum_quadro_dos_vagantes_corta_na_borda_88x128`) | Frame com folga centralizada e camada de anexo separada (Post 2 — *Yarnball*) | **SIM (parcialmente)** | Aumentar o frame de todas as camadas infla memória (51 quadros × camadas × direções). O melhor aproveitamento é **separar FX em nó/sprite de VFX próprio**, fora do grid `88×128` de armadura. |
| **Complexidade do rig 2D de cutout + explosão combinatória** (6 classes × 2 sexos × 8 direções × armaduras na `BOM_DE_ARTE.md`) | Evitar rig 2D de pixel art; usar *palette swaps*, menos direções/espelhamento ou rig 3D único (Post 1) | **SIM** | Confirma o gargalo real sentido em `vagante_rig.py`. Escalar recorte/máscara/inpainting 2D para 8 direções e múltiplas classes multiplica trabalho manual e fragilidade. |

---

## 4. Recomendações acionáveis (próximos passos)

### O que ADOTAR (curto prazo, sem refazer o renderer)
1. **Padronizar pose/âncora de mão canônica entre sets de braços:** fazer `bracos_trincheira`, `bracos_academia` e futuros sets compartilharem a mesma posição de pulso nas animações para eliminar variantes duplicadas (`arma_porrete_alto`, `arma_cajado_baixo`) e o acoplamento `bra_set -> arma` em `src/entities/player.gd`.
2. **Desacoplar FX (`fx_sem_graca`, `fx_com_graca`, `club_arc`, `dodge_dust`, `staff_pulse`) das sheets de armadura `88×128`:** renderizar VFX de golpe/esquiva como sprite/partícula própria no cliente. Elimina cortes de borda sem aumentar o canvas das roupas e impede FX de aparecer desarmado.
3. **Reativar *palette swaps* (preferencialmente via LUT no shader em GPU):** hoje `_recolor` roda em CPU pixel a pixel (`src/client/sprite_sheet.gd`) e está desativado para Vagantes Síntese 5 (`src/entities/player.gd:3376`). Isolar rampas remapeáveis (`pele`, `cabelo`, `iris`, `metal`, `cristal`, como previsto em `CONCEITO_ADOTADO.md` §5 e `BOM_DE_ARTE.md` `EQ-01`/`EQ-02`/`EQ-08`) reduz drasticamente o número de sheets necessárias.

### O que NÃO adotar
- **Não** substituir `SpriteSheet.compose_layers` por múltiplos nós `AnimatedSprite3D` empilhados por slot (padrão do Post 2), devido a z-fighting, sombras duplicadas e `depth_draw_opaque` em `src/client/sprite_lit.gdshader`.

### Decisão arquitetural em aberto (antes de escalar para 8 direções × 6 classes)
Antes de expandir o pipeline de `tools/art/vagante_rig.py` para todas as classes e 8 direções, decidir entre dois caminhos sustentáveis (conforme alerta do Post 1):
- **Opção A — Reduzir escopo 2D (estilo LPC enxuto):** desenhar **5 direções** (`s`, `sl`, `l`, `nl`, `n`) e espelhar as outras 3 (`so`, `o`, `no`) invertendo o canal R do normal map no shader; manter pose de braço única e variar a maioria dos equipamentos por *palette swap* + poucas silhuetas-chave.
- **Opção B — Retomar pipeline 3D-para-pixel-art (evolução de `tools/art/rig3d.py`):** modelagem/rig único 3D estilizado + render quantizado na paleta mestre com normal buffer OpenGL nativo. Resolve na raiz 8 direções, oclusão de camadas, empunhadura por socket e normal maps, exigindo investimento inicial no shader/render para atingir a leitura pictórica do Síntese 5.

---

## 5. Benchmark Empírico: 20 Jogos de Pixel Art (REA + Forense de Assets)

- **Ferramenta instalada e usada:** `rea@7.0.0` (`rea-agents`, via `npm install -g rea-agents@latest`), executada com `rea inspect-artifact` em todos os 20 repositórios (+ APK do jogo Godot) e `rea analyze-javascript-application --semantic-analysis structure-only` nos jogos JS/TS (`BrowserQuest`, `LPC Generator`, `PokeRogue`), complementada por inspeção direta de PNGs, JSON/XML/CFG/LUA e código de renderização.
- **Escopo dos 20 jogos:** 10 jogos/geradores com foco em *paperdoll* e equipamento modular (Grupo A) + 10 jogos de referência em roguelike, ação, estratégia tática, plataforma e engines (Grupo B), abrangendo C++/SDL/SFML, C#/Robust, Java/LibGDX/Arc, JS/TS/Phaser, Python/Pygame e Godot 4.

### 5.1 Tabela consolidada dos 20 jogos

| # | Jogo (Engine) | Modularidade | Composição em runtime | Quantidade (amostra inspecionada) | Camadas / Z-order | Animação (dirs, frames, técnica) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **Flare RPG** (C++/SDL) | Paperdoll modular por slot; **3D pré-renderizado** em sheets alinhadas (`128×128`) | Draw sequencial por slot consultando tabela de Z-order **por direção** (`hero_layers.txt`) | 163 PNGs (`6144×6144` atlases); ~15.636 cores (3D sem quantização) | 7 slots: `main`, `feet`, `legs`, `hands`, `chest`, `off`, `head` — `main`/`off` trocam de profundidade nas 8 direções | **8 direções**; `stance` 4q (`back_forth` 800 ms), `run` 8q (533 ms), `swing`/`cast`/`shoot` 4q (400 ms), `block`/`hit` 2q |
| 2 | **Dungeon Crawl Stone Soup** (C++) | Paperdoll modular extremo (`rltiles/player/`) + transformações que ocultam slots | Empilhamento em memória (`dolls_data` em `tiledoll.cc`) numa ordem fixa de slots | 1.234 PNGs (`32×32`); med. **9 cores** (p90: 23); alfa binário (114/120) | ~13 slots: `SHADOW`, `HALO`, `BASE`, `CLOAK`, `BOOTS`, `LEG`, `BODY`, `ARM`, `HAND1`, `HAND2`, `HAIR`, `BEARD`, `HELM`, `DRCWING` | **1 direção** (roguelike por turnos), sprites estáticos compostos instantaneamente |
| 3 | **Space Station 14** (C#/Robust) | Paperdoll **RSI** (`meta.json` + PNGs por estado `equipped-*` / `inhand-*`) + **StencilMask** | Camadas dinâmicas mapeadas por `LayerMap` (`ClientClothingSystem.cs`), com máscara de recorte por silhueta | 4.126 PNGs + 690 `.rsi` (`32×32`/`64×64`); med. **10 cores** (p90: 34) | ~12+ camadas: espécie/corpo, `StencilMask`, jumpsuit, outerClothing, gloves, shoes, mask, eyes, ears, head/helmet, back, `inhand-left`/`right` | **4 direções** nativas declaradas por estado no `meta.json`; foco em estados visuais/equipáveis, poucos frames de walk |
| 4 | **The Mana World** (C++/XML) | Paperdoll XML por item (`<imageset>` + `<action>` + `offsetX/Y`) + canais de recolor (`\|W`) | Renderização sincronizada de spritesheets independentes por slot no cliente | 590 PNGs + 756 XMLs (`64×64` equipamento); med. 50 cores | Corpo-base, cabelo, chapéu, torso, calça, botas, arma, escudo, asas/amuleto; `offsetX/Y` por ação (ex.: `sit` desloca `offsetY=8`) | **4 direções** (`down`, `left`, `up`, `right`); ações `stand`, `walk`, `sit`, `attack`, `dead`; sequências declarativas (`delay=75 ms`) |
| 5 | **Stendhal** (Java) | Paperdoll 9 camadas + recolor por slot (`OutfitColor`) | **Pré-composição em cache** (`CompositeSprite.java` mescla camadas estáticas numa imagem só) | 751 PNGs (`144×256` = grid 3×4 de `48×64`); med. **21 cores**; alfa binário (111/120) | 9 diretórios fixos: `body`, `dress`, `head`, `mouth`, `eyes`, `hair`, `mask`, `hat`, `detail` | **4 direções** × 3 frames por linha (`48×64`), walk simples em ping-pong |
| 6 | **BrowserQuest** (JS/Canvas — *REA JS*) | Modularidade mínima eficaz: **armadura** (substitui corpo inteiro) + **arma** separada | Draw direto no `<canvas>` (`renderer.js`: `drawEntity` desenha sombra → armadura → arma) | 236 PNGs (`32×32` em 3 escalas `1x/2x/3x`); med. **10 cores** (p90: 30) | 3 camadas: `shadow` fixa + `armor` + `weapon` (mesmo grid `32×32` e mesmas linhas de animação) | **3 direções desenhadas** (`right`, `up`, `down`) + **`flipSpriteX`** para esquerda; `atk` 5q, `walk` 4q, `idle` 2q |
| 7 | **LPC Character Generator** (JS/Canvas — *REA JS*) | Referência máxima de paperdoll 2D: 614 definições JSON, 5 tipos de corpo + dezenas de variantes de cor | Ordenação por `zPos` numérico (`chargen.js`) e bake em canvas único (`832×2944` ou `832×1344`) | 9.729 PNGs (`64×64`/frame); med. **6 cores/camada**; **100% alfa binário** | ~30+ camadas com `zPos` explícito (ex.: `60` arms, `70` gloves, `75` ring, `>=140` arma/sobreposição); mesma peça pode ter `layer_1` atrás e `layer_2` na frente | **4 direções** (`up`, `left`, `down`, `right`); spellcast 7q, thrust 8q, walk 9q, slash 6q, shoot 13q, hurt 6q |
| 8 | **Cataclysm: DDA — Ultica** (C++/JSON) | Overlays modulares massivos para roupas, armas empunhadas, mutações e variantes contextuais (`layering.json`) | Composição em runtime orientada a JSON (`cata_tiles.cpp`) com `layer` + `offset_x/y` por contexto | 14.455 PNGs (`32×32`, `32×36`, `32×48`, `64×64`, `96×96`); med. **8 cores** (p90: 48) | Corpo humano (`32×36`/`32×48`) + dezenas de overlays de roupa/arma + sombras separadas (`shadow_*`) + `layering.json` para props | **1 direção** (roguelike) com múltiplos tamanhos de canvas por categoria (humano, alto, grande, gigante) |
| 9 | **Cendric** (C++/SFML) | Paperdoll side-view de equipamento sobre corpo-base com mesma grade de animação | Sprites sincronizados por slot no `LevelMainCharacter` + color tint de dano/buff | 230 PNGs (201 equipamentos; `2040×120` = strip de `120×120` e `150×200`); med. **7 cores** (p90: 22) | 5+ slots: corpo, `back` (capa/asas com tiers `t1..t3`), torso/armadura, cabeça, arma | **1 direção lateral + espelhamento**; animações de combate/plataforma sincronizadas entre corpo e equipamento |
| 10 | **Tuxemon** (Python/Pygame) | Spritesheets completas por personagem/monstro + composição em grupos `LayeredUpdates` | `DirtySprite` + `SurfaceAnimation` (`sprite.py`); troca de paleta/superfície por cena | 983 PNGs (`128×88`, `128×64`); med. **19 cores** (p90: 37); **100% alfa binário** (120/120) | Separação rígida entre overworld (4 dirs) e batalha (front/back + ícones/efeitos separados) | **4 direções** no mapa (3–4 frames de walk); batalha com poucos frames + tweens de movimento |
| 11 | **Shattered Pixel Dungeon** (Java/LibGDX) | **Modularidade por linhas no mesmo atlas**: cada tier de armadura é uma linha da mesma sheet do herói (`HeroSprite.java`) | `TextureFilm` recorta a linha do tier atual (0 custo de composição; VFX via partículas `Emitter`) | 78 PNGs (`12×15`/frame em sheets `256×16`/`256×32`); med. **28 cores** | **1 camada de corpo** (armadura já pintada na linha do tier) + camadas separadas de `Emitter`/halos/buffs (`CharSprite.java`) | **1 direção + flip horizontal**; 21 quadros cobrem **8 ações**: `idle` 2q (1 fps), `run` 6q (20 fps), `die` 5q, `attack` 4q (15 fps), `operate` 2q, `fly` 1q, `read` 2q |
| 12 | **Mindustry** (Java/Arc) | **Composição procedural por sub-peças + build-time baking** (`ImagePacker.java`) | Montagem em runtime por peça (`-base`, `-leg`, `-joint`, `-foot`, arma) + contorno gerado no build | 433 PNGs (`96×96`/`128×128`); med. **3 cores/peça** (p90: 5); 57 camadas especiais | 6 tipos de camada: corpo, partes móveis (`-leg`/`-joint`), **`-cell`** (máscara de cor do time), **`-heat`** (emissivo), **`-outline`** (auto-gerado no build), sombra | **Rotação contínua/procedural (IK de pernas)** em vez de sprites pré-desenhados por direção |
| 13 | **The Battle for Wesnoth** (C++/WML) | Sem paperdoll; **palette swap de time via chave magenta** (`team-colors.cfg`, 4 cores base) + variações de estado | WML declarativo compõe sprite principal + `[halo]` + `[missile]` + transformações `~CROP`/`~RC` | 1.189 PNGs (`72×72`, `120×100`); med. **35 cores** (p90: 46); alfa parcial nas sombras embutidas | 1 sprite principal + camadas declarativas de `halo`/projétil/aura | **2 direções isométricas (`se`, `ne`) + flip horizontal** → 4–6 direções; **durações assimétricas por frame** (`[400,600,900,300,250]` ms) e idle ferido (`WOUNDED_UNIT`) |
| 14 | **PokeRogue** (TS/Phaser — *REA JS*) | Sem paperdoll; **palette swaps de variantes Shiny** em runtime (`variantData`, `populateVariantColors`, `variantColorCache`) | Atlas + cache de variantes recoloridas por shader/canvas (`char-sprite.ts`, `pokemon.ts`) | Sprites em submódulo externo; REA JS analisou toda a árvore TS/Phaser | Sprite base + camada de VFX de golpe/status + overlay de UI | **2 vistas** (frente/costas) em batalha, animação idle em loop + tweens de ataque/dano |
| 15 | **SuperTux** (C++) | Sheets completas por estado/power-up (`small`, `big`, `fire`, `ice`), sem paperdoll | Motor `.sprite` seleciona ação por nome + `hitbox` por ação | 386 PNGs (`64×80`, `48×48`); arte moderna pintada (~743 cores, alfa parcial) | 1 camada de personagem por estado + tiles/parallax separados | **2 direções** (alguns desenhados `left`/`right`, outros espelhados); walk 8q (14 fps), jump 4q (20 fps), squished 1q |
| 16 | **Widelands** (C++/Lua) | Sem paperdoll; **máscara de cor do jogador (`_pc.png`)** espelhando quase toda sheet | Engine compõe `sprite.png` + `sprite_pc.png` usando `hotspot` (pivô) declarado em `init.lua` | 3.623 PNGs (sendo **1.757 `_pc.png`** — ~48,5%); `27×48` a `57×112` | 2 camadas por entidade: albedo + `_pc.png` (player color mask) | **6 direções** (`directional = true`), `walk` e `walkload` com **10 frames a 10 fps** em grade 4×3 |
| 17 | **Valyria Tear** (C++/Lua) | Sheets completas por personagem; **resolução dupla** (mapa compacto vs batalha detalhada) | Descritores `.lua` definem grade (`rows`/`columns`) e duração em ms por frame | 124 PNGs (`64×64` mapa, `38×110` / `192×256` batalha); med. **38 cores** (p90: 118) | 1 camada de personagem + VFX de batalha separados | **4 direções** no mapa; batalha lateral com `attack` 5q (75 ms/frame), `dead` 1q |
| 18 | **Frogatto** (C++/FFL) | Sem paperdoll; **atlas empacotados `512×512`** com `rect` variável por animação + fundo chroma-key | Engine recorta cada `rect` do atlas e remove chroma-key no load | 25 atlases (`512×512`); med. **27 cores** (p90: 64); 22/25 opacos (chroma-key) | 1 camada de personagem + objetos/VFX independentes | **1 direção + flip**; referência em **animação rica**: `stand` 11q + variante blink 11q (`32×33`), `stand_to_walk` 2q, `walk` 12q (`48×48`), `run` 12q, `skid` 5q, `turn_whilst_running` 7q, `fall` 12q, `land` 2q |
| 19 | **Minicraft+** (Java) | **Atlas indexado + recoloração de 4 tons em runtime** (`Color.java`) + itens empunhados/chapéus | Blit direto de tiles `8×8`/`16×16` remapeando 4 cores por sprite em tempo real | 457 PNGs (`16×16`, `8×8`); med. **3 cores** (p90: 11); **0% alfa parcial** | Base + item empunhado + partículas/efeitos separados | **4 direções** (2 frames de walk por direção, espelhamento em laterais) |
| 20 | **Dupot Little Adventure** (Godot 4 — *REA APK*) | Sem paperdoll; **sheets separadas por ação** com **canvas mais largo só no ataque** (`64×32` vs `32×32`) | `AnimatedSprite2D` + `AtlasTexture` no `.tscn`, com `shadow.png` e `slash.png` em nós separados | 284 PNGs (`32×32`, `40×40`, `64×32`, `160×32`); med. **8 cores** (p90: 20); 115 `.tscn`, 191 `.gd` | 3 camadas: `shadow.png` + corpo `AnimatedSprite2D` + `slash.png` (VFX de golpe separado) | **3 direções desenhadas** (`down`, `up`, `right`) + **flip horizontal** para esquerda; `idle` 4q, `walk` 4q, `attack` 6q (`64×32`) |

---

### 5.2 Padrões recorrentes descobertos nos 20 jogos (os 5 eixos)

1. **Modularidade — A "Lei da Resolução × Modularidade":**
   - Nenhum dos 20 jogos faz **paperdoll 2D desenhado à mão com >4 direções + alta resolução (>72 px) + poses diferentes por armadura**.
   - Todos os paperdolls 2D puros que escalam para dezenas/centenas de itens (DCSS, SS14, LPC, CDDA, Stendhal, Mana World, BrowserQuest) operam em **`32×32` a `64×64`** com **1 a 4 direções** e **pose rigorosamente congelada** no corpo-base.
   - O **único** jogo da amostra com paperdoll em **8 direções e `128×128`** (**Flare RPG**) só conseguiu sustentar isso usando **modelos 3D pré-renderizados** (não pixel art desenhada à mão).
   - Onde a arte é detalhada e manual (**Wesnoth, Frogatto, Valyria Tear**), os jogos abandonam o paperdoll granular e usam **palette swap** (Wesnoth magenta-key, Widelands `_pc.png`, PokeRogue `variantData`) ou **tier-por-linha** (Shattered PD).

2. **Composição — Cache pré-composto vs Draw em camadas vs Máscaras:**
   - **Cache pré-composto** (Stendhal `CompositeSprite`, LPC canvas bake — exatamente o que fazemos em `SpriteSheet.compose_layers`) vence quando o sprite precisa passar por um **shader único** (como nosso billboard 3D + `sprite_lit.gdshader`).
   - **Tabela de Z-order por direção** (Flare `hero_layers.txt`) ou **`zPos` por subcamada frente/trás** (LPC `layer_1`/`layer_2`) é obrigatório assim que existem >1 direção e armas/capas/escudos — uma ordem fixa de camadas só funciona em vista única!
   - **StencilMask** (SS14 `HumanoidVisualLayers.StencilMask`) resolve a variação de silhueta M/F ou cabelo-sob-elmo sem duplicar todas as sheets de armadura.
   - **Outline gerado no build / pós-composição** (Mindustry `ImagePacker`) evita contorno duplo nas junções entre tronco, braços, capa e calças.

3. **Quantidade — Orçamento real de cores, frames e arquivos:**
   - **Cores por peça modular isolada:** mediana de **3 a 10 cores** (Minicraft+ 3, Mindustry 3, LPC 6, Cendric 7, CDDA 8, Godot RPG 8, DCSS 9, SS14 10, BrowserQuest 10).
   - **Cores por personagem completo pronto:** mediana de **19 a 38 cores** (Tuxemon 19, Stendhal 21, Frogatto 27, Shattered PD 28, Wesnoth 35, Valyria Tear 38).
   - **Normal maps:** **0 de 20 jogos** open-source clássicos entregam normal maps pintados à mão (nosso uso de `_n.png` OpenGL volumétrico por membro é um diferencial HD-2D real, mas exige automação — nunca pintura manual quadro a quadro).

4. **Camadas — O que TODOS separam do corpo:**
   - **Sombra de contato** (`shadow.png` no Godot RPG, BrowserQuest, CDDA, DCSS) — sempre camada independente (exceto Wesnoth, que embute sombra semitransparente).
   - **FX de ataque / halos / emissivos** (`slash.png` no Godot RPG, `Emitter`/halos no Shattered PD, `-heat` no Mindustry, `[halo]`/`[missile]` no Wesnoth) — **nunca** assados dentro do grid apertado da armadura.
   - **Recolor / Team mask** (`_pc.png` no Widelands, `-cell.png` no Mindustry, magenta-key no Wesnoth) — separado da textura de albedo ou reservado em rampas exclusivas.

5. **Animação — Economia inteligente que entrega qualidade:**
   - **Espelhamento horizontal é regra quase universal** (BrowserQuest, Godot RPG, Shattered PD, Wesnoth, Cendric, Frogatto, Minicraft+): desenhar só metade das laterais corta ~33–50% da produção.
   - **Canvas variável para ações amplas** (Godot RPG: `32×32` no walk vs `64×32` no attack; Frogatto: `32×33` no stand vs `48×48` no walk/run): evita tanto cortar golpes na borda quanto desperdiçar memória com margem gigante em todas as animações.
   - **Durações assimétricas e reuso de quadros** (Wesnoth `[400,600,900,300,250]` ms; Shattered PD `idle` = 2 quadros repetidos em ritmo `0,0,0,1,0,0,1,1` a 1 fps; Flare `stance` = 4 quadros em `back_forth`): cria sensação orgânica com metade dos desenhos.

---

### 5.3 Aprendizados diretos para o Infinity Adventure

1. **Tabela declarativa de Z-order por direção (inspirada no Flare `hero_layers.txt` + LPC `zPos`):** antes de sair de 1 direção para 8 direções nos Vagantes, trocar a ordem fixa de `vagante_modular_layers()` em `src/entities/player.gd` por um dicionário `LAYER_ORDER_BY_DIR[dir]` (permitindo `arma` e `capote_tras` irem para trás do tronco em `n`/`no`/`nl` e virem para frente em `s`/`sl`/`so`).
2. **Separar FX de golpe/esquiva e permitir canvas maior só nas ações amplas (Godot RPG + Frogatto):** tirar `club_arc`, `dodge_dust` e `staff_pulse` das sheets `88×128` e desenhá-los como nó de VFX próprio; se alguma arma longa ainda estourar `88×128` no ataque, usar frame mais largo só na sheet/tag de ataque (já que `SpriteSheet._frames_from` lê `Rect2(x, y, w, h)` individual por frame do JSON!).
3. **Adotar StencilMask ou contorno pós-composição (SS14 + Mindustry):**
   - Aplicar contorno seletivo `#17100f` **após** compor as camadas (ou no shader/cache), evitando bordas escuras duplicadas nas emendas de pescoço, cintura e ombro.
   - Usar máscara de recorte para ocultar cabelo/orelhas sob elmos fechados sem precisar de versões diferentes do cabelo por elmo.
4. **Conter a explosão combinatória (BrowserQuest + Shattered PD + Wesnoth + Widelands):**
   - **Armadura de corpo por "kit/silhueta" + palette swap** (como BrowserQuest/Shattered PD/Wesnoth) em vez de 6 slots independentes por set em 8 direções — ou, se mantiver 6 slots em 8 direções, **congelar 100% a pose do braço/pulso** entre sets (acabando com `arma_porrete_alto`/`arma_cajado_baixo`) e usar **5 direções desenhadas + 3 espelhadas** (invertendo o canal R do normal map no shader).
   - Se a ambição for **6 classes × 8 direções × muitos equipamentos granulares** com normal map perfeito, o único precedente funcional dos 20 jogos (Flare RPG) aponta para **pipeline 3D-para-pixel-art quantizado** (evolução do `tools/art/rig3d.py` com malhas estilizadas + quantização estrita na paleta Síntese 5).

---

### 5.4 Aprendizados diretos para o Pixely (`pixel-artist` + MCP)

O benchmark dos 20 jogos revelou **6 melhorias concretas** que aumentam muito o valor do `pixely` (`checar_sprite`, `revisar_sprite`, `normalizar_sprite`, `gerar_direcao`, `proximo_quadro`):

1. **Novo modo/check em `checar_sprite`: Auditoria de Camadas Modulares (`--camadas` / `base` + `overlay`)**
   - Hoje `checar_sprite` valida apenas 1 imagem ou 1 sheet isolada. Em produção real (LPC, SS14, Flare, DCSS, Stendhal, Infinity Adventure), os bugs críticos são **inter-camadas**:
     - **Check de borda cortada (`borda_cortada`)**: acusar qualquer frame da sheet com pixel opaco encostando em `x=0`, `x=W-1`, `y=0` ou `y=H-1` (automatizando o que tivemos que escrever na mão em `tests/test_vagantes_art.gd`).
     - **Check de cobertura do corpo-base (`furo_ao_desequipar`)**: verificar se a camada-base fecha sem buracos internos antes da sobreposição de arma/armadura.
     - **Check de compatibilidade de grade e pivô entre camadas**: garantir mesmas dimensões, mesmo número de frames e mesmo pivô de pé entre `corpo`, `torso`, `bracos`, `arma` e `_n.png`.
     - **Check de normal map (`_n.png`) e máscaras auxiliares (`_pc.png` / `_m.png`)**: validar dimensões idênticas ao albedo, cobertura de alfa 1:1 com o albedo e convenção OpenGL (+Y up no canal G, Z > 0.5 no canal B).
2. **Calibração empírica de orçamento de cores por tipo de asset (`revisar_sprite` / `SKILL.md`)**
   - Diferenciar no diagnóstico **peça modular isolada** (referência real nos 20 jogos: **4–12 cores**) vs **personagem completo** (**20–40 cores** em estilizado/clássico, até paleta mestre HD no realista). Isso evita falsos alertas de "poucas cores" em luvas/botas/armas isoladas e detecta ruído de cor em peças pequenas.
3. **Refinamento do check de `alfa_parcial` para sombras e FX**
   - Jogos de altíssima referência (Wesnoth, BrowserQuest, CDDA) usam alfa parcial **exclusivamente** em sombras de chão ou camadas emissivas/FX. Permitir um modo `permitir_alfa_sombra` (ou sinalizar separadamente alfa parcial na faixa dos pés vs no corpo) reduz falsos positivos quando o `pixely` audita referências reais.
4. **Suporte a contorno pós-composição em `normalizar_sprite` / composição de camadas (lição Mindustry)**
   - Além do `contorno_seletivo` em sprite único, suportar gerar contorno apenas na **silhueta externa final** após compor camadas, evitando costuras escuras grossas entre slots encaixados.
5. **Validação de isolamento de rampas remapeáveis (`--rampas_isoladas`) (lição Wesnoth / Widelands / PokeRogue)**
   - Adicionar checagem determinística que garante que cores reservadas para *palette swap* (`pele`, `cabelo`, `metal`, `cristal`, ou chave magenta/máscara `_pc.png`) **não aparecem acidentalmente** em regiões fixas do sprite (o que quebraria o recolor no shader).
6. **Evolução de `gerar_direcao` e `proximo_quadro` para jogos 2.5D/isométricos e alta resolução**
   - Atualmente limitados a `≤ 64×64` e 4 direções ortogonais (`frente`, `costas`, `esquerda`, `direita`), cobrindo bem o padrão LPC/SS14/Stendhal, mas deixando de fora:
     - **Diagonais isométricas (`sl`/`nl` + `espelhar=true` → `so`/`no`)**, padrão de Wesnoth, Flare e Infinity Adventure;
     - **Faixa `72×72` a `128×128`** (Wesnoth, Mindustry, Flare, Infinity Adventure), hoje fora do limite de 64 px;
     - **Geração condicionada a uma camada-base (`--base_camada`)**: para gerar uma roupa/arma já alinhada aos quadros e âncoras de mão do corpo-base, evitando desalinhamento entre slots.
