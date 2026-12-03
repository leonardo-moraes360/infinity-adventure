# ADR 0005 — Relógio do mundo e clima determinístico (ADR-P2)

- **Status:** proposto (rascunho de 2026-12-03, para o épico `mapa-dados-e-relogio-do-mundo`)
- **Data:** 2026-12-03
- **Decisores:** Leonardo (dono); technical-director (redação)
- **Relacionado:** ADR 0001 (servidor autoritativo ENet), ADR 0003 (mapa em zonas e chunks),
  ADR 0004 (ticks do servidor), `design/gdd/cenario-e-mapa.md` §3.6, §3.7, §4.4;
  `design/gdd/habilidades-e-efeitos.md` §3.8 (efeitos de clima no combate)
- **Bloqueia:** clima do épico `mapa-dados-e-relogio-do-mundo`; `cenario-visual-e-clima`,
  `musica-e-ambiencia`, estados §3.8, acampamento (lona), pets e fauna no clima

## Resumo

Hoje o dia e a noite saem do relógio de **cada máquina** (`atmosphere.gd:247`,
`spawn_tables.gd:62`: `Time.get_unix_time_from_system()`), então servidor e clientes podem
discordar da noite de regra; e não existe clima. O GDD pede um clima que **muda o combate** (V12)
sem mensagem de rede por mudança. Este ADR fixa **uma hora do mundo** (a do servidor, com desvio
entregue ao cliente no login) e um **clima por fórmula** (`hash(janela, zona, SEMENTE)`) que
servidor e cliente calculam igual. O servidor é o único que aplica regra; o cliente só desenha e
avisa.

## Decisão

1. **Hora do mundo = `unix` do servidor.** Novo `WorldClock` (`src/shared/world_clock.gd`,
   `RefCounted`, puro, "agora" injetável): `now()` = `unix` local + `offset`. No servidor
   `offset = 0`. No cliente, o servidor manda `server_unix` no fim do login (mesmo RPC do estado
   inicial) e o cliente fixa `offset = server_unix − unix_local + RTT/2`; reenvio a cada 60 s
   no lote do `CombatFeed` ou no estado (barato: 8 B) e o cliente só aceita saltos > 2 s.
   Toda conta de fase passa por `WorldClock`: `day_phase = fposmod(now / DAY_LENGTH, 1)`;
   `SpawnTables.is_night` e `Atmosphere.day_phase` deixam de ler o relógio do sistema.
2. **Clima por fórmula, sem rede.** `Weather` (`src/shared/weather.gd`, puro):
   `janela = floor(now / JANELA_CLIMA)`; `r = (hash(janela, zona, SEMENTE) % 1000) / 1000`;
   estado = primeiro da tabela cumulativa da zona (`cenario-e-mapa.md` §4.4), com o teto de
   repetição pelo **sorteio bruto** das janelas anteriores (sem recursão). A tabela de pesos e
   `SEMENTE` são **dados** (`data/clima.json` ou `Resource`), iguais nos dois lados (vão no
   pacote). `hash` = função própria (FNV-1a de 32 bits sobre os inteiros), não `hash()` do motor,
   para não depender de mudança de versão do Godot.
3. **Quem aplica.** O servidor consulta `Weather.state_at(zona do tile da entidade, now)` para
   cada regra que o clima toca (percepção, alcance de projétil, som/alerta), por entidade. O
   cliente usa o mesmo cálculo para visual, som, ícone e aviso `T_AVISO` antes da virada. O
   efeito de regra só entra **na virada** (janela nova), nunca na transição visual.
4. **Cliente dessincronizado.** Erro de `offset` até ~1 s só adianta ou atrasa o visual; a regra
   é do servidor. Se o cliente nunca recebeu `server_unix` (login antigo), usa `offset = 0` e o
   visual pode errar a janela — sem efeito de regra.
5. **Teste e replay.** `WorldClock` e `Weather` recebem o tempo por parâmetro; os testes fixam
   `now` e verificam a sequência de estados e o teto de repetição. Uma ferramenta imprime 24 h de
   clima por zona para conferir as porcentagens de §4.4.

## Compatibilidade com o motor

| Campo | Valor |
|---|---|
| **Motor** | Godot 4.7 (CI 4.7.2) |
| **Risco de conhecimento** | BAIXO para o desenho: só `Time.get_unix_time_from_system()` e aritmética inteira; nada pós-corte |
| **Verificação exigida** | teste de que o FNV-1a dá o mesmo valor em servidor headless e cliente (mesmo código GDScript; inteiros de 64 bits) |

## Interfaces

- `WorldClock.now() -> float`, `WorldClock.set_offset(server_unix: float, rtt_ms: float)`,
  `WorldClock.day_phase(now) -> float`, `WorldClock.period(phase) -> StringName` (tabela §3.6).
- `Weather.state_at(zone: int, now: float) -> StringName`, `Weather.next_change(now) -> float`,
  `Weather.raw_state(zone, janela) -> StringName`.

## Alternativas consideradas

1. **Servidor manda o estado de clima por rede a cada janela.** Simples, mas é mensagem por
   zona e dá para o cliente ficar sem estado ao trocar de zona antes do pacote; o GDD pede
   "sem rede". Rejeitada.
2. **Relógio local em cada máquina (como hoje).** Barato, mas servidor e cliente discordam da
   noite e do clima; o combate mudaria sem o jogador ver o aviso. Rejeitada.
3. **`hash()` do Godot.** Funciona hoje, mas a função não tem contrato de estabilidade entre
   versões; FNV-1a próprio custa 10 linhas. Rejeitada.

## Consequências

- **Positivas:** um só tempo do mundo; clima previsível (dá para avisar 60 s antes); zero
  banda; testes determinísticos.
- **Negativas:** o login ganha `server_unix`; `Atmosphere` e `SpawnTables` mudam de fonte de
  tempo (pequeno risco de regressão visual na transição).

## Validação

Mesmo `now` → mesmo estado no servidor e no cliente (teste); 24 h simuladas por zona batem com
as porcentagens de §4.4 (± 3 pontos); nunca 3 janelas seguidas de `chuva` ou `neblina`; cliente
com relógio errado em 1 h vê o mesmo clima que o servidor depois do login.

## Dependências de ADR

- ADR 0001 (servidor autoritativo; ainda proposto), ADR 0003 (zona por tile no `MapData`),
  ADR 0004 (o "agora" de regra continua em ticks; o relógio do mundo é só hora do dia e clima).

## Requisitos de GDD atendidos

| GDD | Seção | Requisito | Onde |
|---|---|---|---|
| cenario-e-mapa | §3.6 | tabela única fase → período; noite de regra 0,55–0,95 | decisão 1 |
| cenario-e-mapa | §3.7 | estado por janela de 900 s, teto de 2 janelas, aviso 60 s, sem rede | decisões 2 e 3 |
| cenario-e-mapa | §4.4 | `hash(janela, zona, SEMENTE)`, pesos por zona | decisão 2 |
| habilidades-e-efeitos | §3.8 | efeito de clima por entidade, no servidor | decisão 3 |

## Escolhas para o dono

1. **Aceitar este ADR como está** (recomendado): desbloqueia as histórias de clima do épico 2.
2. Pedir mudanças (ex.: clima mandado por rede em vez de fórmula).
