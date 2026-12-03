# ADR 0006 — Formato dos dados de conteúdo (ADR-P3)

- **Status:** aceito (Leonardo, 2026-12-03, "Aprovado segue"; aceito como está)
- **Data:** 2026-12-03
- **Decisores:** Leonardo (dono); technical-director (redação)
- **Relacionado:** ADR 0001 (stack), ADR 0002 (persistência), ADR 0003 (mapa), ADR 0005 (clima em
  `data/clima.json`); GDDs `bestiario-e-ecologia` §3.1, `npcs` §3.1–3.4, `missoes` §3.2,
  `oficios-e-producao` §3.4, `itens` §3.3, `habilidades-e-efeitos` §3.7
- **Bloqueia:** histórias de dados dos épicos fauna (espécies e traços), npcs, missões, ofícios,
  itens, bestiário novo e arco

## Contexto

Hoje o conteúdo mora em constantes GDScript (`Fauna.SPECIES`, `Skills.DEFS`, `Items`,
`Quests.DEFS`, `GameClasses.DEFS`). Os GDDs pedem conteúdo "em dados, fora do código" (espécie
= dados + traços, missões em `assets/data/missoes/`, receitas, perfis de NPC, feitios). Os dados
novos desta rodada já nasceram em JSON (`data/clima.json`, `data/cenario/biomas.json`,
`assets/mapa/*/entidades.json`). Falta uma regra única antes de vários épicos criarem formatos
diferentes.

## Decisão

1. **JSON em `data/<domínio>/`**, um arquivo por domínio ou por item grande:
   `data/fauna/especies.json`, `data/fauna/tracos.json`, `data/npcs/*.json`,
   `data/missoes/*.json` (uma cadeia por arquivo), `data/oficios/receitas.json`,
   `data/itens/feitios.json`, `data/skills/catalogo.json`. Texto UTF-8, chaves em português
   como nos GDDs, um campo `"fonte"` com a seção do GDD de onde vêm os números.
2. **Carregador único** `Catalog` (`src/shared/catalog.gd`, estático, preguiçoso): lê o arquivo
   na primeira consulta, valida contra um **esquema mínimo em código** (campos obrigatórios,
   tipos, ids que apontam para outros catálogos) e guarda em memória. Servidor e cliente leem
   os mesmos arquivos (vão no pacote). Erro de esquema = `push_error` + o item fica de fora, e
   o teste `test_catalog.gd` falha (o CI pega antes do jogo).
3. **Ids estáveis em `snake_case`**, nunca renumerados; referências cruzadas por id
   (missão → espécie, receita → item). O que vai para o banco é sempre o id.
4. **Migração gradual**: cada épico move o seu domínio quando for mexer nele (fauna primeiro);
   as constantes GDScript viram fachada que lê do `Catalog` com a mesma API, para não quebrar
   quem chama. Nada de mover tudo de uma vez.
5. **Por que não `.tres`**: diff legível, edição sem o editor, e ferramentas Python
   (`tools/balance/simular.py`, geradores) leem JSON direto. `Resource` fica para o que o
   editor monta (cenas, materiais).

## Compatibilidade com o motor

| Campo | Valor |
|---|---|
| **Motor** | Godot 4.7 (CI 4.7.2) |
| **Risco** | BAIXO: `FileAccess.get_file_as_string` + `JSON.parse_string` (desde 4.0). Atenção: JSON traz número como `float`; o `Catalog` converte inteiros no carregamento (já visto em `data/clima.json`). |

## Dependências de ADR

ADR 0002 (só o id vai para o banco), ADR 0005 (o clima já segue este formato).

## Requisitos de GDD atendidos

| GDD | Seção | Requisito |
|---|---|---|
| bestiario-e-ecologia | §3.1 | espécie = dados + traços, sem código por bicho |
| missoes | §3.2 | estrutura de missão em dados, fora do código |
| npcs | §3.1–3.4 | perfis, rotinas e falas em dados |
| oficios-e-producao | §3.4 | receitas em dados |
| itens | §3.3 | catálogo de feitios em dados |

## Consequências

- **Positivas:** um formato e um carregador; balanceamento edita JSON sem tocar código; testes
  validam o conteúdo inteiro.
- **Negativas:** erro de digitação no JSON só aparece em teste/execução (mitigado pelo esquema e
  pelo `test_catalog.gd` no CI); conversão float→int a cuidar.

## Escolhas para o dono

1. **Aceitar como está** (recomendado).
2. Preferir `.tres` (Resources do Godot) em vez de JSON.
