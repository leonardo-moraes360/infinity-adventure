# Epic: Classes — ritmo de recurso, assinatura e cadência de arma

> **Layer**: Core
> **GDD**: design/gdd/classes.md
> **Architecture Module**: `src/shared/game_classes.gd`, `src/shared/character_stats.gd`, `src/shared/combat.gd` (`PATTERNS`), `src/shared/exposure.gd`, `src/shared/skills.gd` (pontos)
> **Status**: Ready
> **Stories**: Not yet created — run `/create-stories classes-ritmo-e-assinatura`

## Overview

- Hoje (§0): classes são tabelas de números; estamina do sem Graça nunca acaba; mana acaba rápido e volta sem ritmo; Vagante sem escolha de rank (pontos = nível); Graça × sem Graça só muda a barra; a arma não muda a cadência.
- Alvo: três camadas de identidade por classe — ritmo de recurso por nascimento, mecânica-assinatura em **dados** (não código por classe) e cadência da arma. D5 e D21 intocados.

## Escopo

- §3.1 Ritmo por nascimento; §3.2 Vagante fase 1–14 (escolha de rank); §3.2b Graça diante dos autômatos (V6) — só o lado de classe; §3.3 Mecânicas-assinatura; §3.4 Cadência da arma; §3.5 Evolução no 15 (regra; custo em ouro é de `economia.md` §4.8); §4 fórmulas

## Fora de escopo

- Sprites das 6 classes (frente do PR #59). O rito narrativo da evolução (`arco-do-cinzento-e-progressao`).

## Depende de

- `combate-fases-e-impacto` (cadência e assinaturas usam as fases). §3.2b precisa dos autômatos de `bestiario-novas-familias`.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0001 (**proposto**) | regras em `src/shared/` | ALTO |

## ADRs que faltam (pré-requisito)

- Nenhum específico; ADR-P1 governa a parte de cadência ligada às fases.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/classes.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/classes.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
