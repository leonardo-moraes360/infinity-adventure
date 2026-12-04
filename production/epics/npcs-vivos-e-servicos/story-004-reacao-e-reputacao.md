# Story 004: Reação a nascimento, Exposição, circuitos e reputação

> **Epic**: NPCs vivos e serviços da vila
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/npcs.md` §3.5, §4 (faixas, reputação de rendição)
**Requirement**: `TR-npcs-???` (TR registry vazio) → npcs §8: critérios 9 e 11

**ADR Governing Implementation**: ADR-0006 (Aceito): perfil de NPC, rotina e falas em `data/npcs/*.json` via `Catalog`. ADR-0003 (Aceito): NPC replicado por área de interesse; servidor decide.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Começo de reputação: Vila 100 sem Graça, 0 com Graça; Raízes 0; povos hostis 0.
- [ ] Com Graça e Vila < 100 a fala é a desconfiada; com Vila ≥ 100, a de vizinho com a variante de reconhecimento; guarda e Mestre não mudam; preço e serviço iguais nos dois casos.
- [ ] Exposto (≥ 50) gera barks de preocupação; Queimado faz Lia e Marta recuarem.
- [ ] Circuito usado a até 10 m do guarda gera bark de aviso; 3 vezes no mesmo dia de jogo → Vila −20.
- [ ] Reputação de rendição pela §4 (p 15 com teto 60/dia, e 30, v 5 com teto 20/dia), clamp 0–1000; faixas Hostil/Tolerado/Trégua como função pura (o ataque por faixa liga com os povos hostis).

---

## Implementation Notes

- Reputação em `story.rep` (estado-persistente/002).

## Out of Scope

- Ataque dos povos hostis (bestiário novo).

## Files

- `src/shared/reputation.gd` (novo), `src/entities/player.gd`, `src/entities/villager.gd`, `data/npcs/*.json`
- `tests/test_npc_reputacao.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_npc_reputacao.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
