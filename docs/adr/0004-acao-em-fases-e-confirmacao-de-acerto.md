# ADR 0004 — Ação em fases e confirmação de acerto

- **Status:** aceito (Leonardo, 2026-12-03, "Aceitar como está": golpe inimigo espera até
  min(150 ms, latência de ida), Rolamento e teleporte por ticks, este ADR antes do ADR-P5). Se o
  spike da etapa 0 (story-000) falhar em algum ponto, o ADR volta a proposto naquele ponto.
- **Data:** 2026-12-03
- **Última verificação:** 2026-12-03 (contra o código em `src/` e os GDDs vigentes)
- **Decisores:** Leonardo (dono); technical-director (redação)
- **Relacionado:** ADR 0001 (stack, servidor autoritativo ENet), ADR 0003 (área de interesse),
  `design/gdd/habilidades-e-efeitos.md` §3.1–3.4, §4 F1–F3, §5;
  `design/gdd/bestiario-e-ecologia.md` §3.3, §4; `design/gdd/personagens-e-animacao.md`
  §3.2–3.4; `design/gdd/som.md` §3.4, §3.5, §3.8
- **Bloqueia:** épicos `combate-fases-e-impacto`, `fauna-comportamento-e-aviso` (§3.3),
  `animacao-cartum` (golpe e reação), `som-golpe-e-manifesto-v2` (acerto confirmado)

## Resumo

Hoje toda ação do jogador e do lobo resolve dano no mesmo tick do comando, o dash é um
teleporte e o cliente adivinha o acerto por diferença de vida e por temporizador. Este ADR
põe toda ação numa máquina de fases **em ticks do servidor** (preparo, ativo, recuperação),
publica a ação corrente num **campo replicado** da entidade, entrega cada acerto como um
**evento confirmado por RPC** só a quem tem atacante ou alvo na área de interesse, e deixa
hit-stop, número e som de acerto como apresentação do cliente disparada por esse evento.

## Compatibilidade com o motor

| Campo | Valor |
|---|---|
| **Motor** | Godot 4.7 (CI fixa 4.7.2) |
| **Domínio** | Rede / Core (simulação de combate) |
| **Camada** | Core |
| **Risco de conhecimento** | ALTO (4.5–4.7 depois do corte do modelo; versão instalada "NOT DETERMINED", `VERSION.md`) |
| **Referências consultadas** | `docs/engine-reference/godot/VERSION.md`, `breaking-changes.md`, `modules/networking.md`, `modules/physics.md` |
| **APIs pós-corte usadas** | Nenhuma. Só APIs que existem desde 4.0 e que `networking.md` registra sem quebra em 4.5–4.7: `@rpc` (com canal de transferência), `rpc_id`, `MultiplayerSynchronizer` (`ON_CHANGE`/`ALWAYS`, `set_visibility_for`), `Engine.get_physics_frames()`, `ENetMultiplayerPeer.get_peer()` → `ENetPacketPeer.get_statistic(PEER_ROUND_TRIP_TIME)` |
| **Verificação exigida** | Spike 4.7.2 headless (etapa 0 do plano): (1) RPC para nó que o peer não tem (fora do interesse) gera só erro de log, sem derrubar a conexão; (2) `@rpc(..., "reliable", 1)` usa canal separado no `ENetMultiplayerPeer` criado com os parâmetros de `src/autoload/network.gd`; (3) `get_statistic(PEER_ROUND_TRIP_TIME)` devolve RTT em ms no servidor; (4) ordem entre uma mudança `ON_CHANGE` do sincronizador e um RPC enviados no mesmo tick (esperado: **sem** garantia; o desenho abaixo não depende dela) |

## Dependências de ADR

| Campo | Valor |
|---|---|
| **Depende de** | ADR 0001 (proposto; servidor autoritativo), ADR 0003 (aceito; `Interest`) |
| **Habilita** | ADR-P5 (decomposição de `player.gd`): os componentes novos daqui são o primeiro corte |
| **Bloqueia** | ver cabeçalho |
| **Ordem** | Pode ser aceito antes do ADR-P5; o plano de migração já tira combate de `player.gd` em componentes, sem exigir a decomposição inteira |

## Contexto

### O que o código faz hoje

