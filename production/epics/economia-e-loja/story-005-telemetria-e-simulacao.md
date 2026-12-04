# Story 005: Telemetria de ouro e simulação de retenção

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §3.4, §4.7, §8 (9, 10)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critérios 9 e 10

**ADR Governing Implementation**: ADR-0002 (Aceito): registro no servidor.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] O servidor registra por personagem e por faixa (A 1–5, B 5–10, C 10–15): ouro ganho por fonte, ouro gasto por sumidouro, saldo ao chegar ao 15 e vendas acima da cota.
- [ ] Registro sai num arquivo de telemetria do servidor (uma linha JSON por evento agregado), sem dado pessoal além do id do personagem.
- [ ] `python3 tools/balance/simular.py` lê os knobs de `data/economia/economia.json` e chega ao 15 em 8,5–11,5 h com R de B e C em 0,25–0,45, saldo no 5 em 100–250 e B_15 em 1 100–1 900.

---

## Implementation Notes

- A simulação já existe; trocar números fixos por leitura dos dados.

## Out of Scope

- Painel de telemetria (fora do jogo).

## Files

- `src/server/telemetry.gd` (novo), `src/entities/player.gd`, `tools/balance/simular.py`
- `tests/test_economia_telemetria.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_economia_telemetria.gd` passando + saída do simulador no PR.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001–004
