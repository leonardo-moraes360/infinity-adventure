# Story 005: Foley de passos por superfície, armadura e cadência

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.7, §4 (Cadência)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 3

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio; manifesto é dado (`assets/audio/sfx_manifest.json`, gerado por `tools/audio/sfx.py`) e lógica de cliente (`Sfx`).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] 5 superfícies, 5 ids (`passo_grama`, `passo_folhas`, `passo_terra`, `passo_pedra`, `passo_agua`), cada um com ≥ 4 arquivos.
- [ ] Camada de armadura a cada 2 passos: sem Graça `foley_placa`, com Graça `foley_tecido`.
- [ ] Cadência `0,34 · vel_base / max(vel, 0,1)` limitada a [0,22; 0,6] s, ×1,15 com `load_ratio > 0,8` (arrasto).
- [ ] Passos de outros jogadores: −6 dB e prioridade 4.

---

## Files

- `tools/audio/sfx.py`, manifesto, `src/entities/player.gd` (lado visual/som), `src/shared/footsteps.gd` (novo, fórmula pura)
- `tests/test_som_passos.gd` (novo)

## Out of Scope

- Passos de NPC e fauna.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_som_passos.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