| Onde | Hoje | Problema para o GDD |
|---|---|---|
| `player.gd:395-411`, `:485-533` | `server_attack`/`server_cast` pagam, aplicam dano e marcam a recarga no mesmo tick do RPC | sem preparo nem recuperação; nada para cancelar, ler ou bufferizar (habilidades §3.1) |
| `player.gd:754-758` (`_dash`) | laço de `WorldLayout.slide` dentro de um tick | Rolamento/Investida/Recuo teleportam (§3.1 regra 4) |
| `player.gd:310`, `:514` | `_invuln_left` em segundos; mas `Wolf.server_take_damage` do jogador ignora o atacante e não há teste de i-frame com latência | esquiva depende de sorte com 100 ms de ida (§3.1 regra 5d) |
| `player.gd:46-47`, `:1695-1758` | `attack_seq`/`attack_target` replicados; o cliente toca o swing e `ataque_acerto` num `create_timer` | o som de acerto toca mesmo quando erra (som §3.5) |
| `wolf.gd:136-142` | morde no tick em que o recarga zera, sem preparo | sem `windup_until` (bestiário §3.3) |
| `wolf.gd:276-281`, `player.gd:1689-1691` | número e piscar vêm da queda de `hp` no sincronizador | não sabe tipo, peso, material, Brecha; vários acertos no mesmo quadro viram um número |
| `shot_system.gd` | projéteis e áreas chamam `Player.server_apply_hit` | ponto único de acerto já existe: bom gancho |
| `skill_fx.gd:12` | disco dura 0,5 s fixo | marcador some antes da área cair (§3.4) |
| `scenes/entities/*.tscn` | `position` em `ALWAYS` (não confiável, todo quadro); o resto em `ON_CHANGE` (confiável); `public_visibility = false` | o cliente não interpola; RPC para nó fora do interesse não existe no cliente |

Física a 60 Hz (padrão; `project.godot` não define `physics_ticks_per_second`). Toda a
simulação roda em `_physics_process` no servidor headless.

### Requisitos (dos GDDs)

- Três fases por ação, com `windup`/`active`/`recover`/`cancel`/`move` por skill e por arma;
  buffer de 0,2 s (último comando); Rolamento cancela preparo (`cancel` ≠ `none`) e
  recuperação; cancelar no preparo não paga nem inicia recarga (habilidades §3.1).
- Básico corpo a corpo: 1º e 2º elos com `windup` 0 (dano no tick do comando); fecho com
  preparo 0,12 s (§3.2).
- Acerto **confirmado pelo servidor** com alvo, peso e posição (`hit_seq`); hit-stop
  40–140 ms (F2) só visual; empurrão deslizado pelo servidor em 0,12 s com colisão (F3);
  um hit-stop por ação (o maior); RTT > 150 ms → hit-stop pela metade (§3.3, §5).
- Compensação da esquiva: `R_ESQUIVA` = 150 ms; o carimbo do cliente tem de ser anterior
  ao fim do preparo; dano já aplicado não volta (§3.1 regra 5d).
- Rolamento encerra o hit-stop local do atacante na hora (§3.1 regra 6).
- Inimigos: preparo publicado como `windup_until`; dano só se o alvo ainda estiver a
  `attack_range × 1,15` no fim; lobo 0,45 s, enxames 0,40 s, aviso de autômato 0,8 s
  (bestiário §3.3, §4).
- Animação segura o quadro de preparo até `windup_until`; antecipação do 1º/2º elo ≤ 40 ms
  (personagens §3.4). Som de aviso no início do preparo; `antecipa_*` no 1º quadro e
  cortado no cancelamento; `ataque_acerto` só na confirmação, por material (som §3.5).

### Restrições

- Servidor autoritativo e headless (ADR 0001); regra em `src/shared/` ou `src/server/`,
  cliente só apresenta.
- Visibilidade por peer do ADR 0003: nenhum RPC broadcast para nó que o peer pode não ter.
- Uma pessoa no projeto; mudança precisa sair em etapas que funcionam sozinhas.
- Testes no runner próprio `tests/run_tests.gd` (`tests/test_*.gd`, `extends TestCase`),
  sem rede nem arquivo; lógica nova precisa ser pura o bastante para isso.

## Opções consideradas

### A. Tempo das fases no servidor

| Opção | Prós | Contras |
|---|---|---|
| **Ticks inteiros de física (60 Hz), `Engine.get_physics_frames()`** | Determinístico; teste avança N ticks sem relógio; histórico de i-frame indexado por tick; comparações exatas | 0,12 s vira 7 ticks (117 ms): arredondamento de até 8 ms nos tempos do GDD |
| Segundos (`float`, como `_invuln_left` hoje) | Sem conversão; casa com os números do GDD | Acumula erro de ponto flutuante; com física atrasada (`max_physics_steps_per_frame`) o "agora" do servidor não é um tick; rebobinar fica aproximado |
| Relógio de parede (`Time.get_ticks_msec`) | Independe da taxa de física | Não determinístico; quebra testes; diverge da simulação quando a física atrasa |

