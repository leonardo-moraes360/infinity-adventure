# Story 001: Estado do pet: nome, vida, vínculo e modo

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.1, §3.8, §4 F2 e F5, §5
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critério 14 e §5 (sanitização)

**ADR Governing Implementation**: ADR-0002 (Aceito): estado do pet em `pet_json`, sanitizado ao carregar.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `pet_json` guarda `{species, name, level, xp, hunger, hp, bond, mode, loot_on}`; os campos novos têm padrão na sanitização (nome da espécie, vida cheia, vínculo 0, "segue", recolhe ligado); vínculo fora de [0, 100] é limitado e `hp` acima do máximo vira o máximo.
- [ ] Vida máxima pela F2 (`hp0 · k_esp · (1 + 0,10·(L−1))`): lobo nível 10 = 76; javali com Couro grosso ×1,4.
- [ ] Vínculo pela F5: +1 a cada 10 min online com fome ≥ 30, +2 por comida com fome < 50, +1 por socorro, −1 a cada 10 min com fome 0; faixas Arisco, Manso, Leal e Companheiro.
- [ ] Nome ao domar: pré-preenchido de uma lista por espécie (em dados), até 14 caracteres, mesmo filtro do nome de personagem; rótulo "Nome · Nv N".
- [ ] Nenhum número de combate ou fome muda entre dono com e sem Graça (mesmas entradas, mesmo dano, vida e fome).

---

## Files

- `src/shared/pets.gd`, `data/pets/*.json` (novo), `src/entities/pet.gd`, `src/entities/player.gd`
- `tests/test_pets_estado.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_pets_estado.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
