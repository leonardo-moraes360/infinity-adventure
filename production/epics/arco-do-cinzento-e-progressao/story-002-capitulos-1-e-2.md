# Story 002: Capítulos 1 e 2: os que voltam e as raízes

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.2, §3.4 (cap. 1–2), §3.1 (canon)
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critérios 1, 2 e 7

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cap. 1 (nível 1–4): feridos na enfermaria da Ilsa; lenha, ervas e peixe viram passos; o galinheiro mantém os 3 lobos do D26 e um deles deixa o item de pista "Pelo chamuscado", entregue ao guarda.
- [ ] O texto de "Rastros do Cinzento" para de revelar a camada 3 no nível 5 (o guarda só fala da camada 1); a missão vira o início do cap. 2 sem mudar a recompensa do D26.
- [ ] Cap. 2 (nível 4–8): seguir rastros; 3 amuletos de galho (`coletar_pista`); posto de suprimento abandonado; à noite, a bruxa na Clareira da Lua conta a camada 3 e dá o nome "galho que secou".
- [ ] Escolha do amuleto: entregar ao guarda (Vila +50) ou devolver à bruxa (`amuleto_bruxa`, Raízes +50).
- [ ] NPC bruxa com rotina só de noite na Clareira; lugares novos `clareira`, `posto_abandonado` em `data/npcs/lugares.json`.
- [ ] Nenhum texto usa "engenharia", "física" ou "ciência" (teste varre `data/missoes/`).

---

## Files

- `data/missoes/*.json` (cadeias do cap. 1–2), `data/npcs/bruxa.json` (novo), `data/npcs/lugares.json`
- `src/entities/villager.gd` (rotina só de noite, se faltar)
- `tests/test_historia_cap1_cap2.gd` (novo)

## Out of Scope

- Arte da bruxa e dos marcos (Clareira, posto): placeholder até a arte chegar; registrar no PR.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_historia_cap1_cap2.gd` passando (cadeia completa com passos forçados) + captura da bruxa na Clareira em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 001
