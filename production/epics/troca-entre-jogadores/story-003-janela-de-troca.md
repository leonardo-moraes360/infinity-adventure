# Story 003: Janela de troca

> **Epic**: Troca entre jogadores (V32)
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/economia.md` §3.8, §5 (troca); `ux/interface-e-componentes.md` §3.3 (janela de papel)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critério 13

**ADR Governing Implementation**: ADR-0002 (Aceito): a troca de dois personagens grava numa transação só (inventários e ouro dos dois).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Pedir troca a quem está perto (opção só aparece na Vila); aceitar ou recusar o pedido.
- [ ] Janela com as duas ofertas lado a lado (6 pilhas + ouro), arrastar ou clicar do inventário para a oferta; item que não troca aparece em cinza com o motivo.
- [ ] Botões Travar e Confirmar com o estado dos dois lados; a tela final mostra o que cada um recebe.
- [ ] Alerta de troca desigual quando um lado dá muito mais valor (V) que o outro.

---

## Files

- `src/client/trade_window.gd` (novo), `src/client/client_main.gd`

## Out of Scope

- Arte nova de moldura: usa `UiKit`.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: Captura da janela em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001 e 002
