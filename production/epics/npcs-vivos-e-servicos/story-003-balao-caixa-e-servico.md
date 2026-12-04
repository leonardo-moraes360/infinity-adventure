# Story 003: Balão, caixa com retrato e serviço separado da conversa

> **Epic**: NPCs vivos e serviços da vila
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/npcs.md` §3.3 (tabela de formatos), §3.2 (serviço não fecha)
**Requirement**: `TR-npcs-???` (TR registry vazio) → npcs §8: critérios 5 e 10

**ADR Governing Implementation**: ADR-0004 (Aceito): cliente só apresenta; o servidor escolhe a fala.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] G num NPC sem serviço nem missão para o jogador: balão (até 120 caracteres, 4,5 s, só ele vê); G de novo dá a próxima fala; o NPC para 6 s.
- [ ] G num NPC com serviço, oferta, missão em andamento ou entrega: caixa de papel com retrato (silhueta carimbada de fallback), serviço e missões como opções; fica aberta até fechar.
- [ ] Com missão pendente no Bruno, a caixa mostra missão e conserto; G na Lia mostra balão e não abre caixa.
- [ ] Fim da cadeia fixa do G no cliente: o servidor diz o que o NPC oferece àquele jogador.
- [ ] Capturas do balão e da caixa em `production/qa/evidence/`.

---

## Implementation Notes

- Aparência da caixa e do balão: UX interface-e-componentes §3.3.

## Out of Scope

- Oferta e escolhas de missão (missoes).

## Files

- `src/client/npc_dialog.gd` (novo), `src/client/client_main.gd`, `src/entities/player.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: capturas do balão e da caixa em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
