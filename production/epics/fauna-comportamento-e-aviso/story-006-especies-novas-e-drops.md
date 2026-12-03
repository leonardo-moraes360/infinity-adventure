# Story 006: Espécies novas da região e regras de drop

> **Epic**: Fauna: comportamento e aviso
> **Status**: Ready
> **Layer**: Core
> **Type**: Config/Data
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.5, §3.11
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Corvo, coruja, raposa e lobo jovem nos dados e nas tabelas de spawn por zona.
- [ ] Tabela de poção e drops por espécie de §3.11 em dados.
- [ ] Arte das espécies novas (pedido ao pixel-artist; provisório enquanto não chega).

---

## Out of Scope

- Marcados e restos da guerra (bestiário novo).

## Files

- `data/fauna/*.json`, `src/shared/spawn_tables.gd`, `src/shared/items.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Config/Data
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002, story-005
