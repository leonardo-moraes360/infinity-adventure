# Story 005: Desmonte, refundir e produção na economia

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.8, §4.8, §5; `economia.md` §4.2
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critérios 13, 14

**ADR Governing Implementation**: ADR-0002 (Aceito): equipamento sai e materiais entram numa transação. ADR-0006 (Aceito): tabela de desmonte em dados.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Desmontar (forja 1, 3 s, X_base 5): n_ret = max(1, floor(r_d · n_ins)), r_d 0,5 com durabilidade ≥ 40%, senão 0,25; começa pelos insumos de maior V. Elmo de chapa Gasto devolve 2; Avariado, 1.
- [ ] Drop sem receita: tabela por slot (3 sucata arma, 2 cabeça/corpo) × tier.
- [ ] Feitio se perde no desmonte; Relíquia pede confirmação dupla e dá b_esp 15 no próximo craft com aquela peça.
- [ ] Item feito não se vende ao Otávio (a opção aparece em cinza).
- [ ] Sem arbitragem: vender 1 barra (V 12) rende 3 de ouro e 1 sucata (V 4) rende 1; lote de N barras rende o mesmo que 3N sucatas (N = 1, 4, 10: 3, 12, 30).

---

## Out of Scope

- Desencaixe de circuito (story 006).

## Files

- `src/shared/recipes.gd`, `src/shared/economy.gd`, `src/entities/player.gd`
- `tests/test_oficios_desmonte.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_oficios_desmonte.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-003, story-004
