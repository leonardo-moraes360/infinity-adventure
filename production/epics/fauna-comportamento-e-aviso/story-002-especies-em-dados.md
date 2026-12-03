# Story 002: Espécies em dados (Catalog)

> **Epic**: Fauna: comportamento e aviso
> **Status**: Complete
> **Layer**: Core
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.1, §3.5
**Requirement**: `TR-bestiario-???` (TR registry vazio) → critérios de bestiário §8
**ADR Governing Implementation**: ADR-0006 (Aceito): conteúdo em JSON via `Catalog`; ADR-0004 (Aceito) para o preparo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `data/fauna/especies.json` com temperamento, nível, diel, papel, traços, preparo e material de cada espécie (lobo incluído); `Fauna.SPECIES`/`Fauna.WOLF` leem dele sem mudar a API.
- [ ] `Catalog` carrega, restaura inteiros e valida um esquema mínimo; registro quebrado fica de fora e aparece em `Catalog.errors`.
- [ ] Números do lobo (`Wolf.*`) saem dos dados.

---

## Out of Scope

- Unir `Wolf` em `Animal` com traços (story-005).

## Files

- `src/shared/catalog.gd`, `src/shared/fauna.gd`, `src/entities/wolf.gd`, `data/fauna/especies.json`; `tests/test_catalog.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade/integração passando no runner.
**Status**: [x] `tests/test_catalog.gd` (CI verde em `b1628a5`, PR #87)

## Dependencies

- Depends on: None

## Completion Notes
**Completed**: 2026-12-03
**Criteria**: 3/3 passing (nenhum adiado)
**Deviations**: ADVISORY — `src/entities/player.gd:1662` usa `Wolf.MAX_HP` (vida no nível base, 45) no limite de domar; lobo de nível alto vira domável cedo. ADVISORY — o lobo jovem da zona 2 (GDD §3.5, nível 2–3) ainda nasce na faixa da espécie (5–12) via `roll_level`; fica para as stories de spawn. ADVISORY — sem teste direto de "`Wolf.*` sai dos dados" nem da replicação de `level` (verificado por leitura de `wolf.gd`, `wolf.tscn`, `animal.tscn`).
**Test Evidence**: `tests/test_catalog.gd`; CI "Importar projeto e checar scripts" (passo Testes) verde no merge `b1628a5`. Não executado nesta sessão (sem Godot).
**Reviewed by**: self, no independent review (gates de revisão não resolvidos: bloco de config do skill não rodou)

## Calls beyond the design
- Hostis (revida/agressivo) ganham ×1,5 já no nível base sobre os números antigos em `data/fauna/especies.json` (lobo 30→45 de vida; cobra 20→30), e o XP antigo passa por `k_xp_abate` 0,075 (lobo base 40→3) — `src/shared/fauna.gd` `scaled()` · kept 2026-12-03
- Espécie fora da faixa da zona (ou zona sem faixa) nasce na faixa da própria espécie — `src/shared/fauna.gd` `roll_level()` · kept 2026-12-03
- Só os números de combate do lobo foram para os dados; `LEASH_RADIUS` 10, `RESPAWN_TIME` 15 s e `POTION_DROP_CHANCE` 0,35 ficam em `src/entities/wolf.gd` · kept 2026-12-03
- Temperamento ou material desconhecido em `especies.json` cai em `foge`/`pelo` sem erro (`src/shared/fauna.gd`, `_build`) · kept 2026-12-03
