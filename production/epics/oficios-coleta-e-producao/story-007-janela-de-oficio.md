# Story 007: Janela de ofício na estação e escolha do ramo

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.1, §3.3; `ux/interface-e-componentes.md` (janela de papel, V13)
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §3.3 (janela)

**ADR Governing Implementation**: N/A — apresentação no cliente; regras ficam no servidor (stories 002–006).
**ADR Version**: N/A

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] G na estação abre a janela de papel com as receitas que o nível permite; as acima do nível aparecem em cinza com o nível exigido.
- [ ] Cada receita mostra insumos (tem/precisa), t_craft, taxa da estação e XP; botões Fazer 1 e Fazer N.
- [ ] Barra de canalização durante a produção; cancelar ao andar mostra o motivo.
- [ ] Planta de qualidade errada não aparece como opção do núcleo.
- [ ] Com o treinador no nível 50: escolha do ramo com aviso de que é definitiva; o HUD mostra a trava enquanto não escolher.
- [ ] Fecha ao se afastar da estação ou com Esc.

---

## Out of Scope

- Arte das estações.

## Files

- `src/client/craft_window.gd` (novo), `src/client/client_main.gd`, `src/entities/player.gd` (RPC de vista)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: UI
**Required evidence**: captura retida em `production/qa/evidence/` de cada tela tocada.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-002, story-003
