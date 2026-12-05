# Story 003: Restos da guerra: rastejante, andador, mula e caixa de suprimento

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.6, §4 (cicatriz ≥ 0,75)
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critério 14 (parte dos autômatos)

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Rastejante de arame: sai das cercas em grupos de 3–5, corte rápido que deixa Lento; drops arame e sucata.
- [ ] Andador de cerco: grande e lento, investida em linha; depois dela o núcleo fica exposto 3 s (dano ×2); drops núcleo de andador e circuito 20%.
- [ ] Mula de carga: neutra, anda em rota fixa; atacada, foge e larga sucata e cristal rachado.
- [ ] Caixa de suprimento: objeto quebrável perto de carroças; poções, ataduras e ouro.
- [ ] Autômatos seguem a regra de alvo da story 002; só nascem em tile com cicatriz ≥ 0,75.
- [ ] Itens novos no catálogo (arame, engrenagem, núcleo de andador, cristal rachado) com os V de `itens.md`.

---

## Files

- `src/entities/automaton.gd`, `data/fauna/automatos.json`, `src/world/spawn_director.gd`, `src/shared/items.gd`
- `tests/test_bestiario_restos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_restos.gd` passando + captura.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
