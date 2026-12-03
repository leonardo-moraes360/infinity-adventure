---
title: Som, música e ambiência
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: audio-director
fontes: src/autoload/sfx.gd, assets/audio/README.md, assets/audio/sfx_manifest.json, tools/audio/sfx.py, tools/audio/musica.py, docs/design/sistemas-de-personagem.md (D21–D25), docs/design/regiao-inicial.md §0, docs/arte/GUIA_DE_ESTILO.md, design/gdd/cenario-e-mapa.md §3.7/§4.4 (clima), design/gdd/bestiario-e-ecologia.md §3.6/§3.8, decisões de visão V2, V3, V5, V6, V9, V11, V12 (Leonardo, 2026-12-03)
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

- **Pedravale** soa como um lugar que sobreviveu: alaúde e flauta, mas também manivela de poço, sino rachado, martelo do ferreiro, e os remendos de sucata (chapa de trincheira pregada num telhado batendo no vento). Quase intacta, mas já remendada. Seguro, cansado, humano.
- **Indo para leste**, o som fica mais seco e metálico: menos pássaros, mais vento nas cercas de espinho, metal solto batendo em estaca, um estrondo raro vindo do Campo de Cinzas. O jogador *ouve* que se aproxima do front antes de ver.
- **Quem tem Graça** soa limpo e consonante: vidro, sino, coro sem palavras. Nobre, fácil, um pouco frio.
- **Quem não tem Graça** soa sujo e de esforço: fôlego, fivela, placa rebitada; o circuito estala, chia e zumbe como arame no limite. Usar Carga deve dar poder *e* desconforto, e o corpo Exposto passa a soar diferente. O golpe sai na hora, e a respiração conta quanto fôlego ainda resta.
- **No combate**, cada golpe tem corpo: a antecipação, o swing, o contato e o peso dizem o que vem, se acertou, em quê e quanto doeu. A animação é cartum (V9); o som exagera junto, mas com materiais do mundo, nunca com brinquedo.
- **O tempo avisa antes de virar**: um trovão longe, o vento mudando de voz. Quem escuta se prepara para a chuva ou a névoa que vai pesar na luta.
- **Diante de um rendido**, o som some quase todo: a música abaixa, sobra o fôlego dele. A escolha de matar ou poupar pesa porque o mix dá espaço a ela.

## 3. Detailed Rules

### 3.1 Identidade e paleta
| Camada | Medieval (base) | Dieselpunk (acento) |
| --- | --- | --- |
| Instrumentos | alaúde, viela de roda, flauta de madeira, harpa, violoncelo, tambor de moldura, gaita de fole | caixa de marcha abafada, metal percutido (chapa, corrente), harmônio/órgão de palheta, drone grave de acumulador |
| Materiais de foley | couro, lã, madeira, pedra | placa rebitada, fivela de latão, lona molhada, cantil |
| Corrente | coro sem palavras, sino de vidro, harmônicos limpos (Graça) | estalo de arco, zumbido de 50–60 Hz, chiado de vapor (Carga/circuitos) |

Regra de dosagem. **Decidido (Leonardo, 2026-12-03, V2):** guerra em **gradiente**. A vila fica quase intacta, mas remendada com sucata; rumo ao leste entram mais metal, trincheira e caixa de marcha. Dosagem (medieval / guerra, medida como fração dos elementos da música e dos eventos soltos de cada zona): Vila e Campos 90/10; Orla 75/25; Floresta das Bruxas 60/40; Pinheiral das Cinzas e Mirante 40/60. O "10" da vila é **sucata**, não tropa: chapa remendada no vento, balde de capacete, ferro de trincheira virado ferramenta; caixa de marcha só a partir da Floresta. A cama de ambiência segue a `cicatriz(t)` de `cenario-e-mapa.md` §4.2 (fórmula em §4), para o gradiente ser contínuo dentro de uma zona.

