# Story 001: Relógio do mundo e tabela de fases

> **Epic**: Mapa por dados de zona e relógio do mundo
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/cenario-e-mapa.md` §3.6
**Requirement**: `TR-cenario-???` (TR registry vazio) → critérios do GDD citado

**ADR Governing Implementation**: ADR-0005 (Aceito): hora do mundo = unix do servidor, desvio entregue ao cliente no login; tudo passa por `WorldClock`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: só `Time.get_unix_time_from_system()` e aritmética inteira.

---

## Acceptance Criteria

- [ ] `WorldClock` (`src/shared/world_clock.gd`) com `now()`, `day_phase()`, `period(fase)` e `is_rule_night(fase)` pela tabela única de §3.6 (Manhã, Tarde, Crepúsculo, Noite, Madrugada, Crepúsculo).
- [ ] Noite de regra = [0,55; 0,95), igual a hoje; `SpawnTables` e `Atmosphere` leem a fase do `WorldClock` (nada mais lê o relógio do sistema para a fase).
- [ ] O servidor manda `server_unix` ao cliente no fim do login e a cada 60 s; o cliente fixa `offset = server_unix − unix_local + RTT/2` e ignora correções < 2 s.
- [ ] Cliente com relógio 1 h errado vê a mesma fase que o servidor depois do login (teste com relógio injetado).
- [ ] `--hora=` continua fixando a fase nos dois lados.
- [ ] Bordas da tabela testadas (0,25; 0,50; 0,55; 0,75; 0,95).

---

## Out of Scope

- Clima (story-002); visual de cada período (épico cenario-visual-e-clima).

## Files

- `src/shared/world_clock.gd` (novo), `src/shared/spawn_tables.gd`, `src/client/atmosphere.gd`, `src/autoload/session.gd`; `tests/test_world_clock.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_world_clock.gd` passando
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
