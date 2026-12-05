# Story 007: Rito de evolução no 15 e XP das missões

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.7, §4 (f_missões)
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critérios 5 e 6

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] A fala do Mestre no rito do 15 muda conforme desfecho (nenhum, `coracao_mestre`, `coracao_raizes`, `cinzento_acalmado`) e nascimento: pelo menos 4 combinações, em dados.
- [ ] Evoluir não exige o Cinzento; ao evoluir, o jogador recebe a missão-ponte do segundo arco (só a oferta; o conteúdo do 15+ fica fora).
- [ ] Teste soma a XP de toda missão de história e secundária da região até o 15 e confere 45–55% de `total_xp_for_level(15)` (o playtest do critério 6 fica para o lead).
- [ ] Jogador acima da faixa recebe a XP pela fórmula de fora de faixa (missoes §4).

---

## Files

- `src/client/client_main.gd` e `src/entities/player.gd` (fala do Mestre vinda do servidor), `data/npcs/mestre.json` (novo ou existente)
- `tests/test_historia_evolucao.gd` (novo)

## Out of Scope

- Conteúdo depois do 15 (§3.8): épico futuro.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_historia_evolucao.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 002, 003, 005 e 006
