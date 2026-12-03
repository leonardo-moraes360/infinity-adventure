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
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None

## Completion Notes
**Completed**: 2026-12-03
**Criteria**: 3/3 passing
**Deviations**: None
**Test Evidence**: waived at qa.level minimal (existe `tests/test_catalog.gd`; CI verde em `e5c3382` e no merge `b1628a5`, passo "Testes" incluído)
**Reviewed by**: self, no independent review

## Calls beyond the design
- Só os números de combate do lobo foram para os dados; `LEASH_RADIUS` 10, `RESPAWN_TIME` 15 s e `POTION_DROP_CHANCE` 0,35 ficam em `src/entities/wolf.gd` · kept 2026-12-03
- Temperamento ou material desconhecido em `especies.json` cai em `foge`/`pelo` sem erro (`src/shared/fauna.gd`, `_build`) · kept 2026-12-03
