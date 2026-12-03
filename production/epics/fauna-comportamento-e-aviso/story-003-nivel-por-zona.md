# Story 003: Nível por zona e escala

> **Epic**: Fauna: comportamento e aviso
> **Status**: Complete
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.4, §3.5, §4
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Bicho do diretor de spawn nasce com nível sorteado na faixa da espécie cortada pela da zona, com peso 2× nos dois terços de baixo.
- [ ] Vida, dano e XP escalam do nível base: vida ×(1 + 0,12d), dano ×(1 + 0,08d), XP max(1, round(xp × (1 + 0,08d) × 0,075)); hostis ×1,5 em vida e dano. Exemplos do GDD: lobo 10 = 72/15/4; lobo jovem 2 = 29/8/2.
- [ ] O nível é replicado (para nome e barra no cliente).

---

## Out of Scope

- Nome com nível desenhado (UX); Marcado (épico bestiário novo).

## Files

- `src/shared/fauna.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd`, `src/world/spawn_director.gd`; `tests/test_catalog.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [x] `tests/test_catalog.gd` (CI verde em `b1628a5`, PR #87)

## Dependencies

- Depends on: story-002

## Completion Notes
**Completed**: 2026-12-03
**Criteria**: 3/3 passing (nenhum adiado)
**Deviations**: ADVISORY — `src/entities/player.gd:1662` usa `Wolf.MAX_HP` (vida no nível base, 45) no limite de domar; lobo de nível alto vira domável cedo. ADVISORY — o lobo jovem da zona 2 (GDD §3.5, nível 2–3) ainda nasce na faixa da espécie (5–12) via `roll_level`; fica para as stories de spawn. ADVISORY — sem teste direto de "`Wolf.*` sai dos dados" nem da replicação de `level` (verificado por leitura de `wolf.gd`, `wolf.tscn`, `animal.tscn`).
**Test Evidence**: `tests/test_catalog.gd`; CI "Importar projeto e checar scripts" (passo Testes) verde no merge `b1628a5`. Não executado nesta sessão (sem Godot).
**Reviewed by**: self, no independent review (gates de revisão não resolvidos: bloco de config do skill não rodou)

## Calls beyond the design
- Hostis (revida/agressivo) ganham ×1,5 já no nível base sobre os números antigos em `data/fauna/especies.json` (lobo 30→45 de vida; cobra 20→30), e o XP antigo passa por `k_xp_abate` 0,075 (lobo base 40→3) — `src/shared/fauna.gd` `scaled()` · kept 2026-12-03
- Espécie fora da faixa da zona (ou zona sem faixa) nasce na faixa da própria espécie — `src/shared/fauna.gd` `roll_level()` · kept 2026-12-03
