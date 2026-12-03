# Story 001: Manifesto v2 — camadas, variação de altura e volume, anti-repetição e `min_gap` por fonte

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Logic
> **Estimate**: M
> **Slice**: 1 — passo S1-B (frente paralela; começa a qualquer hora)
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/som.md` §3.4, §4 (Variação)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8 itens 1, 2, 10

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio (épico); manifesto é dado + lógica de cliente.
**ADR Decision Summary**: N/A
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: `AudioStreamPlayer`/`3D` desde 4.0; conferir `docs/engine-reference/godot/` antes de API de áudio nova.

---

## Acceptance Criteria

- [ ] `assets/audio/sfx_manifest.json` aceita `camadas`, `vol_var` (padrão 1,5), `pitch_var` (padrão 0,05), `sem_repetir`, `prioridade`, `max_instancias` (padrão 4), `min_gap`; ids antigos continuam tocando sem os campos.
- [ ] Com ≥ 2 arquivos, nenhum id toca o mesmo arquivo duas vezes seguidas em 200 disparos (saco por id; som §8.1).
- [ ] Com RNG semeado, pitch fica em [1 − pitch_var, 1 + pitch_var] e volume em `base ± vol_var + offset` (som §4).
- [ ] Checagem do manifesto: nenhum id de efeito com `pitch_var` 0 exceto stingers; ids de alta frequência tocados no slice (golpe da família do Vagante, `acerto_pelo`, `acerto_carne`, dano no jogador) com ≥ 4 arquivos (som §8.2), gerados por `tools/audio/sfx.py` com seeds/parâmetros.
- [ ] `min_gap` vale por fonte, não global (substitui `MIN_GAP_BY_ID`).
- [ ] Servidor dedicado e testes headless continuam sem nenhum `AudioStreamPlayer` (som §8.10).

---

## Implementation Notes

- RNG injetável no `Sfx` para os testes (sem semente aleatória).
- Ids fora do slice podem ficar com 1–3 arquivos; o resto do épico os completa.

## Out of Scope

- story-002 (prioridade e vozes), story-003 (acerto por material). Graça × Carga, foley de passos, UI (resto do épico).

## Files

- `src/autoload/sfx.gd`, `assets/audio/sfx_manifest.json`, `tools/audio/sfx.py`, novos arquivos em `assets/audio/sfx/`
- `tests/test_audio.gd`, `tests/test_sfx_manifest.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_audio.gd` e `tests/test_sfx_manifest.gd` passando no runner `tests/run_tests.gd`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: `production/epics/som-golpe-e-manifesto-v2/story-002-prioridade-e-limite-de-vozes.md`, `production/epics/som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md`
