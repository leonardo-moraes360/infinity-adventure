# Story 005: Proteção de clima e feitio Velada

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.14, §4.6, §4.7
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critérios 13 e 14

**ADR Governing Implementation**: ADR-0005 (Aceito): clima por zona; efeitos de combate em `data/clima.json`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Itens novos: Capa encerada (corpo, p 0,50 garoa/chuva, defesa −30% do Gibão encerado) e Capuz de pele de lobo (cabeça, p 0,40 vento e 0,15 garoa, defesa −30% do Elmo de chapa); Gibão encerado p 0,25; feitio Encerada +0,25.
- [ ] `Pen_ef = Pen · (1 − min(0,75, Σp))` aplicado às penalidades de clima do jogador (estamina na garoa, calm_delay no vento, percepção na chuva); proteções de peças somam.
- [ ] `Pen_ef ≥ 0,25·Pen` para qualquer combinação de peças e feitios (teste de todas as combinações).
- [ ] Velada: `W_alvo = W_base·(1 + b_G·v)` como função pura; duas Veladas dão o mesmo que uma; sem Graça v = 0.

---

## Implementation Notes

- Neblina e cinza sem proteção de item nesta rodada.
- Sem autômatos no jogo ainda: Velada fica como função testada, ligada quando o bestiário novo trouxer a escolha de alvo.

## Out of Scope

- Escolha de alvo dos autômatos (bestiario-novas-familias).

## Files

- `src/shared/items.gd`, `src/shared/weather.gd`, `src/entities/player.gd`, `data/itens/feitios.json`
- `tests/test_item_clima.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_clima.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001 deste épico; `production/epics/estados-e-catalogo-de-skills/story-004-clima-no-combate.md`
