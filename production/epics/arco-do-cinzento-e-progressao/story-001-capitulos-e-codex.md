# Story 001: Capítulos, códex e migração do estado narrativo

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.3, §3.4, §3.9, §5
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critério 1 (parte de dados)

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `story.chapter` avança por missão concluída, lido de dados (cada missão de história diz qual capítulo abre); nunca volta.
- [ ] Códex: ouvir um nome (fala, despacho, sonho) grava a entrada em `story.codex` uma vez; os 5 nomes de §3.3 vêm de dados.
- [ ] Ouvir os 5 nomes dá o título "Quem ouviu todos os nomes" (título guardado em `story.flags`, `titulo:*`).
- [ ] `coracao_mestre`, `coracao_raizes` e `cinzento_acalmado` são exclusivos: gravar um recusa os outros dois.
- [ ] Personagem antigo com `rastros_cinzento` feita entra no cap. 2 com o "Pelo chamuscado" dado como entregue (§5).
- [ ] O estado sobrevive a gravar e carregar (`Quests.pack_state` / `sanitize_state`).

---

## Files

- `src/shared/quests.gd` (capítulo, códex, exclusividade), `src/shared/story.gd` (novo, se a regra crescer)
- `data/missoes/_regras.json` ou `data/historia/codex.json` (novo)
- `tests/test_historia_capitulos.gd` (novo)

## Out of Scope

- Janela do códex no HUD: story 008.
- Texto das missões: stories 002 e 003.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_historia_capitulos.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma (os campos `chapter`, `codex`, `dreams`, `flags` já existem em `Quests.sanitize_state`)
