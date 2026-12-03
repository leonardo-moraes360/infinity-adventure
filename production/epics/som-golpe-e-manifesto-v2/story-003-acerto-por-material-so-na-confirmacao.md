# Story 003: Som de acerto só na confirmação, por material e escalado; aviso e antecipação no preparo

> **Epic**: Som do golpe e manifesto v2
> **Status**: Ready — ADR-0004 aceito pelo Leonardo em 2026-12-03; segue a ordem do slice (a story-000 vem antes e pode reabrir o ADR se o spike falhar)
> **Layer**: Presentation
> **Type**: Integration
> **Estimate**: M
> **Slice**: 1 — passo S1-09
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/som.md` §3.5, §4 (Peso do acerto; Antecipação)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8 itens 7 e 14 (família do Vagante)

**ADR Governing Implementation**: ADR-0004 (decisões 3, 4, 5)
**ADR Decision Summary**: som de acerto só com `hit_confirmed` (material e dano no `HitEvent`); aviso de ataque e `antecipa_*` tocam ao receber `action` e são cortados no cancelamento; o dono prevê só o swing.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] `ataque_acerto`/`acerto_*` só toca em golpe confirmado; ataque no vazio toca só o swing (som §8.7; teste de integração com `CombatFeed` falso).
- [ ] Material do `HitEvent` escolhe o id: `acerto_pelo` (lobo, urso, javali), `acerto_carne` (coelho, veado).
- [ ] Peso: `peso = clamp(dano / vida_max_alvo, 0, 1)`; `vol_contato = −6 + 6·peso` dB; `pitch −= 0,08·peso`; camada grave se `peso ≥ 0,25` ou Brecha/Trinca (som §4; exemplo do GDD: 30 em 120 → −4,5 dB, grave, −0,02).
- [ ] `abate_confirma` só para quem deu o golpe final.
- [ ] Aviso sonoro de ataque da fauna toca no início do preparo (ao receber `action`), não num tempo fixo; cortado se cancelado (som §3.5; bestiário §3.3).
- [ ] `antecipa_<familia>` no primeiro quadro da antecipação e swing no quadro de maior estiramento, ±1 quadro, para a família de arma do Vagante (som §8.14, recorte do slice); cortado no cancelamento; sem Graça, elos sem preparo não tocam `antecipa_*`.
- [ ] Prioridades da story-002 aplicadas: dano no jogador local e aviso mirando você = 0.

---

## Implementation Notes

- `Sfx` assina `CombatFeed.hit_confirmed`; entidade ausente → toca na `pos` do evento.
- Novos ids (`acerto_pelo`, `acerto_carne`, `antecipa_*` da família, aviso do lobo) com ≥ 4/3 arquivos conforme story-001.

## Out of Scope

- 11 famílias de arma, Graça × Carga, rendição, autômatos (resto do épico).

## Files

- `src/autoload/sfx.gd`, `assets/audio/sfx_manifest.json`, `assets/audio/sfx/` (novos), `src/entities/player.gd`, `src/entities/wolf.gd`, `src/entities/animal.gd` (lado cliente)
- `tests/test_sfx_hit_confirmed.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: `tests/test_sfx_hit_confirmed.gd` passando no runner + vídeo com áudio do Vagante × lobo (acerto, erro, mordida, abate) em `production/qa/evidence/slice1-som-combate.*`.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: `production/epics/som-golpe-e-manifesto-v2/story-002-prioridade-e-limite-de-vozes.md`, `production/epics/combate-fases-e-impacto/story-002-acerto-confirmado-combat-feed.md`, `production/epics/combate-fases-e-impacto/story-005-campo-action-predicao-e-telegrafia.md`, `production/epics/fauna-comportamento-e-aviso/story-001-preparo-publicado-lobo-e-animais.md`
- Unlocks: `production/epics/combate-fases-e-impacto/story-007-validacao-do-slice.md`