### 3.2 Música
- Novo autoload `Musica` (cliente, só com visual, como `Sfx`), barramento `Musica`. Lê `musica_manifest.json`.
- Estado de música = `(zona, período, modo)`. Zona vem de `MapPalette.ZONE_NAMES`; período de `Atmosphere.day_phase()` pela **tabela única fase → período de `cenario-e-mapa.md` §3.6** (madrugada, manhã, tarde, crepúsculo, noite; a noite de regra é 0,55–0,95; revisão C26); este GDD não define fases próprias. Os períodos de transição usam a faixa de dia com filtro e volume -2 dB; noite usa a variante `_noite` se existir.
- **Pausas. Decidido (Leonardo, 2026-12-03, V11):** a faixa de exploração toca **1 volta** e entra em silêncio por 60–150 s (1–2,5 min); troca de zona ou de período reinicia a música (com crossfade). Em combate e chefe a música é **contínua** (loop sem pausa). Durante o silêncio, a ambiência e o clima (§3.3, §3.11) carregam a cena; nenhum outro sistema preenche o silêncio com música.
- **Combate**: entra quando o jogador local tem ≥1 inimigo com aggro nele por ≥1,5 s, ou recebe dano de inimigo; sai 6 s depois do último aggro/dano. Faixa `combate_<bioma>`. Entrada em 1,0 s, saída em 3,0 s.
- **Chefe** (`chefe_cinzento`): ativa por gatilho de arena; tem prioridade sobre combate.
- **Stingers** (não-loop) duckam a música -8 dB: `vitoria` (chefe morto), `derrota` (morte do jogador local), `evolucao` (classe escolhida). Level-up continua SFX.
- Taverna e interiores: zona própria por gatilho de área.

### 3.3 Ambiência em camadas
Cada zona × período tem: **cama** (loop OGG de 30–60 s, mono→estéreo largo), até 2 **camadas condicionais** (rio perto, vento alto no Mirante) e uma **lista de eventos soltos** tocados em posição aleatória ao redor do ouvinte (raio 8–20 m), com intervalo sorteado.
| Zona | Cama (dia / noite) | Eventos soltos |
| --- | --- | --- |
| Vila de Pedravale | vozes distantes, galinhas / grilos, cães | manivela do poço, martelo do ferreiro, sino rachado (hora cheia), carroça, chapa de sucata batendo no vento (V2) |
| Campos e Rio Claro | vento no trigo, água / sapos | moinho rangendo, corvos, peixe pulando |
| Orla das Raízes | pássaros, folhas / grilos, coruja | galho estalando, amuleto de galho batendo (madeira oca) |
| Floresta das Bruxas | folhagem densa, menos aves / insetos, uivo distante | lobo ao longe, sussurro de raízes (Clareira da Lua) |
| Pinheiral das Cinzas | vento seco, sem aves / silêncio quase total | metal solto em estaca, terra caindo em cratera, caixa de marcha abafada ao longe, estrondo raro do Campo de Cinzas |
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
- **Fauna**: cada espécie de `fauna.gd` com `alerta`, `ataque`, `dano`, `morte`; o aviso sonoro de ataque (telegrafia) toca **no início do preparo** (evento `windup_until`), não num tempo fixo; os tempos de preparo são de `bestiario-e-ecologia.md` §4 (revisão C2). Pet usa ids `pet_<espécie>_*` (lista de sons em `pets.md` §3.2) mais agudos/menos ameaçadores que os do lobo selvagem.
- **Antecipação e whoosh (V9, animação cartum).** Todo ataque com quadro de antecipação na animação ganha um cue `antecipa_<familia>` (tecido esticando, couro rangendo, inspiração curta; com Graça, o tom de vidro de §3.6), disparado **no primeiro quadro da antecipação** e cortado se o ataque for cancelado. O swing (`ataque_<familia>`) é sincronizado ao quadro de maior estiramento, não ao início do ataque, e fica **mais marcado** que na rodada 1: whoosh com cauda de 0,15–0,25 s e +3 dB em relação ao corpo do golpe. O impacto ganha um transiente "squash" de 30–60 ms junto do hit-stop (fórmula de hit-stop de `habilidades-e-efeitos.md`; o som não a redefine). Exagero só com materiais do mundo (tecido, couro, madeira, metal, ar): **proibidos** apito de êmbolo, boing, buzina de brinquedo.
- **Tempo do golpe pela Graça (V3).** Sem Graça o ataque sai na hora: não há `antecipa_*` de preparo, só o grunhido de esforço junto do swing; à medida que a estamina cai, a respiração entre golpes fica audível (`folego_ofegar`, 3 níveis: estamina < 50%, < 25%, Exausto), prioridade 1, só para o jogador local. Com Graça há preparo curto: o `antecipa_graca` sobe de altura durante todo o preparo e termina no golpe, o que torna o preparo legível para quem está em volta.
- **Rendição (V5). Decidido (Leonardo, 2026-12-03):** goblin, orc ou bruxa hostil a 0 de vida **se rende** e o jogador **decide** matar ou poupar. Sons:
  - `rendicao` (arma caindo no chão + fôlego ofegante + voz curta sem palavra), 3D, prioridade 1 para quem o derrubou e 3 para os outros; substitui o som de morte e o `abate_confirma`.
  - Enquanto o rendido espera a escolha: música (inclusive a de combate) e `SFX_Outros` duckam -10 dB, ambiência -4 dB; sobra um loop de respiração do rendido (`rendido_respira`). O combate do jogador local termina para efeito de música (§3.2) mesmo com o rendido no aggro.
  - `poupar`: passos se afastando + um "obrigado" sem palavra; volta do mix em 2 s.
  - `executar` (**Decidido, Leonardo 2026-12-03:** "soa aguda e alta, seguida de um silêncio sepulcral"): golpe agudo e alto, um estalo metálico ou um grito cortado, acima do golpe comum (+4 dB) e **sem** camada grave nem `abate_confirma`. Depois vem um silêncio sepulcral de 3 s *(provisório)*: a música e as ambiências não prioritárias (pássaros, vento, insetos) caem a −30 dB num raio de 15 m, e só os sons de prioridade 0–2 continuam. Depois o som volta em 2 s. Matar um rendido nunca soa como vitória.
  - Se outro inimigo der aggro durante a escolha, o ducking cai na hora e a música de combate volta.
