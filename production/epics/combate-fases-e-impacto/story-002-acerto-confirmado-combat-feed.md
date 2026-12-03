# Story 002: Acerto confirmado — CombatResolver e CombatFeed (etapa 2)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Integration
> **Estimate**: L
> **Slice**: 1 — passo S1-02
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.3, §5 (Latência)
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8: "Golpe que erra não toca `ataque_acerto` nem gera hit-stop"; som §8 item 7

**ADR Governing Implementation**: ADR-0004 (decisão 4; plano etapa 2). Também ADR-0003 (Aceito; `Interest`).
**ADR Decision Summary**: todo dano passa por `CombatResolver` e gera exatamente um `HitEvent`; o servidor junta os eventos do tick e manda um RPC por peer em `CombatFeed` (canal 1) só a quem vê atacante ou alvo, mais os donos; no cliente o feed emite `hit_confirmed(evt)`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: canal do `@rpc` e RPC para nó ausente conforme resultado da story-000.

---

## Acceptance Criteria

- [ ] `Player.server_apply_hit`, a mordida do lobo e a de animais passam todas por `CombatResolver`; cada dano aplicado gera **exatamente um** `HitEvent` (teste conta eventos por dano).
- [ ] Destinatários: atacante dentro e alvo fora do interesse de um peer → peer recebe; o inverso também; peer que não vê nenhum dos dois não recebe; donos do atacante e do alvo sempre recebem (`test_combat_feed.gd`).
- [ ] Eventos do mesmo tick chegam num único lote por peer; `Interest.peers_seeing(e)` (índice reverso) testado em `test_interest.gd`.
- [ ] Sai o `create_timer` de `ataque_acerto` e o número por diferença de `hp`; golpe sem alvo toca só `cue(&"ataque_erro")` para o dono — golpe que erra não toca `ataque_acerto` nem gera hit-stop (habilidades §8; som §8.7).
- [ ] No cliente, entidade ausente → o evento ainda serve para som/número na posição `pos`.
- [ ] A regra de jogo não muda: mesmo dano, mesmo tempo (teste de regressão em `test_class_skills.gd`/`test_skills.gd` passa sem alteração de valores).

---

## Implementation Notes

- `CombatFeed` é nó fixo em `World` (mesmo caminho em servidor e cliente); RPC `rpc_id` por peer, nunca `rpc()` broadcast em nó de entidade.
- O lote carrega `server_tick` atual (usado depois pela story-006).
- `FloatingText` e `Sfx` só ganham aqui a assinatura de `hit_confirmed`; tamanho por tipo é a story `interface-tema-e-componentes/story-001`, material é `som-golpe-e-manifesto-v2/story-003`.

## Out of Scope

- story-003 (empurrão), story-004 (fases), apresentação rica (animação, som por material, números por tipo).

## Files

- `src/server/combat_feed.gd` (novo), `src/server/combat_resolver.gd` (novo), `src/server/interest.gd`, `src/world/world.gd`, `src/entities/player.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/client/floating_text.gd`, `src/autoload/sfx.gd`
- `tests/test_combat_feed.gd` (novo), `tests/test_interest.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_combat_feed.gd` e `tests/test_interest.gd` passando no runner `tests/run_tests.gd`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-001-base-pura-ticks-runner-formulas.md`
- Unlocks: story-003, `production/epics/interface-tema-e-componentes/story-001-numero-flutuante-por-tipo.md`, `production/epics/som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md`, `production/epics/animacao-cartum/story-003-reacao-ao-acerto-hitstop-flash-recuo.md`
