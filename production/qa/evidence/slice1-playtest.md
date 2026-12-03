# Validação do slice 1 "o golpe que pesa" (story combate/007)

- **Data**: 2026-12-03 · Godot 4.7.2 · código: pilha de PRs #64 → #73
- **Estado**: parte automática feita; **parte humana pendente** (precisa de 3 pessoas jogando).

## Feito por máquina

| Critério | Resultado | Evidência |
|---|---|---|
| Antes × depois gravados lado a lado | pronto para os observadores | `slice1-antes-depois-lado-a-lado.gif` (antes = `main` antes do slice; depois = slice inteiro), `slice1-antes-vagante-lobo.gif`, `slice1-depois-vagante-lobo.gif` |
| Rolamento a tempo com 100 ms de ida (ADR Validação a; faixa prevista 86–97%) | sem trava: **97,2%**; com trava não cancelável de até 0,15 s: **63,5%**; ponderado como o relatório de balanceamento (35% dos avisos com trava): **85,4%** — no limite de baixo da faixa | `tools/net/dodge_latency.gd` (código real do servidor, 400 mordidas por caso, reação ~ Normal(0,24; 0,05) s) |
| Nenhum som de contato em golpe que errou (Validação b) | o contato só sai do `hit_confirmed`; `player.gd` não toca contato | `tests/test_hit_sound.gd`, `tests/test_combat_resolver.gd` |
| Banda de combate ≤ 2 KB/s sustentado (Validação c) | 1,53 KB/s médio, 2,20 KB/s pico | `slice1-net-smoke-combate.md` |
| Suíte inteira sem `await` de tempo nos testes de fases (Validação d) | 312/312; fases avançam por tick (`act`, `_server_tick`, `advance`) | `godot --headless --path . -s tests/run_tests.gd` |

Leitura do 85,4%: o que limita com 100 ms de ida é a mordida esperar só `w` = ida + 1 tick (7 ticks) depois do fim do preparo; quem está num trecho travado e reage devagar chega depois. Ajustar (se o playtest pedir) é knob do épico dono: `R_ESQUIVA`/teto de `w` (habilidades §3.1 r5d) ou o preparo do lobo (bestiário §4). Nenhum número foi mudado aqui.

## Falta (humano)

1. Mostrar `slice1-antes-depois-lado-a-lado.gif` a 3 pessoas: "qual tem mais peso?" (meta 3 de 3 no "depois").
2. 5 min de jogo contra lobos por pessoa, com 100 ms de ida (ex.: `tc qdisc` no servidor ou o relé de `prototypes/spike-adr0004-rede/relay.gd`): contar mordidas esquivadas (meta ≥ 50%).
3. Perguntar se em algum momento "não sei se acertei" (meta: ninguém).
4. Repetir o item 2 com a animação cartum desligada (comentar o `SpriteMotion` no `_build_visuals`) e comparar: a taxa de esquiva não pode cair.

Anotar participantes, latência, contagens e frases aqui.
