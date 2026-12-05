# Story 003: Desgaste no clima, fogueira, lona e bancada

> **Epic**: Estruturas de acampamento (D12)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (efeitos, duração e clima), §4.1, §4.2
**Requirement**: `TR-construcoes-???` (TR registry vazio) → construcoes §8: critério 6

**ADR Governing Implementation**: ADR-0007 (Aceito 2026-12-05): estrutura replicada, regras puras, camada dinâmica de bloqueio, sem gravar a estrutura, baú como linhas de item; ADR-0006 (Aceito): dados em `data/construcao/`. ADR-0005: clima por tile.
**ADR Version**: 2026-12-05

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Desgaste por segundo com `k_clima` do tile (garoa 1,5, chuva 2 para fogueira e lona; 1 sob lona, no braseiro, na bancada e no baú); com 25% vira `worn`; ao zerar some.
- [ ] Fogueira: quem está a ≤ 4 tiles, sem dano há 5 s, regenera vida e estamina × `MULT_FOGO`; não acumula com outra fogueira.
- [ ] Lona: debaixo dela não há o efeito de combate da chuva (abrigo).
- [ ] Bancada: conserto de campo até 75% da durabilidade máxima.
- [ ] Sob chuva, fogueira sem lona dura metade; com lona, a base (critério 6, clima fixo).

---

## Files

- `src/entities/placed.gd`, `src/entities/player.gd` (regen, abrigo, conserto)
- `tests/test_construcao_clima.gd` (novo)

## Out of Scope

- Braseiro e lona de grupo (ramo > 50) entram só como dados.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_construcao_clima.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 002
