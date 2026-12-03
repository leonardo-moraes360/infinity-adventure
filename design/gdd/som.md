---
title: Som, música e ambiência
status: rascunho (brainstorm rodada 1)
date: 2026-12-03
owner: audio-director
fontes: src/autoload/sfx.gd, assets/audio/README.md, assets/audio/sfx_manifest.json, tools/audio/sfx.py, tools/audio/musica.py, docs/design/sistemas-de-personagem.md (D21–D25), docs/design/regiao-inicial.md §0, docs/arte/GUIA_DE_ESTILO.md
---

# Som, música e ambiência

## 0. Diagnóstico: o que está duro hoje

1. **Não toca música nenhuma.** `tools/audio/musica.py` existe, mas não há `assets/audio/musica/`, nem `musica_manifest.json`, nem autoload que toque; `sfx.gd:14` cria só os barramentos `SFX`, `Ambiente`, `UI`.
2. **Ambiência binária e parada no tempo.** `client_main.gd:136` escolhe `amb_floresta` se `x >= 23` (`client_main.gd:11`), senão `amb_vila`. O mapa tem 6 zonas (regiao-inicial §0.2) e um ciclo de dia (`atmosphere.gd:238`, `day_clock.gd`), e o som ignora os dois.
3. **Variação só de altura.** `sfx.gd:80-81` sorteia arquivo com `pick_random()` (pode repetir o mesmo seguido) e varia só o pitch; volume é fixo. 13 dos 28 ids têm 1 arquivo só e 9 têm `pitch_var` 0 (`sfx_manifest.json:76-251`: `magia_luz`, `magia_sombra`, toda a UI, `level_up`, `morte_jogador`...).
4. **Golpe sem peso nem material.** `player.gd:1749` toca o som por classe (não por arma nem skill); `player.gd:1758` toca `ataque_acerto` no ponto mirado depois de *qualquer* ataque, sem confirmação do servidor, sem distinguir pelo/metal/carne, sem escala pelo dano ou crítico.
5. **Sons emprestados.** Rolamento toca `passo_trilha` (`player.gd:515`); Fôlego/Alento, Cristal de Corrente, tratar Exposição e alimentar pet tocam `pocao_beber` (`player.gd:523, 1089, 1494, 1409`); missão, livro e doma tocam `level_up` (`player.gd:1061, 1209, 1422`); o pet morde com `lobo_mordida` (`pet.gd:116`). Vagante com Graça e Curador dividem `magia_luz` (`player.gd:30,32`), que tem 1 arquivo.
6. **A Graça e a Carga não soam.** Circuitos (D24), Carga, Exposição/Queima (D22) e as magias básicas não têm som próprio: a divisão social que é o coração do mundo é muda.
7. **Passos genéricos.** 5 tipos de chão (`world_layout.gd:38`) viram 2 sons (`player.gd:1729-1734`); intervalo fixo de 0,34 s (`player.gd:23`) não acompanha velocidade, peso carregado nem armadura.
8. **Fauna muda.** `animal.gd` (coelho, javali, urso...), `spirit.gd`, `trap.gd` e `villager.gd` não chamam `Sfx`.
9. **Sem prioridade no multijogador.** Ao esgotar as 24 vozes, `sfx.gd:233-237` rouba a que tocou mais tempo, sem olhar importância: o golpe de um estranho pode calar o dano que *você* levou. `MIN_GAP` é global por id (`sfx.gd:76`), então duas mordidas em jogadores diferentes no mesmo instante viram uma.
10. **Sem resposta ao estado.** Vida baixa, Exposto/Queimado, Carga cheia, combate começando: nada muda no mix.
11. **Música pensada só medieval.** `musica.py:53-56` (`ESTILO`) pede "acoustic period instruments"; nada da trincheira. Os ids de zona ainda são os nomes antigos (`orla_mata`, `mata_lobos`, `pinheiral_velho`, `musica.py:92-110`).

## 1. Overview

O som do Infinity Adventure conta a mesma história que a paleta: um mundo feudal de madeira, lã e pedra atravessado por ferro, lona e Corrente da Grande Guerra. Este GDD define (a) a identidade sonora; (b) um tocador de música por zona e período do dia, com camada de combate; (c) ambiências em camadas com eventos soltos; (d) um manifesto v2 de efeitos com camadas, variação de altura e volume, anti-repetição, prioridade e limite de instâncias; (e) o par sonoro **Graça × Carga**; (f) foley de passos por superfície e armadura; (g) mix e prioridades para várias pessoas na tela; (h) o briefing de prompts do ACE-Step 1.5 por faixa. Tudo segue gerado por código (`tools/audio/sfx.py`, `tools/audio/musica.py`), sem áudio de terceiros.

