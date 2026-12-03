# Story 003: Reação ao acerto confirmado — hit-stop, vibração, flash branco, recuo e tremor de câmera

> **Epic**: Animação cartum (motor e gerador)
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: L
> **Slice**: 1 — passo S1-11
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/personagens-e-animacao.md` §3.2 (Hit-stop, Vibração, Flash, Recuo), §4; `design/gdd/habilidades-e-efeitos.md` §3.3 itens 1, 3, 6, 8; §5
**Requirement**: `TR-animacao-???` (TR registry vazio) → personagens §8 itens 5 (congelar e vibrar), 7; habilidades §3.3

**ADR Governing Implementation**: ADR-0004 (decisões 4 e 7; plano etapa 6)
**ADR Decision Summary**: hit-stop é só apresentação: o cliente congela `speed_scale`, molas e squash do atacante e do alvo por `hitstop_ms` do `HitEvent`, um por `(attacker, action_seq)` com o maior valor, metade se RTT próprio > 150 ms; Rolamento local encerra o hit-stop do próprio personagem.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: render 4.7.

---

## Acceptance Criteria

- [ ] Só com `hit_confirmed`: atacante e alvo congelam pelo `hitstop_ms` recebido (F2 de habilidades; o cliente não recalcula), mantendo a pose de pico; o alvo vibra ±1 px (leve/médio) ou ±2 px (pesado) a 30 Hz (personagens §8.5, F vibração).
- [ ] Giro em 5: um só hit-stop por ação, com o maior peso (habilidades §5).
- [ ] RTT próprio > 150 ms → hit-stop pela metade; Rolamento local encerra o hit-stop do próprio personagem na hora (§3.1 regra 6, §5).
- [ ] Levar dano clareia o sprite para branco quente (`#fff1d6`, mistura, não multiplica) e joga o sprite 3/4/6 px conforme o peso, voltando com no máximo um rebote; o jogador também reage (§8.7; habilidades §3.3 item 3).
- [ ] Squash do alvo na direção do golpe durante o hit-stop, stretch ao começar o empurrão (habilidades §3.3 item 8).
- [ ] Tremor de câmera só no jogador local, só em hit-stop pesado e quando ele é atingido forte (≥ 15% da vida), amplitude baixa (habilidades §3.3 item 6).
- [ ] Morte (story-001) começa pelo hit-stop do golpe final quando ele existe.

---

## Implementation Notes

- `SpriteMotion` assina `CombatFeed.hit_confirmed`; entidade ausente → ignora (som/número seguem).
- Recuo de sprite independe do empurrão do servidor (que move a entidade).

## Out of Scope

- Número (interface/story-001) e som (som/story-003) do mesmo evento.

## Files

- `src/client/sprite_motion.gd`, `src/client/sprite_lit.gdshader`, câmera do cliente (`src/client/client_main.gd` ou equivalente)
- `tests/test_hitstop_merge.gd` (novo: um por `(attacker, action_seq)`, metade com RTT > 150, Rolamento encerra)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: captura a 60 fps de acerto leve, fecho e golpe pesado no lobo, e do Vagante levando mordida, retida em `production/qa/evidence/` + sign-off em `production/qa/evidence/animacao-story-003-evidence.md`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/animacao-cartum/story-001-sprite-motion-vida-parada-passo-virada-morte.md`, `production/epics/combate-fases-e-impacto/story-002-acerto-confirmado-combat-feed.md`, `production/epics/combate-fases-e-impacto/story-003-deslocamento-por-ticks.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-007-validacao-do-slice.md`
