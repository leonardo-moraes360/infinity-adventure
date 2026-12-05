# Story 005: Rota A: o Coração de Cinza e a escolha

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.5 (rota A, convivência no mundo), §5
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critério 10

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`. O chefe de mundo já nasce em `AreaEvents._tick_boss`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] O Cinzento caído dá um "Coração de Cinza" a cada jogador que causou dano e ainda não tem desfecho.
- [ ] Levar ao Mestre: `coracao_mestre`, título "Caçador do Cinzento", Vila +150.
- [ ] Devolver à bruxa na Clareira: `coracao_raizes`, título "Quem devolveu à terra", Raízes +150, amuleto ensinado e o último sonho ("dorme de novo").
- [ ] Quem já tem desfecho e ajuda a derrubar o Cinzento ganha o espólio normal, sem Coração, e mantém o desfecho (critério 10).
- [ ] Coração guardado sem escolha não é desfecho; se o jogador acalmar o Cinzento antes, vira "Coração apagado" (vendável, sem efeito).
- [ ] Quem acalmou e luta ouve o bark da bruxa, sem perda de reputação.

---

## Files

- `src/world/area_events.gd` (queda do Coração), `src/entities/player.gd` (entrega), `data/itens/*`, `data/npcs/bruxa.json`
- `tests/test_historia_coracao.gd` (novo)

## Out of Scope

- A luta do Cinzento (chamados em 70% e 35%) é do bestiário.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_historia_coracao.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001 e 003
