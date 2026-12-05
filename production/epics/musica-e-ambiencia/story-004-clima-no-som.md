# Story 004: Clima no som: camadas, aviso e legibilidade

> **Epic**: Música e ambiência
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.11, §4 (aviso, neblina, chuva)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 17

**ADR Governing Implementation**: N/A para áudio; ADR-0005 (Aceito): relógio do mundo e clima determinístico (zona, período, próxima janela).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: sub-barramento `Clima` sob `Ambiente`.

---

## Acceptance Criteria

- [ ] Camada por estado (garoa, chuva com trovão solto U(20, 60) s, vento, neblina, cinza) no sub-barramento `Clima`, crossfade de `T_TRANSICAO`.
- [ ] Aviso `clima_aviso_<estado>` `T_AVISO` antes da próxima janela quando o próximo estado tem efeito de combate e é diferente; nada para `limpo`; um por janela; prioridade 2.
- [ ] Chuva: passos e golpes de outros a mais de 12 m −4 dB; neblina: alertas de inimigo +3 dB e alcance ×1,25; música de exploração com passa-baixa 8 kHz em chuva e neblina.
- [ ] Nenhum clima abaixa prioridade 0–2 do jogador local; a camada de clima sofre −6 dB por 0,3 s sob prioridade 0.

---

## Files

- `tools/audio/sfx.py` (camadas e avisos), `src/shared/weather_sound.gd` (novo), `src/autoload/sfx.gd`, `src/autoload/musica.gd`
- `tests/test_clima_som.gd` (novo)

## Out of Scope

—

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_clima_som.gd` passando (com `--clima=` e relógio forçado).
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 002 e 003
