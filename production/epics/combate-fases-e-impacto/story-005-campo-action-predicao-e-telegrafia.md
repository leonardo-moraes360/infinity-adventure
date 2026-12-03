# Story 005: Campo `action` replicado, predição do atacante e telegrafia até o impacto (etapa 4, cliente)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Integration
> **Estimate**: L
> **Slice**: 1 — passo S1-05
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.4, §5 (Latência)
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8: "Chuva de flechas: o marcador existe do lançamento até o tick do dano (±1 tick)"

**ADR Governing Implementation**: ADR-0004 (decisões 3, 5, 9; plano etapa 4, lado cliente)
**ADR Decision Summary**: `@export var action: PackedInt32Array` em `ON_CHANGE` substitui `attack_seq`/`attack_target`; o cliente segura o preparo por `windup_ticks − (tick_visto − start_tick)`; o dono prevê só animação e swing, nunca dano, número, hit-stop, som de acerto, piscar, empurrão ou posição.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: `MultiplayerSynchronizer` `ON_CHANGE`; ordem com RPC sem garantia (story-000).

---

## Acceptance Criteria

- [ ] `action` = `[seq, action_id, start_tick, windup_ticks, active_ticks, recover_ticks, aim_x_cm, aim_z_cm, client_seq, flags]` na cena do jogador; `attack_seq`/`attack_target` saem; muda só no início e no cancelamento.
- [ ] `rpc_attack`/`rpc_cast` levam `client_seq` e `view_tick`; o dono começa animação e swing na hora; quando `action` chega com o mesmo `client_seq`, nada reinicia; sem `action` em `RTT + 100 ms` ou com `cue` de recusa, a animação é cortada.
- [ ] Hit sem `action` correspondente ainda toca som/número; `action` atrasada só encurta a pose segurada (Riscos do ADR).
- [ ] Marcador de área do jogador existe do lançamento até o tick do dano (±1 tick), anel enchendo no `delay`, some 0,15 s depois com clarão (habilidades §3.4, §8 Chuva de flechas).
- [ ] Brilho de Graça/faísca de circuito no preparo publicados por `flags` de `action` (§3.4).
- [ ] Banda medida com bots no `tools/net_smoke.sh`: combate ≤ 2 KB/s sustentado por peer (4 jogadores + 10 mobs), pico ≤ 8 KB/s por 1 s (ADR decisão 9; Validação c). Resultado anexado em `production/qa/evidence/slice1-net-smoke-combate.md`.

---

## Implementation Notes

- O cliente não converte tick do servidor em hora local (decisão 3).
- `skill_fx.gd`: marcador dura o `delay`; `drop_area` com `fx` fica fora do slice.

## Out of Scope

- Cor de todas as skills (§3.7) e `drop_area` com `fx` — resto do épico, fora do slice. Animação do preparo segurado: `animacao-cartum/story-002`.

## Files

- `src/entities/player.gd`, `src/server/player_actions.gd`, `scenes/entities/player.tscn`, `src/client/skill_fx.gd`, `src/server/shot_system.gd`, `tools/net_smoke.sh`
- `tests/test_action_field.gd` (novo; ida e volta de `to_packed` e derivação de fases no cliente), `tests/test_skill_fx_marker.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: testes acima no runner + relatório do `net_smoke` retido.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-004-fases-do-jogador-e-cadeia-do-basico.md`
- Unlocks: `production/epics/fauna-comportamento-e-aviso/story-001-preparo-publicado-lobo-e-animais.md`, `production/epics/animacao-cartum/story-002-preparo-segurado-e-golpe-do-atacante.md`, `production/epics/som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md`
