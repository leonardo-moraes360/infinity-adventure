# Story 001: Regras de local e limites

> **Epic**: Estruturas de acampamento (D12)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (validação, limites), §5 (vizinhança), §7
**Requirement**: `TR-construcoes-???` (TR registry vazio) → construcoes §8: critérios 4 e 5

**ADR Governing Implementation**: ADR-0007 (Aceito 2026-12-05): estrutura replicada, regras puras, camada dinâmica de bloqueio, sem gravar a estrutura, baú como linhas de item; ADR-0006 (Aceito): dados em `data/construcao/`.
**ADR Version**: 2026-12-05

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `data/construcao/estruturas.json` com os 6 tipos (pegada, nível do ofício, duração, custo, XP base, bloqueia) e os knobs de §7.
- [ ] `PlacedRules.check(kind, origin, ctx) -> String` recusa: pegada na zona 1 ou a < `DIST_VILA` dela; tile não andável, em escada/rampa, trilha `=` ou calçamento `#`; < `DIST_SPAWN` de ninho; < `DIST_COLETA` de ponto de coleta/pesca; < 1 tile de outra estrutura; jogador a > 2 tiles ou em combate.
- [ ] Limites: 1 de cada tipo por dono, `MAX_POR_JOGADOR` no total, `MAX_POR_AREA` no quadrado 16×16 (a 7ª com 6 é recusada).
- [ ] Recusa se um jogador ou pet ficaria sem tile andável vizinho (§5).
- [ ] Nível do ofício de construção abaixo do pedido: recusa com o motivo.

---

## Files

- `src/shared/placed_rules.gd` (novo), `data/construcao/estruturas.json` (novo)
- `tests/test_construcao_regras.gd` (novo)

## Out of Scope

- A estrutura no mundo: story 002.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_construcao_regras.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
