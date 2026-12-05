# Story 006: Mix: ducking, vida baixa e níveis

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.8, §4 (Vida baixa)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: itens 6 e 9

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio; manifesto é dado (`assets/audio/sfx_manifest.json`, gerado por `tools/audio/sfx.py`) e lógica de cliente (`Sfx`).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `AudioEffectLowPassFilter` em `Ambiente` e `Musica`.

---

## Acceptance Criteria

- [ ] Vida baixa entra abaixo de 25% e sai acima de 30%: passa-baixa em `Ambiente` e `Musica` com `corte = lerp(1200, 20000, hp/0,3)` e `vida_baixa_pulso` a cada 0,9 s.
- [ ] Ducking: prioridade 0 abaixa `Musica` e `SFX_Outros` em −4 dB por 0,5 s (conferir o que já existe).
- [ ] Script `tools/audio/niveis.py` mede pico dos SFX (≤ −1 dBTP) e LUFS das faixas de música (−18 ± 1) e falha fora disso.

---

## Files

- `src/autoload/sfx.gd`, `default_bus_layout.tres`, `tools/audio/niveis.py` (novo), `tools/audio/sfx.py` (`vida_baixa_pulso`)
- `tests/test_som_mix.gd` (novo)

## Out of Scope

- Teste de carga com 8 jogadores (critério 6): já coberto pela prioridade do slice.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_som_mix.gd` + `tools/audio/niveis.py` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
