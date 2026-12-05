# Story 002: Vida, dano, desmaio, socorro e luto

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.5, §4 F3, F4 e F6, §5
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critérios 1, 2, 3 e 10

**ADR Governing Implementation**: ADR-0002 (Aceito): vida e fome do pet gravadas; ADR-0004 (Aceito): o pet recebe a resposta ao acerto.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] O pet entra em "targets" só para inimigos; jogadores, pets e efeitos de outros jogadores não o atingem.
- [ ] Inimigo mira o pet se o pet o atacou nos últimos 4 s e está mais perto que o dono: um lobo inimigo nível 10 mordido pelo pet passa a mirá-lo, e o pet lobo nível 10 (76) desmaia em ~8 golpes de 10; javali recebe dano ×0,8.
- [ ] Regenera 2% da vida máxima por segundo após 8 s sem dano.
- [ ] Desmaio: humor `caido`, sai dos alvos, solta o item da boca com a reserva restante, fome −10; levanta em 6 s com 25% de vida, mancando (×0,7), sem atacar nem usar a ativa por 45 s. Nunca morre nem perde XP, nível ou vínculo.
- [ ] Socorro: segurar E 1,5 s a até 1,5 m com comida da dieta gasta 1 e levanta com 50% (75% com vínculo ≥ 75), sem convalescença; sem comida, nada é gasto e aparece "precisa de comida (dieta)".
- [ ] Dono morre: o pet anda até o corpo e deita (`luto`), não é alvo; com vínculo ≥ 75 defende o corpo por 10 s antes; quando o dono levanta, saudação.

---

## Files

- `src/entities/pet.gd`, `src/shared/pets.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/entities/player.gd`
- `tests/test_pets_vida.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_pets_vida.gd` passando + captura do pet caído.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