- **Autômatos que travam na Graça (V6). Decidido (Leonardo, 2026-12-03):** autômatos atacam primeiro quem tem Graça. O som é a contrapartida que impede isso de virar punição cega:
  - `automato_trava`: quando um autômato escolhe ou troca de alvo, toca um tom de ressonância (um diapasão de vidro desafinado contra um relé batendo) **antes** do primeiro ataque, com antecedência mínima de 0,8 s (tempo de aviso, §4). Para o jogador travado: 2D, prioridade 0, nunca roubado; para os outros: 3D, prioridade 2 (o grupo ouve quem virou alvo e pode tirar o aggro).
  - Ao trocar de um alvo com Graça para um sem Graça (por dano recebido, distância ou morte do alvo), toca `automato_destrava` (relé soltando) para o alvo antigo e um `automato_trava` normal para o novo. O sem Graça recebe o mesmo aviso e o mesmo tempo, nada a mais e nada a menos.
  - O corpo do autômato soa como **Carga** (sujo, relé, chiado, motor de passo), nunca com a assinatura limpa da Graça; só o cue de trava usa o vidro, porque é a Graça do alvo que ele "sente".

### 3.6 Graça × Carga
**Decidido (Leonardo, 2026-12-03, V3):** **contraste social explícito**, e ele aparece em tudo: **a Graça soa limpa e a Carga soa suja**. Vale para magias, armas, passos (§3.7), antecipação (§3.5), UI de equipar e o cue dos autômatos. Regra de checagem: nenhum id `graca_*` ou `antecipa_graca` tem distorção, ruído de banda larga acima de -30 dB relativo ao pico, nem batimento; todo id `carga_*`, `circuito_*`, `exposicao_*` e `queima_*` tem pelo menos uma dessas três coisas. (A desconfiança educada da vila diante da Graça é fala e reputação, dono `npcs`; o som não ganha cue próprio para ela.)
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
| 0 | dano no jogador local, morte local, aviso de ataque mirando você, `automato_trava` em você |
| 1 | seus ataques, antecipações, acertos e skills; `folego_ofegar`; Carga/circuito/Exposição; `rendicao` do inimigo que você derrubou |
| 2 | criaturas em aggro com você; `automato_trava` em aliado; `clima_aviso_*`; UI de erro |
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

