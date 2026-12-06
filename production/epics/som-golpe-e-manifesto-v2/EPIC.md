# Epic: Som do golpe e manifesto v2

> **Layer**: Presentation
> **GDD**: design/gdd/som.md
> **Architecture Module**: `src/autoload/sfx.gd`, `assets/audio/sfx_manifest.json`, chamadas de `Sfx` nas entidades
> **Status**: Ready — combate entra no **primeiro slice**
> **Stories**: 8 (001–003 do slice 1; 004–008 o resto do épico)

## Overview

- Hoje (§0): variação só de altura (repete o mesmo arquivo); golpe sem peso nem material e `ataque_acerto` tocando sem confirmação do servidor; sons emprestados; Graça e Carga mudas; passos genéricos; fauna muda; sem prioridade de voz no multijogador; sem resposta ao estado.
- Alvo: manifesto v2 com camadas, variação de altura e volume, anti-repetição, prioridade e limite de instâncias; som de acerto só na confirmação, por material e escalado por dano/crítico; Graça × Carga com voz própria; foley de passos; mix por prioridade.

## Escopo

- §3.4 Manifesto v2; §3.5 Combate; §3.6 Graça × Carga; §3.7 Foley de passos; §3.8 Mix e prioridades; §3.9 UI; §4 (fórmulas de variação, prioridade)
- Ids novos: `pet_<espécie>_*`, fauna de `animal.gd`, sons de circuito/Exposição (substituir os emprestados)

## Fora de escopo

- Música e ambiência (`musica-e-ambiencia`).

## Depende de

- `combate-fases-e-impacto` (evento de acerto confirmado). Manifesto v2, anti-repetição e prioridade não dependem de nada.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| — | nenhum ADR cobre áudio | ALTO (VERSION.md) |

## ADRs que faltam (pré-requisito)

- ADR-P1 (sinal de acerto confirmado). Áudio em si não exige ADR.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/som.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Stories

Recorte do slice 1 "o golpe que pesa" (ordem em `production/epics/index.md`, "Slice 1 — ordem de execução"). ADR-0004 aceito em 2026-12-03: todas Ready.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Manifesto v2 — variação e anti-repetição | Logic | Ready | N/A — nenhum ADR cobre áudio |
| 002 | Prioridade, barramentos e limite de vozes | Logic | Ready | N/A — nenhum ADR cobre áudio |
| 003 | Acerto só na confirmação, por material; aviso e antecipação | Integration | Ready | ADR-0004 |

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/som.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories do resto do épico (2026-12-05)

| # | Story | Type | Status |
|---|-------|------|--------|
| 004 | Graça limpa, Carga suja: sons e ganchos | Integration | Ready |
| 005 | Foley de passos por superfície, armadura e cadência | Logic | Ready |
| 006 | Mix: ducking, vida baixa e níveis | Integration | Ready |
| 007 | Sons próprios de UI e eventos (sem empréstimo) | Integration | Ready |
| 008 | Vozes da fauna e dos pets | Integration | Ready |
