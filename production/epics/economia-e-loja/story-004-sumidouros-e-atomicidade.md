# Story 004: Sumidouros: conserto, Ilsa, evolução e atomicidade

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §3.3, §4.3, §4.4, §4.8, §5
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critérios 5, 6, 7, 8 e 14

**ADR Governing Implementation**: ADR-0002 (Aceito): ouro e item na mesma transação. ADR-0006 (Aceito): knobs em `data/economia/`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Conserto pela F4.3 (`ceil`, por tier, com a máxima da instância); "Consertar tudo" sem ouro suficiente não cobra nada e mostra quanto falta; item a item com ouro parcial conserta o que der.
- [ ] Ilsa: com 23 de ouro e Exposição 40, tratar trata 4 pontos e cobra 20; com Graça a opção não aparece; < 5 de ouro mostra "Faltam N de ouro".
- [ ] Evolução custa 500 (V33): com 499 recusa com "Faltam 1 de ouro"; com 1 265 sobra 765.
- [ ] Toda transação de NPC: falha injetada na gravação do item deixa o ouro igual.
- [ ] Ouro nunca negativo em 10 000 transações aleatórias simuladas.

---

## Implementation Notes

- Conserto, Ilsa e evolução já existem (D16, D22, V33): conferir contra o GDD e cobrir com teste.

## Out of Scope

- Taxas de ofício (oficios).

## Files

- `src/entities/player.gd`, `src/shared/exposure.gd`, `src/shared/progression.gd`
- `tests/test_economia_sumidouros.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_economia_sumidouros.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
