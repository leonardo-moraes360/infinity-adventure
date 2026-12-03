# Story 001: SpriteMotion base — respiração, ritmo do passo, virada sem reiniciar e morte com queda

> **Epic**: Animação cartum (motor e gerador)
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Slice**: 1 — passo S1-A (frente paralela; começa a qualquer hora)
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/personagens-e-animacao.md` §3.2 (Camada A), §4
**Requirement**: `TR-animacao-???` (TR registry vazio) → personagens §8 itens 1, 3, 4, 8, 10, 12

**ADR Governing Implementation**: ADR-0001: Stack (Proposto; 2.5D, sprites billboard) — referência, não governa estas técnicas. ADR-0004 não se aplica: idle, passo, virada e morte não dependem do evento de acerto (épico "Depende de").
**ADR Decision Summary**: N/A para a regra; apresentação pura no cliente.
**ADR Version**: unversioned (ADR-0001)

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: shader de vértice/uniformes em `AnimatedSprite3D` (render 4.7); conferir `docs/engine-reference/godot/` antes de usar API de material.

---

## Acceptance Criteria

- [ ] Nó cliente `SpriteMotion` por entidade (filho do `AnimatedSprite3D`), valores numa `Resource` de perfil por classe/espécie (data-driven).
- [ ] Parado, nenhuma entidade viva fica com pixels idênticos por mais de 2 s (respiração ativa) e dois aldeões lado a lado não respiram em fase (§8.1; F respiração).
- [ ] Com Lento ou carga pesada, o ritmo do passo cai na mesma proporção da velocidade: passos por metro constantes ±10% (§8.3; F velocidade da caminhada).
- [ ] Virar 90° andando não volta ao quadro 0 — jogador, aldeão, lobo, animal (`DirAnim.switch`; §8.4).
- [ ] Morrer não some num quadro: arremesso → queda → rebote → segura → dissolve Bayer, ≥ 1 s até o fim, sem rotação do sprite (§8.8; F morte). Sem `hit_confirmed` ainda, a sequência começa sem hit-stop.
- [ ] Nenhuma transição de mola mostra mais de um rebote (contar a 60 fps; §8.10).
- [ ] Nenhum deslocamento cai fora da grade de px de arte (captura ampliada; §8.12).
- [ ] Servidor headless não instancia `SpriteMotion`.

---

## Implementation Notes

- Px de arte convertidos por `px / pixelsPerUnit` e arredondados (§4).
- Inclinação/mola de partida e follow-through de pano só se couberem; máscara `_m.png` é Camada B, fora.

## Out of Scope

- story-002 (preparo segurado e golpe), story-003 (hit-stop e reação). Camada B e sprites de classe (PR #59). "Reduzir movimento" (§8.13) — junto da opção de acessibilidade do épico de interface.

## Files

- `src/client/sprite_motion.gd` (novo), `src/client/sprite_lit.gdshader`, `src/client/dir_anim.gd`, `src/client/sprite_sheet.gd`, perfis `.tres` em `assets/data/` (novo), entidades (lado visual)
- `tests/test_sprite_motion.gd` (novo, opcional: fase sorteada, `speed_scale` por velocidade, duração da morte)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: GIFs/capturas de parado, andar (normal e Lento), virada e morte do Vagante e do lobo retidos em `production/qa/evidence/` (§8.14) + sign-off em `production/qa/evidence/animacao-story-001-evidence.md`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: `production/epics/animacao-cartum/story-002-preparo-segurado-e-golpe-do-atacante.md`, `production/epics/animacao-cartum/story-003-reacao-ao-acerto-hitstop-flash-recuo.md`
