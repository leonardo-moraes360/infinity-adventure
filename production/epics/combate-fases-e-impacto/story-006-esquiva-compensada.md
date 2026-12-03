# Story 006: Esquiva compensada — DodgeHistory, PendingHits e `w` por RTT (etapa 5, jogador)

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Slice**: 1 — passo S1-07
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.1 regra 5d, §5
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §3.1 regra 5d (compensação até 150 ms; dano aplicado não volta)

**ADR Governing Implementation**: ADR-0004 (decisão 6; plano etapa 5). Leitura de "dano não volta" = `w` adaptativo (Escolhas 1, recomendado; confirmar ao aceitar o ADR).
**ADR Decision Summary**: histórico circular de 12 ticks por jogador; `view_tick` limitado a 150 ms; mordida em jogador vira pendente no fim do preparo `E` e só aplica em `E + w`, `w = min(R_ESQUIVA, RTT/2 + 1 tick)`; Rolamento com `view_tick < E` cobrindo `E` anula.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: RTT por `ENetPacketPeer.get_statistic(PEER_ROUND_TRIP_TIME)` (story-000 item 3).

---

## Acceptance Criteria

- [ ] Rolamento com `view_tick` antes de `E` cuja janela de i-frame cobre `E` anula a mordida e gera evento com `flags = esquivou`.
- [ ] Rolamento com `view_tick` depois de `E` não anula.
- [ ] `view_tick` mais velho que `R_ESQUIVA` (150 ms) é limitado; maior que "agora" é limitado a agora.
- [ ] `w` com RTT 40 ms e 400 ms bate com `min(R_ESQUIVA, RTT/2 + 1 tick)`; dano já aplicado nunca volta.
- [ ] Alcance da mordida (`attack_range × 1,15`) testado em `E` com a posição do histórico.
- [ ] Acertos de jogador em inimigo não são compensados (sem rebobinar mobs).
- [ ] `R_ESQUIVA`, tamanho do histórico e `w` máximo são knobs de dados.

---

## Implementation Notes

- O deslocamento físico do Rolamento começa agora; só o teste de i-frame usa `view_tick`.
- `view_tick` do cliente = último `server_tick` recebido (lote do `CombatFeed`) + ticks locais.

## Out of Scope

- Runner e preparo do lobo: `fauna-comportamento-e-aviso/story-001`.

## Files

- `src/server/dodge.gd` (novo: `DodgeHistory`, `PendingHits`), `src/server/player_actions.gd`, `src/server/combat_resolver.gd`, `src/entities/player.gd`
- `tests/test_dodge.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_dodge.gd` passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/fauna-comportamento-e-aviso/story-001-preparo-publicado-lobo-e-animais.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-007-validacao-do-slice.md`
