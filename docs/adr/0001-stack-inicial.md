# ADR 0001 — Stack inicial

- **Status:** proposto
- **Data:** 2026-12-02

## Contexto

Infinity Adventure é um MORPG 2.5D de ambientação medieval. Precisamos de uma engine
com bom suporte a 3D estilizado com câmera fixa, rede multiplayer e builds para desktop,
e de um modelo de servidor que evite trapaça no cliente.

## Decisão

- **Engine:** Godot 4.7 (versão fixada em CI: 4.7.2).
- **Linguagem:** GDScript com tipagem estática (warnings de declaração sem tipo ativos).
- **2.5D:** mundo em 3D com câmera ortográfica isométrica (`Camera3D`, `projection = orthogonal`),
  permitindo sprites billboard ou modelos low-poly sem mudar a arquitetura.
- **Rede:** servidor **autoritativo** usando a API de alto nível do Godot sobre ENet.
  O mesmo projeto gera cliente e servidor dedicado (`--headless -- --server`).
- **Renderer:** Forward+ (desktop). Revisar se o export Web virar requisito
  (exige o renderer Compatibility).

## Consequências

- Código compartilhado entre cliente e servidor em `src/shared/`, sem duplicar regras.
- Servidor dedicado roda sem GPU, adequado para container/VPS.
- Persistência (contas, inventário) ainda não decidida; será um ADR próprio.
- Escalar além de algumas dezenas de jogadores por instância exigirá sharding/zonas;
  fora do escopo deste ADR.
