# Story 003: Capítulos 3 e 4: cinza nos pinheiros e a Pedra do Uivo

> **Epic**: Arco do Cinzento e progressão até o 15
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/historia-e-progressao.md` §3.2 (camada falsa), §3.4 (cap. 3–4), §3.6 (sonho emprestado)
**Requirement**: `TR-historia-???` (TR registry vazio) → historia §8: critérios 1, 2 e 4

**ADR Governing Implementation**: ADR-0002 (Aceito): estado narrativo em `quests_json`; ADR-0006 (Aceito): missões, falas e sonhos em `data/` via `Catalog`. A instância leve é a do alvo de passo (`AreaEvents`).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cap. 3 (8–12): despacho imperial no Mirante (nome "fera da Confederação" no códex); trincheiras e cristal partido como pistas; escoltar lenhadores; "Lobo chamuscado" como `matar_alvo_de_passo` que foge para leste.
- [ ] Sonho emprestado: a bruxa lê um fragmento no cap. 3 e grava `sonho_emprestado` para quem não tem 3 fragmentos (com Graça ou sem Graça que nunca viu sonho).
- [ ] O cap. 3 fecha com a localização da Pedra do Uivo (marca no mapa da missão).
- [ ] Cap. 4 (12–15): passo "preparar o rito" (coleta com a bruxa) que dá o item de missão "Amuleto de seiva"; o passo final aponta as duas rotas (chefe de mundo ou rito).
- [ ] Um personagem com Graça que termina o arco recebe as mesmas camadas que um sem Graça (teste).

---

## Files

- `data/missoes/*.json` (cap. 3–4), `data/npcs/lugares.json` (`mirante`, `pedra_do_uivo`), `data/itens/*` (Amuleto de seiva)
- `tests/test_historia_cap3_cap4.gd` (novo)

## Out of Scope

- Rito da Pedra em si: story 006. Coração de Cinza: story 005.
- Arte do Mirante e da Pedra do Uivo (ainda sem props).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_historia_cap3_cap4.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 002
