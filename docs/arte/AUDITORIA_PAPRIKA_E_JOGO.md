# Auditoria de Arte: Paprika ↔ Jogo (`assets/art/`) e Plano de Melhorias

- **Data:** 2026-12-05
- **Base auditada:** `main` (`6877957`) + modificações locais de `vagante_walk8.py` / pins #9–#23
- **Workspaces Paprika auditados:**
  - `2q7vet1rhb` — *Magicless: After Effect · Art Board* (v1009, 515 nós, 23/23 pins resolvidos)
  - `jysbht3scc` — *Magicless · Biblioteca de Itens* (v1230, 110 componentes / 100 itens 40×40, v3 publicada, 1/1 pin resolvido)
- **Documentos relacionados:** [CONCEITO_ADOTADO.md](CONCEITO_ADOTADO.md) · [CONTRATO_DE_SPRITES.md](CONTRATO_DE_SPRITES.md) · [BOM_DE_ARTE.md](BOM_DE_ARTE.md) · [HANDOFF_SPRITES_MODULARES.md](HANDOFF_SPRITES_MODULARES.md)

---

## 1. Resumo executivo

A auditoria cobriu **todos os 304 sprites albedo**, **141 normal maps (`_n.png`)**, os **2 workspaces do Paprika**, as definições de dados (`data/`) e os carregadores em `src/`.

**Pontos fortes confirmados:**
- **100% de aderência à paleta Síntese 5 (`docs/arte/itens_v2/paleta_itens.gpl`, 602 tons)** em todos os **102 ícones de itens** (`assets/art/itens/`) e em todas as **46 sheets dos Vagantes** (`corpo/vagante*` + `vagantes/modulares/{m,f}/`).
- **0 pixels com alfa parcial** em personagens, itens, animais, monstros, props, cenário, skills e tiles (alfa parcial existe apenas em `assets/art/fx/sombra.png`, conforme permitido pelo `CONTRATO_DE_SPRITES.md`).
- **100% dos 100 itens da Biblioteca Paprika v3** estão importados em `assets/art/itens/` em `40×40`, e todas as **11 espécies** em `data/fauna/especies.json` possuem sprite no jogo.
- **0 pins abertos** no Paprika (`23/23` resolvidos no Art Board e `1/1` na Biblioteca).

**Principais fragilidades encontradas:**
1. **Fragmentação de 4 gerações visuais/PPU** convivendo no jogo (`72 ppu` Síntese 5, `128 ppu` `pseudo_px` pré-Síntese, `64 ppu` legado, `32 ppu` tiles/skills).
2. **Cortes de borda reais ainda presentes em 31 sheets**, incluindo **4 camadas modulares dos Vagantes** (`arma_porrete_alto` M/F e `arma_cajado_baixo` M/F — não cobertas pelo teste atual), **15/22 armas** e **10/10 corpos** das outras 5 classes, além do **Lobo P0** (`14/64` quadros).
3. **Descompasso Paprika ↔ Jogo:** o Piloto 8 direções (`Seção 9` do Paprika / `tools/art/vagante_walk8.py`) ainda não foi integrado às sheets do jogo; `barra_ferro` e `tabua` estão no jogo mas faltam na Biblioteca Paprika; e domínios inteiros já no jogo (outras 5 classes, NPCs, fauna, cenário, skills, UI, FX) não existem no Art Board do Paprika.
4. **Lacunas funcionais no jogo:** **2 skills jogáveis** (`centelha`, `alento`) sem ícone, **7 NPCs ativos** em `data/npcs/` caindo em fallback, **1 normal map quebrado** (`props/casa_n.png` `208×240` vs `casa.png` `64×64`) junto de 10 arquivos mortos de `casa_*`, **2 normal maps 100% chapados** (`cenario/capim_n.png`, `flores_n.png`) e **57 `.import`** vazando em `docs/`.

---

## 2. Inventário cruzado: Paprika ↔ Jogo (`assets/art/`) ↔ Código/Dados

