# Story 004: Qualidade do item feito, nome do artesão e ferramenta com grau

> **Epic**: Ofícios — coleta viva e produção
> **Status**: Ready
> **Layer**: Feature
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (sem control manifest)
> **Last Updated**: 2026-12-05

## Context

**GDD**: `design/gdd/oficios-e-producao.md` §3.2 item 5, §3.5, §3.7, §4.6; `itens.md` §3.5, §4.3 (dono da fórmula)
**Requirement**: `TR-oficios-???` (TR registry vazio) → oficios §8: critério 10

**ADR Governing Implementation**: ADR-0002 (Aceito): `data.crafter` e `data.q` gravados na instância.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH (VERSION.md)
**Engine Notes**: nenhuma API nova.

---

## Acceptance Criteria

- [ ] Cada unidade feita rola qualidade pela fórmula de `itens.md` 4.3 com B_mat (4.6): potência média do núcleo na alquimia, b_esp 15 para pele de urso ou peça de Relíquia, −10 com insumo de desmonte Avariado; limite −10 a 15.
- [ ] Alquimia: no núcleo vale qualquer planta da mesma qualidade (Ardor vida; Fluidez estamina e mana; Fixidez Exposição); planta de outra qualidade é recusada pelo servidor.
- [ ] Todo item feito guarda `data.crafter` (id e nome no momento); o tooltip mostra "[Item], [grau] — feito por [nome]"; artesão renomeado não muda o item.
- [ ] Ferramenta feita Boa/Fina/Obra-prima reduz o tempo de coleta e pesca em 5/10/15%; emprestada ou comprada é Comum.
- [ ] A primeira Obra-prima de cada receita no servidor vira bark do treinador por 24 h, só na vila.

---

## Out of Scope

- Elixires de dois núcleos (ramo, > 50).

## Files

- `src/shared/recipes.gd`, `src/shared/items.gd`, `src/client/inventory_window.gd` (tooltip)
- `tests/test_oficios_qualidade.gd` (novo)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Logic
**Required evidence**: `tests/test_oficios_qualidade.gd` passando.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: story-003
