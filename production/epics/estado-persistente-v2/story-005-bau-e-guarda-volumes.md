# Story 005: Baú e guarda-volumes — só o esquema

> **Epic**: Estado persistente v2
> **Status**: Ready
> **Layer**: Foundation
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (baú do acampamento; guarda-volumes do carpinteiro, retirada em até 7 dias)
**Requirement**: `TR-construcoes-???` (TR registry vazio) → §3.6: itens do baú expirado vão ao guarda-volumes do dono, retirada em até 7 dias

**ADR Governing Implementation**: ADR-0002: Persistência (Aceito). ADR-P4 (objetos colocados por jogador) ainda não existe: esta story só cria o esquema que ele vai usar, sem regra de colocação.
**ADR Decision Summary**: item em linha própria por `container`; operações atômicas; migrações numeradas.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (godot-sqlite)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Novos containers de item: `bau` (do dono, no mundo) e `guarda_volumes` (na vila), nos mesmos slots/linhas da tabela `item`.
- [ ] Migração numerada nova cria `guarda_volumes` com o prazo por item (`expires_at`, 7 dias a partir da entrada; valor lido de dados).
- [ ] `Store` move atomicamente todos os itens de um `bau` para o `guarda_volumes` do mesmo personagem (tudo ou nada).
- [ ] Itens vencidos no guarda-volumes são apagados por uma função de limpeza do `Store` (chamada no início do servidor), sem tocar outros containers.
- [ ] Banco na versão anterior migra sem perder itens; os testes de migração antiga (`test_equipment`, `test_persistence`) continuam passando.
- [ ] Inventário e equipamento atuais sem mudança.

---

## Implementation Notes

- Sem baú no mundo ainda (épico acampamento, depois do ADR-P4); testar pelo `Store` direto.
- Ao criar coluna/tabela nova, acrescentar o DROP correspondente nos testes de migração antiga (memória do projeto).

## Out of Scope

- Montar baú, expirar estrutura, UI do guarda-volumes, carpinteiro (épico acampamento).

## Files

- `src/server/persistence/store.gd`
- `tests/test_persistence.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_persistence.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: épico acampamento