| Domínio | No Paprika | Importado no jogo (`assets/art/`) | Resolução / PPU / Animação | Normal map (`_n.png`) | Paleta Síntese 5 | Status / Gap principal |
| --- | --- | --- | --- | --- | --- | --- |
| **Conceitos (Síntese 5)** | `2q7vet1rhb` · pág. `Conceitos` (5 pranchas) | `docs/arte/conceito/` (referência) | `88×128`, `176×176`, `320×180` | N/A | 100% | Aprovado e sincronizado. |
| **Vagantes (4 kits + 42 modulares)** | `2q7vet1rhb` · pág. `Personagens` (Seções 1–8) | `personagens/corpo/vagante*.png` (4) + `vagantes/modulares/{m,f}/` (42) | `88×128`, **`72 ppu`**, **1 dir / 51q** (10 anims) | 46/46 (volumétrico) | 100% (0 cores fora) | **Sem 8 direções no jogo**, recolor D18 desativado, **4 armas cruzadas cortam borda direita**, alterações locais pendentes de commit. |
| **Vagante Walk8 (Piloto 8 dir)** | `2q7vet1rhb` · `Personagens` Seção 9 (Rosa dos Ventos) | **Não importado** (`tools/art/vagante_walk8.py` untracked) | `88×128`, 8 dirs × 6q | Gerado no piloto | 100% | Existe no Paprika mas não está integrado às sheets nem ao `player.gd`. |
| **Outras 5 classes** (`guerreiro`, `arqueiro`, `mago`, `curador`, `invocador`) | **Ausente** | `corpo/` (10) + `arma/` (22) + `cabeca/` (12) = 44 albedos | `128×224`, **`128 ppu`**, **8 dirs / 72q** (3 anims) | 44/44 | **0%** (85–95% cores fora) | Estilo antigo (`pseudo_px`), **15/22 armas e 10/10 corpos cortam borda**. |
| **NPCs / Aldeões** | **Ausente** | `personagens/aldeao_*.png` (6) + `mestre_de_classes.png` (1) | `64×112`, **`64 ppu`**, 8 dirs / 32q (`mestre` = 1q) | 7/7 | Legado | **7 NPCs em `data/npcs/` sem sprite** (`curandeira`, `coveiro`, `pescador`, `carpinteiro`, `passante`, `viuva`, `herbolaria`); 0 retratos (`RET-01`). |
| **Itens (ícones 40×40)** | `jysbht3scc` · 100 componentes (v3) | `itens/` (102 albedos + 102 `.json`) | `40×40` (default `32 ppu`) | N/A (UI) | 100% (0 cores fora) | **`barra_ferro` e `tabua`** no jogo mas **fora do Paprika**; 38 ícones ainda sem uso em `items.gd`/`data/`; cards do Paprika ainda marcados `"PILOTO"`. |
| **Fauna & Monstros** | **Ausente** | `animais/` (10) + `monstros/lobo` (1) = 11 espécies | Misto: 3 DEF em **`128 ppu`** (`corvo`, `coruja`, `raposa`) + 8 ANT em **`64 ppu`** (incl. `lobo`) | 11/11 | Misto | **`lobo.png` (P0) em `64 ppu` com 14/64 frames cortando borda**; `cobra.png` com 2/64 frames cortando borda. |
| **Cenário 3D (texturas)** | **Ausente** | `cenario/` (8 texturas) | Texturas 3D | 8/8 | Legado/misto | **`capim_n.png` e `flores_n.png` são 100% chapados** `(128,128,255)`. |
| **Props** | **Ausente** | `props/` (17 albedos, 10 normais) | `64 ppu` (`208×240` a `64×48`) | 10/17 | Legado | **`casa.png` (`64×64`) ≠ `casa_n.png` (`208×240`)**; 5 `casa_*.png` já obsoletas (3D); **7 `marca_*.png` sem `_n.png`**. |
| **Tiles & Fundo** | **Ausente** | `tiles/` (14) + `fundo/` (2) | `32×32` (`32 ppu`) | 14/14 tiles, 0/2 fundo | Legado | Sem normal/revisão Síntese 5; tiles em `32 ppu` contrastam com personagens a `72/128 ppu`. |
| **Skills (ícones)** | **Ausente** | `skills/` (24 albedos + 24 `.json`) | **`32×32`** | N/A (UI) | Legado | **`centelha` e `alento` (Vagante com Graça) sem ícone**; resolução `32×32` abaixo dos itens `40×40`. |
| **FX (`loot_*` + `sombra`)** | **Ausente** | `fx/` (8 albedos + 7 `.json`) | `24×24` (`loot_*`) | N/A | Síntese 5 (`loot_*`) | `fx/loot_*.json` usa schema diferente de `CONTRATO_DE_SPRITES.md` (`frameSize` array, `tags` dict) — funciona só porque `loot_fx.gd` tem parser próprio. |
| **UI / HUD / Minimapa** | Apenas `Slot de Item · 52px` + tokens em `jysbht3scc` | `ui/` (21 albedos + 3 `.json`) | Variado | N/A | Misto | Sem board de UI/HUD no Paprika para governança visual. |

