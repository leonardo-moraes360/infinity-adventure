# Story 003: Deslocamento por ticks — Rolamento, Investida, Recuo, Teleporte e empurrão (etapa 3)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Slice**: 1 — passo S1-03
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.1 regra 4, §3.3 item 2, §4 F3, §5
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8: "Rolamento move o personagem ao longo de 0,18 s"; "Empurrão contra parede nunca deixa o alvo em célula não andável"

**ADR Governing Implementation**: ADR-0004 (decisão 8; plano etapa 3)
**ADR Decision Summary**: `Motion` (`RefCounted`) move a entidade por passos de tick com `WorldLayout.slide`; dashes usam `active`, empurrão 0,12 s; parede devolve o restante.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: nenhuma API nova; tudo em ticks.

---

## Acceptance Criteria

- [ ] Rolamento se desloca ao longo de `active` (0,18 s ≈ 11 ticks): num tick do meio a posição está a ≈ metade da distância (habilidades §8).
- [ ] Investida acerta ao chegar ao alvo (fim do `active`) ou para 0,8 m antes, como hoje; Recuo usa o mesmo `Motion`.
- [ ] Teleporte segue a escolha do dono (ADR-0004 "Escolhas" 2): percorrido em `active` sem teste de colisão intermediário **ou** instantâneo, por knob de dados; "Não há onde aparecer." continua sem pagar.
- [ ] Empurrão do `HitEvent` aplicado pelo servidor: `knockback` de F3 ao longo de 0,12 s; metade se atordoado/preso.
- [ ] Empurrão contra parede nunca deixa o alvo em célula não andável (habilidades §8); o restante vira +0,2 s de Desequilibrado e `flags` "bateu na parede" no evento (§5).
- [ ] Invulnerabilidade do Rolamento = `active + 0,1 s` em ticks.
- [ ] `_dash` (teleporte de um tick) sai de `player.gd`.

---

## Implementation Notes

- Duração do empurrão, `active` do Rolamento e fator "metade se controlado" são knobs de dados, não constantes espalhadas.
- O cliente só interpola posição; nada de posição prevista.

## Out of Scope

- story-004 (Rolamento como cancelamento do runner), story-006 (i-frame contra mordida com `view_tick`).

## Files

- `src/server/motion.gd` (novo), `src/entities/player.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`
- `tests/test_motion.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_motion.gd` (passos por tick, para na parede e devolve o restante, metade se controlado) passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-002-acerto-confirmado-combat-feed.md`
- Unlocks: story-004
