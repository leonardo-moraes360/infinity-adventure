# Story 002: Ofícios de produção, XP de produção e trava do 50

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.1, §4.1, §5
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critérios 1, 2, 3, 11

**ADR Governing Implementation**: ADR-0002 (Aceito): ofícios e ramo gravados em `crafts_json`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Ids `coleta`, `pesca`, `forja`, `alquimia`, `construcao` com a curva de D23 (50 × nível, 1 a 100).
- [ ] Com 2 ofícios de produção acima do 50, XP num terceiro no 50 não muda nível nem XP; o aviso "Já tem dois ofícios mestres" aparece, no máximo um por minuto.
- [ ] Sem ramo, forja 50 não passa ao 51 ("Escolha o ramo com o Bruno"); depois da escolha com o treinador, passa, sem XP retroativa. O ramo é definitivo (V37).
- [ ] Receita com L_rec > 50 é recusada no servidor para quem não tem o ramo, mesmo com pedido forjado.
- [ ] XP de produção (4.1): Machado de sapa feito no nível 30 dá 22 XP; no 42 ou acima, 0.

---

## Out of Scope

- A janela de escolha do ramo com o treinador (UI na story 007).

## Files

- `src/shared/crafts.gd`, `src/entities/player.gd`
- `tests/test_oficios_producao.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_oficios_producao.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