---

## 3. Problemas concretos para corrigir imediatamente (P0)

### P0.1 — Camadas modulares dos Vagantes cortando a borda direita (`88×128`)
Os 4 arquivos de empunhadura cruzada em `assets/art/personagens/vagantes/modulares/` têm pixels opacos cortados na borda direita (`x = 87`):
- `m/arma_porrete_alto.png`: **51/51 quadros** cortando à direita (`R`)
- `f/arma_porrete_alto.png`: **42/51 quadros** cortando à direita (`R`)
- `m/arma_cajado_baixo.png`: **8/51 quadros** cortando à direita (`R`)
- `f/arma_cajado_baixo.png`: **8/51 quadros** cortando à direita (`R`)

**Causa raiz:** `tests/test_vagantes_art.gd` (`test_nenhum_quadro_dos_vagantes_corta_na_borda_88x128`) só testa as 4 sheets compostas padrão (`vagante_m/f`, `vagante_graca_m/f`), deixando passar todas as 42 sheets modulares.
**Ajuste:**
1. Estender `test_nenhum_quadro_dos_vagantes_corta_na_borda_88x128` para cobrir **todas as 42 camadas modulares** em `assets/art/personagens/vagantes/modulares/{m,f}/`.
2. A curto prazo, corrigir o deslocamento/recuo em `tools/art/vagante_rig.py` (ou ampliar o frame só das tags de ataque); a médio prazo, **unificar a pose/âncora da mão direita** entre `bracos_trincheira` e `bracos_academia` para eliminar completamente `arma_porrete_alto` e `arma_cajado_baixo` (ver [HANDOFF_SPRITES_MODULARES.md](HANDOFF_SPRITES_MODULARES.md) §5.3).

### P0.2 — 2 skills jogáveis sem ícone (`centelha` e `alento`)
`src/shared/skills.gd` define `centelha` (nível 1) e `alento` (nível 4) para `VAGANTE_GRACA`, mas **não existem** `assets/art/skills/centelha.png` nem `assets/art/skills/alento.png`.
**Ajuste:** criar os 2 ícones no padrão visual Síntese 5 (preferencialmente já definindo se a barra de skills sobe para `40×40` ou fica em `32×32`) e adicionar teste de regressão garantindo que toda skill jogável em `Skills.DEFS` tem arquivo PNG correspondente.

### P0.3 — 7 NPCs ativos em `data/npcs/` sem sprite (caindo em fallback)
Dos 13 NPCs declarados em `data/npcs/*.json`, apenas 6 têm sheet em `assets/art/personagens/`:
- **Existem:** `aldeao_barbeira`, `aldeao_camponesa`, `aldeao_crianca`, `aldeao_ferreiro`, `aldeao_guarda`, `aldeao_mercador` (+ `mestre_de_classes` com apenas 1 frame estático).
- **Faltam (7):** `aldeao_curandeira` (Ilsa), `aldeao_coveiro`, `aldeao_pescador`, `aldeao_carpinteiro`, `aldeao_passante`, `aldeao_viuva`, `aldeao_herbolaria`.

