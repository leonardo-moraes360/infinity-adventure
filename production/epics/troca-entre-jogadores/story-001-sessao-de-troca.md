# Story 001: Sessão de troca: pedido, ofertas, trava e confirmação

> **Epic**: Troca entre jogadores (V32)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/economia.md` §3.8, §5 (troca); `itens.md` §5 (itens de missão e reservados não trocam)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critério 13

**ADR Governing Implementation**: ADR-0002 (Aceito): a troca de dois personagens grava numa transação só (inventários e ouro dos dois).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Pedir troca só dentro da área segura da Vila, com os dois a ≤ 5 m, nenhum em combate, rendido ou caído; o pedido expira em 30 s.
- [ ] Cada lado oferece até 6 pilhas de item + ouro; item de missão e unidades reservadas por missão ativa são recusados na oferta.
- [ ] Confirmação dupla: os dois travam, depois os dois confirmam a tela final; qualquer mudança em qualquer lado destrava as duas e zera as confirmações.
- [ ] Fechar, afastar-se > 8 m, entrar em combate ou desconectar cancela sem perda.
- [ ] Números (5 m, 8 m, 30 s, 6 pilhas, 300 de ouro do alerta) em `data/economia/troca.json`.

---

## Files

- `src/shared/trade.gd` (novo: regras puras e máquina de estados da sessão)
- `data/economia/troca.json` (novo), `src/shared/items.gd` (marca de item de missão)
- `tests/test_troca_sessao.gd` (novo)

## Out of Scope

- Mover itens de verdade e gravar: story 002. Janela: story 003.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_troca_sessao.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
