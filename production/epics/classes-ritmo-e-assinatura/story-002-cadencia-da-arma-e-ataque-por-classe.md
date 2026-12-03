# Story 002: Cadência da arma, Guarda e ataque por classe

> **Epic**: Classes: ritmo e assinatura
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/classes.md` §3.4, §4 F2, F9
**Requirement**: `TR-classes-???` (TR registry vazio) → critérios de classes §8
**ADR Governing Implementation**: ADR: N/A — regra de classe sobre o servidor existente; usa as fases do ADR-0004 (Aceito)
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Recarga do básico = recarga da classe × cadência da arma (tabela §3.4); dano do básico × (0,6 + 0,4c).
- [ ] Machado: recarga ×1,3 e dano ×1,12; adagas: dano ×0,9.
- [ ] Espada e escudo: parado e sem atacar por 0,4 s, dano de frente ×0,85 (Guarda).
- [ ] Ataque por classe pela F9 (por nível fracionário): no 15, Vagante 22, Guerreiro 33, Arqueiro 29, Mago 44, Curador 37, Invocador 40; Vagante com Graça recarga 0,75.

---

## Out of Scope

- —

## Files

- `src/shared/combat.gd`, `src/shared/game_classes.gd`, `src/entities/player.gd`; `tests/test_classes_rhythm.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