## 2. Player Fantasy

- **Pedravale** soa como um lugar que sobreviveu: alaúde e flauta, mas também manivela de poço, sino rachado, martelo do ferreiro. Seguro, cansado, humano.
- **Indo para leste**, o som fica mais seco e metálico: menos pássaros, mais vento nas cercas de espinho, metal solto batendo em estaca, um estrondo raro vindo do Campo de Cinzas. O jogador *ouve* que se aproxima do front antes de ver.
- **Quem tem Graça** soa limpo e consonante: vidro, sino, coro sem palavras. Nobre, fácil, um pouco frio.
- **Quem não tem Graça** soa sujo e de esforço: fôlego, fivela, placa rebitada; o circuito estala, chia e zumbe como arame no limite. Usar Carga deve dar poder *e* desconforto, e o corpo Exposto passa a soar diferente.
- **No combate**, cada golpe tem corpo: o swing, o contato e o peso dizem se acertou, em quê e quanto doeu.

## 3. Detailed Rules

### 3.1 Identidade e paleta
| Camada | Medieval (base) | Dieselpunk (acento) |
| --- | --- | --- |
| Instrumentos | alaúde, viela de roda, flauta de madeira, harpa, violoncelo, tambor de moldura, gaita de fole | caixa de marcha abafada, metal percutido (chapa, corrente), harmônio/órgão de palheta, drone grave de acumulador |
| Materiais de foley | couro, lã, madeira, pedra | placa rebitada, fivela de latão, lona molhada, cantil |
| Corrente | coro sem palavras, sino de vidro, harmônicos limpos (Graça) | estalo de arco, zumbido de 50–60 Hz, chiado de vapor (Carga/circuitos) |

Regra de dosagem *(Pergunta aberta P1)*: padrão do rascunho = **gradiente geográfico**. Vila e Campos 90% medieval; Orla 75%; Floresta das Bruxas 60%; Pinheiral das Cinzas e Mirante 40% medieval / 60% guerra.

### 3.2 Música
- Novo autoload `Musica` (cliente, só com visual, como `Sfx`), barramento `Musica`. Lê `musica_manifest.json`.
- Estado de música = `(zona, período, modo)`. Zona vem de `MapPalette.ZONE_NAMES`; período de `Atmosphere.day_phase()` pela **tabela única fase → período de `cenario-e-mapa.md` §3.6** (madrugada, manhã, tarde, crepúsculo, noite; a noite de regra é 0,55–0,95; revisão C26); este GDD não define fases próprias. Os períodos de transição usam a faixa de dia com filtro e volume -2 dB; noite usa a variante `_noite` se existir.
- **Pausas** *(Pergunta aberta P3)*: padrão = a faixa de exploração toca 1 volta e entra em silêncio por `SILENCIO_MIN–MAX`; troca de zona ou de período reinicia a música (com crossfade). Em combate e chefe não há pausa.
- **Combate**: entra quando o jogador local tem ≥1 inimigo com aggro nele por ≥1,5 s, ou recebe dano de inimigo; sai 6 s depois do último aggro/dano. Faixa `combate_<bioma>`. Entrada em 1,0 s, saída em 3,0 s.
- **Chefe** (`chefe_cinzento`): ativa por gatilho de arena; tem prioridade sobre combate.
- **Stingers** (não-loop) duckam a música -8 dB: `vitoria` (chefe morto), `derrota` (morte do jogador local), `evolucao` (classe escolhida). Level-up continua SFX.
- Taverna e interiores: zona própria por gatilho de área.

