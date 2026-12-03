# Story 003: Ofícios de produção e ramo do 50 gravados

> **Epic**: Estado persistente v2
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.1 (ids, curva, trava do 50, ramo definitivo V37)
**Requirement**: `TR-oficios-???` (TR registry vazio) → §3.1: ofícios `coleta`, `pesca`, `forja`, `alquimia`, `construcao`; ramo escolhido no 50, definitivo

**ADR Governing Implementation**: ADR-0002: Persistência (Aceito)
**ADR Decision Summary**: SQLite só no servidor; esquema versionado; sanitização ao carregar.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (godot-sqlite)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `crafts_json` guarda os cinco ofícios (`coleta`, `pesca`, `forja`, `alquimia`, `construcao`) como `[nível, xp]`, padrão `[1, 0]`.
- [ ] Guarda `ramo` por ofício de produção (`forja`, `alquimia`, `construcao`), padrão vazio; valores válidos por ofício vêm de dados (`Crafts`), inválido vira vazio.
- [ ] Ramo gravado não pode ser trocado pela API de estado (definitivo, V37): uma segunda escolha é recusada.
- [ ] Personagem antigo (só coleta e pesca) carrega com os três novos em `[1, 0]` e sem ramo.
- [ ] Nível fica em [1, 100] e XP abaixo do necessário para o próximo (curva de D23, de `Crafts`).
- [ ] Ida e volta pelo banco preserva tudo; coleta e pesca sem mudança de regra.

---

## Implementation Notes

- A trava do 50 e o limite de 2 ofícios mestres são regra do épico ofícios; aqui só o campo e a recusa de trocar o ramo.

## Out of Scope

- Estações, receitas, qualidade, treinadores (épico oficios-coleta-e-producao).

## Files

- `src/shared/crafts.gd`
- `tests/test_gathering.gd` ou `tests/test_crafts_state.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de estado de ofícios passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: épico oficios-coleta-e-producao
