# Story 005: Traços de comportamento

> **Epic**: Fauna: comportamento e aviso
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.1, §4 (moral, fome)
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] manada (home comum, fogem juntos), matilha (alfa +30% de vida, cercam por ângulos, moral), predador (caça presas com fome), presa (foge de predador), alarme (avisa em 6 tiles), territorial (aviso de 1,5 s antes de atacar), necrófago, evita:<espécie> (8 tiles).
- [ ] Wolf vira Animal com traços (`wolf.gd` fica adaptador fino).

---

## Out of Scope

- —

## Files

- `src/entities/animal.gd`, `src/entities/wolf.gd`, `src/world/spawn_director.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
