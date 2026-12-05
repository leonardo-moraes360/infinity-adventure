# Story 001: Coleta e pesca vivas (inventário cheio, nível, achado, fisgada)

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §0 (bug), §3.2, §4.2–4.5
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critérios 4, 5, 6, 7, 8

**ADR Governing Implementation**: ADR-0002 (Aceito): criar/consumir item atômico. ADR-0006 (Aceito): fontes, secundários e achados em dados via `Catalog`.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] **Bug (primeiro):** com inventário cheio ou sem peso, G na fonte não gasta carga e mostra "Sem espaço."; checado no início e no fim da ação, antes de `gathering.take` (teste que falha no código antigo).
- [ ] Tempo por nível e ferramenta (4.2): coleta 1 dura 2,0 s e pesca 4,0 s; coleta 100 com foice Obra-prima, 1,19 s ± 0,05.
- [ ] Rendimento extra (4.3): em 10 000 coletas simuladas no nível 60, média de 1,30 ± 0,02 itens por carga.
- [ ] Secundários em dados: carvalho dá bolota, pinheiro da zona 4 dá resina (chances do bestiário §3.10).
- [ ] Achado (4.4) com texto e som próprios: pena (árvore/arbusto), sucata de trincheira (zona 4), peixe graúdo (água: 2 peixes, XP ×2).
- [ ] Fisgada opcional (4.5): t_f sorteado no servidor entre 1,5 e 3,5 s; G 0,5 s após t_f com RTT 0 conta, 0,7 s não conta, com RTT 200 ms conta; acerto dá XP +50% e 3× a chance de peixe graúdo.
- [ ] Errar ou não apertar a fisgada sempre entrega o peixe ao fim; G antes de t_f não conta nem cancela.

---

## Out of Scope

- Nós novos de planta no mapa (posição é de `cenario-e-mapa`); ferramenta feita com grau vem da story 004.

## Files

- `src/shared/gathering.gd`, `src/shared/crafts.gd`, `src/entities/player.gd`, `data/oficios/coleta.json` (novo)
- `tests/test_oficios_coleta.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_oficios_coleta.gd` passando + captura da boia afundando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma (o bug pode entrar já)
