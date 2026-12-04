# Story 003: Loja do Otávio

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §3.3, §3.5, §4.5; `itens.md` §3.12; `npcs.md` §4 (faixas de reputação)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critério 4

**ADR Governing Implementation**: ADR-0002 (Aceito): ouro e item na mesma transação. ADR-0006 (Aceito): knobs em `data/economia/`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Lista de §3.12: poções 15; ferramentas 10/15/20; armas tier 1 40, corpo 35, cabeça 25, Simples, grau Comum, sem feitio.
- [ ] Preço = `round(V·(1 − d))` com d por faixa de reputação da Vila (0/0/5/10%); os preços batem nas 4 faixas.
- [ ] Nada de tier 2, circuito, Relíquia, material ou Unguento à venda.
- [ ] 1ª ferramenta de cada tipo custa 0, a 2ª custa a tabela (registro por personagem).
- [ ] Compra sem ouro, espaço ou peso é recusada inteira; ouro e item na mesma transação.
- [ ] Janela de compra e venda com preço final, aviso de "0 de ouro" e de cota; captura em `production/qa/evidence/`.

---

## Implementation Notes

- Abre ao falar com o Otávio (hoje ele dá ferramentas).

## Out of Scope

- Troca entre jogadores (épico próprio).

## Files

- `src/client/shop_window.gd` (novo), `src/shared/economy.gd`, `src/entities/player.gd`, `src/client/client_main.gd`
- `tests/test_economia_loja.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_economia_loja.gd` passando + captura da loja.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
