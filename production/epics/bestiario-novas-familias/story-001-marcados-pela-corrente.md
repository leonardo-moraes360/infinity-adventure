# Story 001: Marcados pela Corrente: atração pela Carga e tom triste

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.4, §3.5 (Lobo Marcado), §4 (Marcado, atração, cicatriz), §5
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critérios 8 e 15

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Variante `marcado` em dados (vida ×1,5, dano ×1,2, XP ×2; drops do lobo mais cristal +40% e veia de Corrente 20%); tinta e brilho cianos no MVP; nome mostra "Marcado".
- [ ] Atração pela Carga, só contra jogador sem Graça: `aggro_base + Carga/25` tiles (até +4); com Graça, só `aggro_base`. Grupo misto usa a maior Carga em alcance.
- [ ] Tom triste: para 0,6 s entre dois golpes (a janela de ataque); abaixo de 25% de vida fica prostrado até ser atingido ou por 10 s e volta a lutar; morte com som baixo e veias apagando em 3 s.
- [ ] Não se doma (a doma falha sem gastar isca) e prostrado não conta como rendido.
- [ ] Nasce Marcado com a chance da zona (zona 4: 12%; Campo de Cinzas: 35%; zonas 2 e 3: 0, salvo alvo de passo) e só em tile com cicatriz ≥ 0,55.
- [ ] Na cinza, a percepção do Marcado sobe ×1,2.

---

## Files

- `data/fauna/especies.json`, `src/entities/wolf.gd`, `src/shared/fauna.gd`, `src/world/spawn_director.gd`, `src/shared/pets.gd`
- `tests/test_bestiario_marcados.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_marcados.gd` passando + captura do Lobo Marcado.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
