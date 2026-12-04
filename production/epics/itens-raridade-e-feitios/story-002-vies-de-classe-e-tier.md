# Story 002: Viés de classe e origem de cada tier

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.4, §3.6, §4.2
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critérios 2 e 3

**ADR Governing Implementation**: ADR-0006 (Aceito): chances por criatura e zona em dados.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Drop de equipamento sai com probabilidade β = 0,6 do conjunto que a classe de quem abateu usa (armas da classe + toda cabeça e corpo); senão do tier inteiro (F4.2).
- [ ] Para um Vagante sem Graça, ≥ 75% dos equipamentos sorteados podem ser equipados.
- [ ] Chance de equipamento por criatura e zona de §3.6 em dados (lobo/javali 4%/5% na zona 3, 5%/6% na zona 4, urso 15%).
- [ ] Tier 2 só de urso (40%) e da zona 4 (20%); nenhuma outra fonte de drop solta tier 2 (teste por tabela).
- [ ] β e chances em dados.

---

## Implementation Notes

- Zona do abate pela posição do bicho (`WorldLayout.zone`).

## Out of Scope

- Mercador, espólio, forja e missões (outros épicos).

## Files

- `data/itens/drops_equipamento.json` (novo), `src/shared/items.gd`, `src/entities/player.gd`
- `tests/test_item_drop_tier.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_drop_tier.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001 deste épico
