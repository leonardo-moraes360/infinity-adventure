# Story 004: Evolução no 15 custa ouro

> **Epic**: Classes: ritmo e assinatura
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/classes.md` §3.5; `design/gdd/economia.md` §4.8 (valor)
**Requirement**: `TR-classes-???` (TR registry vazio) → critérios de classes §8
**ADR Governing Implementation**: ADR: N/A — regra de classe sobre o servidor existente; usa as fases do ADR-0004 (Aceito)
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Evoluir com o Mestre custa o valor de economia §4.8 (500, em dados); sem ouro, "Faltam N de ouro" e segue Vagante sem perder XP.
- [ ] O ouro sai na mesma transação da evolução (se falhar a gravação, nada muda).
- [ ] Respec continua 100 à parte.

---

## Out of Scope

- Rito narrativo da evolução (arco do Cinzento).

## Files

- `src/entities/player.gd`, `src/shared/progression.gd`; `tests/test_game_flow.gd` ou novo

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