### B. Como o preparo (e a ação corrente) chega aos clientes

| Opção | Prós | Contras |
|---|---|---|
| **Campo replicado `action` (`ON_CHANGE`) em cada entidade** | Estado, não evento: quem entra no interesse no meio do preparo vê a pose certa (o `MultiplayerSpawner` manda o valor no spawn, ADR 0003); muda 1–2 vezes por ação; segue a visibilidade sem código | O sincronizador não garante ordem em relação a RPCs; muda de valor só uma vez por tick de rede |
| RPC de evento "começou preparo" | Latência igual; controle do conteúdo | Quem entra no interesse depois perde o aviso; precisa de reenvio no spawn; RPC para nó fora do interesse |
| Inferir do `facing`/`moving` como hoje | Sem mudança | Não carrega tempo; impossível segurar o quadro até `windup_until` |

### C. Como o acerto confirmado chega aos clientes

| Opção | Prós | Contras |
|---|---|---|
| **RPC de evento, em lote por tick e por peer, num nó fixo `CombatFeed` (existe em servidor e cliente)** | Evento é evento: três acertos no mesmo tick são três números; carrega tipo, material, peso, empurrão; nó fixo não depende de o peer ter atacante/alvo; destinatários vêm do `Interest` | Código de destinatários e de empacotamento é nosso; precisa resolver o id da entidade no cliente (pode não existir: ignora) |
| Contador `hit_seq` + último acerto replicado no alvo (`ON_CHANGE`) | Sem RPC; segue a visibilidade | `ON_CHANGE` envia o valor do fim do quadro: acertos múltiplos no mesmo tick (Giro, projétil perfurante, área) se perdem; o atacante precisa ver o alvo para receber |
| RPC no próprio alvo (`rpc` broadcast) | Simples | Viola ADR 0003 (broadcast para nó que o peer pode não ter) |

### D. Hit-stop

| Opção | Prós | Contras |
|---|---|---|
| **Só apresentação no cliente (sprite/molas congelam; simulação segue)** | É o que o GDD decide (§3.3 item 1, §5); não mexe em tempos de regra nem na janela de esquiva; por cliente, sem afetar quem não viu | O lobo pode iniciar preparo durante o hit-stop de quem atacou (aceito no GDD §5: Rolamento encerra o hit-stop) |
| Pausa de simulação das duas entidades no servidor | Coerência total entre quadro e regra | Contradiz o GDD; atrasa o mundo para todos; janelas de esquiva variam com acertos de terceiros |
| `Engine.time_scale` no cliente | Uma linha | Congela o mundo inteiro e a música/partículas; com vários jogadores, absurdo |

### E. Compensação de latência da esquiva

| Opção | Prós | Contras |
|---|---|---|
| **Acerto de inimigo em jogador fica pendente por `w` = min(R_ESQUIVA, ida estimada do alvo + 1 tick); Rolamento carimbado com o tick visto pelo cliente valida contra o histórico de i-frame no tick do fim do preparo** | Cumpre §3.1 regra 5d sem desfazer dano ("dano já aplicado não volta": o dano só é aplicado depois da janela); jogador em LAN não espera 150 ms | O dano de inimigo chega `w` depois do fim do preparo (≤ 150 ms; na prática ~ a ida do próprio jogador, que ele já sente hoje); fila de pendências e histórico por jogador |
| Aplicar o dano no fim do preparo e devolver a vida se uma esquiva válida chegar depois | Dano imediato | Contradiz "dano já aplicado não volta"; morte, abate, XP e drop já disparados ficam impossíveis de reverter |
| Janela fixa de 150 ms para todo mundo | Simples, igual para todos | Atraso desnecessário para quem tem 20 ms; o mundo parece "mole" em LAN |
| Sem compensação | Nada a fazer | Rolamento a tempo em só 31–45% com 100 ms de ida (balanceamento 2026-12-03); o GDD exige |

### F. Deslocamentos (Rolamento, Investida, Recuo, Teleporte, empurrão)

