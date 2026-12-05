# Story 005: Povos: acampamento, rendição e execução

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.8 (V5), §4 (rendição), §5
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critérios 9 e 12

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk. A rendição usa `Surrender` (missões story 007).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Povos (bruxa, goblin, orc) nunca entram em `SpawnTables`: só como NPCs de facção em acampamentos de missão.
- [ ] Goblin hostil a 0 de vida se rende: ajoelha, sai de "targets", fica imune; a caixa abre para quem o feriu (G); Poupar num toque, Executar segurando 0,8 s; golpe comum ou pesado não executa.
- [ ] Sem escolha em 20 s, ou quem feriu a mais de 12 tiles, conta como poupar (reputação e tributo).
- [ ] Poupar: o rendido foge para o acampamento e o próximo encontro ali começa em alerta (percepção ×1,3); 25% de voltar como contato.
- [ ] Executar: drop do corpo + 1 objeto pessoal; depois de 3 execuções no mesmo acampamento, o 4º luta até a morte.
- [ ] A vila só reage com NPC da vila a até 15 tiles (V23).

---

## Files

- `src/entities/folk.gd` (novo), `data/povos/*.json` (novo), `src/shared/surrender.gd`, `src/entities/player.gd`
- `tests/test_bestiario_povos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_povos.gd` passando + captura do rendido.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
