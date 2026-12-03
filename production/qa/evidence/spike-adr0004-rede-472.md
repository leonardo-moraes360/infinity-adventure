# Spike ADR-0004 — rede no Godot 4.7.2 (story combate/000)

- **Data**: 2026-12-03
- **Motor**: Godot 4.7.2-stable (official) — `godot --version` na máquina do dono: `4.7.2.stable.official.ed1daf0bf`
- **Código**: `prototypes/spike-adr0004-rede/` (descartável; nada em `src/` mudou)
- **Como rodar**: `godot --headless --path . -s prototypes/spike-adr0004-rede/spike.gd`
- **Montagem**: um servidor e dois clientes ENet no mesmo processo, cada um com seu `SceneMultiplayer` (`SceneTree.set_multiplayer`). Servidor criado como em `src/autoload/network.gd`: `create_server(port, NetConfig.MAX_CLIENTS)`, canais no padrão. O cliente B passa por um relé UDP em GDScript com 60 ms de atraso em cada sentido (latência simulada sem root).

## Resultado

| # | Verificação | Resultado | Passa? |
|---|---|---|---|
| 1 | RPC servidor → cliente para nó que o cliente não tem | Cada RPC gera 3 linhas de erro no cliente (`Node not found: "Ghost"`, `Failed to get path from RPC`, `Invalid packet received. Requested node was not found.`). Conexão continua de pé; o RPC seguinte (canal 0 e canal 1) chega. Repetido 50 vezes: conexão de pé, RPC seguinte chega. | Sim |
| 2 | `@rpc("authority", "call_remote", "reliable", 1)` com o peer de `network.gd` | ENet negocia 255 canais com `channel_count` padrão; 5/5 RPC no canal 1 chegam, sem erro de canal. Fallback do ADR **não** é necessário. | Sim |
| 3 | `get_peer(id).get_statistic(PEER_ROUND_TRIP_TIME)` no servidor | Cliente direto: 7 ms (variância 3). Cliente com relé 60+60 ms: 143–144 ms (variância 7). Coerente: 120 ms do relé + quantização de quadro dos três lados no mesmo processo. | Sim |
| 4 | Ordem entre mudança `ON_CHANGE` do `MultiplayerSynchronizer` e RPC no mesmo tick | 40 de 40 casos: **RPC chegou antes** da mudança sincronizada (canais 0 e 1), nos dois clientes. Nenhuma mudança coalescida (intervalo 0). Não há garantia documentada: é o comportamento observado, e o sincronizador sai depois dos RPC do quadro. | Registrado (o ADR não depende) |

Saída bruta (trecho):

```
(2) canais ENet negociados com A: 255 (SceneMultiplayer reserva os de sistema)
(2) rpc canal 1 recebidos pelo A: 5/5
(1) após RPC a nó ausente: A conectado=true, rpc seguinte canal0=1 canal1=1
(1b) após 50 RPC a nó ausente: A conectado=true, rpc seguinte chegou=true
(3) RTT peer … (A direto): 7 ms; variância 3
(3) RTT peer … (B com relé 60 ms ida): 143 ms; variância 7
(4) A: sync antes do rpc=0, rpc antes do sync=40, sync ausente (coalescido)=0
(4) B: sync antes do rpc=0, rpc antes do sync=40, sync ausente (coalescido)=0
```

## O que isso muda no ADR-0004

- Nada no desenho. As quatro premissas valem em 4.7.2.
- **(1)** não derruba a conexão, mas cada RPC a nó ausente vira 3 linhas de `ERROR` no log do cliente. O `CombatFeed` deve continuar mandando só a quem vê atacante ou alvo (como o ADR já diz), senão o log do cliente enche e o `tools/net_smoke.sh` (que falha em `ERROR:`) quebra.
- **(4)** como o RPC chega antes do sincronizador, o cliente pode receber o acerto confirmado antes de ver o `action` mudar. O cliente deve tratar o `HitEvent` sozinho (sem esperar o `action`), o que o ADR já prevê.

## Captura "antes"

`slice1-antes-vagante-lobo.gif` (10 s, 15 fps, 640×360; tirado de 360 quadros PNG de `--write-movie` a 1280×720, 30 fps) e `slice1-antes-vagante-lobo.png` (quadro cheio): Vagante novo contra o lobo mais perto, código de `main` antes do slice. Gerado por `prototypes/captura-slice1/captura.gd` com banco descartável (`--data-dir`).