| Opção | Prós | Contras |
|---|---|---|
| **Componente de movimento por ticks no servidor (`dir`, passo por tick, ticks restantes), com `WorldLayout.slide` em cada tick** | Fim do teleporte; um só código para dash e empurrão; a posição já é replicada todo quadro (`ALWAYS`), então o cliente vê o trajeto | Sem predição de movimento, o próprio jogador vê o Rolamento começar 1 RTT depois do comando (a animação começa na hora, ver predição) |
| Teleporte no servidor + tween no cliente | Simples | A regra continua teleportando: i-frame, colisão e acertos no caminho ficam errados; outros jogadores veem pulos |
| Física (`CharacterBody3D`) | Colisão do motor | O jogo inteiro usa `WorldLayout.slide` sem corpos físicos; Jolt é o padrão em 4.6+ e mudou em 4.7 (risco alto) para nada |

## Decisão

1. **Fases em ticks do servidor.** `NetConfig.TICK_HZ = 60` (e `physics/common/physics_ticks_per_second = 60`
   explícito no `project.godot`, para ninguém mudar a taxa sem ver este ADR). Os tempos do
   GDD continuam em segundos nos dados (`Skills.DEFS`, `Combat.PATTERNS`, espécies) e são
   convertidos uma vez por `Ticks.from_s(s) = maxi(0, roundi(s × TICK_HZ))`. O "agora" é
   `Engine.get_physics_frames()` lido por uma função injetável (testes passam o tick).
2. **Máquina de fases compartilhada** `ActionRunner` (`src/shared/action_runner.gd`,
   `RefCounted`, puro): estado `{seq, id, start, windup, active, recover, cancel, move, aim}`
   em ticks; `request(cmd, now)` (entra direto se livre; senão vai para o buffer de 0,2 s =
   12 ticks, substituindo o anterior); `step(now)` devolve transições
   (`WINDUP_END` → paga custo e inicia recarga; `ACTIVE_START` → efeito; `DONE`);
   `cancel_by_roll(now)` aplica §3.1 regra 2 (no preparo: não paga nem recarga). Jogador,
   lobo e animal usam o mesmo runner; skill com `windup` 0 dispara `ACTIVE_START` no mesmo
   tick do comando (1º/2º elo do básico, classes §3.1 regra 3). Morte cancela sem pagar.
3. **Ação corrente publicada por campo replicado.** Toda entidade que age ganha
   `@export var action: PackedInt32Array` em `ON_CHANGE`, substituindo `attack_seq` e
   `attack_target`:
   `[seq, action_id, start_tick, windup_ticks, active_ticks, recover_ticks, aim_x_cm, aim_z_cm, client_seq, flags]`
   (`flags`: cancelado, fecho, Graça/circuito). `windup_until` do bestiário é
   `start_tick + windup_ticks`. O campo muda no início da ação e no cancelamento; as fases
   são derivadas no cliente. **O cliente não converte ticks do servidor em hora local:** ele
   segura o quadro de preparo por `windup_ticks − (tick_visto − start_tick)` a partir de
   quando recebeu, ou seja, vê o mundo atrasado de uma ida de forma uniforme, e o evento de
   acerto chega com o mesmo atraso (coerente com a animação). Som de aviso e
   `antecipa_*` tocam ao receber; cancelado → corta.
4. **Evento de acerto confirmado.** Todo dano passa por um ponto só
   (`Player.server_apply_hit` hoje; a mordida do lobo e de animais passa a chamar o mesmo
   caminho via `CombatResolver`), que gera um `HitEvent`:

   | Campo | Tipo | Notas |
   |---|---|---|
   | `tick` | int | tick do servidor em que o dano foi aplicado |
   | `attacker`, `target` | id de entidade | nome do nó + índice do root de `Interest` (nomes já são únicos por root) |
   | `action_seq` | int | agrupa acertos da mesma ação (um hit-stop por ação, o maior) |
   | `damage` | int | já com F1 (variação ±8% com RNG injetável no servidor) |
   | `kind` | enum | básico, fecho, skill, projétil, área, inimigo, dano no tempo |
   | `material` | enum | `pelo`, `carne`, `placa`, `espirito` (dado da espécie/classe) |
   | `pos` | 3 × int16 (cm) | ponto de contato |
   | `knockback` | 2 × int16 (cm) | vetor no chão já com F3 (zero se não empurra) |
   | `hitstop_ms` | uint8 | F2 já resolvida no servidor (40–140) |
   | `flags` | bits | Brecha, Trinca, abate, "Resiste", bateu na parede |

   **Quem recebe:** o servidor junta os eventos do tick e manda **um RPC por peer** em
   `CombatFeed` (nó fixo em `World`, mesmo caminho no servidor e no cliente),
   `@rpc("authority", "call_remote", "reliable", 1)` (canal 1, separado do canal padrão
   para não ficar atrás de inventário e estado), só para peers em que
   `Interest.sees(peer, target) or Interest.sees(peer, attacker)`, mais sempre o dono do
   atacante e o dono do alvo. No cliente, `CombatFeed` resolve os ids (entidade ausente →
   o evento vale só para som/número na posição) e emite `hit_confirmed(evt)`; animação
   (`SpriteMotion`), som (`Sfx`) e número (`FloatingText`) assinam esse sinal. O mesmo RPC
   carrega `server_tick` atual, que o cliente usa para o carimbo da esquiva (decisão 6).
   Erro (golpe sem alvo) continua como `cue(&"ataque_erro")` só para o dono.
5. **Predição local do atacante.** O cliente que comanda manda
   `rpc_attack(dir, client_seq, view_tick)` / `rpc_cast(slot, dir, client_seq, view_tick)`
   e, **na hora**, começa a animação e toca `antecipa_*`/swing com os tempos dos mesmos
   dados compartilhados (`Skills.DEFS`, `Combat.PATTERNS`). Quando o campo `action` chega
   com o mesmo `client_seq`, não reinicia nada; se não chega em `RTT + 100 ms` ou chega
   o `cue` de recusa, corta a animação. **Nunca previstos:** dano, número, hit-stop, som de
   acerto, piscar, empurrão, posição. Movimento continua sem predição (fora deste ADR).
6. **Compensação da esquiva.** O cliente estima `view_tick = último server_tick recebido +
   ticks locais desde então` e manda junto do Rolamento. O servidor:
   - mantém por jogador um histórico circular de 12 ticks (200 ms) com
     `{posição, invulnerável}`;
   - limita `view_tick` a `[agora − Ticks.from_s(R_ESQUIVA), agora]` (cliente não compra
     mais que 150 ms) e começa o Rolamento valendo **a partir de `view_tick`** para o teste
     de i-frame (o deslocamento físico começa agora, não é rebobinado);
   - acerto de inimigo em jogador vira **pendente** no fim do preparo: a regra de alcance
     (`attack_range × 1,15`) é testada no tick `E` do fim do preparo com a posição do
     histórico; o dano só é aplicado em `E + w`, `w = min(R_ESQUIVA, RTT/2 do peer + 1 tick)`
     (RTT do `ENetPacketPeer`); se até lá chegar um Rolamento com `view_tick < E` cuja
     janela de i-frame cobre `E`, o acerto é anulado e vira evento `flags = esquivou`;
   - acertos de jogador em inimigo **não** são compensados (sem rebobinar mobs);
   - dano aplicado nunca volta.
7. **Hit-stop é só apresentação.** O servidor nunca pausa. O cliente congela
   `speed_scale`, molas e squash do atacante e do alvo por `hitstop_ms` (metade se o RTT
   próprio > 150 ms), um por `(attacker, action_seq)` com o maior valor; Rolamento local
   encerra o hit-stop do próprio personagem na hora; comando durante o hit-stop entra no
   buffer normal (o buffer é do servidor; o cliente só manda).
8. **Deslocamento por ticks.** `Motion` (`src/server/motion.gd`, `RefCounted`):
   `start(dir, distance, ticks)`; a cada tick `position = WorldLayout.slide(position, passo)`.
   Rolamento/Investida/Recuo usam `active` (0,18 s ≈ 11 ticks); empurrão usa 0,12 s
   (7 ticks) e metade se atordoado/preso; parar na parede devolve o restante (o GDD o
   converte em Desequilibrado). Investida acerta quando chega ao alvo (fim do `active`) ou
   para 0,8 m antes, como hoje. Teleporte segue a regra 4 do GDD: destino calculado como
   hoje, percorrido em `active` sem teste de colisão intermediário (o destino já é válido).
   Invulnerabilidade do Rolamento = `active + 0,1 s` em ticks, no histórico da decisão 6.
