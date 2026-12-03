# Story 002: Clima determinístico por zona

> **Epic**: Mapa por dados de zona e relógio do mundo
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/cenario-e-mapa.md` §3.7, §4.4; `design/gdd/habilidades-e-efeitos.md` §3.8
**Requirement**: `TR-cenario-???` (TR registry vazio) → critérios do GDD citado

**ADR Governing Implementation**: ADR-0005 (Aceito): clima = `hash(janela, zona, SEMENTE)` (FNV-1a próprio), pesos e semente em dados, servidor aplica por entidade na virada.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: só `Time.get_unix_time_from_system()` e aritmética inteira.

---

## Acceptance Criteria

- [ ] `Weather` (`src/shared/weather.gd`) com pesos por zona e `SEMENTE` em `data/clima.json`; janela de 900 s; FNV-1a de 32 bits próprio.
- [ ] Teto: `chuva`/`neblina` nunca 3 janelas seguidas (pelo sorteio bruto; a 3ª vira `nublado`).
- [ ] Em 10 000 janelas seguidas, frequência de cada estado por zona a ±2 pontos do esperado depois do teto (§8.10).
- [ ] Mesmo `now` dá o mesmo estado em qualquer processo (sem rede); `next_change(now)` dá a próxima virada.
- [ ] `--clima=<estado>` fixa o clima nos dois lados (testes e capturas).
- [ ] O servidor aplica a percepção do clima (§3.8: neblina ×0,75, chuva ×0,8, cinza ×0,85) ao lobo e ao animal e o alcance de mira assistida ao jogador no mesmo tile; zona 1 (vila) sem efeito; `limpo` sem efeito (§8.11).
- [ ] O efeito muda só na virada da janela.

---

## Out of Scope

- Visual e som do clima, ícone no HUD, aviso de 60 s no cliente (épicos de apresentação); lona (acampamento); outros eixos (projétil, estamina, Graça) entram com os épicos de estados e classes.

## Files

- `src/shared/weather.gd` (novo), `data/clima.json` (novo), `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/entities/player.gd`; `tests/test_weather.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_weather.gd` passando
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
