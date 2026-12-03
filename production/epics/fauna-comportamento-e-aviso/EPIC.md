# Epic: Fauna — comportamento legível e ataque com aviso

> **Layer**: Core
> **GDD**: design/gdd/bestiario-e-ecologia.md
> **Architecture Module**: `src/shared/fauna.gd`, `src/shared/spawn_tables.gd`, `src/world/spawn_director.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`
> **Status**: Ready (§3.3 bloqueado até ADR-P1)
> **Stories**: 6 (ver tabela)

## Overview

- Hoje (§0): três temperamentos; bichos só enxergam o jogador; matilha só no nome; golpe sem aviso (dano no quadro em que o cooldown zera); sem nível nem variação por zona; noite só muda contagem; drops genéricos (coelho solta poção); `wolf.gd` duplica `animal.gd`.
- Alvo: espécie = dados + traços (manada, predador, presa, horário, território, necrófago, alarme) que reagem ao jogador **e entre espécies**; ataque com preparo publicado (`windup_until`); nível por zona e papéis de combate; drops por criatura.
- Unificar `wolf.gd` e `animal.gd` num só tipo dirigido por dados.

## Escopo

- §3.1 Espécie = dados + traços; §3.2 Dia e noite (fases da tabela de `cenario-e-mapa.md` §3.6); §3.2.1 Clima e comportamento; §3.3 Ataque com aviso e papéis (dono dos tempos de preparo de inimigo, §4); §3.4 Nível e variantes; §3.5 Região inicial 1–15 (espécies existentes + zonas 5 e 6 vazias); §3.11 Regras de drop (dono da tabela de poção, revisão C12); `k_xp_abate` (§4)

## Fora de escopo

- Marcados, restos da guerra, ecos, povos, flora (épico `bestiario-novas-familias`); §3.9 próximas regiões (fora do brief).

## Depende de

- ADR-P1 (preparo publicado); `mapa-dados-e-relogio-do-mundo` (fases, clima); ADR-0003 (spawn por chunk).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | spawn e simulação por chunk/área de interesse | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P1 (preparo e acerto). ADR-P3 (formato de dados de conteúdo: espécie + traços).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/bestiario-e-ecologia.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Stories

Recorte do slice 1 "o golpe que pesa" (ordem em `production/epics/index.md`, "Slice 1 — ordem de execução"). ADR-0004 aceito em 2026-12-03: todas Ready.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Preparo publicado (windup_until) do lobo e dos animais | Logic | Ready | ADR-0004, ADR-0003 |

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/bestiario-e-ecologia.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories (resto do épico)

`/create-stories` em 2026-12-03, modo autônomo (pedido do dono = aprovação). QL-STORY-READY pulado — modo solo.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | [Preparo publicado do lobo e animais](story-001-preparo-publicado-lobo-e-animais.md) | Logic | Ready (slice 1) | ADR-0004 |
| 002 | [Espécies em dados](story-002-especies-em-dados.md) | Logic | Complete | ADR-0006 |
| 003 | [Nível por zona e escala](story-003-nivel-por-zona.md) | Logic | Complete | ADR-0006 |
| 004 | [Dia, noite e clima no comportamento](story-004-dia-noite-e-clima.md) | Logic | Ready | ADR-0006, ADR-0005 |
| 005 | [Traços de comportamento](story-005-tracos.md) | Logic | Ready | ADR-0006 |
| 006 | [Espécies novas e drops](story-006-especies-novas-e-drops.md) | Config/Data | Ready | ADR-0006 |