9. **Orçamento de banda (por peer, servidor → cliente).**
   - `action`: ~44 B por mudança; ~1–2 mudanças por ação; 10 entidades lutando no
     interesse a 1 ação/s ≈ **0,9 KB/s**.
   - `HitEvent`: ~40 B empacotado + ~30 B de cabeçalho do RPC por lote. Meta sustentada
     (4 jogadores + 10 mobs no interesse): **≤ 2 KB/s**; pico (Giro em 5, área): **≤ 8 KB/s**
     por 1 s. Hoje só a `position` em `ALWAYS` de 15 entidades custa ~20 KB/s; combate soma
     < 15%.
   - Cliente → servidor: `client_seq` + `view_tick` = +8 B por comando.
   - Medição obrigatória no `tools/net_smoke.sh` com bots antes de fechar a etapa 4.

### Diagrama

```
cliente (dono)                         servidor (60 Hz)                       clientes no interesse
--------------                         ----------------                       ---------------------
input ataque ─ anima/swing já ─┐
                               └─rpc_attack(dir,cseq,view_tick)──► ActionRunner.request
                                                                   │ step(tick)
                                   ◄──── action (ON_CHANGE) ───────┤ WINDUP ─────► action ──► segura pose até windup_until
                                                                   │ ACTIVE_START: CombatResolver
                                                                   │   ├─ jogador→mob: aplica já
                                                                   │   └─ mob→jogador: pendente w (histórico, esquiva)
                                                                   │ dano aplicado ─► HitEvent
                                   ◄── CombatFeed.rpc_id(peer, lote) ─────────────────► hit_confirmed:
 hit-stop/número/som/piscar                                        │ Motion (dash/empurrão por tick)  hit-stop, número,
                                                                   ▼ RECOVER → DONE                    som por material
```

### Interfaces

- `ActionRunner.request(cmd: Dictionary, now: int) -> bool`,
  `step(now: int) -> Array[int]` (transições), `cancel_by_roll(now: int) -> bool`,
  `to_packed() -> PackedInt32Array`.
- `Ticks.from_s(s: float) -> int`, `Ticks.to_s(t: int) -> float`.
- `Combat.hitstop_ms(m: float, e: float, weight: StringName) -> int` (F2),
  `Combat.knockback(k_skill, k_arma, massa, controlled: bool) -> float` (F3),
  `Combat.damage(..., rng: RandomNumberGenerator) -> int` (F1).
- `HitEvent.pack(evt: Dictionary) -> PackedByteArray`, `HitEvent.unpack(b) -> Dictionary`.
- `CombatFeed.server_emit(evt: Dictionary)`, sinal cliente `hit_confirmed(evt: Dictionary)`.
- `Interest.peers_seeing(e: Node) -> PackedInt32Array` (índice reverso, novo).
- `DodgeHistory.record(tick, pos, invuln)`, `DodgeHistory.invuln_at(tick) -> bool`,
  `PendingHits.add(hit, commit_tick)`, `PendingHits.due(now) -> Array`.

### Regras de implementação

- Regra de combate **deve** rodar no servidor em ticks; o cliente **nunca** aplica dano,
  vida, posição ou estado.
- Todo dano **deve** passar por `CombatResolver` e gerar exatamente um `HitEvent`.
- Nenhum som de acerto, número ou hit-stop **pode** tocar sem `hit_confirmed`.
- RPC servidor → cliente de combate **deve** ser `rpc_id` para peers de
  `Interest.peers_seeing`, nunca `rpc()` broadcast em nó de entidade.
- Tempos de regra **devem** vir dos dados (`Skills.DEFS`, `Combat.PATTERNS`, espécie) e
  ser convertidos por `Ticks.from_s`; nada de segundos soltos na lógica.
- Animação **nunca** alonga nem encurta tempo de regra (habilidades §3.1 regra 5).
- `R_ESQUIVA`, buffer, `w` máximo e duração do empurrão são knobs de dados, não constantes
  espalhadas.

## Plano de migração (ordem; cada etapa entra sozinha e passa nos testes)

