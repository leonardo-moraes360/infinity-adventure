# Story 003: Ambiência em camadas por zona e período

> **Epic**: Música e ambiência
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.3, §4 (eventos soltos, dose de guerra)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 4

**ADR Governing Implementation**: N/A para áudio; ADR-0005 (Aceito): relógio do mundo e clima determinístico (zona, período, próxima janela).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `AudioStreamPlayer3D` para eventos soltos ao redor do ouvinte.

---

## Acceptance Criteria

- [ ] Cama por zona × período (dia/noite) para as 6 zonas, geradas por síntese em `tools/audio/sfx.py`.
- [ ] Eventos soltos da tabela de §3.3 em posição aleatória a 8–20 m, intervalo `U(6, 18)` s, sem repetir o mesmo seguido.
- [ ] Dose de guerra: camada de guerra a `−24 + 12 · mix_guerra` dB com `mix_guerra = clamp(dose_zona + 0,5 · cicatriz, 0, 0,8)`.
- [ ] Troca de zona com histerese e crossfade de 3 s; de período com 20 s.

---

## Files

- `tools/audio/sfx.py` (camas e eventos), `src/shared/ambience.gd` (novo, regra pura), `src/autoload/sfx.gd`, `src/client/client_main.gd`
- `tests/test_ambiencia.gd` (novo)

## Out of Scope

- Interiores (taverna) além da chuva no telhado.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_ambiencia.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 002 (histerese compartilhada)
