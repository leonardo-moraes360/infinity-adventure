# Story 003: Nível por zona e escala

> **Epic**: Fauna: comportamento e aviso
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.4, §3.5, §4
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Bicho do diretor de spawn nasce com nível sorteado na faixa da espécie cortada pela da zona, com peso 2× nos dois terços de baixo.
- [ ] Vida, dano e XP escalam do nível base: vida ×(1 + 0,12d), dano ×(1 + 0,08d), XP max(1, round(xp × (1 + 0,08d) × 0,075)); hostis ×1,5 em vida e dano. Exemplos do GDD: lobo 10 = 72/15/4; lobo jovem 2 = 29/8/2.
- [ ] O nível é replicado (para nome e barra no cliente).

---

## Out of Scope

- Nome com nível desenhado (UX); Marcado (épico bestiário novo).

## Files

- `src/shared/fauna.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/world/spawn_director.gd`; `tests/test_catalog.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
