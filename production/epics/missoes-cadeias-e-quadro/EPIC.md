# Epic: Missões — cadeias, diálogo e quadro de avisos

> **Layer**: Feature
> **GDD**: design/gdd/missoes.md
> **Architecture Module**: `src/shared/quests.gd`, `src/entities/player.gd` (aceite/progresso), `src/client/hud.gd` (rastreador)
> **Status**: Ready
> **Stories**: 7 (abaixo)

## Overview

- Hoje (§0): só "matar" e "entregar"; um passo e um pré-requisito; aceite automático; abate genérico; nada se repete; recompensa ignora nascimento; doadores fixos no código; Marta manda o nível 2 para zona 4+.
- Alvo: cadeias de passos em dados com objetivos variados, condições e escolhas; quatro tipos (história, secundária, contrato, evento de área); diálogo com texto inteiro e respostas; rastreador com pista.

## Escopo

- §3.1 Tipos; §3.2 Estrutura em dados; §3.3 Objetivos; §3.4 Diálogo com escolha; §3.5 Quadro de avisos (orçamento de ouro em `economia.md` §3.7); §3.6 Eventos de área; §3.7 Recompensas por nascimento; §3.8 Lista da região (as 5 missões atuais migram para o formato novo); §3.9 Rendição (regra dona: bestiário; aqui só a escolha)
- Corrigir a faixa da missão da Marta

## Fora de escopo

- O conteúdo do arco do Cinzento (`arco-do-cinzento-e-progressao`).

## Depende de

- `estado-persistente-v2` (flags, cadeias, contratos do dia); `npcs-vivos-e-servicos` (caixa de diálogo).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | estado de missão por personagem | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (formato de dados: cadeias, condições). ADR-P2 se o sorteio diário de contratos usar o relógio do mundo.

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/missoes.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/missoes.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Missões em dados e cadeias de passos | Integration | Ready | ADR-0006, ADR-0002 |
| 002 | Objetivos de pista, rastro, uso, ofício, noite e escolha | Integration | Ready | ADR-0006 |
| 003 | Escoltar, defender, guiar e crédito em grupo | Integration | Ready | ADR-0006 |
| 004 | Oferta, recusa e escolha na caixa de diálogo | UI | Ready | ADR-0004 |
| 005 | Quadro de avisos e contratos do dia | Integration | Ready | ADR-0006 |
| 006 | Eventos de área e alvo de passo | Integration | Ready | ADR-0003, ADR-0005 |
| 007 | Recompensa por nascimento e rendição nos objetivos | Logic | Ready | ADR-0006 |