### 3.11 Clima (V12)
**Decidido (Leonardo, 2026-12-03, V12):** o clima **também afeta o combate** (visão, estamina etc.). Os efeitos e números de jogo são de `cenario-e-mapa.md` §3.7 (dono do clima); este GDD só define o som, que tem duas funções: dar corpo ao clima e **avisar** a mudança antes que ela pese na luta.
- **Camadas** (somadas à cama da zona, barramento `Ambiente`, sub-barramento `Clima`):
  | Estado (`cenario-e-mapa` §3.7) | Camada | Efeito no mix |
  | --- | --- | --- |
  | `limpo`, `nublado` | nenhuma (nublado: -2 dB nos pássaros) | — |
  | `garoa` | chuva fina em folha/lona/telha conforme a zona | — |
  | `chuva` | chuva forte + escorrer de calha; trovão como evento solto (U(20, 60) s) | eventos soltos de ambiência -6 dB; **passos e golpes de outros a mais de 12 m caem -4 dB** (a chuva cobre); prioridade 0–2 do local intocada |
  | `vento` | rajadas com envelope lento, assobio em cerca/arame no leste | eventos soltos de ambiência deslocados para o lado do vento |
  | `neblina` | cama abafada (passa-baixa 3 kHz na cama, não nos SFX), gotas pingando | cues de alerta/aviso de inimigos ganham +3 dB e +25% de `MAX_DISTANCE`: quando a visão cai, o ouvido compensa |
  | `cinza` | chiado seco de cinza caindo, vento baixo | igual a `vento`, sem pássaros |
- **Regra de legibilidade:** nenhum clima abaixa ou mascara som de prioridade 0–2 do jogador local. A camada de clima sofre ducking de -6 dB por 0,3 s sob qualquer prioridade 0 (sidechain).
- **Aviso de mudança** (`clima_aviso_<estado>`): como o clima é determinístico (`cenario-e-mapa` §4.4), o cliente sabe o estado da próxima janela. `T_AVISO_CLIMA` antes da virada, se o próximo estado **tiver efeito de combate** e for diferente do atual, toca um evento diegético 3D distante: `chuva`/`garoa` = trovão longe; `neblina` = vento cessando + gota; `vento` = rajada assobiando; `cinza` = estrondo abafado do leste. Só um aviso por janela; nada de bipe de UI. Prioridade 2 (não some no meio do combate). Mudança para `limpo` não tem aviso, só a transição de `T_TRANSICAO`.
- **Transição:** crossfade da camada igual a `T_TRANSICAO` de `cenario-e-mapa` (60 s padrão).
- **Música:** o clima não troca a faixa; com `chuva` ou `neblina` a música de exploração ganha passa-baixa leve (corte 8 kHz). Interiores (taverna) recebem só a chuva no telhado, -12 dB.

## 4. Formulas