### 3.3 Ambiência em camadas
Cada zona × período tem: **cama** (loop OGG de 30–60 s, mono→estéreo largo), até 2 **camadas condicionais** (rio perto, vento alto no Mirante) e uma **lista de eventos soltos** tocados em posição aleatória ao redor do ouvinte (raio 8–20 m), com intervalo sorteado.
| Zona | Cama (dia / noite) | Eventos soltos |
| --- | --- | --- |
| Vila de Pedravale | vozes distantes, galinhas / grilos, cães | manivela do poço, martelo do ferreiro, sino rachado (hora cheia), carroça |
| Campos e Rio Claro | vento no trigo, água / sapos | moinho rangendo, corvos, peixe pulando |
| Orla das Raízes | pássaros, folhas / grilos, coruja | galho estalando, amuleto de galho batendo (madeira oca) |
| Floresta das Bruxas | folhagem densa, menos aves / insetos, uivo distante | lobo ao longe, sussurro de raízes (Clareira da Lua) |
| Pinheiral das Cinzas | vento seco, sem aves / silêncio quase total | metal solto em estaca, terra caindo em cratera, estrondo raro do Campo de Cinzas |
| Colinas do Norte | vento alto, pedras / vento frio | cascalho rolando, bandeira rasgada estalando |
Troca de zona com histerese (§4) e crossfade de 3 s; troca de período com crossfade de 20 s.

### 3.4 Efeitos: manifesto v2
Cada id ganha campos novos (todos opcionais, com padrão):
- `camadas`: lista de sub-sons tocados juntos, cada um com `arquivos`, `atraso_s`, `volume_db` (ex.: golpe = *swing* + *tinido de metal* + *pano/capote*).
- `vol_var` (dB, padrão 1,5), `pitch_var` (padrão 0,05; nunca 0 exceto stingers).
- `sem_repetir`: sorteio em saco (shuffle bag) por id, nunca o mesmo arquivo duas vezes seguidas.
- `prioridade` 0–4 (§3.8), `max_instancias` (padrão 4), `min_gap` (substitui `MIN_GAP_BY_ID`, e passa a valer **por fonte**, não global).
- Mínimo de arquivos: 4 para id de alta frequência (passos, golpes, acertos, dano), 3 para combate em geral, 2 para UI. A síntese em `sfx.py` gera variantes mudando seed e parâmetros.

### 3.5 Combate
- **Ataque por arma**, não por classe: um id `ataque_<arma>` para cada um dos 11 tipos de D15 (porrete, adagas, espada e escudo, machado, lança, arco, besta, cajado, cajado de folha, orbe, livro), agrupados por família de som para não gerar 11 sons: lâmina leve (adagas), lâmina pesada (espada, machado), contundente (porrete), haste (lança), corda (arco, besta), foco (cajado, cajado de folha, orbe, livro) (revisão C34). Skills com som próprio: Golpe firme (swing pesado), Giro, Golpe esmagador, Centelha, Alento, Rolamento (`rolamento`: capote + rolagem na terra + fivelas), Fôlego (`folego`: inspiração funda).
- **Acerto confirmado pelo servidor**: o som de contato só toca quando o servidor resolve o golpe (`server_apply_hit`), replicado no estado do alvo (seq de dano) em vez do timer cego de `player.gd:1758`. Até lá o cliente toca só o *swing*.
- **Material do alvo**: `acerto_pelo` (lobo, urso, javali), `acerto_carne` (coelho, veado), `acerto_placa` (futuro, humanos), `acerto_espirito`. Peso: camada grave extra se o golpe tirar ≥25% da vida do alvo ou for Brecha/Trinca (§4; o jogo não tem crítico aleatório, revisão C8).
- **Abate**: som de morte da criatura + `abate_confirma` curto (só para quem deu o golpe final).
- **Fauna**: cada espécie de `fauna.gd` com `alerta`, `ataque`, `dano`, `morte`; o aviso sonoro de ataque (telegrafia) toca **no início do preparo** (evento `windup_until`), não num tempo fixo; os tempos de preparo são de `bestiario-e-ecologia.md` §4 (revisão C2). Pet usa ids `pet_<espécie>_*` mais agudos/menos ameaçadores que os do lobo selvagem.

