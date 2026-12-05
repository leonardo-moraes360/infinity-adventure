# Story 008: Códex e capítulo na interface

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.3, §6 (HUD)
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: apoio aos critérios 2 e 4

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova; usa `UiKit`.

---

## Acceptance Criteria

- [ ] Uma aba do diário mostra o capítulo atual e os nomes do Cinzento já ouvidos (quem disse e o nome), com os não ouvidos como "???".
- [ ] Os sonhos vistos aparecem relidos em itálico; títulos ganhos listados.
- [ ] O servidor manda só o que o jogador já tem (nada de spoiler no cliente).

---

## Files

- `src/client/` (aba do diário/códex), `src/entities/player.gd` (`_publish_state`)
- `tests/test_historia_codex_ui.gd` (novo, se houver lógica)

## Out of Scope

- Arte nova de moldura: usa o tema atual.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: Captura da aba em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001 e 004
