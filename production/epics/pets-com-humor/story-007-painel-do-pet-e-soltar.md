# Story 007: Painel do pet e soltar

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.1, §3.8, §3.9, §5
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critério 13

**ADR Governing Implementation**: ADR-0002 (Aceito): apagar `pet_json` ao soltar.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Painel do pet: nome, nível, vida, fome visível e a faixa do vínculo como palavra (sem barra numérica); renomear com o filtro de nome.
- [ ] Caixa de nome ao domar, pré-preenchida.
- [ ] Soltar: segurar o botão 1,5 s ("Soltar Nome? Ele não volta."); o pet anda 6 m, olha para trás 1 s e some; `pet_json` é apagado.
- [ ] Domar outro da mesma espécie antes de 5 min falha com aviso; outra espécie vale na hora; o pet solto não vira bicho selvagem.
- [ ] Ícones replicados sobre o pet: item na boca, "mochila cheia" e "com medo".

---

## Files

- `src/client/pet_panel.gd` (novo), `src/client/client_main.gd`, `src/entities/player.gd`
- `tests/test_pets_soltar.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: captura retida de cada tela tocada em `production/qa/evidence/` + `tests/test_pets_soltar.gd`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
