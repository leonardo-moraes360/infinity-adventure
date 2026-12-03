# Epic: Animação cartum (motor e gerador)

> **Layer**: Presentation
> **GDD**: design/gdd/personagens-e-animacao.md
> **Architecture Module**: `src/client/sprite_sheet.gd`, `src/client/dir_anim.gd`, `src/shared/appearance.gd`, entidades (`player.gd`, `wolf.gd`, `animal.gd`, `villager.gd`, `pet.gd` — lado visual), `tools/art/manequim.py`, `pseudo_px.py`
> **Status**: Ready — Camada A entra no **primeiro slice**
> **Stories**: 3 (só o recorte do slice 1; resto do épico ainda sem stories)

## Overview

- Hoje (§0): ciclo de andar inclui a pose parada e manca; braços não balançam; timing uniforme; parado = estátua; ritmo do passo não acompanha a velocidade; virada reinicia o passo; ataque sem antecipação nem peso; dano é só cor; morte some de uma vez; sem movimento secundário.
- Alvo: registro **cartum de trincheira** (V9): antecipação, overshoot, squash & stretch, smears, reações legíveis; primeiro com técnicas no motor sem sprite novo (Camada A), depois no gerador (Camada B).

## Escopo

- §3.1 Princípios; §3.2 Camada A (hit-stop visual, squash no impacto, respiração/idle, segurar o quadro de preparo até `windup_until`, duração por quadro, ritmo do passo pela velocidade, virada com `DirAnim.switch`, morte com queda); §3.3 Camada B (ciclo de andar sem pose parada, braços, timing por quadro, mesma contagem ou +1 por direção); §3.4 Lista por entidade; §3.5 Leitura (silhueta, nascimento, NPCs em sheet); §4

## Fora de escopo

- **Refazer os sprites das 6 classes** (frente do PR #59). Camada B que regenere sheets de classe só depois do merge do PR #59 e coordenada com ele (mesmo contrato `docs/arte/CONTRATO_DE_SPRITES.md`).

## Depende de

- `combate-fases-e-impacto` (evento de acerto, fases); `fauna-comportamento-e-aviso` (`windup_until`). Idle, passo e morte não dependem de nada.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0001 (**proposto**) | 2.5D: mundo 3D, câmera ortográfica, sprites billboard | ALTO (render 4.7) |

## ADRs que faltam (pré-requisito)

- ADR-P1 para a parte de golpe/reação (hit-stop é local ou do mundo?).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/personagens-e-animacao.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Stories

Recorte do slice 1 "o golpe que pesa" (ordem em `production/epics/index.md`, "Slice 1 — ordem de execução"). ADR-0004 aceito em 2026-12-03: todas Ready.

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | SpriteMotion base — respiração, passo, virada, morte | Visual/Feel | Ready | N/A — não depende do acerto (ADR-0001 referência) |
| 002 | Preparo segurado até windup_until e golpe do atacante | Visual/Feel | Ready | ADR-0004 |
| 003 | Reação ao acerto — hit-stop, vibração, flash, recuo, câmera | Visual/Feel | Ready | ADR-0004 |

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/personagens-e-animacao.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta
