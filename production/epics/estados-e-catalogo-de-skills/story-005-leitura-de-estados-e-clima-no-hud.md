# Story 005: Leitura de estados no jogador e clima no HUD

> **Epic**: Estados, catálogo de skills e clima no combate
> **Status**: Ready
> **Layer**: Core
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.5 (coluna Leitura, regra 3), §3.8 regra 4
**Requirement**: `TR-habilidades-???` (TR registry vazio) → §3.5: buffs com contorno colorido no jogador e ícone no HUD; §3.8: ícone do clima com o efeito em uma linha

**ADR Governing Implementation**: ADR-0004 (Aceito): cliente só apresenta o que o servidor publica (`status_mask`).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: contorno por shader de sprite; conferir `docs/engine-reference/godot/` antes de mexer em material.

---

## Acceptance Criteria

- [ ] Cada estado tem a leitura de §3.5: Atordoado amarelo + estrelas, Preso roxo + correntes, Lento azul, Desequilibrado inclinação do sprite, Em brasa laranja + fumaça, Presa sinal sobre a cabeça.
- [ ] Buffs (Defesa, Ataque, Escudo, Regenera) aparecem como contorno colorido no jogador e ícone no HUD.
- [ ] Com mais de um estado, o sprite mostra o de maior prioridade e os outros viram ícones pequenos.
- [ ] HUD mostra o ícone do clima atual e o efeito em uma linha (ex.: "Neblina: inimigos te veem menos; flechas alcançam menos").
- [ ] Aviso de 60 s antes da troca de clima (cenário) aparece na mesma área.
- [ ] Captura de cada estado e de cada clima em `production/qa/evidence/`.

---

## Implementation Notes

- Ler o `status_mask` já replicado; nada novo no servidor.
- Texto do efeito do clima vem de dados (`data/clima.json`), não do código.

## Out of Scope

- Regras dos estados (story 001) e do clima (story 004).

## Files

- `src/client/hud.gd`, `src/entities/player.gd` (visual), `src/client/skill_fx.gd`, `data/clima.json`
- `assets/art/ui/` (ícones de estado e de clima)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: captura de cada tela tocada em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001, story-004 deste épico
