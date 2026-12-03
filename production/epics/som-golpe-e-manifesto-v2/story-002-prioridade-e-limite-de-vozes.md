# Story 002: Prioridade "o que acontece com você" — barramentos, roubo de voz e limites

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Logic
> **Estimate**: M
> **Slice**: 1 — passo S1-C (frente paralela, depois da som/story-001)
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/som.md` §3.8
**Requirement**: `TR-som-???` (TR registry vazio) → som §8 item 6

**ADR Governing Implementation**: N/A — nenhum ADR cobre áudio (épico).
**ADR Decision Summary**: N/A
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: layout de barramentos (`default_bus_layout.tres`); conferir API de `AudioServer` em `docs/engine-reference/godot/`.

---

## Acceptance Criteria

- [ ] Barramentos `Master` ← `Musica`, `Ambiente`, `SFX` (← `SFX_Local`, `SFX_Outros`), `UI`; tudo de outro jogador e seus pets vai para `SFX_Outros`.
- [ ] Prioridades 0–4 da tabela §3.8 atribuídas aos ids de combate do slice (dano no jogador local e aviso de ataque mirando você = 0; seus ataques/acertos = 1; criaturas em aggro com você = 2; combate de outros = 3).
- [ ] Voz nova rouba a de menor prioridade (empate: a mais avançada); prioridade 0 nunca é roubada; 32 vozes 3D, 8 2D; teto de 3 instâncias por id nas prioridades 3–4.
- [ ] Ducking: prioridade 0 abaixa `Musica` e `SFX_Outros` em −4 dB por 0,5 s.
- [ ] Com 8 jogadores lutando no mesmo ponto (teste de carga local), o dano no jogador local toca 100% das vezes (som §8.6).

---

## Implementation Notes

- Pool de vozes testável sem áudio real (injetar fábrica de player) para rodar headless.
- Vida baixa (passa-baixa e batimento) fica no resto do épico.

## Out of Scope

- story-003 (material e confirmação). Vida baixa, clima, rendição.

## Files

- `src/autoload/sfx.gd`, `default_bus_layout.tres`, `assets/audio/sfx_manifest.json`
- `tests/test_sfx_priority.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_sfx_priority.gd` passando no runner (roubo, prioridade 0 protegida, tetos, 8 jogadores simulados).
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/som-golpe-e-manifesto-v2/story-001-manifesto-v2-variacao-e-anti-repeticao.md`
- Unlocks: `production/epics/som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md`
