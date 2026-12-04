# Story 003: Procedência, nomes do mundo e Relíquias

> **Epic**: Itens — identidade, raridade e feitios
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/itens.md` §3.1, §3.7
**Requirement**: `TR-itens-???` (TR registry vazio) → itens §8: critério 7

**ADR Governing Implementation**: ADR-0006 (Aceito). ADR-0002 (Aceito): ids estáveis, só o nome muda.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Todo equipamento tem procedência (Trincheira, Academia, Oficina) e o nome sóbrio de §3.1 (ex.: "Machado de sapa", "Cajado rúnico de carvalho"); ids não mudam.
- [ ] Nenhum `name` em `Items.DEFS` contém "arcano", "engenharia", "física" ou "ciência".
- [ ] Procedência define o peso dos feitios no sorteio (coluna Trincheira/Academia).
- [ ] Relíquias de §3.7 em dados (base tier 2, 2 feitios fixos, traço): Baioneta do 3º Batalhão, Lanterna de patrulha apagada, Couraça de quem voltou; caem só de urso, dentro da faixa Relíquia.
- [ ] Traços no servidor: golpe que mata devolve 5 de estamina; à noite +15% dano de magias; ao morrer perde 5% de durabilidade em vez de 10%.

---

## Implementation Notes

- Descrição do mundo no tooltip (story 006), não no nome.

## Out of Scope

- Arte das Relíquias e tooltip (006).

## Files

- `src/shared/items.gd`, `data/itens/reliquias.json` (novo), `src/entities/player.gd`
- `tests/test_item_reliquias.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_item_reliquias.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001 deste épico
