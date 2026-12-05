# Story 006: Circuitos na forja: desencaixar, estudar e montar

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.6, §4.7, §5; D24
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critério 12

**ADR Governing Implementation**: ADR-0002 (Aceito): circuito sai do corpo e entra no inventário numa transação. ADR-0006 (Aceito): moldes e custos em dados.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Desencaixar pelo serviço da Oficina (custo de `economia.md`) para todos, ou pelo próprio ferreiro de armas (> 50) sem custo; devolve o circuito ao inventário.
- [ ] p_quebra (4.7): em 10 000 tentativas, serviço 10% ± 1%; ferreiro 100, 5% ± 1%; partido vira 1 sucata, avisado antes ("10% de partir").
- [ ] Circuito na barra rápida: o slot esvazia ao desencaixar.
- [ ] Estudar: ferreiro de armas consome um circuito caído e aprende o molde do tipo para sempre.
- [ ] Montar na Oficina: molde + 1 cristal de Corrente + 2 sucata + 1 resina; L_rec 52 (Vaso), 55 (Lâmina), 60 (Descarga); rola qualidade; o grau reduz a Exposição por uso (`itens.md` 4.4).

---

## Out of Scope

- Encaixes por nível (D24 não muda).

## Files

- `src/shared/circuits.gd`, `src/shared/recipes.gd`, `src/entities/player.gd`
- `tests/test_oficios_circuitos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_oficios_circuitos.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002, story-003, story-004
