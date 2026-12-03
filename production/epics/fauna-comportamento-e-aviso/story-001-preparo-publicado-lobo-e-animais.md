# Story 001: Preparo publicado (`windup_until`) do lobo e dos animais (etapa 5, mobs)

> **Epic**: Fauna — comportamento legível e ataque com aviso
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Slice**: 1 — passo S1-06
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.3, §4 (preparação do golpe; acerto no fim)
**Requirement**: `TR-fauna-???` (TR registry vazio) → bestiário §8 item 4 e item 5 (parte "a preparação do lobo dura 0,45 s")

**ADR Governing Implementation**: ADR-0004 (decisões 2, 3, 4; plano etapa 5). Também ADR-0003 (Aceito).
**ADR Decision Summary**: lobo e animais usam o mesmo `ActionRunner`; o campo `action` publica `windup_until = start_tick + windup_ticks`; a mordida passa por `CombatResolver`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Todo golpe de lobo e de animal que ataca tem preparo: o bicho para, vira para o alvo e publica `action` (bestiário §3.3).
- [ ] Tempos de preparo lidos dos dados da espécie, com os valores de bestiário §4 (lobo 0,45 s; enxames 0,40; padrão 0,5); teste: a preparação do lobo dura 0,45 s = `Ticks.from_s(0,45)` ticks (§8 item 5).
- [ ] O jogador que sai do alcance durante a preparação não leva dano; o acerto exige `dist ≤ attack_range × 1,15` no fim (§8 item 4; §4).
- [ ] A mordida gera exatamente um `HitEvent` (`kind` inimigo, `material` da espécie) via `CombatResolver`.
- [ ] Morte do bicho no preparo cancela sem dano.
- [ ] `test_mob_movement.gd`: lobo para e vira no preparo; só morde a ≤ ×1,15.

---

## Implementation Notes

- Neste passo a mordida aplica em `E` (w = 0); o atraso `w` e a esquiva compensada entram na `combate-fases-e-impacto/story-006`.
- Não unificar `wolf.gd`/`animal.gd` aqui (resto do épico); só ligar os dois ao runner.
- Números: ler §4 vigente; nada copiado como constante solta.

## Out of Scope

- Traços, matilha, nível por zona, clima, drops (resto do épico). Som de aviso: `som-golpe-e-manifesto-v2/story-003`. Pose do agacha: `animacao-cartum/story-002`.

## Files

- `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/shared/fauna.gd`, `scenes/entities/wolf.tscn` e cenas de animais
- `tests/test_mob_movement.gd`, `tests/test_fauna_windup.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: os dois testes acima passando no runner `tests/run_tests.gd`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-005-campo-action-predicao-e-telegrafia.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-006-esquiva-compensada.md`, `production/epics/animacao-cartum/story-002-preparo-segurado-e-golpe-do-atacante.md`, `production/epics/som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md`