### 3.6 Graça × Carga *(Pergunta aberta P2)*
Padrão do rascunho: **contraste social explícito**.
- **Graça** (com Graça): magias em escala maior, ataque suave, cauda longa com reverberação de sala de pedra. Ids: `graca_centelha`, `graca_alento`, `graca_fogo`, `graca_luz`, `graca_sombra`. Nunca distorção.
- **Carga** (sem Graça): ganho de Carga = estalo seco curto (`carga_ganho`), altura sobe com o nível (§4); ao cruzar 20, 35 e 100 (custos de D24), clique de acumulador (`carga_pronta`). Circuito: `circuito_encaixe` (trava metálica), `circuito_lamina` (arco elétrico + swing), `circuito_descarga` (estouro com cauda de chiado), `circuito_vaso` (sopro de vapor + fôlego). Cristal: `cristal_absorver` (vidro trincando + zumbido que entra no corpo).
- **Exposição**: a cada uso de circuito, chiado agudo de 0,3 s (`exposicao_pulso`). **Exposto** (≥50): o pulso fica mais longo e ganha batimento. **Queimado** (100): ao levar dano, zumbido de ouvido de 1,5 s (`queima_zumbido`) e filtro passa-baixa breve. Tratar com a Curandeira Ilsa: `exposicao_tratar` (pano molhado + suspiro), nunca `pocao_beber`.

### 3.7 Foley de passos
- 5 superfícies, 5 ids: `passo_grama`, `passo_folhas` (FLORESTA), `passo_terra` (TRILHA), `passo_pedra`, `passo_agua`.
- Camada de armadura por corpo: sem Graça = `foley_placa` (chocalho de placas e fivelas, a cada 2 passos); com Graça = `foley_tecido`.
- Cadência pela velocidade real (§4), não por `STEP_INTERVAL` fixo; carga pesada (`load_ratio` > 0,8) acrescenta arrasto.
- Passos de outros jogadores: -6 dB e prioridade 4.

### 3.8 Mix e prioridades
Barramentos: `Master` ← `Musica`, `Ambiente`, `SFX` (← `SFX_Local`, `SFX_Outros`), `UI`. `SFX_Outros` recebe tudo que vem de outros jogadores e seus pets.
| Prioridade | O quê |
| --- | --- |
| 0 | dano no jogador local, morte local, aviso de ataque mirando você |
| 1 | seus ataques, acertos e skills; Carga/circuito/Exposição |
| 2 | criaturas em aggro com você; UI de erro |
| 3 | combate de outros jogadores, criaturas sem aggro |
| 4 | passos de outros, eventos soltos de ambiência |
- Voz nova rouba a de **menor prioridade** (empate: a mais avançada). Prioridade 0 nunca é roubada.
- Vozes 3D: 32; 2D: 8. Teto de instâncias por id e por prioridade 3–4: 3.
- Ducking: prioridade 0 abaixa `Musica` e `SFX_Outros` em -4 dB por 0,5 s. Vida baixa (entra abaixo de 25%, sai acima de 30%; limiar de UX F6, revisão C33): passa-baixa em `Ambiente` e `Musica` + batimento (`vida_baixa_pulso`) a cada 0,9 s.
- Alvos de nível: música -18 LUFS-I, cama de ambiência -26 LUFS-I, SFX pico -1 dBTP (mantém o formato do README: mono 44,1 kHz 16 bits; música em OGG estéreo).

### 3.9 UI
2+ variantes por id, `pitch_var` 0,03. Ids distintos para: `ui_missao_concluida`, `ui_livro_lido`, `ui_pet_domado`, `ui_moeda`, `ui_equipar_<metal|couro|tecido>`. Tom da UI: madeira e latão (clique de trava, papel), nada de bipe.