- Variação: `pitch = 1 + U(-pitch_var, pitch_var)`; `vol_db = base + U(-vol_var, vol_var) + offset`. *(provisório)* Faixa: pitch em [1 − pitch_var, 1 + pitch_var]. Ex.: `pitch_var` 0,05, U = 0,02 → 1,02; base -6, U = -1, offset 0 → -7 dB.
- Peso do acerto: `peso = clamp(dano / vida_max_alvo, 0, 1)`; `vol_contato = -6 + 6 * peso` dB; camada grave se `peso >= 0,25` ou Brecha/Trinca; `pitch_contato -= 0,08 * peso`. *(provisório)* Faixa: -6 a 0 dB; pitch -0,08 a 0. Ex.: 30 de dano em 120 de vida → 0,25 → -4,5 dB, camada grave, pitch -0,02.
- Carga: `pitch_carga_ganho = 0,8 + 0,4 * (carga / 100)`. *(provisório)* Faixa 0,8–1,2. Ex.: carga 50 → 1,0.
- Cadência: `intervalo_passo = 0,34 * (vel_base / max(vel_atual, 0,1))`, limitada a [0,22; 0,6] s; com `load_ratio > 0,8`, ×1,15. *(provisório)* Ex.: vel_base 5, vel_atual 4 → 0,425 s; com load_ratio 0,9 → 0,489 s.
- Vida baixa: se `hp_ratio < 0,3`, `corte_hz = lerp(1200, 20000, hp_ratio / 0,3)`. *(provisório)* Faixa 1 200–20 000 Hz. Ex.: hp_ratio 0,15 → 10 600 Hz.
- Silêncio entre voltas (V11): `SILENCIO = U(60, 150)` s, sem multiplicador noturno (a rodada 1 tinha ×1,5 à noite, o que passava dos 2,5 min decididos). Ex.: `U` = 0,4 → 60 + 0,4 × 90 = 96 s.
- Dosagem de guerra na cama (V2): `mix_guerra = clamp(dose_zona + 0,5 * cicatriz(t), 0, 0,8)`, com `dose_zona` = fração de guerra de §3.1 (0,1 a 0,6) e `cicatriz(t)` de `cenario-e-mapa` §4.2 (0–1). Volume da camada de guerra = `-24 + 12 * mix_guerra` dB; peso de sorteio dos eventos soltos de guerra = `mix_guerra`. Ex.: Floresta (0,4) num tile com cicatriz 0,1 → 0,45 → camada a -18,6 dB. *(provisório)*
- Antecipação (V9): `antecipa` dispara em `t0` = primeiro quadro de antecipação; swing em `t0 + duracao_antecipacao` (dado da animação). Com Graça, `pitch_antecipa = 1,0 + 0,25 * (t / preparo)` para `t` ∈ [0, preparo]. *(provisório)* Faixa 1,0–1,25. Ex.: preparo 0,6 s, t = 0,3 → 1,125.
- Aviso de autômato (V6): `aviso = max(0,8, preparo_ataque)` s entre `automato_trava` e o primeiro golpe; se o autômato estiver pronto para atacar antes disso, **espera** (a regra é do bestiário; o som pede o mínimo). *(provisório)* Faixa ≥ 0,8 s. Ex.: preparo 0,5 → 0,8 s; preparo 1,2 → 1,2 s.
- Aviso de clima (V12): toca em `inicio_proxima_janela - T_AVISO_CLIMA`, `T_AVISO_CLIMA` = `T_AVISO` de `cenario-e-mapa.md` §7 (60 s; dono do valor), sempre ≤ `JANELA_CLIMA`. *(provisório)* Ex.: janela nova em t = 1 800 s → aviso em 1 740 s.
- Neblina: `alcance_alerta = MAX_DISTANCE * 1,25`, `vol_alerta += 3` dB. Chuva: `vol_outros_longe -= 4` dB se distância > 12 m. *(provisório)* Ex.: MAX_DISTANCE 40 m (ilustrativo) → 50 m; alerta a -10 dB → -7 dB. Chuva: golpe alheio a 15 m e -8 dB → -12 dB; a 10 m, sem mudança.
- Histerese de zona: troca só depois de 1,5 s dentro da nova zona ou 2 m além da fronteira. *(provisório)* Ex.: 1,0 s e 1,5 m dentro → não troca; 1,6 s → troca.
- Eventos soltos: intervalo `U(6, 18)` s por zona, sem o mesmo evento duas vezes seguidas. *(provisório)* Faixa 6–18 s. Ex.: U = 0,5 → 12 s.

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
- **Ataque cancelado na antecipação** (V9): o `antecipa_*` é cortado com fade de 40 ms; nenhum swing toca.
- **Dois rendidos ao mesmo tempo** (V5): um só ducking (não soma); cada rendido tem seu `rendido_respira`, máximo 2 instâncias. O ducking termina quando o último for resolvido ou sair de 15 m.
- **Rendido derrubado por outro jogador**: o ducking e a prioridade 1 valem só para quem o derrubou; para os outros, `rendicao` é prioridade 3 e não há ducking.
- **Vários autômatos travando no mesmo jogador no mesmo instante** (V6): um único `automato_trava` 2D por jogador a cada 0,5 s, com camada extra de relé por autômato a mais (máx. 3); o aviso de cada um continua respeitando o mínimo de §4.
- **Grupo sem ninguém com Graça** (V6): os autômatos travam em quem a regra do bestiário mandar; o cue é idêntico.
- **Mudança de clima durante combate ou chefe** (V12): o aviso toca normalmente (prioridade 2); a camada entra no mesmo `T_TRANSICAO`. Arena do chefe com clima fixo por roteiro: sem aviso.
- **Fronteira com climas diferentes**: vale o estado da zona de maior peso (`cenario-e-mapa` §4.4); a camada segue a mesma histerese da zona (§4).
- **Interior** (taverna): sem aviso de clima; chuva só no telhado.

