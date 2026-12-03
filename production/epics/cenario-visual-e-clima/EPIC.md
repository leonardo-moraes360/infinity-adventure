# Epic: Cenário visual, dia/noite e clima

> **Layer**: Presentation
> **GDD**: design/gdd/cenario-e-mapa.md
> **Architecture Module**: `src/world/world_visuals.gd`, `props3d.gd`, `src/client/atmosphere.gd`, `src/world/*.gdshader`, `assets/art/props/`
> **Status**: Ready
> **Stories**: Not yet created — run `/create-stories cenario-visual-e-clima`

## Overview

- Hoje (§0): a zona não muda o visual; paleta saturada contra o guia; distribuição uniforme (campo, não mata); resto do mapa de 40 tiles; cerca automática em todo paredão; nenhuma marca da guerra; relevo de um degrau; dia/noite só recolore; árvores clonadas.
- Alvo: visual dirigido pelos dados de bioma e cicatriz; marcas da guerra; composição com clareiras e moitas; verticalidade legível; céu, névoa e fundo por zona e fase; chuva/neblina/vento visíveis.

## Escopo

- §3.1–3.7 lado visual; §3.4 Composição dentro da zona; §4.x de distribuição; §8 critérios com captura

## Fora de escopo

- Compilador, camadas e clima como dado (`mapa-dados-e-relogio-do-mundo`).

## Depende de

- `mapa-dados-e-relogio-do-mundo`. Arte nova de props de guerra (pendente da arte, brief).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | visual montado por chunk | ALTO (render/shaders 4.7) |

## ADRs que faltam (pré-requisito)

- ADR-P2 (clima).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/cenario-e-mapa.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/cenario-e-mapa.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
