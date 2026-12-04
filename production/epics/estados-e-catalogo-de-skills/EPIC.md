# Epic: Estados, catálogo de skills e clima no combate

> **Layer**: Core
> **GDD**: design/gdd/habilidades-e-efeitos.md
> **Architecture Module**: `src/shared/status_effects.gd`, `src/shared/skills.gd`, `src/client/skill_book.gd`, `src/entities/player.gd` (aplicação)
> **Status**: Ready (§3.8 bloqueado até ADR-P2)
> **Stories**: 5 (abaixo)

## Overview

- Hoje (§0): estados binários, reaplicar fica com o maior tempo, sem rendimento decrescente (lobo travado quase sempre); 3 estados negativos; sem dano ao longo do tempo; o jogador não tem cor de estado.
- Alvo: duração com rendimento decrescente, três estados novos (Em brasa, Desequilibrado, Presa), escolha no rank 3 das básicas, catálogo D5 com intenção por skill, clima mexendo no combate dentro do teto definido no GDD.

## Escopo

- §3.5 Estados; §3.6 Escolha no rank 3; §3.7 Catálogo revisado (nomes/níveis D5 mantidos); §3.8 Clima no combate (V12); §4 fórmulas de estado e clima
- Decisões fechadas a respeitar: `design-review-2026-12-03.md` §3.2a itens 1 e 2 (neblina ×percepção para todo mob/pet; Em brasa sem efeito de chuva)

## Fora de escopo

- Fases e impacto (`combate-fases-e-impacto`).

## Depende de

- `combate-fases-e-impacto`; `mapa-dados-e-relogio-do-mundo` (clima); `estado-persistente-v2` (escolha de rank 3, se gravada).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0001 (**proposto**) | regras compartilhadas, servidor autoritativo | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P2 (clima) para §3.8. ADR-P3 (formato de dados de conteúdo) se o catálogo sair de `skills.gd` para dados.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/habilidades-e-efeitos.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/habilidades-e-efeitos.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Resistência, Em brasa com dano e Presa | Logic | Ready | ADR-0004 |
| 002 | Catálogo revisado das skills (§3.7) | Logic | Ready | ADR-0004, ADR-0006 |
| 003 | Escolha no rank 3 das básicas | Integration | Ready | ADR-0004, ADR-0002 |
| 004 | Clima no combate (V12) | Logic | Ready | ADR-0005, ADR-0004 |
| 005 | Leitura de estados no jogador e clima no HUD | UI | Ready | ADR-0004 |
