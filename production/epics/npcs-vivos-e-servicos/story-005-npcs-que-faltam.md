# Story 005: NPCs que faltam e o Mestre como aldeão

> **Epic**: NPCs vivos e serviços da vila
> **Status**: Ready
> **Layer**: Feature
> **Type**: Config/Data
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/gdd/npcs.md` §3.1 (tabela de arquétipos)
**Requirement**: `TR-npcs-???` (TR registry vazio) → npcs §8: §3.1 (NPCs da região)

**ADR Governing Implementation**: ADR-0006 (Aceito): perfil de NPC, rotina e falas em `data/npcs/*.json` via `Catalog`. ADR-0003 (Aceito): NPC replicado por área de interesse; servidor decide.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Perfis em dados para herbolária, pescador, carpinteiro, viúva do moleiro, coveiro, sentinela do Mirante, bruxa da Clareira (noite e madrugada) e os 2 lenhadores, com ficha de voz e falas.
- [ ] Passantes: soldado dispensado, refugiado e mascate, um de cada vez, trocando a cada 2 dias reais.
- [ ] O Mestre de Classes vira aldeão em dados (fala e serviço no servidor, não no cliente).
- [ ] Sprite provisório (sheet de aldeão existente com variação) até a arte chegar; pedido de arte registrado.

---

## Implementation Notes

- Posições no mapa (`assets/mapa/pedravale/entidades.json`) e recompilação.

## Out of Scope

- Retratos e sheets novos (animacao-cartum).

## Files

- `data/npcs/*.json`, `assets/mapa/pedravale/entidades.json`, `data/mapa/pedravale.res`, `src/entities/villager.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Config/Data
**Required evidence**: smoke check: NPCs aparecem no mapa e falam.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: stories 001–003
