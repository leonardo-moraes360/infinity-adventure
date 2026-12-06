# Story 004: Graça limpa, Carga suja: sons e ganchos

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.6, §4 (Carga)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: itens 3, 8 e 13

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio; manifesto é dado (`assets/audio/sfx_manifest.json`, gerado por `tools/audio/sfx.py`) e lógica de cliente (`Sfx`).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `AudioEffectLowPassFilter` no barramento para a Queima; nada no servidor (critério 10).

---

## Acceptance Criteria

- [ ] Ids gerados por síntese própria: `graca_centelha`, `graca_alento`, `graca_fogo`, `graca_luz`, `graca_sombra` (limpos, cauda longa) e `carga_ganho`, `carga_pronta`, `circuito_encaixe`, `circuito_lamina`, `circuito_descarga`, `circuito_vaso`, `cristal_absorver`, `exposicao_pulso`, `exposicao_pulso_exposto`, `queima_zumbido`, `exposicao_tratar` (sujos).
- [ ] Ganchos no cliente: ganho de Carga toca `carga_ganho` com `pitch = 0,8 + 0,4 · carga/100`; cruzar 20, 35 e 100 toca `carga_pronta`; usar circuito toca o id dele e o pulso de Exposição (longo e com batimento quando Exposto); Queimado levando dano toca o zumbido com passa-baixa breve; tratar com a Ilsa toca `exposicao_tratar` (nunca `pocao_beber`).
- [ ] As magias com Graça usam `graca_*` no lugar de `magia_*`.
- [ ] Script `tools/audio/checar_graca_carga.py` confere o critério 13 (sem distorção/ruído/batimento em `graca_*`; ao menos um nos sujos) e passa.

---

## Files

- `tools/audio/sfx.py` (receitas novas), `tools/audio/checar_graca_carga.py` (novo), `assets/audio/sfx/*`, `assets/audio/sfx_manifest.json`
- `src/entities/player.gd` / `src/client/` (ganchos por evento já existentes)

## Out of Scope

- Teste cego com ouvintes (critério 8): playtest do lead.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: Script de checagem passando + `tests/test_som_graca_carga.gd` (ganchos e fórmula).
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
