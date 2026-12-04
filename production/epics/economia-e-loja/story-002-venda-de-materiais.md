# Story 002: Venda de materiais por lote com saturação

> **Epic**: Economia de ouro e loja do Otávio
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/economia.md` §3.6, §4.2, §5; `itens.md` §3.8
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critérios 2 e 3

**ADR Governing Implementation**: ADR-0002 (Aceito): ouro e item na mesma transação. ADR-0006 (Aceito): knobs em `data/economia/`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] V de cada material de itens §3.8 em dados; venda ao Otávio só de material (equipamento, circuito e consumível recusados).
- [ ] `G = floor(Σ V·(s·a + s_sat·b))` uma vez por transação (s 0,25; s_sat 0,05): 22 peles + 16 couros + 10 madeiras na cota pagam 62; 100 madeiras com cota zerada pagam 26; 1 madeira paga 0 e pede confirmação.
- [ ] Cota de 40 unidades por material, por personagem, por dia real; a 41ª paga `s_sat`; o contador zera à meia-noite do servidor (teste com relógio injetado) e fica salvo.
- [ ] Unidades reservadas por missão ativa ("entregar") não são vendidas.
- [ ] Material e ouro na mesma transação; falha na gravação não muda nada.

---

## Implementation Notes

- Contador diário no estado do personagem (JSON, sem coluna nova se couber).

## Out of Scope

- Janela da loja (story 003).

## Files

- `data/economia/economia.json`, `data/itens/valores.json` (novo), `src/shared/economy.gd` (novo), `src/entities/player.gd`, `src/shared/character_stats.gd`
- `tests/test_economia_venda.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_economia_venda.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
