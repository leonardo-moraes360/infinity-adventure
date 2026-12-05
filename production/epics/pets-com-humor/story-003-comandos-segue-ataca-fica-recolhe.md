# Story 003: Comandos: Segue, Ataca, Fica e Recolhe

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.3, §5
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critérios 6, 7 e 8

**ADR Governing Implementation**: ADR-0002 (Aceito): `mode` e `loot_on` gravados.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Roda de 4 opções numa tecla própria; um comando por 0,5 s; o servidor valida.
- [ ] Ataca: alvo sob o cursor (ou o último que o dono acertou) a até 12 m do dono; persegue até o alvo morrer, sair de 12 m ou vir outro comando, e volta a Segue. 11 m vale, 13 m é recusado; rendido não é alvo.
- [ ] Fica: para e só revida; não teleporta com o dono a até 30 m (a 25 m fica; a 31 m volta a Segue); casa ou zona nova faz voltar a Segue.
- [ ] Recolhe liga e desliga o loot automático (story 005).
- [ ] Hesitação: vínculo < 25 atrasa todo comando 1,0 s. Contra autômato, Ataca só vale com vínculo ≥ 50; abaixo, recusado com aviso e o ícone pisca "com medo".

---

## Files

- `src/entities/pet.gd`, `src/entities/player.gd`, `src/client/pet_wheel.gd` (novo), `src/client/client_main.gd`
- `tests/test_pets_comandos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_pets_comandos.gd` passando + captura da roda.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001
