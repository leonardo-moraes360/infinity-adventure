# Story 007: Recompensa por nascimento e rendição nos objetivos

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.7, §3.9
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critérios 5, 9 e 10

**ADR Governing Implementation**: ADR-0006 (Aceito): missão = cadeia em `data/missoes/*.json` via `Catalog`. ADR-0002 (Aceito): estado `{state, passo, count, escolhas}` por personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Recompensa com efeito para um nascimento tem par: Cristal (sem Graça) ↔ poção de mana do mesmo valor (com Graça); −N de Exposição ↔ +N × 5 de ouro.
- [ ] Rendição: caixa com "Vá embora." (um toque) e "Não." (segurado); decide o primeiro; reputação só para quem decidiu (npcs §4); sem resposta conta como poupar; XP igual nos três casos.
- [ ] Um `matar` contra um povo se cumpre com poupar, executar, omissão ou fuga.

---

## Out of Scope

- Rendição em si (bestiário novo); a caixa liga quando os povos existirem.

## Files

- `src/shared/quests.gd`, `src/entities/player.gd`, `src/client/npc_dialog.gd`
- `tests/test_missoes_recompensa.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_missoes_recompensa.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001; npcs-vivos-e-servicos/story-004
