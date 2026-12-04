# Story 002: Barks e seleção de fala por condições

> **Epic**: NPCs vivos e serviços da vila
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/npcs.md` §3.3 (barks), §3.4, §4 (intervalos)
**Requirement**: `TR-npcs-???` (TR registry vazio) → npcs §8: critérios 3, 4, 6, 7 e 8

**ADR Governing Implementation**: ADR-0006 (Aceito): perfil de NPC, rotina e falas em `data/npcs/*.json` via `Catalog`. ADR-0003 (Aceito): NPC replicado por área de interesse; servidor decide.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cada fala tem texto, condições, peso e prioridade; condições: nascimento, exposição, classe, nível, capítulo, flags/sem_flags, rep_faixa, período, morte_recente, usou_circuito_perto.
- [ ] Filtra as que batem, fica com a maior prioridade, sorteia pelo peso excluindo as 3 últimas que aquele jogador ouviu daquele NPC; sem fala válida, usa a genérica.
- [ ] Bark de proximidade (5 m, até 70 caracteres, 3,5 s, visível a até 10 m) com `cd_npc` 25–40 s e `cd_jog` 15 s; gatilhos (período, morte) ignoram `cd_npc`. Avaliação a 2 Hz só para pares a ≤ 5 m.
- [ ] Barks que dependem do jogador só ele vê; barks de mundo todos veem.
- [ ] Fala nova com `flags: [coracao_mestre]` entra só por dados e só aparece para quem tem a flag.
- [ ] Cruzando a praça com 4 NPCs em 20 s, no máximo 2 barks de proximidade; nenhuma fala usa "engenharia", "física" ou "ciência".

---

## Implementation Notes

- Seleção pura (`NpcLines.pick`), testável sem mundo.

## Out of Scope

- Balão e caixa (003).

## Files

- `src/shared/npc_lines.gd` (novo), `src/entities/villager.gd`, `data/npcs/*.json`
- `tests/test_npc_falas.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_npc_falas.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
