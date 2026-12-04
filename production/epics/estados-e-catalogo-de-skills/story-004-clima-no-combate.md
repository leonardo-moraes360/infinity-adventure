# Story 004: Clima no combate (V12)

> **Epic**: Estados, catálogo de skills e clima no combate
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.8, §4 F5, F6, §5 (clima muda com Em brasa ativo)
**Requirement**: `TR-habilidades-???` (TR registry vazio) → habilidades §8: "Tabela de clima em dados: todo multiplicador em [0,75; 1,2]…"; "Sob chuva, Em brasa dura 3 s… na garoa, 2,25 s; sob neblina, a percepção… = 0,75 × base"

**ADR Governing Implementation**: ADR-0005 (Aceito): estado de clima determinístico por zona e janela (`Weather`), números em `data/clima.json`. ADR-0004 (Aceito): efeito no servidor.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Bloco de combate em `data/clima.json`: neblina (percepção ×0,75 já feita; alcance de projétil ×0,9), garoa (regen de estamina ×0,9; Em brasa ×0,75), chuva (percepção/alerta ×0,8 para jogador e inimigos), vento (velocidade de projétil ×0,9; `calm_delay` +0,5 s), cinza (percepção de inimigo ×0,85; mana em Calma ×0,85; Lâmina carregada e Descarga ×1,1).
- [ ] Teste de dados: todo multiplicador em [0,75; 1,2]; aditivo com teto +0,5 s; nenhuma entrada mexe em `windup` de inimigo, custo, recarga ou invulnerabilidade.
- [ ] Simétrico: projéteis de jogador e de inimigo usam o mesmo fator.
- [ ] A ação usa o clima do seu início (troca de clima no meio não muda o golpe já iniciado); Em brasa ativo não é recalculado.
- [ ] Sob neblina, nomes e barras de vida a mais de 8 m somem no cliente.
- [ ] Sob chuva, Em brasa dura 3 s; na garoa, 2,25 s.

---

## Implementation Notes

- Reusar `Weather.state_at_pos` e o padrão de `perception_factor`/`resource_factors`; uma função `combat_factor(pos, eixo)` lendo o bloco novo.
- O que o slice já fez (percepção na neblina, fatores de recurso) fica; só completar os eixos que faltam.

## Out of Scope

- Ícone do clima no HUD (story 005). Estados e frequência do clima (cenário, ADR-0005).

## Files

- `data/clima.json`, `src/shared/weather.gd`, `src/server/shot_system.gd`, `src/entities/player.gd`, `src/shared/status_effects.gd`, `src/client/client_main.gd`
- `tests/test_weather_combat.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_weather_combat.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/estados-e-catalogo-de-skills/story-001-resistencia-em-brasa-e-presa.md`
