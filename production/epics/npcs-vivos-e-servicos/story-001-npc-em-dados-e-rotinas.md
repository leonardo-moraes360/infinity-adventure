# Story 001: NPC em dados e rotinas de 4 períodos

> **Epic**: NPCs vivos e serviços da vila
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/npcs.md` §3.1, §3.2
**Requirement**: `TR-npcs-???` (TR registry vazio) → npcs §8: critérios 1 e 2

**ADR Governing Implementation**: ADR-0006 (Aceito): perfil de NPC, rotina e falas em `data/npcs/*.json` via `Catalog`. ADR-0003 (Aceito): NPC replicado por área de interesse; servidor decide.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cada NPC é um arquivo em `data/npcs/` (nome, sheet, ficha de voz, falas genéricas, âncoras por período); o `Villager` único lê os dados, sem tabela `KINDS` no código.
- [ ] Rotina de 4 colunas (manhã, tarde, noite, madrugada) pela tabela única de períodos (crepúsculo do entardecer = noite; do amanhecer = manhã); ao mudar o período o NPC anda até a nova âncora a 0,9.
- [ ] Com `--hora=`, Bruno está na forja de manhã e na taverna à noite, e o conserto funciona nos dois lugares (serviço não fecha).
- [ ] Não congela: o NPC só para quando um jogador aperta G nele (6 s) ou é bloqueado; quem só passa perto faz o NPC virar o rosto sem parar.
- [ ] Dez jogadores parados na praça não impedem os aldeões de seguir a rotina.

---

## Implementation Notes

- Âncoras relativas à casa do NPC ou a pontos nomeados da vila (praça, taverna, forja), resolvidos no mapa.
- O G no cliente avisa o servidor (`rpc`) para segurar o NPC.

## Out of Scope

- Barks (002), caixa/balão (003), reação (004), NPCs novos (005).

## Files

- `data/npcs/*.json` (novo), `src/entities/villager.gd`, `src/entities/player.gd`, `src/client/client_main.gd`
- `tests/test_npc_rotinas.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_npc_rotinas.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
