# Story 001: Número flutuante por tipo (dano, Brecha/Trinca, errou, cura) com tamanho F2 e empilhamento F3

> **Epic**: Interface — tema, componentes e telas
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Presentation
> **Type**: UI
> **Estimate**: M
> **Slice**: 1 — passo S1-08
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/ux/interface-e-componentes.md` §3.1 (tempos), §3.3 Texto flutuante, §4 F2–F3, §5 (Muitos números); `design/gdd/habilidades-e-efeitos.md` §3.3 item 4
**Requirement**: `TR-interface-???` (TR registry vazio) → ux §8 item 1 (recorte: `floating_text.gd`); habilidades §3.3 item 4

**ADR Governing Implementation**: ADR-0004 (decisão 4: número só com `hit_confirmed`). Sem ADR de UI (épico).
**ADR Decision Summary**: o número nasce do `HitEvent` confirmado (dano, `kind`, `flags` Brecha/Trinca, alvo); nunca previsto, nunca por diferença de `hp`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: `Label3D`/fonte pixel; ver `docs/engine-reference/godot/` antes de API de Theme (4.5+).

---

## Acceptance Criteria

- [ ] Tipos com cor de token: dano causado (latão claro), dano recebido (`vida`), Brecha/Trinca (maior, com "!"), cura (`estamina`, "+"), errou ("errou", `texto_mudo`) — ux §3.3; nenhum usa `rar_reliquia`.
- [ ] Tamanho F2: `fs = 28 × (1 + 0,6 × clamp(dano / vida_max_alvo, 0, 1))`, Brecha/Trinca ×1,3 (exemplo do GDD: 30 em 120 → 32,2; com Brecha 41,9) — teste unitário.
- [ ] Empilhamento F3: n-ésimo número no mesmo alvo em 0,4 s nasce `n × 0,25` m mais alto, alternando ±0,15 m; após 4, funde num "−N" — teste unitário.
- [ ] Nasce com estalo (escala 1,25 → 1 em 0,08 s) e depois só sobe, sem balançar; leve arco para o lado (ux §3.1/§3.3).
- [ ] Limite de 24 números vivos; os mais velhos somem primeiro (ux §5).
- [ ] Número de dano só aparece com `hit_confirmed`; golpe que erra mostra "errou" ao dono (via `cue` de erro), nunca dano.
- [ ] `floating_text.gd` sem `Color(...)`, tamanho ou duração literais; tudo de `UiKit` (ux §8.1, grep no arquivo).

---

## Implementation Notes

- Cura não passa por `HitEvent` (ADR decisão 4 é só dano): manter o caminho atual de cura, só trocando cor/tamanho pelo tipo; registrar se a cura precisar de evento próprio (pendência para o ADR, não inventar aqui).
- XP e Exposição flutuantes ficam fora do slice.
- Knobs F3 (janela, passo, limite) e limite de vivos em dados/`UiKit`.

## Out of Scope

- Tema, componentes e telas (resto do épico). "Reduzir movimento".

## Files

- `src/client/floating_text.gd`, `src/client/ui_kit.gd`
- `tests/test_floating_text.gd` (novo: F2, F3, limite de 24)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: screenshot retido em `production/qa/evidence/slice1-numeros-flutuantes.png` mostrando dano normal, Brecha, errou, dano recebido e empilhamento no lobo; `tests/test_floating_text.gd` passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-002-acerto-confirmado-combat-feed.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-007-validacao-do-slice.md`
