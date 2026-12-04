# Story 007: Consumíveis novos: unguento, comida e atadura

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.9
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: §3.9 (consumíveis)

**ADR Governing Implementation**: ADR-0004 (Aceito): efeito no servidor.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Unguento de resina: por 10 min, −30% de Exposição ganha (morte e circuito); não trata Exposição já ganha.
- [ ] Carne assada e peixe na brasa: +2 vida/s por 20 s fora de combate; interrompe ao entrar em combate.
- [ ] Atadura de couro: canalizada 3 s, cura 30; dano interrompe sem gastar.
- [ ] Grau de consumível feito multiplica o efeito (poção Boa cura 55).
- [ ] Números em dados.

---

## Implementation Notes

- Receitas na alquimia e fogueira são de oficios/acampamento; aqui o item e o efeito.

## Out of Scope

- Receitas (oficios), fogueira (acampamento), venda (economia).

## Files

- `src/shared/items.gd`, `src/entities/player.gd`, `data/itens/consumiveis.json` (novo)
- `tests/test_item_consumiveis.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_consumiveis.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