### 3.10 Briefing ACE-Step 1.5 (`tools/audio/musica.py`)
`ESTILO` novo: `"dark medieval fantasy game soundtrack, instrumental, no vocals, period acoustic instruments with sparse industrial war textures, muted and weathered, warm analog recording, seamless loop"`. Ids renomeados para as zonas novas. Prompts em inglês (o modelo entende melhor; não é texto do mundo).
| id | Zona / uso | Prompt (resumo) | BPM | Tom | Comp. | s |
| --- | --- | --- | --- | --- | --- | --- |
| menu | menu | slow solemn main theme, solo lute then low strings and distant muted horn, faint marching snare, nostalgic and weary | 72 | D min | 4 | 90 |
| vila_dia | Pedravale dia | gentle village theme, lute, recorder, hand drum, fiddle, warm, a little tired, simple folk melody | 92 | G maj | 3 | 120 |
| vila_noite | Pedravale noite | quiet night village, solo lute and soft harmonium drone, sparse, lullaby feeling | 64 | E min | 3 | 120 |
| taverna | taverna | rowdy tavern jig, fiddle, hurdy-gurdy, bodhran, tambourine, stomping | 120 | D maj | 6 | 90 |
| campos_rio | Campos e Rio Claro | pastoral fields, harp, wooden flute, soft strings, flowing, open sky | 84 | F maj | 4 | 120 |
| orla_raizes | Orla das Raízes | forest edge exploration, nylon guitar arpeggios, flute, light frame drum, wooden clicks, curious and wary | 88 | A min | 4 | 120 |
| floresta_bruxas | Floresta das Bruxas dia | dark folk forest, low cello ostinato, frame drum, hurdy-gurdy drone, distant horn, mysterious | 78 | E min | 4 | 120 |
| floresta_bruxas_noite | idem noite | eerie night forest, bowed psaltery, breathy wordless female hum, low drone, very sparse | 60 | E min | 4 | 120 |
| clareira_lua | Clareira da Lua | ritual circle, wooden flute, hand drum heartbeat, wordless choir, hypnotic and calm | 70 | D dor | 4 | 90 |
| pinheiral_cinzas | Pinheiral das Cinzas | desolate burned forest, low strings, harmonium drone, struck metal plate, slow muffled war drum, grief | 62 | C min | 4 | 120 |
| colinas_mirante | Colinas e Mirante | highland hills, bagpipe drone, low drums, anvil hits, wind, distant military bugle echo | 96 | B min | 4 | 120 |
| combate_campos | combate (oeste) | tense skirmish, driving frame drums, staccato fiddle and cello, short brass stabs | 140 | D min | 4 | 90 |
| combate_leste | combate (floresta/leste) | brutal battle, war drums and marching snare, staccato low strings, metallic percussion, horns | 150 | E min | 4 | 90 |
| chefe_cinzento | Cinzento | epic boss, timpani and taiko, low brass, dissonant strings, clanking chains, industrial hits, grim | 138 | C min | 4 | 120 |
| vitoria | jingle | short victory fanfare, trumpets, timpani, ends on a weary major chord | 120 | C maj | 4 | 12 |
| derrota | jingle | short somber motif, solo cello and harp, distant bell | 66 | A min | 4 | 12 |
| evolucao | jingle | short rising motif, strings swell, horn call, hopeful | 90 | D maj | 4 | 15 |
Seeds seguem o esquema atual (`1101`, `1201`...) com uma faixa nova por centena. Faixas de combate usam tom relativo ao bioma para o crossfade não soar errado.

## 4. Formulas

- Variação: `pitch = 1 + U(-pitch_var, pitch_var)`; `vol_db = base + U(-vol_var, vol_var) + offset`. *(provisório)*
- Peso do acerto: `peso = clamp(dano / vida_max_alvo, 0, 1)`; `vol_contato = -6 + 6 * peso` dB; camada grave se `peso >= 0,25` ou Brecha/Trinca; `pitch_contato -= 0,08 * peso`. *(provisório)*
- Carga: `pitch_carga_ganho = 0,8 + 0,4 * (carga / 100)`. *(provisório)*
- Cadência: `intervalo_passo = 0,34 * (vel_base / max(vel_atual, 0,1))`, limitada a [0,22; 0,6] s; com `load_ratio > 0,8`, ×1,15. *(provisório)*
- Vida baixa: se `hp_ratio < 0,3`, `corte_hz = lerp(1200, 20000, hp_ratio / 0,3)`. *(provisório)*
- Silêncio entre voltas: `SILENCIO = U(60, 150)` s; à noite ×1,5. *(provisório)*
- Histerese de zona: troca só depois de 1,5 s dentro da nova zona ou 2 m além da fronteira. *(provisório)*
- Eventos soltos: intervalo `U(6, 18)` s por zona, sem o mesmo evento duas vezes seguidas. *(provisório)*

## 5. Edge Cases

