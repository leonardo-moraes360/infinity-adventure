# Story 006: Eventos de área e alvo de passo

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.6
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: §3.6

**ADR Governing Implementation**: ADR-0003 (Aceito): instância leve por interesse. ADR-0005 (Aceito): ciclos do relógio do mundo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Evento de área começa sozinho num marco a cada 2–3 ciclos, preferindo a noite; quem está na área entra; recompensa por contribuição (f 0,15, g 4).
- [ ] Alvo de passo ("Lobo chamuscado"): nasce perto de quem tem o passo; só ele e o grupo veem e acertam; some em 3 min sem combate e volta em 30 s.
- [ ] O Cinzento nasce na Pedra do Uivo e renasce a cada 30 min (a luta é do bestiário).

---

## Out of Scope

- Conteúdo do arco (arco-do-cinzento), luta do Cinzento (bestiário).

## Files

- `src/world/area_events.gd` (novo), `src/world/world.gd`, `src/entities/wolf.gd`, `src/shared/quests.gd`
- `tests/test_missoes_eventos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_missoes_eventos.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001–003
