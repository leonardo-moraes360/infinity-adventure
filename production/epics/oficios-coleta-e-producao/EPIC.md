# Epic: Ofícios — coleta viva e produção

> **Layer**: Feature
> **GDD**: design/gdd/oficios-e-producao.md
> **Architecture Module**: `src/shared/crafts.gd`, `src/shared/gathering.gd`, `src/entities/player.gd` (coleta, pesca, estações), `src/shared/circuits.gd` (forja)
> **Status**: Ready
> **Stories**: 7 stories (ver tabela)

## Overview

- Hoje (§0): só coleta e pesca; limite de D10 não aplicado; nível não muda nada; uma fonte = um item; pesca é ficar parado; ferramenta sem grau e de graça; D13 inexistente; circuito não sai do corpo.
- **Bug conhecido (story obrigatória, primeira do épico):** `src/entities/player.gd:1136` consome a carga do ponto (`gathering.take`) antes de `server_give_item` (`:1141`); com inventário cheio o jogador perde carga, item e XP sem aviso (§0, 5º item). Corrigir checando espaço/peso antes de consumir, com teste de unidade.
- Alvo: cinco ofícios (D10) com coleta de variação leve e produção em estações da vila e na bancada; receitas, qualidade de artesão e nome (D13), circuitos na forja (D24), desmonte.

## Escopo

- §3.1 Ofícios e limite (D10, D20; ramo do 50 definitivo — V37); §3.2 Coleta e pesca (fisgada opcional, errar não perde o peixe — V36); §3.3 Estações e ação de produção; §3.4 Receitas do slice; §3.5 Alquimia; §3.6 Circuitos na forja; §3.7 Qualidade e nome; §3.8 Produção na economia; §4.1–4.8

## Fora de escopo

- Os prédios das estações (arte: `arquitetura-da-vila`); bancada de campanha (`acampamento`).

## Depende de

- `estado-persistente-v2`; `itens-raridade-e-feitios` (qualidade no item); `economia-e-loja` (taxas e venda). O bug não depende de nada: pode entrar já.

## Governing ADRs

| ADR | Decision Summary | Engine Risk |
|-----|------------------|-------------|
| ADR-0002: Persistência | criar/consumir item atômico | ALTO |

## ADRs que faltam (pré-requisito)

- ADR-P3 (receitas em dados).

## GDD Requirements

O TR registry está vazio (`docs/architecture/tr-registry.yaml`, `requirements: []`). Até `/architecture-review` registrar TR-IDs, os requisitos deste épico são os critérios de **§8 Acceptance Criteria** de `design/gdd/oficios-e-producao.md` dentro das seções listadas em Escopo. Números de balanceamento: ler sempre o GDD vigente (outra frente pode editá-lo); não copiar para as stories.

## Definition of Done

- Toda story implementada, revisada e fechada com `/story-done`
- Todo critério de §8 de `design/gdd/oficios-e-producao.md` que cai no Escopo verificado
- Stories de Logic e Integration com testes passando em `tests/unit/` / `tests/integration/`
- Stories Visual/Feel e UI com captura retida em `production/qa/evidence/` (Visual/Feel com sign-off do lead)
- Nenhuma regressão no servidor autoritativo: regra nova roda no servidor; cliente só apresenta

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Coleta e pesca vivas (inventário cheio, nível, achado, fisgada) | Integration | Ready | ADR-0002, ADR-0006 |
| 002 | Ofícios de produção, XP de produção e trava do 50 | Logic | Ready | ADR-0002 |
| 003 | Receitas em dados, estações e ação de produção | Integration | Ready | ADR-0006, ADR-0002 |
| 004 | Qualidade do item feito, nome do artesão e ferramenta com grau | Logic | Ready | ADR-0002 |
| 005 | Desmonte, refundir e produção na economia | Logic | Ready | ADR-0002, ADR-0006 |
| 006 | Circuitos na forja: desencaixar, estudar e montar | Integration | Ready | ADR-0002, ADR-0006 |
| 007 | Janela de ofício na estação e escolha do ramo | UI | Ready | N/A |
