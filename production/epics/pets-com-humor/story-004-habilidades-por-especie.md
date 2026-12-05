# Story 004: Passiva e ativa por espécie

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.4, §4 F8
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critério 12

**ADR Governing Implementation**: ADR-0004 (Aceito): ativa com preparo e estados pelo resolvedor de combate.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Lobo: Faro marca animais dormindo ou abrigados a até 10 m; Bote no tendão (nível 8, recarga 12 s) aplica Lento 0,3 por 2 s.
- [ ] Javali: Couro grosso (vida ×1,4, dano recebido ×0,8); Investida (nível 8, recarga 10 s, preparo 0,6 s) empurra 1,5 m e aplica Desequilibrado 1,5 s; o golpe seguinte do dono conta Brecha (+20%).
- [ ] Veado: Lombo de carga (+5 kg além do +5 de D25); Sentinela (nível 8, recarga 15 s) bufa e mostra seta de direção por 2 s para hostil acordado a até 12 m fora da tela ou atrás do dono.
- [ ] O pet usa a ativa sozinho quando a condição vale e a recarga acabou; com fome 0 ou convalescença, não usa.
- [ ] Lento e Desequilibrado são controle leve e não entram no rendimento decrescente.

---

## Files

- `src/shared/pets.gd`, `data/pets/especies.json` (novo), `src/entities/pet.gd`
- `tests/test_pets_habilidades.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_pets_habilidades.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001, story-002
