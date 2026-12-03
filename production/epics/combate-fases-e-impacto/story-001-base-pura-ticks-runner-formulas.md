# Story 001: Base pura — Ticks, ActionRunner, HitEvent e F1/F2/F3 (etapa 1)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Slice**: 1 — passo S1-01
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.1, §3.2, §4 F1–F3, §5
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8 funcionais: variação de dano; base do cancelamento no preparo

**ADR Governing Implementation**: ADR-0004 (decisões 1, 2, 4; plano etapa 1). Depende de ADR-0001 (Proposto).
**ADR Decision Summary**: tempos do GDD ficam em segundos nos dados e viram ticks por `Ticks.from_s`; uma máquina de fases pura `ActionRunner` serve jogador, lobo e animal; todo acerto vira um `HitEvent` empacotado.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: só APIs de 4.0+ (`Engine.get_physics_frames()`); "agora" injetável.

---

## Acceptance Criteria

- [ ] `NetConfig.TICK_HZ = 60` e `physics/common/physics_ticks_per_second = 60` explícito em `project.godot`; `Ticks.from_s(s) = maxi(0, roundi(s × TICK_HZ))` e `Ticks.to_s` com ida e volta testadas.
- [ ] `ActionRunner.request` com o runner livre entra no mesmo tick; ocupado, vai para buffer de 0,2 s (12 ticks) e um segundo comando **substitui** o primeiro — nunca dois na fila (habilidades §3.1 regra 1, §5).
- [ ] `step(now)` emite `WINDUP_END` (paga custo e inicia recarga), `ACTIVE_START` e `DONE` nos ticks certos; `windup` 0 dispara `ACTIVE_START` no tick do comando (§3.2, 1º/2º elo).
- [ ] `cancel_by_roll` no preparo de ação com `cancel` em `windup`/`any` não paga custo nem inicia recarga (habilidades §8: "Cancelar Golpe esmagador no preparo com Rolamento não gasta recurso nem inicia recarga" — no nível do runner); morte cancela sem pagar (§5).
- [ ] Com semente fixa, F1 fica em [0,92; 1,08] × base e não há crítico aleatório (habilidades §8); Brecha +20%.
- [ ] F2 reproduz os exemplos do GDD: fecho do básico → 70; Golpe esmagador rank 1 → 100; rank 5 → 115; teto 140, piso 40.
- [ ] F3 reproduz: fecho de machado num lobo = 1,12 m; num urso ≈ 0,37 m.
- [ ] `HitEvent.pack`/`unpack` fazem ida e volta de todos os campos da tabela do ADR (decisão 4), incluindo `flags`.
- [ ] Nenhum segundo solto na lógica: tempos lidos de `Skills.DEFS`/`Combat.PATTERNS` (ou parâmetro) e convertidos por `Ticks`.

---

## Implementation Notes

- `ActionRunner` é `RefCounted`, puro, sem nó; estado `{seq, id, start, windup, active, recover, cancel, move, aim}` em ticks; `to_packed()` gera o `PackedInt32Array` do campo `action` (consumido na story-005).
- Números de balanceamento: ler o GDD vigente; testes usam os exemplos do próprio GDD (boundary).
- Nada é ligado a `player.gd` aqui; a regra em jogo não muda.

## Out of Scope

- story-002: `CombatFeed`/`CombatResolver` em jogo. story-004: ligar o runner ao jogador.

## Files

- `src/shared/net_config.gd`, `src/shared/ticks.gd` (novo), `src/shared/action_runner.gd` (novo), `src/shared/hit_event.gd` (novo), `src/shared/combat.gd`, `project.godot`
- `tests/test_ticks.gd`, `tests/test_action_runner.gd`, `tests/test_hit_event.gd`, `tests/test_combat_formulas.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: os 4 arquivos de teste acima passando com `godot --headless --path . -s tests/run_tests.gd`. (O runner só lê `tests/test_*.gd` no topo; por isso não `tests/unit/`.) `qa.level: minimal` tornaria advisory, mas o pedido do dono e o DoD do épico exigem.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-000-spike-rede-godot-472.md` + ADR-0004 aceito
- Unlocks: story-002, story-003, story-004 deste épico