## 6. Dependencies

- `src/autoload/sfx.gd` (manifesto v2, prioridade, instâncias, shuffle bag), novo autoload `Musica`.
- `src/client/client_main.gd` (zona via `MapPalette.ZONE_NAMES` em vez de `FOREST_START_X`), `src/client/atmosphere.gd` (`day_phase`), `day_clock.gd`.
- `src/entities/player.gd` (cues distintos, acerto confirmado, foley), `wolf.gd`, `animal.gd`, `pet.gd`, `spirit.gd`, `trap.gd`, `villager.gd`.
- `src/shared/circuits.gd`, `exposure.gd`, `fauna.gd`, `world_layout.gd` (Ground).
- `tools/audio/sfx.py`, `tools/audio/musica.py`, `assets/audio/README.md` (contrato v2).
- Decisões D21, D22, D24, D25 e regiao-inicial §0. Arte: paleta e classes sociais do `GUIA_DE_ESTILO.md`.
- `design/gdd/cenario-e-mapa.md` §3.7/§4.4: estado de clima atual **e o da próxima janela** (função pública consultável pelo cliente), `T_TRANSICAO`, `cicatriz(t)`. Efeitos de combate do clima são de lá (V12).
- `design/gdd/bestiario-e-ecologia.md` §3.6/§3.8: evento de troca de alvo dos autômatos (V6) e estado "rendido aguardando escolha" com resultado poupar/executar (V5).
- `design/gdd/personagens-e-animacao.md` (animação, V9): o evento de "primeiro quadro de antecipação" e o quadro de maior estiramento por ataque.
- `design/gdd/classes.md`: estamina e Exausto (respiração do sem Graça, V3); preparo com Graça.
- `design/gdd/oficios-e-producao.md`: cue da fisgada e do achado.
- `design/gdd/pets.md` §3.2: ids `pet_<espécie>_*` e lista de sons por humor e gesto.

## 7. Tuning Knobs

Todos em dados (manifesto ou `assets/audio/mix.json`):

| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| `vol_var`, `pitch_var` por id | manifesto | 0–3 dB, 0–0,1 | quanto repetições soam iguais |
| `max_instancias`, `min_gap` por id | manifesto | 1–8, 0,03–0,2 s | empilhamento e ruído em luta cheia |
| vozes 3D/2D | 32/8 | 24–48 / 6–12 | sons cortados × custo de CPU |
| `UNIT_SIZE`, `MAX_DISTANCE` | manifesto | ±25% | a que distância se ouve o mundo |
| ducking | -4 dB / 0,5 s | -2 a -8 dB / 0,3–1 s | destaque do som prioritário |
| limiar de vida baixa | entra 0,25, sai 0,3 (UX F6, dono) | — | quando o filtro de perigo liga |
| silêncio entre voltas | 60–150 s | 45–180 s | cansaço × ausência de música |
| histerese | 1,5 s / 2 m | 1–3 s / 1–4 m | ping-pong na fronteira |
| crossfades | combate 1,0/3,0 s; zona 3 s; período 20 s | ×0,5–×2 | suavidade das trocas |
| atraso de saída do combate | 6 s | 4–10 s | música de combate "grudando" ou cortando cedo |
| limiares de Carga | 20/35/100 | ±10 (ordem mantida) | quando o som de Carga muda de estágio |
| eventos soltos | 6–18 s | mín. 4, máx. 30 s | densidade da ambiência |
| dosagem medieval/guerra por zona | §3.1 | 0,1–0,6 | quanto a guerra se ouve na cama |
| volume de `SFX_Outros` | -6 dB | -3 a -10 dB | destaque do jogador local sobre os outros |

