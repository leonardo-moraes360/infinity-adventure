# Story 003: Receitas em dados, estações e ação de produção

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.3, §3.4, §3.8 (taxa), §5
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critério 9

**ADR Governing Implementation**: ADR-0006 (Aceito): receitas em `data/oficios/receitas.json` via `Catalog`. ADR-0002 (Aceito): material sai e item entra numa transação só.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Receitas do slice (3.4) em dados: ofício, L_rec, estações, insumos, t_craft, X_base; barra de ferro e tábua entram no catálogo de itens (V = soma dos insumos).
- [ ] Estações da vila (Forja do Bruno, Oficina de circuitos, Estufa, Serraria) e bancada de campanha com posição em dados; receita "de campo" só na bancada.
- [ ] Fazer = canalização de t_craft no servidor; andar ou levar dano cancela a unidade e não consome material; o material só sai ao concluir.
- [ ] Lote "fazer N" repete a canalização; cada unidade rola a própria qualidade (story 004); desconectar cancela só a unidade atual.
- [ ] Estação da vila cobra 3 de ouro por produção (desmontar também); sem ouro, recusa antes de começar.
- [ ] Inventário cheio no fim: o item cai no chão reservado ao artesão (D3).
- [ ] Estações compartilhadas, sem fila: dois jogadores usam a mesma ao mesmo tempo.

---

## Out of Scope

- Prédios das estações (`arquitetura-da-vila`); bancada de campanha montável (`acampamento`).

## Files

- `data/oficios/receitas.json`, `data/oficios/estacoes.json` (novos), `src/shared/recipes.gd` (novo), `src/entities/player.gd`, `data/itens/*.json`
- `tests/test_oficios_receitas.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_oficios_receitas.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002
