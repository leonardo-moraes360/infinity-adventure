# Story 006: Tooltip de item e cor de raridade

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.1, §3.2, §3.11, `design/ux/interface-e-componentes.md`
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critérios 9 e 10

**ADR Governing Implementation**: ADR-0004 (Aceito): cliente só apresenta o que o servidor gravou no item.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Tooltip mostra nome, procedência, raridade, feitios (inertes em cinza com "sem efeito para quem nasceu sem/com Graça"), grau, artesão, inscrição e estado de desgaste.
- [ ] Cor do nome por raridade em tons apagados; Relíquia em vermelho de lacre (token `rar_reliquia`) sempre com selo; nenhuma outra raridade usa vermelho.
- [ ] Proteção de clima no tooltip com o valor bruto e "(teto)" quando passar de 0,75.
- [ ] Captura de cada raridade em `production/qa/evidence/`.

---

## Implementation Notes

- Tokens de cor no `UiKit`.

## Out of Scope

- Loja e venda (economia-e-loja).

## Files

- `src/client/inventory_window.gd`, `src/client/ui_kit.gd`, `src/shared/items.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: captura de cada raridade e de um item feito em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001–005 deste épico