**Ajuste:** produzir os 7 sprites faltantes (ou variações por paleta/acessório sobre uma base de aldeão unificada, evitando multiplicar 13 sheets desenhadas do zero) e animar `mestre_de_classes.png`.

### P0.4 — Normal map corrompido/incompatível e 10 arquivos obsoletos em `props/casa*`
- `assets/art/props/casa.png` tem **`64×64`**, mas `assets/art/props/casa_n.png` tem **`208×240`** (erro de dimensão: o shader descarta o normal map silenciosamente).
- `CONTRATO_DE_SPRITES.md` (linha 20) já declara que `props/casa_*.png` não são mais usadas porque casas viraram geometria 3D (`src/world/house3d.gd`). `grep` confirma 0 referências a `casa_{s,n,l,o}.png` em `src/`.
**Ajuste:** remover os arquivos obsoletos `props/casa{,_s,_n,_l,_o}.{png,json}` e `props/casa*_n.png` (e a geração legada em `tools/art/sprites.py` se não houver teste dependente).

### P0.5 — 57 arquivos `.import` vazando em `docs/`
Apenas `docs/arte/itens_v2/` e `docs/arte/personagens/` possuem `.gdignore`. Como `docs/` raiz não tem `.gdignore`, o Godot está importando **57 imagens de documentação, prévias e referências JPG** (`docs/arte/previas/`, `docs/arte/pseudo_px/`, `docs/arte/referencias/`, `docs/arte/conceito/`, `docs/arte/hd/`).
**Ajuste:** adicionar `.gdignore` em `docs/` (ou `docs/arte/`) e apagar os 57 `.import` acumulados em `docs/`.

### P0.6 — Sincronizar `barra_ferro` e `tabua` na Biblioteca Paprika (`jysbht3scc`)
Os 2 ícones de Ofícios (`assets/art/itens/barra_ferro.png` e `tabua.png`, `40×40`, commit `9a4a6b9`) estão no jogo, mas **não constam** na biblioteca `Magicless · Biblioteca de Itens` (`jysbht3scc`, que ainda tem 100 itens).
**Ajuste:** publicar `barra_ferro` e `tabua` na página `04 · Materiais & Moeda` e na página `07 · Componentes` de `jysbht3scc` (subindo a biblioteca para v4 / 102 itens) e atualizar os badges `"PILOTO"` das páginas `01`..`05` para `"DEFINITIVO"` onde já foram aprovados e importados no jogo.

---

## 4. Inconsistências estruturais para alinhar antes de escalar (P1)

### P1.1 — Unificar contrato de resolução/PPU e atualizar a Seção 3 do Paprika
Hoje há contradição direta **dentro da própria página `Personagens` do Paprika** e entre os assets do jogo:
- `Personagens` Seção 3 (`frame#mbncf1bgqy`) ainda escreve `128×224 px (pivô 64, 208 · 128 ppu)` e tags `parado_*`/`andar_*`/`atacar_*`.
- `Personagens` Seções 1, 5, 6 e 9 + os Vagantes importados usam **`88×128 px` (`72 ppu`, pivô `44, 119`)** e tags `idle_1..3`, `caminhada`, `corrida`, `ataque`, `defesa`, `esquiva`, `interacao_npc`, `interacao_coleta`.
- Enquanto isso, as outras 5 classes estão em `128×224` (`128 ppu`), fauna nova em `128 ppu`, fauna/NPCs/props antigos em `64 ppu` e tiles em `32 ppu`.