Novos na rodada 2 (faixa segura → o que afeta):
| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| `whoosh_ganho_db` | +3 | 0 a +6 | quão cartum soa o golpe (V9); acima de +6 encobre o contato |
| `ducking_rendicao_db` (música / `SFX_Outros` / ambiência) | -10 / -10 / -4 | -6 a -18 | peso dramático da escolha (V5) |
| `silencio_pos_execucao_s` | 3 | 2–5 | quanto a execução "pesa" (silêncio sepulcral) |
| `aviso_automato_min_s` | 0,8 | 0,6–1,5 | justiça do V6 para quem tem Graça; abaixo de 0,6 vira punição sem reação |
| `T_AVISO_CLIMA` | 60 s (valor de `cenario-e-mapa.md`, dono do clima; não ajustar aqui) | — | tempo para se preparar ao clima (V12) |
| `neblina_alerta_db` / `neblina_alcance` | +3 / ×1,25 | 0 a +6 / ×1,0–1,5 | compensação auditiva da visão curta |
| `chuva_outros_db` / distância | -4 / 12 m | 0 a -8 / 8–20 m | quanto a chuva esconde o combate alheio |
| `folego_ofegar` limiares | 50% / 25% / Exausto | ±10 pp | quando o sem Graça ouve o cansaço |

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
11. Evidência: gravação curta (vídeo com áudio) de vila→floresta, combate, noite, uma mudança de clima e uma rendição em `production/qa/evidence/`.
12. (V11) Em 10 voltas de exploração, todo silêncio medido fica entre 60 e 150 s, de dia e de noite; em combate não há silêncio maior que 0,5 s entre loops.
13. (V3) Checagem do manifesto/espectro: nenhum id `graca_*`/`antecipa_graca` tem distorção, ruído > -30 dB rel. ao pico ou batimento; todo id `carga_*`/`circuito_*`/`exposicao_*`/`queima_*` tem pelo menos um (script em `tools/audio/`).
14. (V9) Em gravação quadro a quadro de cada família de arma, `antecipa_*` começa no primeiro quadro de antecipação (±1 quadro) e o swing no quadro de maior estiramento (±1 quadro); nenhum id contém os sons proibidos de §3.5 (lista de ids revisada pelo audio-director).
15. (V5) Ao render um inimigo: `rendicao` toca, `abate_confirma` não toca, a música cai -10 dB ±1 até a escolha; `executar` é agudo, toca +4 dB ±1 acima do golpe comum e não tem camada grave. Depois vem ≥3 s de silêncio de música e ambiência (−30 dB) num raio de 15 m, enquanto os sons de prioridade 0–2 continuam audíveis.
16. (V6) Em 20 travamentos de autômato (10 em alvo com Graça, 10 sem), `automato_trava` toca em 100% dos casos ≥0,8 s antes do primeiro golpe, com o mesmo som e tempo para os dois grupos.
17. (V12) Com `--clima=` e relógio forçado, a virada para `chuva` ou `neblina` é precedida pelo `clima_aviso_*` correto `T_AVISO` ± 1 s antes (60 s no padrão de `cenario-e-mapa.md`); virada para `limpo` não toca aviso; sob chuva forte o dano no jogador local continua tocando 100% das vezes (mesmo teste de carga do item 6).

## Perguntas abertas

- **P1** ~~Quanto de guerra~~ **Decidido (Leonardo, 2026-12-03, V2):** gradiente; vila remendada com sucata, leste com metal/trincheira/caixa de marcha (§3.1).
- **P2** ~~Graça × Carga~~ **Decidido (Leonardo, 2026-12-03, V3):** Graça limpa, Carga suja, em tudo (§3.6).
- **P3** ~~Silêncios~~ **Decidido (Leonardo, 2026-12-03, V11):** uma volta e 1–2,5 min de silêncio; contínua em combate (§3.2).
- **P4. Quão cartum é o som do golpe (V9).** **Decidido (Leonardo, 2026-12-03; V29):** exagero moderado, só com materiais do mundo, whoosh +3 dB. Sons de brinquedo ficam fora.
- **P5 — Decidido (Leonardo, 2026-12-03; V23):** a execução de um rendido soa aguda e alta, seguida de um silêncio sepulcral (§3.5).
- **Decididas em outras áreas (Leonardo, 2026-12-03; V8, V19, V20, V21):** armas de fogo raras, só de oficiais/front, o jogador não usa — o som prevê só `tiro_distante` como evento solto do leste, sem id de arma do jogador; Marta (V21 corrigida em 2026-12-03: lobos jovens na Orla, D26 sem emenda) usa os ids de fauna existentes do lobo; tempo até o nível 15 (10 h, V19 corrigida em 2026-12-03) não afeta este GDD. V8 (cura da Queima) segue D22: `queima_zumbido` e `exposicao_tratar` não mudam.
