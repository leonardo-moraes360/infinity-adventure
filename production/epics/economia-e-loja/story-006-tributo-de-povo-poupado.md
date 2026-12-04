# Story 006: Tributo de povo poupado

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §4.6; `itens.md` §3.13, §4.8
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: §4.6 (tributo) e itens §8 critério 15

**ADR Governing Implementation**: ADR-0006 (Aceito): τ e tabelas em dados.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `G_trib = max(0, round(τ·EV_corpo) − V_mat)` como função pura, τ = 0,8 em dados; exemplo do orc dá 9 de ouro + 1 material.
- [ ] Tributo nunca contém equipamento nem Relíquia.
- [ ] Em 10 000 rendições simuladas, valor médio do tributo a ±5% de τ·EV_corpo (ouro e material somados por V).

---

## Implementation Notes

- Rendição e povos hostis só existem depois do 15 (bestiário novo): a função fica pronta e testada para ser ligada lá.

## Out of Scope

- Rendição, janela de escolha e reputação (bestiario-novas-familias, npcs).

## Files

- `src/shared/economy.gd`, `data/economia/economia.json`
- `tests/test_economia_tributo.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_economia_tributo.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002 (V dos materiais)
