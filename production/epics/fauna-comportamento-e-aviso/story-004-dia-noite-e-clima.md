# Story 004: Dia, noite e clima no comportamento

> **Epic**: Fauna: comportamento e aviso
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.2, §3.2.1
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Fora do horário (`diel`), o bicho dorme perto do `home`: não vaga, medo a 40% e o primeiro golpe com +50%.
- [ ] Noturno à noite e o lobo à noite: raio de alerta ×1,3.
- [ ] Chuva: diurnos e crepusculares se abrigam (sem bônus furtivo), pássaros pousam, alarme ×0,5; garoa alarme ×0,75; vento medo das presas ×1,2.
- [ ] O clima nunca encurta preparo.

---

## Out of Scope

- Coruja de dia na neblina (espécie nova, story-006).

## Files

- `src/entities/animal.gd`, `src/entities/wolf.gd`, `data/fauna/especies.json`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
