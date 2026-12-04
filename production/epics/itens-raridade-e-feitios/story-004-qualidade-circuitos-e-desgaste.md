# Story 004: Qualidade de artesão, circuitos e desgaste

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.5, §3.10, §3.11, §4.3, §4.4
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critérios 4 e 5

**ADR Governing Implementation**: ADR-0002 (Aceito): `q` e `crafter` já no `data` (estado-persistente/004).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `Q` pela F4.3 (corte de nível em +20), função pura; `Q` em [0,100] para entradas extremas; nada feito sai abaixo de Comum.
- [ ] Grau multiplica atributo e durabilidade (×1,00/1,10/1,20/1,30) no servidor.
- [ ] Exposição por uso de circuito pela F4.4 (grau e feitio Isolado); nunca < 0,25 nem > 1,0. Circuito que cai é "de trincheira" (Comum, 1,0).
- [ ] Estado de desgaste pela durabilidade: Novo (≥80%), Gasto (40–79%), Avariado (1–39%), Quebrado (0, sem atributos).
- [ ] Números (faixas, multiplicadores, corte) em dados.

---

## Implementation Notes

- Produção (quem chama `Q`) é do épico oficios; aqui só função e efeito no item.

## Out of Scope

- Receitas e forja (oficios). Escurecer a rampa `metal` (animacao-cartum).

## Files

- `src/shared/items.gd`, `src/shared/circuits.gd`, `data/itens/qualidade.json` (novo)
- `tests/test_item_qualidade.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_qualidade.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001 deste épico
