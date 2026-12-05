# Story 002: Autômatos: regra de alvo por Graça e Sentinela de trincheira

> **Epic**: Bestiário — Marcados, restos da guerra, ecos, povos e flora
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/bestiario-e-ecologia.md` §3.6 (V6), §4 (percepção e ordem de cálculo), §5
**Requirement**: `TR-bestiario-???` (TR registry vazio) → bestiário §8: critério 11

**ADR Governing Implementation**: ADR-0006 (Aceito): espécies, variantes e traços em `data/fauna/*.json` via `Catalog`; ADR-0003 (Aceito): nascimento por chunk.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Percepção: com Graça a `aggro_base` (+3 com núcleo quente, Graça usada há ≤ 5 s); sem Graça a `aggro_base × 0,7`, sem termo de Carga.
- [ ] Prioridade: com Graça mais próximo; senão sem Graça que o feriu há ≤ 4 s; senão sem Graça mais próximo. Troca só no fim de um ciclo de ataque.
- [ ] Aviso de mira: as runas acendem voltadas para o alvo com Graça antes do ataque (0,8 s pela ordem de cálculo).
- [ ] Teto: no máximo 2 autômatos de controle por alvo; o 3º vai para o próximo ou patrulha.
- [ ] Sentinela de trincheira: fixa, acorda num raio de 7, arpão em linha com aviso de 1 s, dano maior pelas costas; drops engrenagem e circuito 5%. Marca `automato` (o pet tem medo).
- [ ] Teste do critério 11: com Graça a 6 e sem Graça a 3, mira o com Graça; sem Graça sozinho com Carga 100 a 6 não acorda, a 4 acorda; 3 sentinelas, no máximo 2 no mesmo alvo.

---

## Files

- `src/entities/automaton.gd` (novo), `scenes/entities/automaton.tscn` (novo), `data/fauna/automatos.json` (novo), `src/world/spawn_director.gd`
- `tests/test_bestiario_automatos.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_bestiario_automatos.gd` passando + captura da sentinela mirando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma
