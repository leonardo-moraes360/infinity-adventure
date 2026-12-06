# Story 008: Vozes da fauna e dos pets

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.4 (ids novos), §3.5
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 3

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio; manifesto é dado (`assets/audio/sfx_manifest.json`, gerado por `tools/audio/sfx.py`) e lógica de cliente (`Sfx`).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cada espécie de `animal.gd` tem aviso, dano e morte próprios (`<especie>_aviso|dano|morte`), em vez de muda.
- [ ] Pets: `pet_<especie>_alegre|alerta|dor` tocam nas reações já replicadas (saudação, alerta, caído), prioridade 1 para o dono e 3 para os outros.
- [ ] Ids gerados pela síntese do `tools/audio/sfx.py` (sem áudio de terceiros).

---

## Files

- `tools/audio/sfx.py`, manifesto, `src/entities/animal.gd`, `src/entities/pet.gd` (lado de som)
- `tests/test_som_fauna.gd` (novo)

## Out of Scope

- Autômatos e povos: placeholder até a arte e o desenho de som deles.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_som_fauna.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
