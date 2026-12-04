# Story 005: Quadro de avisos e contratos do dia

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.5; `economia.md` §3.7 (orçamento)
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critério 6

**ADR Governing Implementation**: ADR-0006 (Aceito): missão = cadeia em `data/missoes/*.json` via `Catalog`. ADR-0002 (Aceito): estado `{state, passo, count, escolhas}` por personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Quadro na Praça do Poço: cada personagem vê 3 contratos sorteados pela faixa de nível; o sorteio troca às 06:00 do servidor.
- [ ] Até 3 entregas por dia (a 4ª é recusada); 1 troca grátis por dia, as outras custam ouro.
- [ ] Famílias: caça com `onde`, coleta para um NPC, pesca, patrulha (`ir` a 3 marcos), entrega ao posto; 3 variantes de texto com remetente.
- [ ] Recompensa: XP (f 0,1), ouro (5 × L), Vila +10; sem itens raros; dentro do orçamento ≤ 15 × L de ouro por dia.

---

## Out of Scope

- Segundo quadro no posto (cap. 2).

## Files

- `data/missoes/contratos.json` (novo), `src/shared/contracts.gd` (novo), `src/entities/player.gd`, `src/client/board_window.gd` (novo)
- `tests/test_missoes_quadro.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_missoes_quadro.gd` passando + captura do quadro.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
