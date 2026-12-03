# Banda de combate por peer — story combate/005 (ADR-0004 decisão 9, Validação c)

- **Data**: 2026-12-03 · Godot 4.7.2 headless
- **Como**: `godot --headless --path . -s tools/net/combat_bandwidth.gd`
- **Cenário**: servidor em processo, 4 jogadores e 10 lobos colados neles (pior caso: todos brigando o tempo todo), 10 s. Conta, por peer, o que o servidor mandaria: lotes do `CombatFeed` (bytes do lote + 30 B de cabeçalho de RPC por lote), mudanças do campo `action` dos jogadores (44 B) e de `attack_seq` dos lobos (8 B), só para quem vê a entidade (`Interest.peers_seeing`).

| Peer | Média sustentada | Pior segundo | Lotes de acerto |
|---|---|---|---|
| 2 | 1,73 KB/s | 2,38 KB/s | 63 |
| 3 | 1,73 KB/s | 2,38 KB/s | 63 |
| 4 | 1,73 KB/s | 2,38 KB/s | 63 |
| 5 | 1,73 KB/s | 2,38 KB/s | 63 |

Meta do ADR: ≤ 2 KB/s sustentado, ≤ 8 KB/s de pico por 1 s. **Passa.**

Desvio: a medição não usa bots de rede no `tools/net_smoke.sh` (o cliente não tem modo bot de combate); mede no servidor, que é quem decide o que vai para cada peer. Não inclui compressão do ENet (o número real tende a ser menor). 

**Recontagem na story fauna/001** (lobos publicando `action` de 44 B no lugar de `attack_seq`, mordida com preparo): média **1,53 KB/s**, pior segundo **2,20 KB/s** por peer. Continua dentro da meta.
