# Story 004: Item v2 — feitios, qualidade e artesão no `data`

> **Epic**: Estado persistente v2
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/itens.md` §3.3 (feitios), §3.5 (qualidade de artesão), `design/gdd/oficios-e-producao.md` §3.7
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §3.3/§3.5: item guarda feitios, `Q`/grau, `crafter` e inscrição

**ADR Governing Implementation**: ADR-0002: Persistência (Aceito)
**ADR Decision Summary**: item em linha própria com `data_json`; operações de item atômicas; sanitização ao carregar.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (godot-sqlite)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `data` de equipamento aceita `feitios` (lista de ids, sem repetir), `q` (0–100), `crafter` (nome) e `inscricao` (texto curto filtrado, só em Obra-prima).
- [ ] Ao carregar, feitio desconhecido ou repetido é descartado; `q` fora de [0, 100] é cortado; `inscricao` sem grau Obra-prima é apagada.
- [ ] Itens antigos com `bonus` (o `BONUS_ROLLS` atual) carregam como antes e continuam somando atributo; nenhum item some.
- [ ] O grau (Comum, Bom, Fino, Obra-prima) é derivado de `q` por função pura, não gravado (faixas de itens §3.5, lidas dos dados).
- [ ] Ida e volta pelo banco preserva `feitios`, `q`, `crafter`, `inscricao`; mover e equipar não perdem campos (operação atômica).
- [ ] Tooltip/nome não mudam ainda (só o estado); nenhum valor de atributo muda para itens existentes.

---

## Implementation Notes

- Catálogo de feitios como dados (ids e slots de itens §3.3); números ficam no GDD/épico itens.
- `sanitize_data(def, data)` em `Items`, chamado por `Store.load_items`.

## Out of Scope

- Rolar feitios no drop, efeito dos feitios, rolar qualidade ao fazer (épicos itens e ofícios).

## Files

- `src/shared/items.gd`, `src/server/persistence/store.gd`
- `tests/test_equipment.gd`, `tests/test_persistence.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_equipment.gd` e `tests/test_persistence.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: épicos itens-raridade-e-feitios, oficios-coleta-e-producao