**Ajuste:** fechar uma decisão única de **densidade alvo (PPU)** para o jogo inteiro (ex.: padronizar personagens humanos em `88×128 @ 72 ppu` — mais viável para pixel art manual e legível em câmera 35° — ou `128 ppu`), atualizar `CONTRATO_DE_SPRITES.md`, `BOM_DE_ARTE.md` e a Seção 3 da página `Personagens` no Paprika.

### P1.2 — Integrar 8 direções nos Vagantes (e evitar a explosão combinatória)
No estado atual em `main`, o Vagante Síntese 5 ignora `facing` (`Dir8`) porque só tem 1 vista frontal (`51q`), enquanto o piloto de 8 direções (`tools/art/vagante_walk8.py`, Seção 9 do Paprika) já existe localmente e ainda não foi integrado ao jogo nem estendido para as outras animações/modulares.
**Ajustes recomendados (alinhados a [HANDOFF_SPRITES_MODULARES.md](HANDOFF_SPRITES_MODULARES.md)):**
1. Substituir a ordem fixa de camadas em `Player.vagante_modular_layers()` por uma **tabela `LAYER_ORDER_BY_DIR[dir]`** (padrão Flare RPG `hero_layers.txt`), necessária assim que `andar_n`/`andar_no`/`andar_nl` entrarem no jogo.
2. **Desacoplar FX** (`fx_sem_graca`, `fx_com_graca`, `club_arc`, `dodge_dust`, `staff_pulse`) das sheets `88×128` para um nó de VFX próprio no cliente.
3. **Decidir a arquitetura antes de multiplicar `vagante_walk8.py` por 10 animações × 6 classes × 2 sexos:**
   - Se continuar em 2D cutout, reduzir escopo (pose de braço única, 5 direções desenhadas + 3 espelhadas invertendo canal R do normal map no shader, e recolor via shader para tiers); **ou**
   - Avaliar pipeline 3D-para-pixel-art quantizado na paleta Síntese 5 (evolução de `tools/art/rig3d.py`), único caminho que os 20 jogos analisados sustentam para 8 direções × alta resolução × paperdoll granular.

### P1.3 — Restaurar customização de aparência (D18) nos Vagantes Síntese 5
Em `src/entities/player.gd` (linha 3376), o recolor foi **desabilitado para Vagantes** (`var recolor: Dictionary = {} if is_vagante else ...`), o que significa que escolher tom de pele, cor de cabelo ou olhos na criação de personagem / Barbeira **não tem efeito visual** nos Vagantes Síntese 5.
**Ajuste:** isolar as rampas remapeáveis (`pele`, `cabelo`, `iris`, `metal`, `cristal`) na geração de `vagante_rig.py` (como já previsto em `CONCEITO_ADOTADO.md` §5) e migrar `_recolor` de loop CPU em `sprite_sheet.gd` para **LUT/shader em GPU** em `sprite_lit.gdshader`.

### P1.4 — Unificar schema JSON de `fx/loot_*.json` com o `CONTRATO_DE_SPRITES.md`
Os 7 arquivos `assets/art/fx/loot_*.json` usam `"frameSize": [24, 24]` (array) e `"tags": {"brilho": {...}}` (objeto), formato incompatível com `SpriteSheet._frames_from()` (que exige `"frameSize": {"w": 24, "h": 24}`, `"frames": [...]` e `"tags": [{"name": ...}]`). Hoje só funciona porque `loot_fx.gd` implementa um parser paralelo.
**Ajuste:** migrar `tools/art/loot_fx.py` para exportar no formato padrão `paprika` do `CONTRATO_DE_SPRITES.md` e reutilizar `SpriteSheet` (reduzindo código duplicado e evitando que auditores/ferramentas quebrem nesses JSONs).

