# Story 001: Missões em dados e cadeias de passos

> **Epic**: Missões — cadeias, diálogo e quadro de avisos
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/missoes.md` §3.2, §3.3 (matar, entregar, falar, ir), §3.8, §4
**Requirement**: `TR-missoes-???` (TR registry vazio) → missoes §8: critérios 4 e 8 (e a base do 1)

**ADR Governing Implementation**: ADR-0006 (Aceito): missão = cadeia em `data/missoes/*.json` via `Catalog`. ADR-0002 (Aceito): estado `{state, passo, count, escolhas}` por personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Missão = arquivo em `data/missoes/` (id, tipo, nome, doador, nível, condições, passos, recompensa, textos); `Quests.DEFS` vira fachada.
- [ ] As 5 do D26 migradas com a recompensa aprovada; quem já tinha feito continua com ela feita.
- [ ] Passos em sequência com `matar`, `entregar`, `falar` e `ir` (até 6 tiles de um lugar nomeado); o passo do meio avança sozinho; o último entrega no doador.
- [ ] Condições de oferta: nível mínimo, missões feitas, flags, sem_flags, nascimento.
- [ ] Recompensa pela fórmula do tipo (§4) quando a missão pede, com queda fora de faixa (`P > L + 4`).
- [ ] Marta manda caçar nas bordas da Orla (lobo jovem), nunca na zona 3+; nenhuma missão de nível ≤ 3 exige zona de faixa acima de 4.

---

## Out of Scope

- Objetivos novos (002, 003), diálogo de oferta (004), quadro (005).

## Files

- `data/missoes/*.json` (novo), `src/shared/quests.gd`, `src/entities/player.gd`
- `tests/test_missoes_dados.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_missoes_dados.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: estado-persistente-v2/story-002
