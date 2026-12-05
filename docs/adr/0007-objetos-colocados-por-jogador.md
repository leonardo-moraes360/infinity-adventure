# ADR 0007 — Objetos colocados por jogador (ADR-P4)

- **Status:** aceito (Leonardo, 2026-12-05, "Aceito"; aceito como está)
- **Data:** 2026-12-05
- **Decisores:** Leonardo (dono); technical-director (redação)
- **Relacionado:** ADR 0001 (servidor autoritativo ENet), ADR 0002 (persistência; guarda-volumes,
  migração 13), ADR 0003 (mapa em chunks e área de interesse), ADR 0005 (clima por tile),
  ADR 0006 (dados em `data/`); `design/gdd/construcoes.md` §3.6, §4, §5, §8
- **Bloqueia:** épico 15 `acampamento`

## Contexto

O acampamento (D12) é o primeiro conteúdo em que o **jogador** põe algo no mundo que fica lá
depois que ele vai embora: fogueira, lona, bancada e baú. Hoje tudo que existe no mapa vem do
mapa compilado (`MapData`, estático) ou do servidor (bichos, itens no chão, que somem). Faltam
quatro respostas antes das stories: quem é dono e quanto dura, como a estrutura bloqueia o
caminho, como chega aos clientes e o que acontece com o baú.

## Decisão

1. **Uma entidade replicada por estrutura** (`src/entities/placed.gd` + `scenes/entities/placed.tscn`,
   com `MultiplayerSynchronizer` "Sync", listada no `_spawnable_scenes` de um spawner novo
   `PlacedSpawner` → nó `World/Placed`). Campos replicados: `kind`, `owner_name`, `left_s`
   (restante), `worn` (≤ 25%), `stage` (pilha → pronta). Tipos, pegada, duração, custo e efeitos
   vêm de `data/construcao/estruturas.json` (ADR 0006).
2. **Posse e validade são do servidor.** Dono = id do personagem (não do peer, que muda a cada
   conexão). A duração cai a cada segundo por `k_clima` do tile (ADR 0005); ao zerar, o
   servidor tira o nó. A validação de local é uma função pura
   `PlacedRules.check(kind, tiles, ctx) -> String` (motivo ou ""), testável sem cena, com as 5
   regras do §3.6 e o teste de vizinhança do §5.
3. **Colisão numa camada dinâmica do `WorldLayout`.** `WorldLayout.block(tile, owner_id)` /
   `unblock(...)` mantém um `Dictionary` de tiles bloqueados. `is_walkable` passa a consultar
   essa camada depois da célula. É a mesma função em servidor e cliente: o cliente aplica os
   bloqueios ao receber a estrutura (o spawn replicado traz a pegada). O caminho de bichos
   (`find_path`) já usa `is_walkable`, então recalcula sozinho. Só fogueira, baú e os postes
   da lona e da bancada bloqueiam.
4. **Replicação por área de interesse.** O nó entra no mesmo filtro de `Interest` dos bichos
   (por chunk, ADR 0003). Quem não está perto não recebe. O que importa para a regra (regen,
   abrigo da chuva, conserto) roda no servidor, que vê tudo.
5. **Persistência: as estruturas não são gravadas.** Elas duram minutos e somem num reinício do
   servidor. Só o **conteúdo do baú** importa, e ele já tem casa: os itens dentro do baú são
   linhas de item com `container = 'acampamento'` e `character_id` do dono, na tabela de itens
   que já existe. Ao expirar, quando o dono passa da `CARENCIA_BAU` offline ou quando o
   servidor sobe e acha itens de baú sem baú vivo, tudo vai para o guarda-volumes numa
   transação só (`Store.move_chest_to_stash`, já existente, generalizado para o container).
   Nenhum item fica no chão, nada duplica (§8 critério 7).
6. **Limites contados no servidor**: um índice `tile → estrutura` e uma contagem por quadrado de
   16 × 16 (`MAX_POR_AREA`) e por dono (`MAX_POR_JOGADOR`, 1 de cada tipo), em memória.

## Alternativas descartadas

- **Gravar as estruturas no banco**: dá trabalho de migração, de reidratação e de colisão no
  boot para algo que dura minutos; o único dado que não pode se perder (o baú) já é coberto
  pela opção 5.
- **Estrutura como célula do `MapData`** (mudar o mapa em tempo de jogo): o mapa é recurso
  compilado e compartilhado. Mutá-lo exigiria replicar diffs de mapa e invalidar caches de
  chunk. A camada dinâmica é menor e reversível.
- **Colisão por física (`StaticBody3D`)**: o jogo anda por tiles (`WorldLayout.slide`, `find_path`);
  física à parte daria dois sistemas de colisão discordando.

## Consequências

- **Bom:** regras testáveis sem cena; zero migração de banco (o baú reaproveita a linha de
  item e o guarda-volumes da migração 13); bichos desviam sem código novo.
- **Custo:** `is_walkable` ganha um lookup de `Dictionary` (barato); o cliente precisa aplicar
  e remover bloqueios ao receber e perder a estrutura (sair da área de interesse **não** pode
  desbloquear o tile para a previsão local; o cliente guarda os bloqueios até o despawn
  explícito).
- **Risco:** reinício do servidor apaga fogueiras e lonas de quem estava acampado. Aceitável
  pela duração curta; o baú é protegido pela opção 5.
- **Engine:** nenhuma API nova. `MultiplayerSpawner` e `MultiplayerSynchronizer` como nos bichos
  (Godot 4.7; ver `docs/engine-reference/godot/`).

## Validação

- `tests/unit/construcao/`: as recusas do §8 critério 4 e 5 em `PlacedRules.check`.
- Integração: baú com itens de dono offline além da carência vai inteiro ao guarda-volumes
  (critério 7).
- Integração: lobo recalcula o caminho em volta de uma fogueira recém-montada.
