# Epic: Bestiário — Marcados, restos da guerra, ecos, povos e flora

> **Layer**: Feature
> **GDD**: design/gdd/bestiario-e-ecologia.md
> **Architecture Module**: `src/shared/fauna.gd`, `src/shared/spawn_tables.gd`, `src/entities/` (tipo único de criatura), `src/shared/gathering.gd` (flora)
> **Status**: Ready
> **Stories**: 7 stories (ver tabela)

## Overview

- Hoje (§0): nada da guerra nem da Corrente; o Cinzento só existe no documento; flora com cinco coletáveis sem região, hora ou papel.
- Alvo: as três famílias Magicless (Marcados, restos da guerra/autômatos, ecos do Estilhaço), povos que se rendem (poupar/executar) e flora regional com papel na alquimia.

## Escopo

- §3.6 Restos da guerra; §3.7 Ecos do Estilhaço; §3.8 Povos não são bestas (dono da regra de rendição: primeira confirmação processada, `design-review-2026-12-03.md` §3.2a item 4); §3.10 Flora; partes de §3.5 que citam essas famílias
- "Perguntas abertas" do GDD: decidir antes das stories afetadas

## Fora de escopo

- §3.9 Próximas regiões (fora do brief). Comportamento base e ataque com aviso (`fauna-comportamento-e-aviso`).

## Depende de

- `fauna-comportamento-e-aviso`; `missoes-cadeias-e-quadro` (rendição); `economia-e-loja` (tributo).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | spawn por chunk | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (espécies em dados).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/bestiario-e-ecologia.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/bestiario-e-ecologia.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Marcados pela Corrente: atração pela Carga e tom triste | Integration | Ready | ADR-0006, ADR-0003 |
| 002 | Autômatos: regra de alvo por Graça e Sentinela de trincheira | Integration | Ready | ADR-0006, ADR-0003 |
| 003 | Restos da guerra: rastejante, andador, mula e caixa | Integration | Ready | ADR-0006, ADR-0003 |
| 004 | Ecos do Estilhaço e bichos Estilhaçados | Integration | Ready | ADR-0006, ADR-0003 |
| 005 | Povos: acampamento, rendição e execução | Integration | Ready | ADR-0006 |
| 006 | Flora regional e nós novos | Integration | Ready | ADR-0006 |
| 007 | Gradiente da guerra pela cicatriz do tile | Logic | Ready | ADR-0006, ADR-0003 |
