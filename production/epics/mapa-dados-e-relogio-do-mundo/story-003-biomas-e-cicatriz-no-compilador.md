# Story 003: Biomas por zona e cicatriz no compilador

> **Epic**: Mapa por dados de zona e relógio do mundo
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/cenario-e-mapa.md` §3.1, §3.2, §4.1, §4.2
**Requirement**: `TR-cenario-???` (TR registry vazio) → critérios do GDD citado

**ADR Governing Implementation**: ADR-0003 adendo A (aceito em 2026-12-03); antes: precisava da atualização do ADR-0003 (campos `tinta`/`cicatriz` no `MapData` e camada `marcas.png`), pedida em cenario-e-mapa §6.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: só `Time.get_unix_time_from_system()` e aritmética inteira.

---

## Acceptance Criteria

- [ ] `data/cenario/biomas.tres` com um registro por zona (§3.1).
- [ ] O compilador grava `tinta` (RGB8) e `cicatriz` (8 bits) por tile com a mistura de raio `R_MISTURA` (4.1) e a fórmula 4.2.
- [ ] Sai o limiar `x >= 23` de todo o código.
- [ ] Cicatriz monotônica pela trilha central da vila até x 580 (§8.2).

---

## Out of Scope

- Visual (cenario-visual-e-clima).

## Files

- `tools/mapa/compilar.gd`, `src/shared/map_data.gd`, `src/shared/world_layout.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: teste sobre o mapa compilado
**Status**: [ ] Not yet created

## Dependencies

- Depends on: ADR-0003 atualizado
