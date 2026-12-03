# Story 004: Camada marcas, verticalidade e Pedra do Uivo

> **Epic**: Mapa por dados de zona e relógio do mundo
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/cenario-e-mapa.md` §3.3, §3.5, §3.8; `design/gdd/construcoes.md` §3.3
**Requirement**: `TR-cenario-???` (TR registry vazio) → critérios do GDD citado

**ADR Governing Implementation**: ADR-0003 adendo A (aceito em 2026-12-03); antes: precisava da atualização do ADR-0003 (camada `marcas.png`, campos `tipo`/`estado` em `entidades.json`).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: só `Time.get_unix_time_from_system()` e aritmética inteira.

---

## Acceptance Criteria

- [ ] Camada `marcas.png` compilada (tipos de §3.3) e rampas em `entidades.json`.
- [ ] Toda trincheira com rampa a cada ≤ 20 tiles; paredão de 2+ níveis sem face sul (§8.8, §8.9).
- [ ] Aviso do compilador para ponto andável a mais de 30 tiles de elemento alto (§8.3).
- [ ] Círculo do Rito a ≥ 20 tiles da arena e ≥ 12 de âncora de spawn (§8.14).

---

## Out of Scope

- Arte das marcas e da arena.

## Files

- `tools/mapa/compilar.gd`, `assets/mapa/PALETA.md`, `src/shared/map_data.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: testes sobre o mapa compilado
**Status**: [ ] Not yet created

## Dependencies

- Depends on: ADR-0003 atualizado; story-003
