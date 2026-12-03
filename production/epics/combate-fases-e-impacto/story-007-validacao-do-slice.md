# Story 007: Validação do slice — antes × depois e playtest com latência

> **Epic**: Combate em fases e impacto
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Core
> **Type**: Integration
> **Estimate**: M
> **Slice**: 1 — passo S1-12 (fecha o slice)
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` §8 (experienciais); `design/gdd/bestiario-e-ecologia.md` §8 item 5
**Requirement**: `TR-combate-???` (TR registry vazio) → critérios experienciais de habilidades §8 e Validação do ADR-0004

**ADR Governing Implementation**: ADR-0004 (Validação a–d)
**ADR Decision Summary**: o slice deu certo se a esquiva por leitura funciona com 100 ms de ida, nenhum acerto falso soa, e o combate cabe na banda.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: playtest com latência simulada (100 ms de ida).

---

## Acceptance Criteria

- [ ] Gravação lado a lado antes (story-000) × depois do Vagante contra o lobo: 3 de 3 observadores dizem que o "depois" tem mais peso (habilidades §8 experiencial 1).
- [ ] Jogadores esquivam de pelo menos metade das mordidas de lobo depois de 5 min (experiencial 2); com 100 ms de ida simulada, Rolamento a tempo na faixa prevista 86–97% (ADR Validação a).
- [ ] Ninguém relata "não sei se acertei" (experiencial 3).
- [ ] Com a animação cartum ligada, a taxa de esquiva de mordida não cai em relação à versão sem cartum (experiencial 4).
- [ ] Nenhum `ataque_acerto`/`acerto_*` em golpe que errou durante a sessão (ADR Validação b; som §8.7).
- [ ] Suíte inteira passa no runner, sem `await` de tempo nos testes de fases (ADR Validação d).

---

## Implementation Notes

- Documento de playtest: `production/qa/evidence/slice1-playtest.md` (participantes, latência, contagem de esquivas, frases).
- Falhou em algum item → abrir story de ajuste de knob no épico dono (nunca mudar número sem o GDD).

## Out of Scope

- Teste de clima (experiencial 5) — fora do slice.

## Files

- `production/qa/evidence/slice1-depois-vagante-lobo.*`, `production/qa/evidence/slice1-playtest.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: playtest documentado + capturas antes/depois retidas em `production/qa/evidence/`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: todas as outras stories do slice (ver `production/epics/index.md` "Slice 1 — ordem de execução")
- Unlocks: None (fecha o slice 1)
