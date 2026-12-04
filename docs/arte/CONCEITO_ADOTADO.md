# Conceito visual adotado — Síntese: Front, Graça e Motor (2 + 3 + 4)

- **Status:** aprovado pelo Leonardo em 2026-12-04 (`"Síntese ficou ótima, vamos adotar ela como concept"`)
- **Origem no Paprika:** workspace `Magicless: After Effect · Art Board` (`2q7vet1rhb`), página `concepts` (`yp4v27wo9h`), coluna `x = 3680`, frame `v3ft2cgaxd` (`5 · Síntese: Front, Graça e Motor (2 + 3 + 4)`)
- **Documentos relacionados:** [GUIA_DE_ESTILO.md](GUIA_DE_ESTILO.md) · [BOM_DE_ARTE.md](BOM_DE_ARTE.md) · [CONTRATO_DE_SPRITES.md](CONTRATO_DE_SPRITES.md) · [CONTRATO_CENARIO_3D.md](CONTRATO_CENARIO_3D.md)

![Prancha completa do conceito adotado](conceito/prancha_sintese.png)

## 1. Tese visual

O conceito adotado funde três frentes visuais da rodada 3 no **mesmo lugar** e na **mesma linguagem de pixel art**:

1. **Front e Trincheira (conceito 2 · sotaque Militar):** couraças de ferro fosco rebitado, ombreiras com tinta vermelha lascada, sacos de areia, trincheiras revestidas de tábuas, arame caído, estandartes rasgados e barro subindo pelas perneiras.
2. **A Graça e a Clareira da Lua (conceito 3 · sotaque Império / Seiva):** contraste social imediato de quem nasce com Graça (sobrecasaca imperial limpa, vestes ornamentadas, postura ereta, zero lama), pedra lavrada com vitrais ciano e a fronteira selvagem noturna (carvalhos com amuletos de galho, pedra rúnica, cachoeira ao luar, lua azul e o lobo na orla).
3. **Motor da Corrente (conceito 4 · sotaque Industrial / Autômatos):** maquinário pesado em ferro verde-pinho e aço preto rebitado, tubulação de latão, turbinas e núcleos circulares de cristal ciano, arcos de ferro de estação e autômatos quadrúpedes de latão (`Mula de carga`).

O resultado define a identidade do **Infinity Adventure (Magicless)**: um mundo feudal-imperial atravessado por tecnologia da Corrente e marcas da Grande Guerra, encostado diretamente na magia orgânica e selvagem da floresta.

## 2. Assets de referência salvos

Todos os sprites nativos estão quantizados estritamente em `tools/art/paleta.py` (`rampas_hd()` 7 tons + `#17100f`), com alfa binário (`0`/`255`), contorno seletivo, luz única do alto-esquerda e **0 defeitos confirmados** no `pixely` (`revisar_sprite`, `realismo="realista"`).

| Peça | Arquivo | Resolução nativa | Exibição na prancha | Paprika ID | Papel no conceito |
| --- | --- | --- | --- | --- | --- |
| Prancha completa | [prancha_sintese.png](conceito/prancha_sintese.png) | `1672×550` | `1×` | `v3ft2cgaxd` | Visão unificada (personagens, construção e cenário) |
| Sem Graça · Veterano da Corrente | [sem_graca_veterano.png](conceito/sem_graca_veterano.png) | `88×128` | `×3` (`264×384`) | `lalxpvz2kk` | Pilares 2 + 4: quepe + óculos de latão, couraça rebitada, núcleo ciano no peito, ombreira vermelha lascada, capote ao vento, joelheiras, barro e baioneta-lança |
| Com Graça · Oficial-Bruxa Imperial | [com_graca_oficial_bruxa.png](conceito/com_graca_oficial_bruxa.png) | `88×128` | `×3` (`264×384`) | `icjrp215s9` | Pilares 3 + 4: sobrecasaca imperial azul-ardósia e carmim bordado, capuz/tiara de latão, botas limpas sem lama, orbe ciano de Graça e cajado-lanterna |
| Construção · Estação-Capela Fortificada | [estacao_capela_fortificada.png](conceito/estacao_capela_fortificada.png) | `176×176` | `×2` (`352×352`) | `zvs6fn0gap` | Pilares 2 + 3 + 4: capela imperial de pedra lavrada com vitral ciano e telhado de ardósia, fortificada com sacos de areia, chapas rebitadas, sino e placa vermelha, acoplada a anexo industrial verde-pinho com turbina ciano, chaminé e `Mula de carga` |
| Cenário · Front da Clareira da Lua | [front_clareira_da_lua.png](conceito/front_clareira_da_lua.png) | `320×180` | `×2` (`640×360`) | `46nksk50od` | Pilares 2 + 3 + 4 no mesmo lugar: carvalhos com amuletos de galho, pedra rúnica, lobo (`FAU-05`), trincheira com ponte de tábuas, cachoeira sob a lua azul, trilhos e locomotiva da Corrente sob arcos de ferro, `Mula de carga`, dois viajantes (sem Graça e com Graça) e capela-bunker |

