# Story 004: Baú de acampamento e guarda-volumes

> **Epic**: Estruturas de acampamento (D12)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (baú ao expirar ou o dono sair), §5
**Requirement**: `TR-construcoes-???` (TR registry vazio) → construcoes §8: critério 7

**ADR Governing Implementation**: ADR-0007 (Aceito 2026-12-05): estrutura replicada, regras puras, camada dinâmica de bloqueio, sem gravar a estrutura, baú como linhas de item; ADR-0006 (Aceito): dados em `data/construcao/`. ADR-0002: transação; guarda-volumes da migração 13.
**ADR Version**: 2026-12-05

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Baú de 12 slots, só o dono abre; itens gravados como `container = 'acampamento'` do dono.
- [ ] Não expira com itens com o dono online; dono offline por `CARENCIA_BAU` ou fim do tempo: tudo vai ao guarda-volumes do carpinteiro numa transação (7 dias).
- [ ] No boot, item de baú sem baú vivo vai ao guarda-volumes.
- [ ] Nenhum item some ou duplica (critério 7, com o banco real).

---

## Files

- `src/server/persistence/store.gd`, `src/autoload/session.gd`, `src/entities/placed.gd`, janela simples do baú em `src/client/`
- `tests/test_construcao_bau.gd` (novo)

## Out of Scope

- Retirada no carpinteiro (já existe o guarda-volumes; só a origem nova).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_construcao_bau.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 002
