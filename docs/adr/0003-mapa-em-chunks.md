# ADR 0003 — Mapa em chunks e área de interesse

- **Status:** aceito (decisão 1 escolhida pelo Leonardo em 2026-12-03; ADR mergeado e implementação
  autorizada por ele no mesmo dia)
- **Data:** 2026-12-03
- **Relacionado:** ADR 0001 (stack), ADR 0002 (persistência), `docs/design/regiao-inicial.md`
  (região originalmente 600 × 480; compactada em 2026-12-06 no PR #205 para **320 × 240**,
  ~76,8 mil tiles em 10 × 8 chunks, mantendo toda a arquitetura de chunks e camadas PNG),
  doc "Spawn e densidade de mobs" (orçamento por chunk 32 × 32),
  PR #21 (minimapa em blocos de 32 × 32), `docs/arte/CONTRATO_CENARIO_3D.md`

## Contexto

O mapa de hoje é uma lista de strings em `src/shared/world_layout.gd`: 40 × 18 tiles, com
`MAP` (caracteres de chão e objetos), `HEIGHTS` (nível de cada tile), `STAIRS`,
`HOUSE_FACING`, `VILLAGERS` e o ponto de nascimento. Servidor e cliente leem o mesmo mapa.

A região inicial aprovada tem **600 × 480 tiles** (288 mil, 400× a de hoje). Isso quebra
quatro coisas:

| Onde | Hoje | Problema com 600 × 480 |
| --- | --- | --- |
| Autoria | strings ASCII editadas à mão | inviável desenhar rio, trilhas e três faixas de floresta |
| Visual do cliente | `WorldVisuals.build` monta chão, paredões, casas, árvores e capim do mapa inteiro de uma vez | centenas de milhares de nós/instâncias; carga longa |
| Rede | todo `MultiplayerSynchronizer` é visível para todos os peers | todo mob, NPC e item do chão vai para todo cliente |
| Simulação | todos os mobs pensam todo frame | resolvido pelo diretor de spawn (doc à parte), que depende dos chunks |

Restrições que continuam valendo:

- Servidor autoritativo e headless (ADR 0001); colisão, altura e spawns são decididos lá.
- Terreno 3D com platôs: nível inteiro por tile, paredão entre níveis, troca só por escada
  (`WorldLayout.height_at`, `can_step`, `slide`).