## 3. Diretrizes práticas para produção

### Personagens (sem Graça × com Graça)
- **Proporção e pose:** corpo realista de ~7,5 cabeças em contraposto natural, barra de capote/manto com movimento assimétrico, braços e pernas sem simetria rígida.
- **Leitura social imediata:**
  - *Sem Graça:* capote oliva/cáqui, ferro fosco rebitado, couro gasto, joelheiras, perneiras e lama até o joelho; tecnologia da Corrente visível em acumuladores/núcleos ciano acoplados por correias e tubulação de latão.
  - *Com Graça:* corte limpo de sobrecasaca/manto estruturado (azul-oficial, carmim apagado, creme), acabamento de latão e bordados sutis, botas limpas sem lama; foco de Graça em orbe ou cajado-lanterna ciano-pálido.
- **Acento de cor:** manter a paleta do corpo dessaturada (saturação baixa); reservar o ciano (`cristal`/`orbe`) como acento luminoso principal e o vermelho lascado (`tinta_vermelha`) como acento secundário militar.

### Arquitetura e props (reaproveitamento e adaptação pós-guerra)
- As construções contam história por **camadas de uso**: pedra lavrada imperial ou pedra seca do povo na base, reforçadas depois com sacos de areia e chapas de ferro rebitadas do front, e acopladas a módulos industriais verde-pinho/latão da Corrente onde houver maquinário (`CON-04`, `CON-06`, `CON-10`, `PRO-12`).
- Autômatos (`INI-07`..`INI-09`, ex. `Mula de carga`) seguem latão envelhecido + ferro fosco + núcleo/cristal ciano, lendo como extensão do mesmo maquinário das estações e oficinas.

### Cenário e atmosfera
- **4 planos com perspectiva atmosférica** sem blur e sem faixas de dithering pesado: primeiro plano de maior contraste e textura (trincheira, trilho, raízes, pedra rúnica), plano médio com construções/personagens/fauna, fundo de árvores e serra puxado para a névoa fria do céu, horizonte com lua/fumaça/clarão ciano.
- **Unificação de luz:** mesmo em cenas noturnas da Orla/Clareira da Lua, a lua azul-ciano e os núcleos da Corrente compartilham a mesma família luminosa, contrastados pontualmente por brilhos quentes pequenos (vaga-lumes, lanternas de porta, forjas).

## 4. Auditoria `pixely` (rodada aprovada)

Todos os 4 sprites passaram por `revisar_sprite` (`realismo="realista"`):

| Sprite | Defeitos confirmados | Notas do crítico |
| --- | --- | --- |
| `sem_graca_veterano.png` | **0** (`defeitos: []`) | `reamostrado: 0.029`, `alfa_parcial: 0.033`, `chuvisco: 0.055`, `pillow: 0.100` |
| `com_graca_oficial_bruxa.png` | **0** (`defeitos: []`) | `reamostrado: 0.028`, `alfa_parcial: 0.035`, `chuvisco: 0.044`, `pillow: 0.097` |
| `estacao_capela_fortificada.png` | **0** | `rgb_float` com estado `invalidada`; `reamostrado: 0.036`, `alfa_parcial: 0.035` |
| `front_clareira_da_lua.png` | **0** | `rgb_float` com estado `invalidada`; `reamostrado: 0.028`, `alfa_parcial: 0.067` |

## 5. Implicações na BOM de arte

Este conceito orienta diretamente a produção dos itens pendentes em [BOM_DE_ARTE.md](BOM_DE_ARTE.md):
- **P0 (Slice 1):** o lobo a 128 ppu (`FAU-05..07`) segue a silhueta, proporção e paleta cinzenta da orla vistas em `front_clareira_da_lua.png`.
- **P2 (Vila, Front e Inimigos):** estabelece a linguagem visual de `CON-04`/`CON-06` (Portão Leste e Oficina da Corrente), `CON-10`/`CON-11` (Capela/Torre Imperial), `PRO-12` (Máquina da Corrente), `PRO-13` (amuletos de galho), `NPC-17` (Bruxa da Clareira da Lua) e `INI-09` (Mula de carga).
- **Nota de paleta:** os sprites do conceito usam 143–206 tons dentro de `paleta.py` (`rampas_hd()`); na produção de sheets em 8 direções a 128 ppu, manter a mesma paleta mestre e isolar as rampas remapeáveis (`pele`, `cabelo`, `iris`, `metal`, `cristal`).
