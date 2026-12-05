# Epic: Troca entre jogadores (V32)

> **Layer**: Feature
> **GDD**: design/gdd/economia.md §3.8 (+ itens.md: o que troca; ux: janela de troca)
> **Architecture Module**: `src/server/persistence/store.gd` (transação de dois personagens), `src/entities/player.gd`, nova janela em `src/client/`
> **Status**: Ready
> **Stories**: 3 stories (ver tabela)

## Overview

- Hoje: não iniciado (systems-index sistema 33).
- Alvo: troca direta de itens e ouro entre dois jogadores, sem leilão: só na área segura da vila, a curta distância, confirmação dupla, atômica, alerta de troca desigual (valores no GDD).

## Escopo

- `economia.md` §3.8; regras de "o que troca" em `itens.md` (itens de missão fora; livros de skill negociáveis, D14); tela de troca em `interface-e-componentes.md` §3.3

## Fora de escopo

- Leilão e venda assíncrona (cortados no brief). PvP.

## Depende de

- `economia-e-loja` (V para o alerta); `interface-tema-e-componentes`.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | transação ACID cobre a troca entre dois personagens | ALTO |

## ADRs que faltam (pré-requisito)

- Nenhum; confirmar com o technical-director que ADR-0002 cobre a troca de dois personagens numa transação.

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
| 001 | Sessão de troca: pedido, ofertas, trava e confirmação | Logic | Ready | ADR-0002 |
| 002 | Troca atômica no servidor e gravação dos dois lados | Integration | Ready | ADR-0002 |
| 003 | Janela de troca | UI | Ready | ADR-0002 |

ADR-0002 cobre a troca: `Store.transaction` já grava tudo ou nada; a troca usa uma transação com os dois personagens.
