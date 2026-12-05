# Story 005: Recolher loot reservado ao dono

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.7, §4 F7, §5
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critérios 4 e 5

**ADR Governing Implementation**: ADR-0002 (Aceito): remoção atômica do chão (D3) e entrega no inventário numa transação.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Com Recolhe ligado, fora de combate há 3 s e fome > 0, o pet vai ao item mais próximo do dono a até 6 m **reservado ao dono** (livres e de outros são ignorados).
- [ ] A posse é validada ao morder, com a remoção atômica de D3; o item aparece na boca (ícone replicado). Dois pets no mesmo item: um ganha, o outro volta sem nada.
- [ ] A até 1,5 m do dono, entrega no inventário; se não couber, larga aos pés com a reserva restante, mostra "mochila cheia" e para de recolher até abrir espaço.
- [ ] Um item por viagem; desmaio, combate, teleporte ou dono saindo do jogo larga ou entrega o item, nunca o perde.
- [ ] Com 3 itens do dono a até 6 m, os 3 chegam ao inventário; o de outro jogador fica no chão. Velocidade ×0,5 com fome < 30; vínculo < 25 não recolhe.

---

## Files

- `src/entities/pet.gd`, `src/world/world.gd`, `src/entities/ground_item.gd`
- `tests/test_pets_loot.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_pets_loot.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001, story-003
