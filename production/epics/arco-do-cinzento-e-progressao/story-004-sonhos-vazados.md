# Story 004: Sonhos vazados pela Exposição

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.6, §4 (limiar de sonho), §5
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critério 3

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `Label` com fade por `Tween`; nenhuma API nova.

---

## Acceptance Criteria

- [ ] Limiar `L1 + passo × (i − 1)` (padrão 25 / 10, de dados); só para quem nasceu sem Graça.
- [ ] Condições: Exposição atual ≥ limiar, zona ligada ao arco, noite (`SpawnTables.is_night`), capítulo do fragmento já iniciado.
- [ ] Cada fragmento toca uma vez (`story.dreams`) e entra no códex o nome "sem nome: onde estou?".
- [ ] Sem Graça com Exposição 40 à noite na Floresta das Bruxas com cap. 2 ativo vê o fragmento 1 e não o vê de novo (critério 3).
- [ ] Cliente: texto em itálico no centro, 4 s, som abafado; a Exposição cair no meio não corta o fragmento.

---

## Files

- `src/shared/dreams.gd` (novo), `data/historia/sonhos.json` (novo)
- `src/entities/player.gd` (checagem no servidor), `src/client/hud.gd` (janela de sonho)
- `tests/test_historia_sonhos.gd` (novo)

## Out of Scope

- Música ou SFX próprios do sonho (usa o abafado existente).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_historia_sonhos.gd` passando + captura da janela de sonho em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 001
