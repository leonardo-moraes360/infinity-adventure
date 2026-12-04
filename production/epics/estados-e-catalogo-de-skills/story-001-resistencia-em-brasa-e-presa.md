# Story 001: Resistência, Em brasa com dano e Presa

> **Epic**: Estados, catálogo de skills e clima no combate
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.5 (regras 1–3), §4 F4, F5, §5 (Imune por Resistência)
**Requirement**: `TR-habilidades-???` (TR registry vazio) → habilidades §8: "Segundo atordoar em 4 s dura metade; o terceiro não aplica e emite 'Resiste'"

**ADR Governing Implementation**: ADR-0004 (Aceito): estado e dano decididos no servidor, cliente só apresenta; `HitEvent` leva o resultado.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] **Resistência** (F4): quando Atordoado ou Preso termina, o alvo fica 4 s em Resistência; o 2º controle duro nesse período dura ×0,5, o 3º não aplica. Lento e Desequilibrado não contam.
- [ ] Controle negado por Resistência gera "Resiste" (cinza) no texto flutuante do cliente.
- [ ] **Em brasa** (F5): 15% do ataque do autor por s, por 3 s × `k_brasa`; o dano sai em ticks do servidor, credita o autor (XP e abate) e conta como dano de skill; reaplicar só renova o tempo.
- [ ] **Presa** (marcador do Invocador): estado sem efeito próprio, lido por quem consulta (espírito, Correntes, Drenar).
- [ ] Prioridade de leitura no sprite: Atordoado > Preso > Em brasa > Lento > Desequilibrado; `mask()` publica todos para os ícones pequenos.
- [ ] Purificar tira Em brasa e dá 2 s de imunidade a controle duro aos aliados no raio.
- [ ] Números (4 s, ×0,5, 15%/s, 3 s) em dados, não no código.

---

## Implementation Notes

- `StatusEffects` ganha a Resistência como contador por alvo (não é estado visível); `apply()` devolve a duração efetiva (0 = resistiu) para o chamador publicar "Resiste".
- Em brasa precisa do autor: guardar o `Player` (ou peer) e o `A` do momento da aplicação; o tick usa esses valores, não o ataque atual.
- `k_brasa` vem do clima no momento da aplicação (story 004); nesta story fica 1,0.

## Out of Scope

- Ajustes de cada skill do catálogo (story 002), escolha no rank 3 (story 003), clima (story 004), HUD de estados (story 005).

## Files

- `src/shared/status_effects.gd`, `src/entities/player.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/client/floating_text.gd`
- `data/skills/estados.json` (novo)
- `tests/test_status_effects.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_status_effects.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-008-brecha-fecho-por-skill-e-areas.md`
