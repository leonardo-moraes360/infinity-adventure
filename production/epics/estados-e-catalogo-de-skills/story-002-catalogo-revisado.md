# Story 002: Catálogo revisado das skills (§3.7)

> **Epic**: Estados, catálogo de skills e clima no combate
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.7 (nomes e níveis do D5 mantidos, V16), §5
**Requirement**: `TR-habilidades-???` (TR registry vazio) → habilidades §8: varredura de `Skills.DEFS` (cancelamento e trechos não canceláveis ≤ 0,15 s)

**ADR Governing Implementation**: ADR-0004 (Aceito): fases da ação em ticks, efeito no servidor. ADR-0006 (Aceito) se o catálogo for para `data/skills/catalogo.json`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] **Guerreiro**: Investida atordoa 1,0 s e dá 1 Ímpeto; Giro empurra 1,2 m todos no raio; Grito de guerra dá Defesa e resistência a empurrão a aliados a 4 m.
- [ ] **Arqueiro**: Armadilha aplica Desequilibrado ao prender; Recuo arma Pé firme ao pousar.
- [ ] **Mago**: Bola de fogo aplica Em brasa e empurra 0,6 m no raio; Teleporte curto deixa 0,3 s de rastro com Lento 20%; Escudo arcano empurra 1,5 m em volta ao quebrar.
- [ ] **Invocador**: Espírito lobo prioriza a Presa e morde com 35% do ataque a cada 1,1 s, empurrão 0,3 m; Correntes +50% em alvo com Presa; Drenar devolve 70% em alvo com Presa.
- [ ] **Circuitos**: Lâmina carregada aplica Desequilibrado e empurra 1,5 m; durante Fúria do Urso todo acerto corpo a corpo é hit-stop médio no mínimo.
- [ ] Preparos e recuperações de §3.7 em `Skills.DEFS` (ou dados); o que já foi feito em combate/008 e classes/001–004 é conferido, não refeito.
- [ ] Varredura: toda ação com `windup` > 0,15 s tem `cancel` em `windup` ou `any`; nenhum trecho não cancelável passa de 0,15 s.
- [ ] Nomes e níveis do D5 sem mudança.

---

## Implementation Notes

- Cada linha de §3.7 vira um campo de dado da skill (`fx`, `knockback`, `windup`), não um `if` por nome.
- Estados usados aqui (Em brasa, Presa, Desequilibrado) vêm da story 001.

## Out of Scope

- Escolha no rank 3 (story 003), clima (story 004).

## Files

- `src/shared/skills.gd`, `src/entities/player.gd`, `src/server/player_actions.gd`, `src/server/shot_system.gd`, `src/entities/spirit.gd`
- `tests/test_skill_catalog.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_skill_catalog.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/estados-e-catalogo-de-skills/story-001-resistencia-em-brasa-e-presa.md`
