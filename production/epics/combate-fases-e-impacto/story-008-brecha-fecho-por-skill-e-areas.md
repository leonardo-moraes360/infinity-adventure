# Story 008: Brecha, fecho por skill, áreas com efeito e telegrafia completa

> **Epic**: Combate em fases e impacto
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §3.2 (skill conta como elo), §3.3 item 7 (Brecha), §3.4 (telegrafia, cores), §3.7 (Chuva de flechas, Luz sagrada, Descarga), §4 F1
**Requirement**: `TR-combate-???` (TR registry vazio) → habilidades §8: "Áreas aplicam `fx`: Descarga atordoa 0,6 s todos no raio"

**ADR Governing Implementation**: ADR-0004 (Aceito): dano e efeito no servidor, `HitEvent` com `flags` (Brecha), marcador do cliente dura o tempo da regra.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] **Brecha**: acertar alvo Atordoado, Preso ou Desequilibrado (antes do acerto) causa +20% (F1 `B`) e o `HitEvent` sai com `FLAG_BRECHA`; o número sai maior com "!" (interface/001).
- [ ] **Skill como elo** (§3.2): skill corpo a corpo de efeito `golpe` conta como elo da cadeia; como 3º elo vira fecho (×1,4, hit-stop médio no mínimo, Desequilibrado 1 s); não reinicia a cadeia.
- [ ] **Áreas com efeito** (`drop_area` com `fx`): Chuva de flechas aplica Lento 30% por 2 s; Luz sagrada atordoa 0,5 s com marcador de 0,35 s; Descarga atordoa 0,6 s todos no raio e empurra 1,0 m.
- [ ] **Telegrafia `ground`** no preparo (Golpe esmagador): marcador no chão do início do preparo até o golpe, no alcance do golpe.
- [ ] **Cores**: toda skill com área, buff ou marcador tem cor em `SkillFx.COLORS` (varredura).
- [ ] Nenhuma mudança no preparo de inimigo, custo ou recarga.

---

## Out of Scope

- Rolamento em Exausto e o próprio Exausto (épico classes-ritmo-e-assinatura, estamina). Em brasa e Trinca (épico estados). Rendimento decrescente (estados).

## Files

- `src/entities/player.gd`, `src/server/player_actions.gd`, `src/shared/skills.gd`, `src/client/skill_fx.gd`
- `tests/test_combat_rest.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_combat_rest.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/combate-fases-e-impacto/story-004-fases-do-jogador-e-cadeia-do-basico.md`
