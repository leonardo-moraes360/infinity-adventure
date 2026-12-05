# Story 007: Gradiente da guerra pela cicatriz do tile

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.5 (gradiente V2), §4
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critério 14

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Peso de nascimento das presas `× (1 − 0,6·c)` e dos necrófagos `× (1 + c)`, com `c` a cicatriz do tile.
- [ ] Marcado só com `c ≥ 0,55` (salvo alvo de passo); resto da guerra só com `c ≥ 0,75`.
- [ ] Com RNG semeado, 1.000 nascimentos de presa em `c = 0,5` dão ~70% (±5%) dos de `c = 0`.
- [ ] Galinhas neutras nos Campos (vila e galinheiro), sem XP.

---

## Files

- `src/world/spawn_director.gd`, `src/shared/spawn_tables.gd`, `data/fauna/*.json`
- `tests/test_bestiario_gradiente.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_bestiario_gradiente.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
