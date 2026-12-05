# Story 002: Tocador de música: zona, período, silêncios e combate

> **Epic**: Música e ambiência
> **Status**: Ready
> **Layer**: Presentation
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/som.md` §3.2, §4 (silêncio, histerese)
**Requirement**: `TR-som-???` (TR registry vazio) → som §8: itens 4, 5 e 12

**ADR Governing Implementation**: N/A para áudio; ADR-0005 (Aceito): relógio do mundo e clima determinístico (zona, período, próxima janela).
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: `AudioStreamPlayer` no barramento `Musica`; nada no servidor (critério 10).

---

## Acceptance Criteria

- [ ] Diretor puro (`MusicDirector`) decide a faixa de `(zona, período, modo)`: exploração toca 1 volta e silencia `U(60, 150)` s; troca de zona ou período reinicia com crossfade.
- [ ] Histerese de zona: só troca depois de 1,5 s dentro ou 2 m além da fronteira (zigue-zague de 10 s troca no máximo uma vez).
- [ ] Combate: entra com aggro ≥ 1,5 s ou dano de inimigo, sai 6 s depois; entrada 1 s, saída 3 s; contínuo, sem silêncio.
- [ ] Noite (22:00) toca a variante `_noite` quando existe; chefe tem prioridade sobre combate; stingers `vitoria`, `derrota`, `evolucao` duckam −8 dB.
- [ ] Autoload `Musica` só no cliente com visual; sem faixa no manifesto, fica mudo sem erro.

---

## Files

- `src/shared/music_director.gd` (novo), `src/autoload/musica.gd` (novo), `project.godot` (autoload), `src/client/client_main.gd`
- `tests/test_musica_diretor.gd` (novo)

## Out of Scope

- As faixas em si (story 001).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_musica_diretor.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: nenhuma (testável sem faixas)
