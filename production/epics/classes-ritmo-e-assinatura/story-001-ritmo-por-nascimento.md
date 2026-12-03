# Story 001: Ritmo por nascimento — fôlego, Exausto e Calma

> **Epic**: Classes: ritmo e assinatura
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/classes.md` §3.1, §4 F1, F3, F1b/F3b, §5
**Requirement**: `TR-classes-???` (TR registry vazio) → critérios de classes §8
**ADR Governing Implementation**: ADR: N/A — regra de classe sobre o servidor existente; usa as fases do ADR-0004 (Aceito)
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Estamina pausa a regeneração 0,6 s depois de gastar e volta a 14/s; Vagante esvazia em 10 golpes e volta a 60 em ≤ 5,0 s.
- [ ] Zerar a estamina dá Exausto por 1,2 s: movimento ×0,7, próximo básico sem custo, skill de estamina travada; Rolamento sai sem custo e com a recarga cheia.
- [ ] Mana a 3/s; depois de 1,5 s sem gastar, Calma a 9/s.
- [ ] Básico com Graça custa a metade com a mana abaixo de 20%.
- [ ] Clima no recurso (habilidades §3.8): garoa estamina ×0,9; cinza mana em Calma ×0,85; vento calm_delay +0,5 s; nenhum multiplicador abaixo de ×0,8; vila sem efeito.
- [ ] Circuito usado com a Carga cheia: +25% de efeito ("transbordar").

---

## Out of Scope

- HUD do Exausto/Calma (UX); escolha no rank 3 das básicas (habilidades §3.6, épico estados).

## Files

- `src/shared/character_stats.gd`, `src/shared/game_classes.gd`, `src/entities/player.gd`, `src/shared/weather.gd`, `data/clima.json`; `tests/test_classes_rhythm.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
