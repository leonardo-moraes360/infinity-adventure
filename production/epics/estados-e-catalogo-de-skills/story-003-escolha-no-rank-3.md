# Story 003: Escolha no rank 3 das básicas

> **Epic**: Estados, catálogo de skills e clima no combate
> **Status**: Ready
> **Layer**: Core
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.6
**Requirement**: `TR-habilidades-???` (TR registry vazio) → §3.6: no rank 3 a básica pede uma de duas variantes; refazer pontos reabre a escolha

**ADR Governing Implementation**: ADR-0004 (Aceito) para o efeito no servidor; ADR-0002 (Aceito) para gravar a escolha (só o id).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Ao chegar no rank 3 de Golpe firme, Rolamento, Fôlego, Centelha ou Alento, o livro de skills pede a escolha entre as duas variantes de §3.6; sem escolha, a skill fica no rank 2 de efeito.
- [ ] Golpe firme: Quebra-guarda (Desequilibrado 1,5 s) ou Arremesso (empurrão 2,5 m).
- [ ] Rolamento: Longo (+1 m) ou Contra-passo (próximo básico em 1 s é fecho da cadeia).
- [ ] Fôlego: Fundo (+50% de recuperação) ou Rápido (recarga −40%, recupera −30%).
- [ ] Centelha: Fagulha (atravessa 1 alvo) ou Faísca densa (atordoa 0,4 s). Alento: Firme (cura +30%) ou Brando (Regenera 6 s, total +20%).
- [ ] A escolha é validada e aplicada no servidor e gravada por personagem; ida e volta pelo banco preserva.
- [ ] Refazer pontos apaga as escolhas e as pede de novo.

---

## Implementation Notes

- Variantes como dados da skill (`variantes: {a: {...}, b: {...}}`), sem código por nome.
- Gravar no JSON de skills do personagem (sem coluna nova se couber no existente).

## Out of Scope

- Catálogo das skills de classe (story 002), HUD de estados (story 005).

## Files

- `src/shared/skills.gd`, `src/shared/character_stats.gd`, `src/entities/player.gd`, `src/client/skill_book.gd`, `src/server/persistence/store.gd`
- `tests/test_skill_variants.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_skill_variants.gd` passando; captura do livro com a escolha em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/estados-e-catalogo-de-skills/story-001-resistencia-em-brasa-e-presa.md`