- **Servidor dedicado / testes headless**: `Musica` e `Sfx` não fazem nada sem visual (mantém `World.visuals_enabled()`); `stop_all()` também para música.
- **Muitos jogadores no mesmo ponto**: teto por id e por prioridade; prioridade 0 do jogador local nunca é roubada.
- **Fronteira de zona** (correr em zigue-zague): histerese evita ping-pong de música e ambiência.
- **Morte durante combate**: stinger `derrota` corta o combate; ao renascer na vila, música da vila começa já em volume cheio após 1 s (sem crossfade do combate).
- **Combate de outro jogador perto**: não liga a música de combate (só aggro/dano no jogador local).
- **Arquivo de música ausente** (ACE-Step ainda não rodou): aviso único e silêncio; o jogo segue.
- **Período muda durante combate**: aplica só quando o combate termina.
- **Pet morde lobo**: ids do pet são distintos para o jogador saber que o aliado agiu.
- **Cue do servidor atrasado**: o swing toca localmente na hora; o contato chega com a confirmação (latência aceitável até 150 ms; acima, descarta o contato).
- **Com Graça tentando usar circuito**: `ui_erro` normal, sem som de Carga.

## 6. Dependencies

- `src/autoload/sfx.gd` (manifesto v2, prioridade, instâncias, shuffle bag), novo autoload `Musica`.
- `src/client/client_main.gd` (zona via `MapPalette.ZONE_NAMES` em vez de `FOREST_START_X`), `src/client/atmosphere.gd` (`day_phase`), `day_clock.gd`.
- `src/entities/player.gd` (cues distintos, acerto confirmado, foley), `wolf.gd`, `animal.gd`, `pet.gd`, `spirit.gd`, `trap.gd`, `villager.gd`.
- `src/shared/circuits.gd`, `exposure.gd`, `fauna.gd`, `world_layout.gd` (Ground).
- `tools/audio/sfx.py`, `tools/audio/musica.py`, `assets/audio/README.md` (contrato v2).
- Decisões D21, D22, D24, D25 e regiao-inicial §0. Arte: paleta e classes sociais do `GUIA_DE_ESTILO.md`.

## 7. Tuning Knobs

Todos em dados (manifesto ou `assets/audio/mix.json`):
`vol_var`, `pitch_var`, `max_instancias`, `min_gap` por id · vozes 3D/2D (32/8) · `UNIT_SIZE`, `MAX_DISTANCE` · ducking (-4 dB/0,5 s) · limiar de vida baixa (lido de UX F6: entra 0,25, sai 0,3) · silêncio entre voltas (60–150 s) · histerese (1,5 s/2 m) · tempos de crossfade (combate 1,0/3,0 s; zona 3 s; período 20 s) · atraso de saída do combate (6 s) · limiares de Carga (20/35/100) · intervalo de eventos soltos (6–18 s) · dosagem medieval/guerra por zona (§3.1) · volume de `SFX_Outros` (-6 dB).

## 8. Acceptance Criteria

1. Com ≥2 arquivos, nenhum id toca o mesmo arquivo duas vezes seguidas em 200 disparos (teste unitário do sorteio).
2. Nenhum id de efeito tem `pitch_var` 0 exceto stingers; ids de alta frequência têm ≥4 arquivos (checagem do manifesto).
3. Cada `Ground` toca um id diferente; cada ação listada em §0 itens 5–6 toca um id próprio (nenhum `pocao_beber`/`level_up`/`passo_trilha` emprestado).
4. Ao cruzar de Pedravale para a Orla das Raízes, música e ambiência trocam em ≤ 4,5 s; zigue-zague na fronteira por 10 s não causa mais de uma troca.
5. Às 22:00 do relógio do jogo, a vila toca `vila_noite` e a cama noturna.
6. Com 8 jogadores lutando no mesmo ponto (teste de carga local), o dano no jogador local toca 100% das vezes.
7. `ataque_acerto`/`acerto_*` só toca em golpe confirmado pelo servidor; ataque no vazio toca só o swing.
8. Teste cego: 9 de 10 ouvintes distinguem som de Graça de som de Carga.
9. Músicas medidas em -18 ± 1 LUFS-I e efeitos com pico ≤ -1 dBTP (script em `tools/audio/`).
10. Servidor dedicado e testes headless continuam sem nenhum `AudioStreamPlayer` criado.
11. Evidência: gravação curta (vídeo com áudio) de vila→floresta, combate e noite em `production/qa/evidence/`.

## Perguntas abertas

- **P1** Quanto de guerra/dieselpunk na música e no som? Padrão: gradiente geográfico (vila medieval, leste industrial).
- **P2** Graça e Carga: contraste social explícito (limpo × sujo)? Padrão: sim.
- **P3** Música contínua ou com silêncios? Padrão: uma volta e silêncio de 60–150 s na exploração; contínua em combate.
