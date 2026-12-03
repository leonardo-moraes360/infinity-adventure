# Epic: Arco do Cinzento e progressão até o 15

> **Layer**: Feature
> **GDD**: design/gdd/historia-e-progressao.md
> **Architecture Module**: `src/shared/progression.gd`, `src/shared/quests.gd` (conteúdo), `src/entities/villager.gd` (falas), `src/shared/exposure.gd` (sonhos)
> **Status**: Ready
> **Stories**: Not yet created — run `/create-stories arco-do-cinzento-e-progressao`

## Overview

- Hoje (§0): o arco acaba na 5ª missão; a revelação vem pronta; missões pesam pouco na XP; ritmo de nível e lugar não bate; a evolução no 15 não fecha nada; nascer com ou sem Graça não muda a história.
- Alvo: quatro capítulos presos a faixas de nível e marcos do mapa, códex do Cinzento, duas lentes (Império × sonhos vazados pela Exposição), rito de evolução no 15 que fecha o arco, fração de XP de missões conforme o GDD.

## Escopo

- §3.1–3.7 (época, quatro camadas de revelação, códex, capítulos, duas rotas do desfecho, sonhos vazados, rito do 15); §3.9 Estado narrativo por personagem; §4 (curva, `f_missões`, limiares de sonho)

## Fora de escopo

- §3.8 Depois do 15 (Campo de Cinzas e regiões seguintes estão fora do brief; épico futuro).

## Depende de

- `missoes-cadeias-e-quadro`, `npcs-vivos-e-servicos`, `estado-persistente-v2`; `bestiario-novas-familias` (chefe/ecos do Cinzento); `classes-ritmo-e-assinatura` §3.5.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | estado narrativo gravado | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (conteúdo em dados).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/historia-e-progressao.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/historia-e-progressao.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
