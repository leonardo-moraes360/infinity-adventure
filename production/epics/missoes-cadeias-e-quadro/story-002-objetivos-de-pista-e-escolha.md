# Story 002: Objetivos de pista, rastro, uso, ofício, noite e escolha

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.3
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critério 1

**ADR Governing Implementation**: ADR-0006 (Aceito): missão = cadeia em `data/missoes/*.json` via `Catalog`. ADR-0002 (Aceito): estado `{state, passo, count, escolhas}` por personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `coletar_pista` (G num objeto visível só com o passo; some para quem já coletou), `seguir_rastro` (3–6 marcas, cada uma revela a próxima; refaz de onde parou), `usar_em` (item perto de um alvo), `oficio` (pescar/coletar algo específico, D23), `estar_a_noite` (no marco entre fases da noite), `escolher` (o passo é a resposta).
- [ ] Uma missão de 3 passos com `seguir_rastro`, `usar_em` e `escolher` é definida só em dados e concluída sem mudar código.

---

## Out of Scope

- Escoltar, defender, guiar (003).

## Files

- `src/shared/quests.gd`, `src/entities/player.gd`, `src/world/quest_marks.gd` (novo), `data/missoes/*.json`
- `tests/test_missoes_objetivos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_missoes_objetivos.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
