# Story 006: Flora regional e nós novos

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.10
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critério 10

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk. Coleta pelas regras de `oficios` (story 001).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Nós novos em dados, com cargas e recarga da coleta: raiz-de-bruxa (zona 3, perto de amuletos), flor-da-lua (Clareira da Lua, só à noite), cardo-cinza (crateras), musgo-de-veio (onde a Corrente aflora), junco (Remanso), mel (colmeias; picada de 3 sem fumaça), cogumelo-de-trincheira (Campo de Cinzas, noite).
- [ ] Itens novos no catálogo com qualidade (Fluidez, Fixidez, Ardor) e potência de `data/oficios/plantas.json`.
- [ ] A flor-da-lua só se coleta à noite; a bolota cai do carvalho e alimenta um javali domado.
- [ ] Receitas de alquimia que esperavam essas plantas (poção de estamina, poção de mana) entram em `receitas.json`.

---

## Files

- `src/shared/gathering.gd`, `data/oficios/coleta.json`, `data/oficios/receitas.json`, `src/shared/items.gd`, mapa (`tools/mapa`)
- `tests/test_bestiario_flora.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_flora.gd` passando + captura de um nó novo.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
