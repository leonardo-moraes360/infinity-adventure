# Epic: Arquitetura da vila (kit modular e prédios-marco)

> **Layer**: Presentation
> **GDD**: design/gdd/construcoes.md (bloco A)
> **Architecture Module**: `src/world/house3d.gd` (substituído), `src/world/world_visuals.gd`, `src/shared/map_palette.gd`, `assets/mapa/pedravale/entidades.json`
> **Status**: Ready
> **Stories**: Not yet created — run `/create-stories arquitetura-da-vila`

## Overview

- Hoje (§0 itens 1–6): uma casa só, 32 vezes; vila em grade; todas as janelas acendem juntas; lanterna e barril em toda casa; nenhum prédio com função; nada de classe social, Corrente ou guerra na arquitetura.
- Alvo: kit modular (base, corpo, telhado, anexos, estado) com três sotaques sociais e prédios-marco com função (forja, estufa, serraria, capela, paliçada, guarita...) dentro do layout aprovado; luz por casa.

## Escopo

- §3.1 Kit modular; §3.2 Três sotaques; §3.3 Prédios-marco; §3.4 Construções do mundo; §3.5 Luz e vida; §4 (bloco A)

## Fora de escopo

- Acampamento D12 (`acampamento`).

## Depende de

- `mapa-dados-e-relogio-do-mundo` (`tipo`/`estado` em `entidades.json`). Os prédios-marco hospedam as estações de `oficios-coleta-e-producao`.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | entidades do mapa compiladas | ALTO |

## ADRs que faltam (pré-requisito)

- Nenhum.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/construcoes.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/construcoes.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
