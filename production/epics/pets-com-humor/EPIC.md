# Epic: Pets com humor

> **Layer**: Feature
> **GDD**: design/gdd/pets.md
> **Architecture Module**: `src/shared/pets.gd`, `src/entities/pet.gd`
> **Status**: Ready
> **Stories**: 7 stories (ver tabela)

## Overview

- Hoje (§0): pet imune e fora do mundo; não reage ao dono; parado = quadro 0; um som para todos; sem nome; sem comando; espécies iguais; fome invisível; utilidade mínima; soltar não existe; cego ao mundo.
- Alvo: bicho com nome, vida e desmaio (nunca morre), fome visível, reações, quatro comandos (Segue, Ataca, Fica, Recolhe), passiva e ativa por espécie, recolhe loot, vínculo, soltar (V35), reações a autômatos (V34) e clima.

## Escopo

- §3.1–3.11; §4
- Ids de som `pet_<espécie>_*` (`design-review-2026-12-03.md` §3.3 item 9) pedidos a `musica-e-ambiencia`/manifesto de `som-golpe-e-manifesto-v2`

## Depende de

- `estado-persistente-v2` (nome, vida, vínculo); `fauna-comportamento-e-aviso` (Marcado não domável, alvo); `combate-fases-e-impacto` (pet leva dano); `animacao-cartum` (idle/reações).

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | estado do pet | ALTO |

## ADRs que faltam (pré-requisito)

- Nenhum específico; ADR-P2 para §3.11 (clima).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/pets.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/pets.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Estado do pet: nome, vida, vínculo e modo | Logic | Ready | ADR-0002 |
| 002 | Vida, dano, desmaio, socorro e luto | Integration | Ready | ADR-0002, ADR-0004 |
| 003 | Comandos: Segue, Ataca, Fica e Recolhe | Integration | Ready | ADR-0002 |
| 004 | Passiva e ativa por espécie | Logic | Ready | ADR-0004 |
| 005 | Recolher loot reservado ao dono | Integration | Ready | ADR-0002 |
| 006 | Humor, reações, saudação, nascimento e clima | Visual/Feel | Ready | ADR-0002 |
| 007 | Painel do pet e soltar | UI | Ready | ADR-0002 |
