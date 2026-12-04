# Story 003: Escoltar, defender, guiar e crédito em grupo

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.3 (escoltar, defender, guiar; crédito em grupo)
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critério 7

**ADR Governing Implementation**: ADR-0006 (Aceito): missão = cadeia em `data/missoes/*.json` via `Catalog`. ADR-0002 (Aceito): estado `{state, passo, count, escolhas}` por personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `escoltar`: NPC anda uma rota; falha se morrer ou ficar a > 25 tiles do jogador por 20 s; refaz do início do passo.
- [ ] `defender`: N ondas ou T segundos num raio; falha ao sair do raio por 10 s.
- [ ] `guiar`: atrair um animal com isca da dieta até um marco, sem domar (D25).
- [ ] Crédito em grupo: abate e `defender` contam para todo jogador com o passo que causou dano ou estava no raio; dano de pet e espírito conta para o dono.

---

## Out of Scope

- Eventos de área (006).

## Files

- `src/shared/quests.gd`, `src/entities/player.gd`, `src/entities/villager.gd`, `src/entities/animal.gd`
- `tests/test_missoes_grupo.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_missoes_grupo.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
