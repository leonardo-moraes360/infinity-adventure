# Epic: Itens — identidade, raridade e feitios

> **Layer**: Feature
> **GDD**: design/gdd/itens.md
> **Architecture Module**: `src/shared/items.gd`, `src/shared/inventory.gd`, `src/shared/circuits.gd` (objeto), `src/entities/ground_item.gd`
> **Status**: Ready
> **Stories**: 7 (abaixo)

## Overview

- Hoje (§0): bônus é só número (+1–3); o raro quase nunca é da sua classe; tier 2 sem origem; qualidade de artesão (D13) não existe; nomes de fantasia genérica; circuito é botão fixo.
- Alvo: escada de raridade (Simples→Relíquia), **feitios** com efeito de jogo, viés de classe no drop, qualidade de artesão no item, origem de cada tier, nomes do mundo de Auralis, desgaste visível, proteção de clima.

## Escopo

- §3.1 Identidade e nomes; §3.2 Raridade; §3.3 Feitios; §3.4 Viés de classe; §3.5 Qualidade de artesão (dados no item; produção em `oficios-coleta-e-producao`); §3.6 Origem de cada tier; §3.7 Relíquias; §3.9 Consumíveis; §3.10 Circuitos (objeto); §3.11 Desgaste visível (dado; arte em `animacao-cartum`); §3.14 Proteção de clima; §4.1–4.4, §4.6, §4.7

## Fora de escopo

- Valor, venda, loja e espólio (§3.8, §3.12, §3.13, §4.5, §4.8 → `economia-e-loja`). Retêmpera (próxima rodada).

## Depende de

- `estado-persistente-v2` (feitios e artesão gravados). §3.14 e §4.6 dependem de ADR-P2.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | operações de item atômicas, esquema versionado | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (formato de dados de conteúdo: feitios, catálogo). Pendência de design: pesos de raridade sem faixa segura (`design-review-2026-12-03.md` §3.2a, "ainda aberto").

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/itens.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/itens.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Feitios com efeito e raridade no drop | Logic | Ready | ADR-0006, ADR-0002 |
| 002 | Viés de classe e origem de cada tier | Logic | Ready | ADR-0006 |
| 003 | Procedência, nomes do mundo e Relíquias | Logic | Ready | ADR-0006, ADR-0002 |
| 004 | Qualidade de artesão, circuitos e desgaste | Logic | Ready | ADR-0002 |
| 005 | Proteção de clima e feitio Velada | Logic | Ready | ADR-0005 |
| 006 | Tooltip de item e cor de raridade | UI | Ready | ADR-0004 |
| 007 | Consumíveis novos: unguento, comida e atadura | Logic | Ready | ADR-0004 |
