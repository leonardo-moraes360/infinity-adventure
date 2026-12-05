# Epic: Música e ambiência

> **Layer**: Presentation
> **GDD**: design/gdd/som.md
> **Architecture Module**: `src/autoload/sfx.gd` (barramentos), novo tocador de música, `tools/audio/musica.py`, `src/client/client_main.gd` (troca de ambiência)
> **Status**: Ready
> **Stories**: 4 stories (ver tabela)

## Overview

- Hoje (§0): não toca música nenhuma; ambiência binária por `x >= 23`, parada no tempo; música pensada só medieval, ids de zona antigos.
- Alvo: tocador de música por zona e período do dia com camada de combate; ambiências em camadas com eventos soltos; briefing de geração atualizado para trincheira; resposta ao clima.

## Escopo

- §3.1 Identidade e paleta; §3.2 Música; §3.3 Ambiência em camadas; §3.10 Briefing ACE-Step (`tools/audio/musica.py`); §3.11 Clima (V12); §4 (crossfade, camadas)

## Depende de

- `mapa-dados-e-relogio-do-mundo` (zona por tile, fases, clima); `som-golpe-e-manifesto-v2` (mix e prioridades).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| — | nenhum ADR cobre áudio | ALTO (VERSION.md) |

## ADRs que faltam (pré-requisito)

- ADR-P2 para §3.11.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/som.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/som.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status |
|---|-------|------|--------|
| 001 | Briefing ACE-Step e as 17 faixas | Config/Data | Ready |
| 002 | Tocador de música: zona, período, silêncios e combate | Logic | Ready |
| 003 | Ambiência em camadas por zona e período | Integration | Ready |
| 004 | Clima no som: camadas, aviso e legibilidade | Integration | Ready |

A ADR-P2 citada acima virou o ADR-0005 (aceito).