- Minimapa já gera blocos de 32 × 32 sob demanda a partir de uma `MinimapData` trocável (#21).
- O diretor de spawn usa chunk de 32 × 32, chunk ativo = 3 × 3 em volta de jogadores.
- Persistência só no servidor, em SQLite (ADR 0002); o personagem guarda `pos_x`/`pos_z`.

## Opções consideradas

### Autoria do mapa

| Opção | Prós | Contras |
| --- | --- | --- |
| **PNG por camadas (1 pixel = 1 tile) + ferramenta que compila** | Região inteira numa imagem; edição no Aseprite/canvas, no mesmo fluxo da pixel art; paleta fechada facilita validar | Precisa de ferramenta de compilação e de uma paleta documentada; diffs de PNG não são legíveis |
| GridMap/TileMap no editor da Godot | Editor visual pronto | Cena enorme que o servidor headless teria de carregar; o terreno 3D próprio (bordas, paredões, capim) teria de ser refeito |
| ASCII dividido em ~300 arquivos de 32 × 32 | Mantém o formato atual; diff legível | Desenhar estruturas longas atravessando arquivos à mão é impraticável |

### Dados em execução

| Opção | Prós | Contras |
| --- | --- | --- |
| **Mapa inteiro em memória (servidor e cliente); só visuais e simulação por chunk** | ~1,4 MB de dados; colisão e altura seguem simples; sem carga assíncrona no servidor | O cliente baixa/instala o mapa inteiro (já vem no pacote do jogo) |
| Streaming de dados por chunk nos dois lados | Escala para mundos muito maiores | Complexidade (carga assíncrona, colisão na borda de chunk não carregado) sem necessidade neste tamanho |

### Área de interesse (rede)

| Opção | Prós | Contras |
| --- | --- | --- |
| **Visibilidade por peer do `MultiplayerSynchronizer` (`set_visibility_for`)** | Já existente na Godot 4.7; o `MultiplayerSpawner` cria e remove o nó no cliente conforme a visibilidade (ver Validação); pouca mudança nas entidades | Granularidade por nó; custo de atualizar visibilidade é nosso |
| Protocolo próprio de replicação com RPCs | Controle total (prioridade, compressão) | Reescrever spawn/sync de todas as entidades; prematuro |

## Decisão

1. **Autoria em PNG por camadas** (escolhida pelo Leonardo em 2026-12-03). Em
   `assets/mapa/<regiao>/`, todas com 600 × 480 px, 1 pixel = 1 tile, cores de uma paleta
   fechada documentada em `assets/mapa/PALETA.md`:
   - `chao.png`: grama, chão da floresta, trilha, calçamento, água.
   - `altura.png`: nível do tile (tons de cinza em degraus; 0 a 7).
   - `objetos.png`: carvalho, pinheiro, frutífera, arbustos, poço, canto de casa (2 × 2),
     cerca etc.; transparente onde não há objeto.
   - `zonas.png`: id da zona/faixa (vila, orla, mata dos lobos, pinheiral, campos, colinas);
     usada pelas tabelas de spawn, pela zona segura e pelo nome da área no HUD.
   - `densidade.png`: máscara pintada à mão do diretor de spawn (0 a 255).
   - `entidades.json`: o que não é tile: escadas (tile + lado que sobe), fachada das casas,
     ponto de nascimento, NPCs e rotas, spawns fixos (lobo alfa, urso da Toca), marcos.
2. **Ferramenta de compilação** `tools/mapa/compilar.gd` (Godot headless, `-s`), rodada pelo
   desenvolvedor e no CI:
   - Lê as camadas e o JSON, valida e grava `data/mapa/<regiao>.res` (um recurso binário com
     `PackedByteArray` por camada, metadados e as âncoras de spawn agrupadas por chunk).
   - Validações que falham o build: cor fora da paleta; casa 2 × 2 incompleta; escada sem
     desnível de exatamente 1 nível; objeto bloqueante sobre água; ponto de nascimento,
     NPCs e spawns fixos em tile não andável; tiles andáveis inalcançáveis a partir do ponto
     de nascimento (flood fill com `can_step`) quando são ninho, aldeão ou vizinho do Mestre.
     Outros bolsões andáveis isolados (grama cercada de árvores) só geram aviso; o diretor de
     spawn não usa âncoras neles. (Ajustado na etapa 1: o mapa atual já tem 3 bolsões assim.)
   - Âncoras de spawn (Poisson disk com semente fixa por chunk, conforme o doc de spawn) são
     geradas aqui, não em execução.
   - O `.res` compilado entra no repositório para o jogo rodar sem a ferramenta; o CI
     recompila e falha se o arquivo versionado estiver desatualizado.
   - Marcadores de entidade (`@` nascimento, `M` Mestre, `w` ninho) entram na grade de
     caracteres, como no mapa ASCII, para o resto do jogo não mudar; por isso exigem o chão
     correspondente (calçamento ou chão da floresta).
3. **Dados inteiros em memória.** 600 × 480 × 5 camadas de 1 byte ≈ 1,4 MB. `WorldLayout`
   continua sendo a fachada (`cell`, `ground`, `level`, `height_at`, `can_step`, `slide`,
   `is_walkable`, `spawn_point`...), agora lendo um `MapData` carregado do `.res`. Colisão e
   altura não mudam de algoritmo. O mapa ASCII atual vira fixture de teste.
4. **Chunk = 32 × 32 tiles**, só como unidade de visual, simulação e rede (não de arquivo).
   A região tem 19 × 15 chunks (a última coluna, em X, fica com 24 tiles). Funções
   `WorldLayout.chunk_of(pos)` e `chunk_rect(c)` compartilhadas por minimapa, spawn e rede.
5. **Área de interesse no servidor** (`src/server/interest.gd`, 4 Hz):
   - Grade espacial entidade → chunk, atualizada quando a entidade muda de chunk.
   - Para cada peer: entra no interesse tudo nos **3 × 3** chunks em volta do personagem;
     sai só quando fica fora dos **5 × 5** (histerese, sem piscar na borda).
   - Aplica pela diferença com `MultiplayerSynchronizer.set_visibility_for(peer, bool)`;
     `public_visibility = false` em mobs, animais, aldeões, itens do chão e outros
     jogadores. O próprio personagem é sempre visível para o dono.
   - RPCs servidor → cliente continuam por `rpc_id` ao dono (já é assim); nenhum RPC
     broadcast para um nó que o peer pode não ter.
   - Com a câmera vendo ~15 × 15 tiles, 3 × 3 chunks deixam ≥ 32 tiles de folga: nada surge
     dentro da tela.
6. **Visual do cliente por chunk** (`WorldVisuals.build_chunk(c)`):
   - Monta chão, paredões, escadas, casas, props e capim (MultiMesh) de um chunk; quem está na
     borda consulta o vizinho direto no `MapData` (está todo em memória).
   - Objetos maiores que um tile pertencem ao chunk do canto superior esquerdo.
   - Carrega num raio de **5 × 5** chunks em volta da câmera (a câmera vê mais para o norte)
     e descarta fora de **7 × 7**; a montagem da malha roda no `WorkerThreadPool` e a entrada
     na árvore fica limitada a um chunk por frame.
   - O anel de cenário de fora do mapa passa a ser gerado só para chunks da borda.
   - Minimapa: nova `MinimapData` lendo `MapData` (o contrato de #21 não muda).
7. **Persistência:** o mapa é conteúdo do repositório, não vai para o SQLite. Uma migração
   do ADR 0002 move personagens gravados no mapa antigo para o novo ponto de nascimento;
   além disso, ao entrar, posição inválida (fora do mapa ou em tile bloqueado) vai para o
   ponto de nascimento. O estado dormente dos chunks (contagens e timers do diretor de spawn)
   fica só em memória e recomeça quando o servidor reinicia.

## Validação já feita

Spike com Godot 4.7.2 headless, servidor e cliente ENet em processos separados, um
`MultiplayerSpawner` e dois nós com `MultiplayerSynchronizer` em `public_visibility = false`:

```
srv: A visivel  -> cli: ["A(hp=10)"]            (o nó é criado no cliente)
srv: hp de A = 7, B visivel -> cli: ["A(hp=7)", "B(hp=10)"]
srv: A oculto   -> cli: ["B(hp=10)"]            (o nó é removido do cliente)
```

Ou seja, a visibilidade por peer controla criação, sincronização e remoção do nó no cliente,
sem código extra de spawn.

## Consequências

- Positivas: custo de rede e de cliente passa a depender do entorno do jogador, não do tamanho
  do mapa; o mapa se edita como pixel art; a ferramenta impede mapa quebrado de chegar ao
  jogo; `WorldLayout` mantém a API, então servidor, entidades e testes mudam pouco.
- Negativas: diffs de PNG não são legíveis (a revisão é pela prévia gerada e pelas
  validações); o cliente precisa lidar com entidades que entram e saem (nameplates, alvos,
  sons); objetos grandes na borda de chunk exigem cuidado na montagem visual.
- Riscos e o que medir:
  - Custo do interesse com muitos jogadores agrupados (a medir com bots no `net_smoke`).
  - Engasgo ao montar chunk no cliente (medir tempo por chunk; meta < 4 ms na thread
    principal).
  - Árvores como sprites individuais em 600 × 480 podem passar de dezenas de milhares; se
    necessário, trocar por MultiMesh por chunk.

## Plano de implementação

1. `MapData` + compilador + paleta; converter o mapa atual para PNG e garantir que todos os
   testes atuais passam com ele (sem mudar o jogo).
2. Interesse no servidor (3 × 3 / 5 × 5) e cliente tolerante a entidades entrando e saindo;
   teste de rede com dois jogadores distantes.
3. Visual por chunk no cliente e nova `MinimapData`.
4. Diretor de spawn fase 2 (âncoras do compilador, chunks ativos/dormentes).
5. Pintar a região de 600 × 480 por etapas (vila e Orla primeiro) e a migração de posição.
   Feito em 2026-12-03 como blockout gerado (`tools/mapa/gerar_pedravale.py`): vila com o
   centro antigo, Orla, Mata dos Lobos, Pinheiral, campos, Rio Claro e colinas; zonas e
   densidade para o diretor de spawn, sem ninhos nem animais fixos; migração 7 do ADR 0002.
   O mapa antigo virou mapa de teste (`tests/fixtures/mapas/antigo`).

Testes: compilador (cada validação com um mapa pequeno inválido), `chunk_of`/`chunk_rect`,
interesse (entra a 3 × 3, sai só fora de 5 × 5, dono sempre visível), regressão de
`test_world_layout` e `test_game_flow` com o mapa compilado.

## Adendo A (aceito, 2026-12-03): marcas, tinta, cicatriz e tipos de construção

**Status do adendo:** aceito (Leonardo, 2026-12-03, "aceito"; pedido por `design/gdd/cenario-e-mapa.md` §6 e
`design/gdd/construcoes.md` §3.3/§6; bloqueia as histórias 003 e 004 do épico
`mapa-dados-e-relogio-do-mundo`). O resto do ADR continua aceito.

1. **Camada nova `marcas.png`** (1 px = 1 tile, transparente = nada, cores em
   `assets/mapa/PALETA.md`): carroça, estaca, cerca de espinho, cratera, estandarte, amuleto de
   galho, marco de cemitério, pinheiro gigante, trincheira, e "força cicatriz = m" (canal alfa ou
   cor própria). O compilador a lê junto das outras camadas; tile marcado que bloqueia entra na
   colisão como hoje.
2. **Campos novos no `MapData`**: `tinta` (RGB8 por tile, `PackedByteArray` de 3 × N) e
   `cicatriz` (8 bits por tile) — **só cliente**: o servidor não lê nem usa para regra (o carregamento
   do servidor pode descartá-los). Calculados no compilador (mistura de raio `R_MISTURA`, fórmulas
   4.1 e 4.2 do GDD), com os parâmetros de bioma em `data/cenario/biomas.tres`.
3. **`entidades.json`**: entrada `"rampa"` (mesma conta de `height_at` das escadas) e, em
   `casas`, campos opcionais `tipo`, `estado`, `semente` (construcoes §6). Entradas antigas sem
   esses campos continuam válidas.
4. **Validações novas do compilador** (falham o build): trincheira sem rampa a cada ≤ 20 tiles;
   paredão de 2+ níveis com face sul; Círculo do Rito a < 20 tiles da arena ou < 12 de âncora de
   spawn. **Aviso** (não falha): tile andável a > 30 tiles de elemento alto.
5. **Tamanho**: `tinta` + `cicatriz` = 4 B por tile → 600 × 480 ≈ 1,15 MB a mais no `.res` do
   cliente (aceitável; comprime bem). Sem mudança de rede.

Escolha para o dono: aceitar o adendo como está (recomendado), ou guardar `tinta` fora do
`MapData` (gerada no cliente ao carregar; custa ~0,3 s na abertura).
