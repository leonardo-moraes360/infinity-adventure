# Epic: Estado persistente v2

> **Layer**: Foundation
> **GDD**: vários (ver Escopo) — dono técnico: ADR-0002
> **Architecture Module**: `src/server/persistence/store.gd`, `src/autoload/session.gd`, `src/shared/character_stats.gd`
> **Status**: Ready
> **Stories**: 5 (ver tabela)

## Overview

- Hoje: o personagem grava o que o código "duro" usa (stats, inventário, skills, ofícios coleta/pesca, pet `{species, level, xp, hunger}`, missões por id).
- Alvo: migrações numeradas (ADR-0002 §6) para o estado novo que os GDDs pedem, **antes** dos épicos de Feature, para que cada épico só leia e escreva campos que já existem.
- Só esquema, leitura/escrita e migração de personagens antigos; a regra de jogo de cada campo fica no épico dono.

## Escopo (campos por GDD)

- `pets.md` §3.1 (estado gravado: nome, vida/desmaio, vínculo, humor persistente)
- `historia-e-progressao.md` §3.9 (estado narrativo por personagem: capítulo, códex, fragmentos de sonho, rota)
- `missoes.md` §3.2 (cadeias de passos, flags, escolhas, contratos do dia)
- `npcs.md` §3.5 (reputação)
- `oficios-e-producao.md` §3.1 (ofícios de produção, ramo do 50 — V37 definitivo)
- `itens.md` §3.3, §3.5 (feitios e `data.crafter`/qualidade no item)
- `construcoes.md` §3.6 (baús e guarda-volumes — só o esquema; regra no épico acampamento)

## Fora de escopo

- Mudar o backend (SQLite fica, ADR-0002). Regras de jogo dos campos.

## Depende de

- Nada (Foundation). Bloqueia: pets, missões, npcs, arco, ofícios, itens, acampamento.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | SQLite (godot-sqlite), só o servidor grava, operações de item atômicas, esquema versionado com migrações | ALTO (GDExtension nativa; Godot 4.7 pós-corte) |
| ADR-0001: Stack (status **proposto**) | Godot 4.7, GDScript tipado, servidor autoritativo ENet | ALTO — não conta como cobertura enquanto proposto |

## ADRs que faltam (pré-requisito)

- Nenhum novo. Recomendado: aceitar ADR-0001 (ainda "proposto").

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/* (ver Escopo)` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/* (ver Escopo)` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

`/create-stories` em 2026-12-03, modo autônomo (pedido do dono de seguir os épicos = aprovação). QL-STORY-READY pulado — modo solo.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | [Pet v2 gravado: nome, vida, vínculo, modo, recolher](story-001-pet-v2-nome-vida-vinculo.md) | Logic | Ready | ADR-0002 |
| 002 | [Missões v2 e estado narrativo](story-002-missoes-e-estado-narrativo.md) | Integration | Ready | ADR-0002 |
| 003 | [Ofícios de produção e ramo](story-003-oficios-de-producao-e-ramo.md) | Logic | Ready | ADR-0002 |
| 004 | [Item v2: feitios, qualidade e artesão](story-004-item-v2-feitios-e-artesao.md) | Integration | Ready | ADR-0002 |
| 005 | [Baú e guarda-volumes (esquema)](story-005-bau-e-guarda-volumes.md) | Integration | Ready | ADR-0002 |
