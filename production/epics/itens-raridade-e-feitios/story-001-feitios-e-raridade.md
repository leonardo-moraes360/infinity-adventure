# Story 001: Feitios com efeito e raridade no drop

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.2, §3.3, §4.1, §5 (item antigo com bonus)
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critérios 1 e 8

**ADR Governing Implementation**: ADR-0006 (Aceito): catálogo de feitios em `data/itens/feitios.json` via `Catalog`. ADR-0002 (Aceito): `data` do item gravado, sanitizado ao carregar.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Catálogo de feitios de §3.3 em dados: efeito por tier, slots, peso Trincheira/Academia.
- [ ] Raridade sorteada pela F4.1 (pesos 55/35/9/1 com `k_r` por criatura; urso Raro ×2, Relíquia ×3): Simples 0 feitio, Notável 1, Raro 2; Relíquia fica para a story 003.
- [ ] Em 10 000 drops simulados de lobo na zona 3, raridades a ±1 ponto de 55/35/9/1.
- [ ] Feitios somam no servidor: Afiada (ataque), Reforçada (defesa), Robusta (vida máx), Incansável (estamina máx), Bento (mana máx), Ligeira (recarga do básico), Leve (peso), Durável (durabilidade máx da instância), Isolada (Exposição ganha), Absorvente (Carga por abate), Rúnica (dano de magia).
- [ ] Sem repetir feitio no mesmo item; feitio fora do slot não é sorteado.
- [ ] Feitio que não serve ao nascimento do portador (Bento e Velada sem Graça; Isolada e Absorvente com Graça) fica no item e não soma.
- [ ] Item antigo com `bonus` carrega como o feitio equivalente (attack → Afiada, defense → Reforçada) sem perder valor.
- [ ] O nome do item ganha os feitios ("Machado de sapa, afiado e isolado").

---

## Implementation Notes

- Substitui `BONUS_ROLLS` e `roll_rare_gear`; o valor rolado de cada feitio fica em `data.feitios` como `{id: valor}` (lista de ids da v2 continua aceita).
- Encerada e Velada só entram como dado aqui; efeito nas stories 005.

## Out of Scope

- Viés de classe e tier por fonte (002), Relíquias (003), qualidade de artesão (004), clima e Velada (005), tooltip (006).

## Files

- `data/itens/feitios.json` (novo), `src/shared/items.gd`, `src/shared/character_stats.gd`, `src/entities/player.gd`
- `tests/test_item_feitios.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_feitios.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/estado-persistente-v2/story-004-item-v2-feitios-e-artesao.md`
