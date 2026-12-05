# Story 006: Humor, reações, saudação, nascimento e clima

> **Epic**: Pets com humor
> **Status**: Ready
> **Layer**: Feature
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/pets.md` §3.2, §3.6, §3.10, §3.11
**Requirement**: `TR-pets-???` (TR registry vazio) → pets §8: critérios 9, 11, 15 e 17

**ADR Governing Implementation**: ADR-0002 (Aceito): `mood` e `react_seq` replicados; o cliente só desenha.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] O servidor replica `mood` (caido, luto, medo, triste, faminto, com_fome, alegre, contente, nessa prioridade) e `react_seq`; o cliente desenha com o `SpriteMotion` de cada espécie dentro dos limites de `personagens-e-animacao.md` §3.1.
- [ ] Medo: autômato acordado a ≤ 6 m põe o pet do lado oposto do dono, encolhido, e ele não ataca sozinho. Triste: Marcado a ≤ 8 m (luta normal).
- [ ] Saudação ao entrar, voltar de longe, levantar da morte ou dar comida, no máximo 1 por 60 s (entrar e sair 3 vezes em 60 s dá 1).
- [ ] Nascimento só na leitura: com Graça vira a cabeça para a luz; sem Graça, com Carga ≥ 50, fica 0,5 m mais longe e eriça no circuito; dono Queimado e parado, deita encostado.
- [ ] Clima: neblina percebe a ×0,75; sacode na garoa e na chuva, o veado olha em volta no vento, espirro na cinza a cada 30 s; o pet não se abriga.
- [ ] Ids de som `pet_<espécie>_mordida|rosnado|ganido|saudacao` pedidos ao manifesto de som.

---

## Files

- `src/entities/pet.gd`, `src/client/motion_profile.gd`, `data/pets/*.json`
- `tests/test_pets_humor.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: `tests/test_pets_humor.gd` (regras do humor) + captura retida de 30 s dos gestos e sign-off do lead.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-001, story-002
