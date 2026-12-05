# Story 002: Montar, desmontar e bloquear o caminho

> **Epic**: Estruturas de acampamento (D12)
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/construcoes.md` §3.6 (montagem, colisão, uso, desmontar), §4.3, §4.4, §5
**Requirement**: `TR-construcoes-???` (TR registry vazio) → construcoes §8: critério 8

**ADR Governing Implementation**: ADR-0007 (Aceito 2026-12-05): estrutura replicada, regras puras, camada dinâmica de bloqueio, sem gravar a estrutura, baú como linhas de item; ADR-0006 (Aceito): dados em `data/construcao/`. ADR-0003: replicação por área de interesse.
**ADR Version**: 2026-12-05

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `MultiplayerSpawner`/`MultiplayerSynchronizer` como nos bichos.

---

## Acceptance Criteria

- [ ] Entidade replicada `Placed` (`scenes/entities/placed.tscn`, spawner próprio) com `kind`, `owner_name`, `left_s`, `worn`, `stage`.
- [ ] Montar = canalização (3 s fogueira, 5 s o resto); andar ou tomar dano cancela sem gastar; o material sai só ao concluir; dá XP de construção (`XP_BASE · (1 + 0,02 · nível)`, 0 se repetir o tipo no mesmo lugar em < 5 min).
- [ ] Camada dinâmica `WorldLayout.block/unblock`: fogueira e baú bloqueiam; lona e bancada só nos postes; bichos desviam (`find_path` usa `is_walkable`).
- [ ] Só o dono desmonta, devolvendo 50% do material.
- [ ] Dois jogadores no mesmo tile: o segundo recebe "lugar ocupado" sem gastar.

---

## Files

- `src/entities/placed.gd`, `scenes/entities/placed.tscn`, `scenes/world/world.tscn` (spawner), `src/shared/world_layout.gd` (camada), `src/entities/player.gd` (RPCs)
- `tests/test_construcao_montar.gd` (novo)

## Out of Scope

- Efeitos e clima: story 003. Baú: story 004. Visual final: story 005.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_construcao_montar.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story 001
