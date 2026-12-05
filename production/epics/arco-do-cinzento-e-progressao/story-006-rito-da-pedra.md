# Story 006: Rota B: o rito da Pedra do Uivo

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.5 (rota B), §5
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critérios 8 e 9

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`. Instância leve: a mesma do alvo de passo (`Wolf.only_peers`).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `usar_em` o Amuleto de seiva na Pedra abre o rito só com os 4 requisitos; faltando um, o `usar_em` mostra qual (critério 8, Raízes 99 sem `amuleto_bruxa`).
- [ ] Rito em instância leve: Cinzento visível só para o jogador e o grupo; o Cinzento de mundo não mira nem é atingido por quem está no rito (critério 9).
- [ ] 90 s, 3 pedras de vigília em qualquer ordem, 4 s parado em cada; ser atingido reinicia a pedra em andamento.
- [ ] Investidas de aviso a cada 6–8 s com a telegrafia de bruto; dois lobos rondam e só atacam se atacados.
- [ ] Sucesso: `cinzento_acalmado`, título "Quem fez o Cinzento dormir", Raízes +150, amuleto e último sonho; sem Coração.
- [ ] Quebra (dano no Cinzento ou num lobo do rito) ou fim dos 90 s: encerra sem custo; recomeça só 3 min depois.
- [ ] Grupo misto: só quem cumpre os requisitos recebe o desfecho; o dia virar durante o rito não o encerra.
- [ ] Números (90 s, 3 pedras, 4 s, 6–8 s, 3 min) em dados.

---

## Files

- `src/world/area_events.gd` ou `src/world/rite.gd` (novo), `data/historia/rito.json` (novo)
- `src/entities/wolf.gd` (investida de aviso sem dano de luta, se faltar)
- `tests/test_historia_rito.gd` (novo)

## Out of Scope

- Arena e Círculo do Rito como cenário (`cenario-e-mapa.md` §3.8): placeholder.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_historia_rito.gd` passando + captura do rito em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001, 003 e 004
