# Story 002: Preparo segurado até `windup_until` e golpe do atacante (antecipação, stretch, arco)

> **Epic**: Animação cartum (motor e gerador)
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Presentation
> **Type**: Visual/Feel
> **Estimate**: M
> **Slice**: 1 — passo S1-10
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/personagens-e-animacao.md` §3.2 (Avanço do ataque, Arco de golpe), §3.4, §4
**Requirement**: `TR-animacao-???` (TR registry vazio) → personagens §8 itens 5 (parte do atacante), 6, 9

**ADR Governing Implementation**: ADR-0004 (decisões 3 e 5; plano etapa 6)
**ADR Decision Summary**: o cliente lê o campo `action` e segura o quadro de preparo por `windup_ticks − (tick_visto − start_tick)`; o dono prevê a animação com os tempos dos dados; animação nunca muda tempo de regra.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: render 4.7; ver `docs/engine-reference/godot/`.

---

## Acceptance Criteria

- [ ] **Contrato do lobo:** do início do preparo ao bote passam 0,45 s ±1 quadro de render (medido na captura), igual ao bestiário; o agacha cresce em squash até o bote; mudar os knobs de squash não altera esse tempo (§8.6).
- [ ] Fecho corpo a corpo: squash de antecipação (≥ 4 px de altura a menos), stretch no golpe com arco/smear visível (§8.5, parte do atacante).
- [ ] 1º e 2º elos do sem Graça: antecipação ≤ 40 ms (§8.5; habilidades §3.2).
- [ ] O servidor registra o mesmo tempo de dano com e sem os efeitos (§8.5; teste de servidor com `SpriteMotion` ligado e desligado).
- [ ] Ação cancelada (`flags` cancelado ou recusa) corta a pose na hora.
- [ ] Limites do cartum: em 30 s de captura de combate lobo × Vagante, nenhum quadro passa de 15% de squash ou 10% de stretch e a região acima de `pescoco_y` é idêntica ao quadro da sheet, só deslocada (§8.9).

---

## Implementation Notes

- Envelope por evento (§4): `t_entrada` de antecipação 60–140 ms (≤ 40 ms nos elos sem preparo), golpe 40 ms, mola ω 22, ζ 0,4.
- Arco de golpe: se não houver sprite de arco por família, usar o arco existente de `skill_fx.gd` e registrar a falta como pendência de arte (não criar sprite de classe; PR #59).

## Out of Scope

- story-003 (hit-stop, vibração, flash, recuo no alvo).

## Files

- `src/client/sprite_motion.gd`, `src/client/skill_fx.gd`, perfis de lobo/Vagante, `src/entities/wolf.gd` (lado visual)
- `tests/test_windup_hold.gd` (novo: tempo de pose segurada a partir de `action`, independente dos knobs)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: captura quadro a quadro do bote do lobo e do fecho do Vagante retida em `production/qa/evidence/` + sign-off em `production/qa/evidence/animacao-story-002-evidence.md`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/animacao-cartum/story-001-sprite-motion-vida-parada-passo-virada-morte.md`, `production/epics/combate-fases-e-impacto/story-005-campo-action-predicao-e-telegrafia.md`, `production/epics/fauna-comportamento-e-aviso/story-001-preparo-publicado-lobo-e-animais.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-007-validacao-do-slice.md`
