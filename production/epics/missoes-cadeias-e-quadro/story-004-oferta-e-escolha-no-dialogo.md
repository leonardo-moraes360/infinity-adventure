# Story 004: Oferta, recusa e escolha na caixa de diálogo

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.4
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critérios 2, 3 e 11

**ADR Governing Implementation**: ADR-0004 (Aceito): cliente apresenta; o servidor grava flags e reputação.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] G num NPC com oferta abre a caixa com retrato, texto inteiro, "Aceitar" e "Agora não"; recusar mantém a oferta.
- [ ] Respostas de sabor mostram uma fala extra e voltam; respostas de escolha gravam flags e reputação, avisam "Isso não tem volta" e não se desfazem.
- [ ] A escolha sobrevive a relogar; escolhas nunca bloqueiam evolução nem o arco.
- [ ] Captura da caixa com oferta e com escolha.

---

## Out of Scope

- Rendição (007).

## Files

- `src/client/npc_dialog.gd`, `src/entities/player.gd`, `src/shared/quests.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: captura em `production/qa/evidence/` + teste de flags no banco.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001; npcs-vivos-e-servicos/story-003
