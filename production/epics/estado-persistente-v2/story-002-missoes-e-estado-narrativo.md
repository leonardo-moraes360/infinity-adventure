# Story 002: Missões v2 e estado narrativo por personagem

> **Epic**: Estado persistente v2
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/missoes.md` §3.2 (estado por personagem), `design/gdd/historia-e-progressao.md` §3.9, `design/gdd/npcs.md` §3.5 (reputação)
**Requirement**: `TR-missoes-???` (TR registry vazio) → missões §3.2: `{id: {state, passo, count, escolhas{}}}` mais `flags`, `rep`, `codex`, `dreams`; história §3.9: `chapter` 0–4

**ADR Governing Implementation**: ADR-0002: Persistência (Aceito)
**ADR Decision Summary**: SQLite só no servidor; esquema versionado; o que vem do banco é sanitizado.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (godot-sqlite)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `quests_json` passa a guardar `{quests: {id: {state, passo, count, escolhas}}, flags: [], rep: {}, codex: [], dreams: [], chapter: 0}`.
- [ ] Estado antigo (`{id: {state, count}}` direto na raiz) carrega como `quests` com `passo = 0` e `escolhas = {}` (missões §3.2), sem perder progresso.
- [ ] `rep` tem um valor por povo (`vila`, `raizes`, `espinho`, `goblins`, `orcs`), padrão 0; povo desconhecido é descartado.
- [ ] `chapter` fica em [0, 4]; `flags`, `codex`, `dreams` são listas de strings sem repetição.
- [ ] As flags `coracao_mestre`, `coracao_raizes` e `cinzento_acalmado` são exclusivas entre si: se o banco trouxer mais de uma, só a primeira gravada fica (história §3.9).
- [ ] Ida e volta pelo banco preserva tudo; as missões atuais (`Quests.DEFS`) continuam funcionando sem mudança de regra (testes de `test_quests.gd` sem alteração de valor).
- [ ] O rastreador e o quadro de missões leem `quests` pela nova chave.

---

## Implementation Notes

- Manter a API usada hoje por `Quests` (contagem, entrega) apontando para `estado["quests"]`; o resto dos campos só é gravado e lido.
- Sem coluna nova: `quests_json` já existe (migração 12). Se o formato pedir, uma migração SQL só para converter (numerada, ADR-0002 §6).

## Out of Scope

- Cadeias de passos, escolhas em diálogo, contratos do dia, efeitos da reputação (épicos missoes, npcs, arco).

## Files

- `src/shared/quests.gd`, `src/shared/character_stats.gd`, `src/server/persistence/store.gd`
- `tests/test_quests.gd`, `tests/test_persistence.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_quests.gd` e `tests/test_persistence.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: épicos missoes-cadeias-e-quadro, npcs-vivos-e-servicos, arco-do-cinzento-e-progressao
