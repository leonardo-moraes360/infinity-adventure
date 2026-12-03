# Story 001: Pet v2 gravado — nome, vida, vínculo, modo, recolher

> **Epic**: Estado persistente v2
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Logic
> **Estimate**: S
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/pets.md` §3.1 (estado gravado), §3.8 (vínculo 0–100)
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §3.1: `{species, name, level, xp, hunger, hp, bond, mode, loot_on}` em `pet_json` com padrões na sanitização

**ADR Governing Implementation**: ADR-0002: Persistência (Aceito)
**ADR Decision Summary**: SQLite só no servidor; esquema versionado por migrações numeradas; o que vem do banco é sanitizado antes de virar estado.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (godot-sqlite, GDExtension)
**Engine Notes**: nenhuma API nova; só JSON em coluna já existente.

---

## Acceptance Criteria

- [ ] `Pets.sanitize` aceita e devolve `name`, `hp`, `bond`, `mode`, `loot_on` além dos campos atuais.
- [ ] Padrões quando ausentes: `name` = nome da espécie, `hp` = vida máxima do pet no nível, `bond` = 0, `mode` = "segue", `loot_on` = true.
- [ ] `bond` fica em [0, 100]; `hp` em [0, máximo]; `mode` fora da lista válida vira "segue".
- [ ] `name` com até 14 caracteres e o mesmo filtro do nome de personagem; inválido volta ao padrão.
- [ ] Pet gravado no formato antigo (`{species, level, xp, hunger}`) carrega com os padrões, sem migração SQL.
- [ ] Ida e volta pelo banco (`:memory:`) preserva todos os campos.
- [ ] Nenhuma regra de jogo nova (vínculo não muda comportamento ainda; é o épico pets).

---

## Implementation Notes

- Sem coluna nova: `pet_json` já existe (migração 11).
- Vida máxima: derivar de `Pets` (dono dos números); não copiar número.

## Out of Scope

- Comandos, humor, desmaio, efeitos do vínculo (épico pets-com-humor). Caixa de nome ao domar (UI).

## Files

- `src/shared/pets.gd`
- `tests/test_pets.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_pets.gd` passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: épico pets-com-humor