### P1.5 — Reconciliar os 38 itens desenhados na Biblioteca sem cadastro em código
Existem **38 ícones 40×40** prontos em `assets/art/itens/` e na Biblioteca Paprika (`amuleto_bruxa`, `baioneta_3o_batalhao`, `couraca_quem_voltou`, `lanterna_patrulha`, `corpo_academia_t1`, `couraca_pele`, `engrenagem`, `arame`, `mel`, `galhada`, etc.) que ainda não aparecem no parser de `src/shared/items.gd` / `data/itens/`.
**Ajuste:** checar quais são P2/P4 planejados (manter documentados como pré-produzidos) e quais já deveriam estar ligados em `data/itens/reliquias.json` / `src/shared/items.gd` (especialmente as 3 Relíquias `EQ-06` e armaduras `EQ-07`).

---

## 5. Melhorias de qualidade visual, iluminação e governança no Paprika (P2)

### P2.1 — Corrigir cortes de borda em massa nas outras 5 classes e na fauna
- **Lobo (`assets/art/monstros/lobo.png` — P0 da BOM):** ainda em `64 ppu` legado e com **14/64 quadros cortando na borda** (`L`/`R`). É a prioridade máxima de refação visual em fauna (`FAU-05..07`), alinhando à silhueta e paleta de `front_clareira_da_lua.png`.
- **Cobra (`assets/art/animais/cobra.png`):** `2/64` quadros cortando (`L`/`R`).
- **Outras 5 classes (`128×224` `pseudo_px.py`):** **15/22 armas** (especialmente `cajado` 15/72, `cajado_folha` 15/72, `lanca` 12/72, `orbe` 10/72, `porrete` 8/72) e **10/10 corpos** (2/72 quadros cada) encostam nas bordas `T`/`L`/`R`. Quando migrarem para Síntese 5, garantir folga de margem e teste automatizado de borda em 100% das sheets.

### P2.2 — Iluminação e Normal Maps de cenário e props
- **`assets/art/cenario/capim_n.png` e `flores_n.png`:** estão **100% chapados** em `(128, 128, 255)`, ignorando direção do sol e lanternas. Regerar com relevo direcional de tufos/folhas em `tools/art/texturas3d.py`.
- **`assets/art/props/marca_*.png` (7 marcos de bioma):** são os únicos props sem `_n.png` (ficam *unshaded* no meio de árvores e terreno iluminados). Gerar `_n.png` volumétricos em `tools/art/marcas.py` para integrá-los à luz dia/noite e névoa.

### P2.3 — Coerência visual de ícones (Skills `32×32` vs Itens `40×40`) e UI
- Os 102 itens foram elevados para `40×40` no padrão Síntese 5 com excelente acabamento (0 cores fora da paleta, contorno seletivo), enquanto os 24 ícones de `assets/art/skills/` continuam em `32×32` na geração anterior (11–16 cores).
- **Melhoria:** atualizar a barra de skills para o mesmo nível pictórico Síntese 5 (`32×32` ou `40×40` unificado) e documentar o kit de UI (`assets/art/ui/`) no Paprika usando os tokens já criados em `jysbht3scc` (`$couro_*`, `$latao_*`, `$papel_*`, `$corrente`, `$rar_*`).

### P2.4 — Organizar novas páginas no Paprika Art Board (`2q7vet1rhb`)
Hoje o Art Board só contém `Conceitos` e `Personagens` (Vagantes). Para manter o Paprika como fonte visual única de verdade (como previsto no `CONTRATO_DE_SPRITES.md`), criar páginas dedicadas conforme cada frente entrar em refação Síntese 5:
1. `Fauna & Monstros` (começando pelo Lobo P0 + 3 aves/raposa já DEF + 7 espécies a migrar)
2. `NPCs & Retratos` (os 13 aldeões + Mestre de Classes + retratos `96×96` `RET-01`)
3. `Classes Evoluídas` (migração de Guerreiro, Arqueiro, Mago, Curador, Invocador para Síntese 5)
4. `Cenário, Props & Tiles` (texturas 3D, marcos com `_n.png`, árvores, tiles)
5. `UI, Skills & VFX` (HUD, barra de skills, minimapa e VFX de loot/combate)

---

## 6. Checklist sugerido de execução

