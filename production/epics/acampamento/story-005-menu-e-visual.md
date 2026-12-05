# Story 005: Menu de construção e visual das estruturas

> **Epic**: Estruturas de acampamento (D12)
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (montagem em duas etapas, desgaste visível)
**Requirement**: `TR-construcoes-???` (TR registry vazio) → construcoes §8: apoio aos critérios 4 e 8

**ADR Governing Implementation**: ADR-0007 (Aceito 2026-12-05): estrutura replicada, regras puras, camada dinâmica de bloqueio, sem gravar a estrutura, baú como linhas de item; ADR-0006 (Aceito): dados em `data/construcao/`.
**ADR Version**: 2026-12-05

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: malhas simples (placeholder) até a arte; `UiKit`.

---

## Acceptance Criteria

- [ ] Tecla de construção abre a lista do que o nível permite (cinza com o motivo), com custo e duração.
- [ ] Prévia da pegada no chão em verde/vermelho conforme `PlacedRules.check`; o servidor decide.
- [ ] Visual em duas etapas (pilha → pronta) e desgaste com 25% (fogo baixo, lona caída); fogueira acesa ilumina.

---

## Files

- `src/client/build_window.gd` (novo), `src/entities/placed.gd` (visual), `src/client/client_main.gd`, `src/client/controls.gd`

## Out of Scope

- Arte final (texturas `lona`, fogueira): placeholder até a frente de arte.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: Captura de cada tipo e da prévia em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 002, 003 e 004