| Etapa | O que muda | Arquivos | Testes (`tests/test_*.gd`, runner próprio) |
|---|---|---|---|
| 0. Spike de motor | 4 verificações da tabela de compatibilidade, em projeto descartável fora do código root | `prototypes/` | registro no PR |
| 1. Base pura | `Ticks`, `ActionRunner`, `HitEvent`, F1/F2/F3 em `Combat`; `TICK_HZ` | `src/shared/net_config.gd`, `src/shared/ticks.gd` (novo), `src/shared/action_runner.gd` (novo), `src/shared/hit_event.gd` (novo), `src/shared/combat.gd`, `project.godot` | `test_ticks.gd`, `test_action_runner.gd` (fases, buffer substitui, cancelamento não paga, windup 0 no mesmo tick, morte cancela), `test_hit_event.gd` (ida e volta), `test_combat_formulas.gd` (exemplos do GDD: fecho 70, Golpe esmagador 100, rank 5 115; machado em lobo 1,12 m) |
| 2. Acerto confirmado (sem mudar regra) | `CombatFeed` + `CombatResolver`; `server_apply_hit` e mordidas geram evento; número e som do cliente passam a vir de `hit_confirmed`; sai o `create_timer` de `ataque_acerto` e o número por diferença de `hp` | `src/server/combat_feed.gd` (novo), `src/server/combat_resolver.gd` (novo), `src/server/interest.gd` (`peers_seeing`), `src/world/world.gd` (instancia o feed), `src/entities/player.gd` (`server_apply_hit`, `_play_attack_fx`, `_update_visuals`), `wolf.gd`, `animal.gd`, `src/client/floating_text.gd` (tamanho por faixa), `src/autoload/sfx.gd` (acerto por material) | `test_combat_feed.gd` (destinatários: atacante dentro e alvo fora do interesse, e vice-versa; lote por tick), extensão de `test_interest.gd` (índice reverso) |
| 3. Deslocamento por ticks | `Motion` para Rolamento, Investida, Recuo, Teleporte; empurrão do `HitEvent` aplicado pelo servidor | `src/server/motion.gd` (novo), `player.gd` (`_dash` sai), `wolf.gd`, `animal.gd` (empurrão) | `test_motion.gd` (passos por tick, para na parede e devolve o restante, metade se controlado) |
| 4. Fases do jogador e predição | `server_attack`/`server_cast` viram `request` no runner; efeitos no `ACTIVE_START`; cadeia do básico; `action` substitui `attack_seq`/`attack_target` na cena; RPCs ganham `client_seq` e `view_tick`; predição de animação/swing | `player.gd` (ações saem para `src/server/player_actions.gd`, primeiro corte do ADR-P5), `scenes/entities/player.tscn`, `src/shared/skills.gd` (campos `windup`/`active`/`recover`/`cancel`/`move`/`knockback`/`hitstop`/`telegraph`), `src/client/skill_fx.gd` (marcador dura o `delay`), `src/server/shot_system.gd` (`drop_area` com `fx`) | `test_skills.gd`/`test_class_skills.gd` ajustados para avançar ticks; caso novo: Rolamento no preparo do fecho não paga e zera a cadeia |
| 5. Preparo dos inimigos e esquiva compensada | Lobo e animais com runner e `windup_until`; `DodgeHistory` e `PendingHits`; RTT por peer | `wolf.gd`, `animal.gd`, `scenes/entities/wolf.tscn` e cenas de animais, `src/server/dodge.gd` (novo), `player.gd` (Rolamento com `view_tick`) | `test_dodge.gd` (esquiva com `view_tick` antes de `E` anula; depois de `E` não anula; `view_tick` mais velho que 150 ms é limitado; `w` com RTT 40 e 400 ms), `test_mob_movement.gd` (lobo para e vira no preparo, só morde a ≤ ×1,15) |
| 6. Hit-stop e reação | `SpriteMotion` consome `hit_confirmed` e `action` (épico `animacao-cartum`) | cliente apenas | captura em `production/qa/evidence/` (Visual/Feel) |

Etapas 2 e 3 já tiram dois itens do diagnóstico (som que mente, teleporte) sem mudar tempo
de regra; a 4 e a 5 são as que mudam a sensação e exigem playtest com latência simulada.

## Requisitos de GDD atendidos

