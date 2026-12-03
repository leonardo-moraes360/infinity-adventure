# Epic: Interface — tema, componentes e telas

> **Layer**: Presentation
> **GDD**: design/ux/interface-e-componentes.md
> **Architecture Module**: `src/client/ui_kit.gd`, `hud.gd`, `inventory_window.gd`, `skill_book.gd`, `skill_bar_view.gd`, `repair_window.gd`, `minimap.gd`, `nameplates.gd`, `floating_text.gd`, `login_panel.gd`, `creation_window.gd`
> **Status**: Ready — números flutuantes (F do texto de dano) entram no **primeiro slice**
> **Stories**: 1 (só o recorte do slice 1; resto do épico ainda sem stories)

## Overview

- Hoje (§0): janelas aparecem e somem num quadro; foco invisível; barras saltam; mensagens com tempo fixo; número de dano igual para tudo; duas linguagens visuais e widgets crus do tema padrão; sem fonte própria; Exposição e Carga sem forma; rastreador é um `Label`; tudo depende de cor/opacidade.
- Alvo: um **Tema** Godot gerado pelo `UiKit` (tokens) na raiz do HUD e do login, um `UiAnim` com tempos padronizados, estados em todo componente, transições cartum curtas, telas novas (diálogo com retrato, loja, troca).

## Escopo

- §3.1 Tokens; §3.2 Componentes; §3.3 Telas (inclui caixa de NPC, loja, troca, rastreador, criação com peso no nascimento); §3.4 Acessibilidade básica; §4 F1–F9

## Fora de escopo

- Regras dos sistemas por trás das telas (cada épico de Feature).

## Depende de

- Tema e componentes: nada. Telas de loja/troca/diálogo: os épicos donos. Número de acerto: `combate-fases-e-impacto`.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| — | nenhum ADR cobre UI | ALTO (Theme/Control no 4.7, VERSION.md) |

## ADRs que faltam (pré-requisito)

- Nenhum. Ver `docs/engine-reference/godot/` antes de usar API de Theme/AccessKit (4.5+).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/ux/interface-e-componentes.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Stories

Recorte do slice 1 "o golpe que pesa" (ordem em `production/epics/index.md`, "Slice 1 — ordem de execução"). ADR-0004 aceito em 2026-12-03: todas Ready.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Número flutuante por tipo (F2, F3) | UI | Ready | ADR-0004 |

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/ux/interface-e-componentes.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
