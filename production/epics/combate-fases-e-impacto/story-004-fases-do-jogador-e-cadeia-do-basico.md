# Story 004: Fases do jogador no servidor e cadeia do ataque básico (etapa 4, servidor)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Slice**: 1 — passo S1-04
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.1, §3.2, §5
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8: cadeia ×1,4; cancelamento no preparo; varredura de `cancel`; Rolamento durante hit-stop

**ADR Governing Implementation**: ADR-0004 (decisão 2; plano etapa 4, lado servidor). Primeiro corte do ADR-P5.
**ADR Decision Summary**: `server_attack`/`server_cast` viram `request` no `ActionRunner`; efeitos saem em `ACTIVE_START`; ações do jogador saem de `player.gd` para `player_actions.gd`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `Skills.DEFS` e `Combat.PATTERNS` ganham `windup`/`active`/`recover`/`cancel`/`move`/`knockback`/`hitstop`/`telegraph`; valores lidos do GDD vigente.
- [ ] Três básicos corpo a corpo com intervalo ≤ 0,8 s: o 3º causa ×1,4 e aplica Desequilibrado; com intervalo de 1,0 s o 3º é ×1,0 (habilidades §8).
- [ ] 1º/2º elo com `windup` 0 aplicam dano no tick do comando; o fecho tem preparo (`cancel` = `any`) — §3.2 / classes §3.1 regra 3.
- [ ] Cancelar Golpe esmagador no preparo com Rolamento não gasta recurso nem inicia recarga (habilidades §8); Rolamento no preparo do fecho não paga e zera a cadeia (§5).
- [ ] Varredura de `Skills.DEFS` e `Combat.PATTERNS`: toda ação com `windup` > 0,15 s tem `cancel` em `windup` ou `any`; nenhum trecho não cancelável passa de 0,15 s (habilidades §8).
- [ ] Rolamento enviado durante hit-stop local sai no tick seguinte (habilidades §8) — o servidor nunca pausa; comando vai ao buffer normal.
- [ ] Rolamento tem `recover` 0,08 s não cancelável por ele mesmo; todo outro `recover` é cancelável por Rolamento (§3.1 regras 2 e 4).
- [ ] Ações do jogador movidas para `src/server/player_actions.gd`; `test_skills.gd`/`test_class_skills.gd` ajustados para avançar ticks, sem `await` de tempo.

---

## Implementation Notes

- Tempos sempre por `Ticks.from_s`; animação nunca alonga nem encurta tempo de regra (§3.1 regra 5).
- Alvo morto durante o preparo: o golpe sai na direção travada no início (§5).

## Out of Scope

- story-005 (campo `action`, predição no cliente, telegrafia). Estados novos/rendimento decrescente (épico `estados-e-catalogo-de-skills`).

## Files

- `src/server/player_actions.gd` (novo), `src/entities/player.gd`, `src/shared/skills.gd`, `src/shared/combat.gd`
- `tests/test_skills.gd`, `tests/test_class_skills.gd`, `tests/test_basic_chain.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: testes acima passando no runner `tests/run_tests.gd`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-003-deslocamento-por-ticks.md`
- Unlocks: story-005