| GDD | Seção | Requisito | Onde neste ADR |
|---|---|---|---|
| habilidades-e-efeitos | §3.1 | fases, buffer 0,2 s, cancelamento por Rolamento sem custo no preparo | decisão 2 |
| habilidades-e-efeitos | §3.1 regra 4 | deslocamentos ao longo de `active`, i-frame `active + 0,1 s` | decisão 8 |
| habilidades-e-efeitos | §3.1 regra 5d | compensação da esquiva até 150 ms; dano aplicado não volta | decisão 6 |
| habilidades-e-efeitos | §3.1 regra 6, §3.3, F2, §5 | hit-stop só visual, ≤ 140 ms, um por ação, metade com RTT > 150 ms, Rolamento encerra | decisões 4 e 7 |
| habilidades-e-efeitos | §3.2 | 1º/2º elo sem preparo; fecho com preparo | decisão 2 |
| habilidades-e-efeitos | §3.3 itens 2, 4, 5, 7; F1, F3 | empurrão no servidor; número por faixa; som só na confirmação; ±8% | decisões 4 e 8 |
| habilidades-e-efeitos | §3.4 | marcador de área até cair | plano, etapa 4 |
| bestiario-e-ecologia | §3.3, §4 | `windup_until` publicado; alcance ×1,15 no fim; lobo 0,45 s, aviso 0,8 s | decisões 3 e 6 |
| personagens-e-animacao | §3.2–3.4 | segurar preparo até `windup_until`; hit-stop/squash no acerto confirmado | decisões 3, 4, 7 |
| som | §3.5, §3.8 | aviso no início do preparo; `antecipa_*` cortado no cancelamento; acerto por material só confirmado | decisões 3, 4, 5 |

## Consequências

- **Positivas:** os quatro épicos do slice ganham um contrato único (`action` + `HitEvent`);
  tempos testáveis em ticks; o número, o som e o hit-stop passam a dizer a verdade; esquiva
  justa até 150 ms de ida; o primeiro corte de `player.gd` sai em componentes testáveis.
- **Negativas:** dano de inimigo em jogador chega até `w` (≤ 150 ms) depois do fim do
  preparo; o próprio jogador vê o Rolamento se mover 1 RTT depois do comando (só a
  animação é prevista); mais estado por entidade (runner, histórico de 12 ticks por
  jogador); arredondamento de até 8 ms nos tempos do GDD.
- **Não decidido aqui:** predição/reconciliação de movimento; interpolação de entidades
  remotas no cliente (hoje a `position` chega a cada quadro sem suavização: dash a 60 Hz
  em rede ruim pode tremer); rebobinar mobs para acertos do jogador.

## Riscos

| Risco | Mitigação |
|---|---|
| Comportamento de rede 4.7 diferente do assumido (canal do `@rpc`, RPC para nó ausente, `get_statistic`) — o modelo não conhece 4.5–4.7 | Etapa 0 (spike 4.7.2 headless, como o do ADR 0003) antes de qualquer código; se o canal 1 não funcionar, usar o canal padrão confiável (só perde isolamento) |
| `action` (`ON_CHANGE`) e `HitEvent` (RPC) chegam fora de ordem | O cliente não depende da ordem: hit sem `action` correspondente ainda toca som/número; `action` atrasada só encurta a pose segurada |
| Física atrasa no servidor sob carga (vários passos num quadro) | Tudo em ticks: a regra fica certa; só o tempo de parede estica. Medir no `net_smoke` |
| Histórico e pendências por jogador custam CPU com muitos jogadores | 12 entradas por jogador, O(1); pendências só existem durante mordidas; medir com bots |
| Cliente manipula `view_tick` | Limitado a 150 ms e a "agora"; ganho máximo é a própria compensação que o GDD concede |
| Teleporte "atravessando" parede visualmente ao percorrer `active` | Aceitável para teleporte; se o design discordar, volta a instantâneo sem mexer no resto |
| Resto de `player.gd` (1767 linhas) em conflito com outros épicos | Ações saem para `player_actions.gd` já na etapa 4; o resto fica para o ADR-P5 |

## Escolhas para o dono

1. **Leitura de "dano já aplicado não volta" (habilidades §3.1 regra 5d).** Este ADR lê como:
   segurar o acerto de inimigo em jogador por `w` = min(150 ms, ida do jogador) e então
   aplicar. Alternativas: janela fixa de 150 ms para todos, ou aplicar já e devolver a vida
   (contraria o GDD). Recomendado: `w` adaptativo.
2. **Teleporte ao longo de `active`** (a regra 4 do GDD o inclui) ou instantâneo como hoje.
   É de design (game-designer); o ADR suporta os dois.
3. **ADR-P5 antes ou depois.** Recomendado: aceitar este primeiro; a etapa 4 já tira as
   ações de `player.gd`.

## Validação

Saberemos que acertou se: (a) com 100 ms de ida simulada, o Rolamento contra o lobo sai a
tempo na faixa que o balanceamento previu (86–97%); (b) nenhum `ataque_acerto` toca em golpe
que errou (teste de integração e captura); (c) combate fica ≤ 2 KB/s sustentado por peer no
`net_smoke`; (d) os testes de fases passam avançando ticks, sem `await` de tempo.
