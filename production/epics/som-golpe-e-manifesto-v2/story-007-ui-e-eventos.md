# Story 007: Sons próprios de UI e eventos (sem empréstimo)

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.9, §0 itens 5–6
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 3

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio; manifesto é dado (`assets/audio/sfx_manifest.json`, gerado por `tools/audio/sfx.py`) e lógica de cliente (`Sfx`).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Ids distintos com ≥ 2 variantes e `pitch_var` 0,03: `ui_missao_concluida`, `ui_livro_lido`, `ui_pet_domado`, `ui_moeda`, `ui_equipar_metal`, `ui_equipar_couro`, `ui_equipar_tecido`; tom de madeira e latão.
- [ ] Missão concluída, livro lido, pet domado, ouro recebido e equipar tocam o id próprio (nenhum `level_up`/`ui_notificacao` emprestado).

---

## Files

- `tools/audio/sfx.py`, manifesto, `src/entities/player.gd` (cues), `src/client/`
- `tests/test_som_ui.gd` (novo)

## Out of Scope

—

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_som_ui.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
