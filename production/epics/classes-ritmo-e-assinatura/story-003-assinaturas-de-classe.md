# Story 003: Mecânicas-assinatura das cinco classes

> **Epic**: Classes: ritmo e assinatura
> **Status**: Ready
> **Layer**: Core
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-03

## Context

**GDD**: `design/gdd/classes.md` §3.3, §4 F4–F7
**Requirement**: `TR-classes-???` (TR registry vazio) → critérios de classes §8
**ADR Governing Implementation**: ADR: N/A — regra de classe sobre o servidor existente; usa as fases do ADR-0004 (Aceito)
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Guerreiro — Ímpeto: +1 por acerto de básico ou skill corpo a corpo (máx. 3), +6% de dano cada, zera 2,5 s depois do último acerto; Golpe esmagador consome (+0,25 s de atordoar por Ímpeto); 3 Ímpetos = 118%.
- [ ] Arqueiro — Pé firme: 0,5 s sem andar arma; o próximo disparo sai com +30% de dano e +40% de velocidade e consome; andar antes cancela; Rolamento e Recuo não cancelam.
- [ ] Mago — Afinidade: Bola de fogo deixa Em brasa, Raio gélido deixa Lento; fogo em alvo Lento ou gelo em alvo Em brasa = Trinca (×1,4, `FLAG_TRINCA`) e remove os dois.
- [ ] Curador — Graça guardada: o básico guarda 1 carga (máx. 5) em vez de curar; Cura e Bênção consomem, +15% por carga.
- [ ] Invocador — Presa: o básico marca o alvo por 4 s (um por vez); o Espírito lobo prioriza e causa +35% nele; Correntes sombrias em alvo com Presa duram +50%.
- [ ] Assinatura aparece no estado (para o HUD) com uma linha de aviso ao evoluir.

---

## Out of Scope

- Desenho do marcador no HUD (UX). Runa hesitante e Flanco contra autômatos (§3.2b) esperam o épico bestiario-novas-familias.

## Files

- `src/entities/player.gd`, `src/shared/status_effects.gd`, `src/entities/spirit.gd`; `tests/test_class_signatures.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: teste de unidade passando no runner.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001, story-002
