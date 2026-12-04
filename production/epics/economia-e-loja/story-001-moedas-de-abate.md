# Story 001: Moedas de abate com k_ouro_abate

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §3.1, §3.2, §4.1, §5 (teto)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critério 1

**ADR Governing Implementation**: ADR-0002 (Aceito): ouro e item na mesma transação. ADR-0006 (Aceito): knobs em `data/economia/`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Moeda por abate = `round(U(min, max) · k_ouro_abate)`, meio para cima, sorteio no servidor; `k_ouro_abate` = 0,16 e `GOLD_DROP` em dados (javali 3–8, lobo jovem 2–5).
- [ ] Em 10 000 abates de lobo, média 0,83 ± 0,02 e nenhum fora de [0, 1]; urso só em [2, 5].
- [ ] Abate que dá 0 de ouro não deixa moeda no chão.
- [ ] Ouro tem teto de 999 999: acima disso a moeda fica no chão com reserva e o jogador vê "Bolsa cheia de ouro".

---

## Implementation Notes

- `GOLD_DROP` já vem de `data/fauna/drops.json` (fauna/006); o knob vai para `data/economia/economia.json`.

## Out of Scope

- Venda, loja e sumidouros (stories 002–004).

## Files

- `data/economia/economia.json` (novo), `data/fauna/drops.json`, `src/shared/items.gd`, `src/entities/player.gd`
- `tests/test_economia_moedas.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_economia_moedas.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