- [x] **Higiene rápida (executado em 2026-12-05 — PR #148):** adicionado `docs/.gdignore`, removidos 57 `.import` de `docs/`, removidos `props/casa*.{png,json}` obsoletos (incl. colisão `casa.png` × `casa_n.png`), estendido `tests/test_vagantes_art.gd` para validar borda de todas as **46 sheets** dos Vagantes (4 compostas + 42 modulares).
- [x] **Fixes imediatos de arte (P0 — executado em 2026-12-05 — PR #148):** corrigido corte de borda em `arma_porrete_alto` e `arma_cajado_baixo` M/F (0/46 sheets cortando), criados ícones de `centelha` e `alento` + corrigido fallback em `Skills.icon()` para os 3 circuitos (`assets/art/itens/circuito_*.png`), sincronizados `barra_ferro` e `tabua` na Biblioteca Paprika (`jysbht3scc` **v4**, atualizada em `2q7vet1rhb`), regerados `cenario/capim_n.png` e `flores_n.png` volumétricos e gerados `_n.png` OpenGL para as 7 `props/marca_*.png`.
- [x] **Alinhamento estrutural & cobertura de sprites (P1 — executado em 2026-12-05 — PR #150):**
  - Paprika atualizado: Seção 3 de `Personagens` (`2q7vet1rhb`) alinhada ao contrato ativo Síntese 5 (`88×128 @ 72 ppu`, 51q/10 tags, Walk8 piloto, biblioteca v4), todos os 100 badges `"PILOTO"` da biblioteca `jysbht3scc` promovidos para `"DEF"`, e criada nova página `Fauna` (`vbmpc6t6h7`) com todas as 11 espécies em escala proporcional.
  - Schema JSON unificado: os 7 `assets/art/fx/loot_*.json` e `tools/art/loot_fx.py` migrados para o formato canônico `paprika` (`CONTRATO_DE_SPRITES.md`) + parser compatível em `src/client/loot_fx.gd`.
  - Base Dir8 nos Vagantes: tabela declarativa `VAGANTE_LAYER_ORDER_BY_DIR` e resolução de tags direcionais (`<acao>_<dir>` / `andar_<dir>`) implementadas em `src/entities/player.gd`.
  - Zero clipping em fauna crítica: `assets/art/monstros/lobo.png` (`116×96`) e `assets/art/animais/cobra.png` (`96×88`) regerados sem cortes de borda (`0/64` cada) + removida exportação legada `casa_*` de `tools/art/arte_96.py`.
- [x] **Redesenho completo dos 14 NPCs no padrão Síntese 5 (executado em 2026-12-05):**
  - `mestre_de_classes` (estático · `1q` · `88×128 @ 72 ppu`) e todos os 13 aldeões de `data/npcs/` redesenhados via `tools/art/npcs_sintese.py` em `88×128 @ 72 ppu` com 8 direções e 3 animações (`parado_*` 4q + `andar_*` 6q + `interacao_npc` 5q = `85q` cada, `1.106` quadros totais, `0` defeitos no `pixely`, `0` cortes de borda, normal maps `_n.png` OpenGL).
  - Suporte a `parado_<dir>` ativado em `src/entities/villager.gd`; todos os 14 publicados na Seção 10 + prancha consolidada na Seção 11 de `Personagens` no Paprika (`pin #24` resolvido).
- [ ] **Fechamento dos Vagantes (P1 restante):** integrar `vagante_walk8.py` (ou fechar arquitetura 2D vs 3D-to-pixel), desacoplar FX das sheets `88×128` para nó de VFX próprio, e restaurar recolor D18 (pele/cabelo/olhos) via rampas isoladas + shader.
- [ ] **Próxima frente visual (P2):** migração estética Síntese 5 da Fauna (começando pelo Lobo P0 e espécies em 64 ppu), atualizar ícones de skills `32×32` para o padrão Síntese 5 e migrar as 5 classes evoluídas.
