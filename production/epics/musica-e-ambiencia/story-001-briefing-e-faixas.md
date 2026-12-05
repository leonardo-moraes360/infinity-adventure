# Story 001: Briefing ACE-Step e as 17 faixas

> **Epic**: Música e ambiência
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Config/Data
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.1, §3.10
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: item 9

**ADR Governing Implementation**: N/A para áudio; ADR-0005 (Aceito): relógio do mundo e clima determinístico (zona, período, próxima janela).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma (OGG importado).

---

## Acceptance Criteria

- [ ] `tools/audio/musica.py` com o `ESTILO` de trincheira e os 17 ids de §3.10 (prompt, BPM, tom, compasso, duração, seed).
- [ ] As faixas geradas pelo ACE-Step 1.5 no dispositivo do Leonardo, em `assets/audio/musica/*.ogg`, com `musica_manifest.json`.
- [ ] `tools/audio/niveis.py` mede −18 ± 1 LUFS-I em todas (normalizar se preciso).

---

## Files

- `tools/audio/musica.py`, `assets/audio/musica/*`, `assets/audio/musica_manifest.json`

## Out of Scope

- Revisão de gosto das faixas: o Leonardo ouve e pede refações por id.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Config/Data
**Required evidence**: `tools/audio/niveis.py` passando + manifesto.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: GPU livre no dispositivo
