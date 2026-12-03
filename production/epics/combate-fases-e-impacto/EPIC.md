# Epic: Combate em fases e impacto

> **Layer**: Core
> **GDD**: design/gdd/habilidades-e-efeitos.md
> **Architecture Module**: `src/shared/combat.gd`, `src/shared/skills.gd`, `src/server/shot_system.gd`, `src/entities/player.gd` (ações), `src/client/skill_fx.gd`, `src/client/floating_text.gd`
> **Status**: Ready (bloqueado até ADR-P1) — **primeiro slice**
> **Stories**: 8 (só o recorte do slice 1; resto do épico ainda sem stories)

## Overview

- Hoje (habilidades §0): tudo é instantâneo; Rolamento/Investida teleportam num tick; acerto sem peso (sem hit-stop, sem empurrão, só pisca vermelho); o som de acerto toca mesmo quando erra; o disco de área some antes do dano; áreas não carregam efeito.
- Alvo: toda skill e ataque básico em três fases (preparo, ativo, recuperação) com janelas de cancelamento; todo acerto **confirmado pelo servidor** gera resposta em camadas (hit-stop, empurrão, piscar, número, som); telegrafia dura até o impacto.
- É o épico de maior redução de "duro" por linha de código.

## Escopo

- §3.1 Estrutura de uma skill (fases, cancelamento)
- §3.2 Cadeia do ataque básico (inclui regra do sem Graça: 1º/2º elo sem preparo de regra, `classes.md` §3.1 regra 3)
- §3.3 Impacto (hit-stop, empurrão, squash no alvo — quadros vêm de `personagens-e-animacao.md`)
- §3.4 Telegrafia (marcador até cair; cores das skills sem cor)
- Dash/Investida como movimento ao longo de ticks (fim do teleporte)
- `drop_area` passa a levar efeito
- Evento de confirmação de acerto consumido por animação (`animacao-cartum`), som (`som-golpe-e-manifesto-v2`) e número (`interface-tema-e-componentes`)

## Fora de escopo

- Estados novos e rendimento decrescente, catálogo revisado, clima (épico `estados-e-catalogo-de-skills`); assinaturas de classe (`classes-ritmo-e-assinatura`); preparo dos inimigos (`fauna-comportamento-e-aviso`).

## Depende de

- ADR-P1. Recomendado ADR-P5 antes (o código de ação vive em `player.gd`, 1758 linhas).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0001: Stack (**proposto**) | servidor autoritativo ENet, regras em `src/shared/` | ALTO |

## ADRs que faltam (pré-requisito)

- **ADR-P1 — Ação em fases e confirmação de acerto**: onde vivem as fases (servidor), como `windup_until` e o acerto confirmado chegam ao cliente (RPC/sincronizador, ordem, latência ~75 ms citada no bestiário §4), hit-stop local vs. global, dash por ticks com colisão. Bloqueia este épico, `fauna-comportamento-e-aviso`, o lado de golpe de `animacao-cartum` e `som-golpe-e-manifesto-v2`.
- **ADR-P5 — Decomposição do `player.gd`** (recomendado).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/habilidades-e-efeitos.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Stories

Recorte do slice 1 "o golpe que pesa" (ordem em `production/epics/index.md`, "Slice 1 — ordem de execução"). ADR-0004 aceito em 2026-12-03: todas Ready.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 000 | Spike de rede no Godot 4.7.2 (etapa 0) + captura "antes" | Integration | Ready | ADR-0004 (pré-condição) |
| 001 | Base pura — Ticks, ActionRunner, HitEvent, F1–F3 | Logic | Ready | ADR-0004 |
| 002 | Acerto confirmado — CombatResolver e CombatFeed | Integration | Ready | ADR-0004, ADR-0003 |
| 003 | Deslocamento por ticks (dash e empurrão) | Logic | Ready | ADR-0004 |
| 004 | Fases do jogador no servidor e cadeia do básico | Logic | Ready | ADR-0004 |
| 005 | Campo action, predição e telegrafia até o impacto | Integration | Ready | ADR-0004 |
| 006 | Esquiva compensada (DodgeHistory, PendingHits) | Logic | Ready | ADR-0004 |
| 007 | Validação do slice — antes × depois e playtest | Integration | Ready | ADR-0004 |

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/habilidades-e-efeitos.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
