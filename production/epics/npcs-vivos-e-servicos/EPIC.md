# Epic: NPCs vivos e serviços da vila

> **Layer**: Feature
> **GDD**: design/gdd/npcs.md
> **Architecture Module**: `src/entities/villager.gd`, `src/client/client_main.gd` (G e fala), `src/entities/player.gd` (serviços)
> **Status**: Ready
> **Stories**: 5 (abaixo)

## Overview

- Hoje (§0): três falas em ciclo iguais para todos; ninguém fala sozinho; uma rotina dia e noite; a vila congela com gente perto; sem reação a nascimento, Queima ou reputação; serviço e conversa disputam o mesmo G; o Mestre fala do cliente; faltam NPCs previstos.
- Alvo: NPC como **dados** (papel, voz, rotina de 4 períodos, falas condicionadas) lidos por um `Villager` único no servidor; barks; balão × caixa com retrato (V15); reação a nascimento, Exposição, reputação, capítulo e hora.

## Escopo

- §3.1 Arquétipos (inclui NPCs que faltam e o Mestre como aldeão); §3.2 Rotinas; §3.3 Barks, balão e caixa (aparência em `interface-tema-e-componentes`); §3.4 Seleção de fala; §3.5 Reação; §4 fórmulas
- Separar serviço e conversa (fim da cadeia fixa do G no cliente)

## Fora de escopo

- Oferta e escolhas de missão (`missoes-cadeias-e-quadro`); retratos/arte nova de NPC em sheet (`animacao-cartum` §3.5).

## Depende de

- `estado-persistente-v2` (reputação); `mapa-dados-e-relogio-do-mundo` (fases do dia).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0003: Mapa em chunks | NPCs replicados por área de interesse | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (formato de dados de conteúdo: perfil de NPC e condições de fala).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/npcs.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/npcs.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | NPC em dados e rotinas de 4 períodos | Integration | Ready | ADR-0006, ADR-0003 |
| 002 | Barks e seleção de fala por condições | Logic | Ready | ADR-0006 |
| 003 | Balão, caixa com retrato e serviço separado da conversa | UI | Ready | ADR-0004 |
| 004 | Reação a nascimento, Exposição, circuitos e reputação | Logic | Ready | ADR-0006 |
| 005 | NPCs que faltam e o Mestre como aldeão | Config/Data | Ready | ADR-0006 |
