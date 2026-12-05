# Story 002: Troca atômica no servidor e gravação dos dois lados

> **Epic**: Troca entre jogadores (V32)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/economia.md` §3.8, §5 (troca)
**Requirement**: `TR-economia-???` (TR registry vazio) → economia §8: critério 13

**ADR Governing Implementation**: ADR-0002 (Aceito): a troca de dois personagens grava numa transação só (inventários e ouro dos dois).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Com as duas confirmações, o servidor valida espaço, peso e ouro dos dois no mesmo tick; se algo falha, nada muda.
- [ ] Itens (com durabilidade e dados) e ouro mudam de dono numa transação só no banco; falha de gravação desfaz os dois lados.
- [ ] O ouro somado dos dois é igual antes e depois; nenhum item some nem duplica (critério 13).
- [ ] Com o inventário do receptor cheio, a troca confirmada não move nada (critério 13).
- [ ] Telemetria registra toda troca; troca com > 300 de ouro num sentido e nada de volta fica marcada.

---

## Files

- `src/autoload/session.gd`, `src/server/persistence/store.gd` (commit de dois personagens), `src/entities/player.gd` (RPCs da troca)
- `tests/test_troca_atomica.gd` (novo)

## Out of Scope

- Janela: story 003.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_troca_atomica.gd` passando (inclui falha de gravação simulada).
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 001
