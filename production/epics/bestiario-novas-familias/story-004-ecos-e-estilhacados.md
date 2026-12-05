# Story 004: Ecos do Estilhaço e bichos Estilhaçados

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.4 (Estilhaçado), §3.7, §4
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: §3.7 (sem critério numerado próprio)

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Estilhaçado (só a leste, perto do Campo de Cinzas): ao morrer estoura com aviso de 0,8 s e dano em área de 1,5 tiles; variantes de corvo, lobo e javali.
- [ ] Eco de trincheira: repete um movimento num padrão fixo e legível; dispersa ao cair e volta 60 s depois; solta pó de eco (Fixidez).
- [ ] Enxame de estilhaços: cristais juntos, `atraido_carga` forte; solta cristal.
- [ ] Mistério: à noite, alguns Marcados andam em fila para leste sem atacar, a menos que alguém bloqueie; as pegadas apontam para o mesmo lugar.
- [ ] Na cinza, a percepção dos Estilhaçados sobe ×1,2.

---

## Files

- `data/fauna/*.json`, `src/entities/`, `src/world/spawn_director.gd`
- `tests/test_bestiario_ecos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_ecos.gd` passando + captura do estouro.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
