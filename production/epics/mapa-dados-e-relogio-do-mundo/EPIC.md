# Epic: Mapa por dados de zona e relógio do mundo

> **Layer**: Foundation
> **GDD**: design/gdd/cenario-e-mapa.md (lado de dados) + design/gdd/construcoes.md §3.3 (tipos no mapa)
> **Architecture Module**: `src/shared/world_layout.gd`, `map_data.gd`, `map_palette.gd`, `tools/mapa/compilar.gd`, `src/client/day_clock.gd`, `src/shared/spawn_tables.gd` (`is_night`)
> **Status**: Ready (stories de clima bloqueadas até ADR-P2)
> **Stories**: 4 (2 Ready, 2 Blocked no ADR-0003)

## Overview

- Hoje: `WorldVisuals` ignora `WorldLayout.zone()`; um só limiar `x >= 23` decide floresta/pinheiro/ambiência (resto do mapa 40×18); dia/noite só recolore; não existe clima (cenario §0).
- Alvo: o compilador do mapa resolve por tile bioma + cicatriz da guerra + camada `marcas.png`; uma **tabela única de fases do dia** e um **clima determinístico** (mesmo no servidor e em todos os clientes, sem rede) viram dados compartilhados que combate, fauna, pets, som e construções consultam.
- Remove o limiar `x >= 23` de todo o código (cenário, som).

## Escopo

- `cenario-e-mapa.md` §3.1 (bioma por zona como dados), §3.2 (gradiente/cicatriz), §3.3 (camada `marcas.png`), §3.5 (verticalidade: rampas, trincheiras — colisão), §3.6 (tabela de fases), §3.7 (estados de clima, frequência, aviso), §3.8 (Pedra do Uivo, dois acessos), §4 (fórmulas)
- `construcoes.md` §3.3 e §6: campos `tipo`/`estado` em `entidades.json`

## Fora de escopo

- O visual de cada bioma/clima (épico `cenario-visual-e-clima`); efeitos de clima no combate (`estados-e-catalogo-de-skills`).

## Depende de

- ADR-0003. Bloqueia: cenario-visual-e-clima, arquitetura-da-vila, musica-e-ambiencia, fauna (fases), acampamento (clima).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | Camadas PNG compiladas, chunks 32×32, área de interesse no servidor | ALTO (Godot 4.7 pós-corte) |

## ADRs que faltam (pré-requisito)

- ~~ADR-P2~~ → **ADR-0005, aceito em 2026-12-03** — relógio do mundo e clima determinístico: fonte do tempo (servidor), semente, como cliente e servidor chegam ao mesmo estado sem rede, o que acontece com cliente dessincronizado. O clima mexe em combate (V12), então é decisão de servidor autoritativo.
- Atualização de ADR-0003 (camada `marcas.png`, campos `tinta`/`tipo`/`estado`) — `cenario-e-mapa.md` §6 já pede.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/cenario-e-mapa.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/cenario-e-mapa.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

`/create-stories` em 2026-12-03, modo autônomo (pedido do dono = aprovação). QL-STORY-READY pulado — modo solo.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | [Relógio do mundo e tabela de fases](story-001-relogio-do-mundo-e-fases.md) | Integration | Ready | ADR-0005 |
| 002 | [Clima determinístico por zona](story-002-clima-deterministico.md) | Logic | Ready | ADR-0005 |
| 003 | [Biomas e cicatriz no compilador](story-003-biomas-e-cicatriz-no-compilador.md) | Integration | Ready (adendo A aceito) | ADR-0003 adendo A |
| 004 | [Marcas, verticalidade e Pedra do Uivo](story-004-marcas-verticalidade-e-pedra-do-uivo.md) | Integration | Ready (adendo A aceito) | ADR-0003 adendo A |
