# Epic: Estruturas de acampamento (D12)

> **Layer**: Feature
> **GDD**: design/gdd/construcoes.md (bloco B)
> **Architecture Module**: novo `src/entities/` (estrutura) + `src/server/` (validação), `src/server/interest.gd`, `src/server/persistence/store.gd`
> **Status**: Ready (bloqueado até ADR-P4)
> **Stories**: 5 stories (ver tabela)

## Overview

- Hoje (§0 item 7): D12 não existe; o cabeçalho "Construção" no HUD é sobra.
- Alvo: fogueira, bancada de campanha, baú e lona montados pelo jogador fora da vila, temporários, validados pelo servidor, que reagem a clima e dia/noite.

## Escopo

- §3.6 Estruturas de acampamento; §4 (fórmulas do bloco B); limite por área (`MAX_POR_AREA`)
- Pendência de design a decidir antes das stories: adoção da proposta de ofícios (`design-review-2026-12-03.md` §3.3 item 8)

## Fora de escopo

- Kit modular e prédios da vila (`arquitetura-da-vila`).

## Depende de

- ADR-P4; `oficios-coleta-e-producao` (Construção como ofício); `mapa-dados-e-relogio-do-mundo` (clima).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | baús e guarda-volumes | ALTO |
| ADR-0003: Mapa em chunks | replicação por área de interesse | ALTO |

## ADRs que faltam (pré-requisito)

- **ADR-P4 — Objetos colocados por jogador**: posse, validade/expiração, colisão e caminho dos bichos, replicação por chunk, persistência do conteúdo do baú.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/construcoes.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/construcoes.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Regras de local e limites | Logic | Ready | ADR-0007 |
| 002 | Montar, desmontar e bloquear o caminho | Integration | Ready | ADR-0007 |
| 003 | Desgaste no clima, fogueira, lona e bancada | Integration | Ready | ADR-0007 |
| 004 | Baú de acampamento e guarda-volumes | Integration | Ready | ADR-0007 |
| 005 | Menu de construção e visual das estruturas | UI | Ready | ADR-0007 |

Custos: os de `construcoes.md` §4.4 (madeira, couro, pele de urso). A troca por tábua (proposta de `oficios-e-producao.md` §3.4) segue pendente e é só dado.
