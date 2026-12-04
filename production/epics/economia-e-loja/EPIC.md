# Epic: Economia de ouro e loja do Otávio

> **Layer**: Feature
> **GDD**: design/gdd/economia.md (+ itens.md §3.8, §3.12, §3.13, §4.5, §4.8)
> **Architecture Module**: `src/shared/character_stats.gd` (ouro), `src/shared/items.gd` (V e lista), `src/entities/villager.gd` + `player.gd` (serviços), nova janela de loja em `src/client/`
> **Status**: Ready
> **Stories**: 6 (abaixo)

## Overview

- Hoje (systems-index §4): ouro entra (moedas de abate) e quase não sai; nada tem preço; "Um dia abro uma loja"; ferramentas de graça; materiais sem venda; poção é sobra.
- Alvo: todas as fontes e sumidouros do GDD com seus knobs (`k_ouro_abate`, fator de venda, cota diária, τ, `C_evo`) em dados, loja do Otávio, venda **só de materiais** por lote com saturação, retenção R por faixa dentro do alvo do GDD.
- Os números estão em simulação por outra frente: implementar os knobs como dados e ler os valores do GDD vigente.

## Escopo

- `economia.md` §3.1–3.7, §4.1–4.8 (moedas de abate, venda por lote, conserto e morte D16, Ilsa D22, preço de compra, tributo de poupado, retenção, custo de evolução V33)
- `itens.md` §3.8 (todo material tem saída), §3.12 (lista da loja), §3.13 (espólio de povos), §4.5, §4.8
- Desconto de reputação só na compra (decisão fechada, `design-review-2026-12-03.md` §3.2a item 3)
- Telemetria mínima de F/S por sessão para validar R (critérios §8)

## Fora de escopo

- Troca entre jogadores (§3.8 → `troca-entre-jogadores`). Taxas de bancada (orçamento aqui, regra em ofícios).

## Depende de

- `itens-raridade-e-feitios` (V por item); `npcs-vivos-e-servicos` (caixa de serviço do Otávio); `estado-persistente-v2` (cota diária).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | moeda e item em transação atômica | ALTO |

## ADRs que faltam (pré-requisito)

- Nenhum. Verificar se a cota diária precisa de relógio de servidor (ADR-P2).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/economia.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/economia.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Moedas de abate com k_ouro_abate | Logic | Ready | ADR-0002, ADR-0006 |
| 002 | Venda de materiais por lote com saturação | Integration | Ready | ADR-0002, ADR-0006 |
| 003 | Loja do Otávio | Integration | Ready | ADR-0002, ADR-0006 |
| 004 | Sumidouros: conserto, Ilsa, evolução e atomicidade | Integration | Ready | ADR-0002 |
| 005 | Telemetria de ouro e simulação de retenção | Logic | Ready | ADR-0002 |
| 006 | Tributo de povo poupado | Logic | Ready | ADR-0006 |
