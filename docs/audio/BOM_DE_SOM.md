# Bill of Materials de Som — Infinity Adventure

Levantamento completo da produção de áudio do jogo, cruzando `design/gdd/som.md`, os dois épicos de som (`production/epics/musica-e-ambiencia/EPIC.md` `#22` e `production/epics/som-golpe-e-manifesto-v2/EPIC.md` `#18`), os GDDs relacionados (`pets.md`, `oficios-e-producao.md`, `bestiario-e-ecologia.md`, `cenario-e-mapa.md`) e o estado real do repositório após o PR #198 (`feat/clima-som`).

- **Data:** 2026-12-05 · **Base:** `main` (`4af0385`)
- **Hardware validado:** NVIDIA GeForce RTX 5090 (32 GB VRAM, Tier Unlimited · 24,7 GB usados com `acestep-v15-xl-sft` + `acestep-5Hz-lm-4B`)
- **Alvos técnicos (`design/gdd/som.md` §3.8):**
  - Música: OGG estéreo, **−18 ± 1 LUFS-I**, loop sem emenda (exceto stingers).
  - Camas de ambiência e clima: OGG, **−26 LUFS-I**, loop sem emenda (30–60 s).
  - SFX e eventos soltos: WAV mono, 44,1 kHz, 16 bits, pico **≤ −1 dBTP**, validados por `tools/audio/niveis.py` e `tools/audio/checar_graca_carga.py`.

## Decisões de Pipeline (validadas no Spike da Fase 0)

Evidência auditiva e métricas gravadas em `production/qa/evidence/audio-spike-f0/README.md`:

1. **Música e Stingers (Fase 1) — 100% ACE-Step 1.5 (`acestep-v15-xl-sft` + `acestep-5Hz-lm-4B`, 48 passos):**
   - **Direção estética aprovada (2026-12-06 — Leonardo · Opção A):** **folk industrial dieselpunk degradado** (`vila_dia_dp_a.ogg`) — guitarra resonator empoeirada, guitarra elétrica/slide eventual, bateria/caixa seca abafada, harmônio gasto, celo arrastado, percussão metálica esparsa e textura degradada de fita analógica. Aplicado ao `ESTILO` e a todas as 17 faixas em `tools/audio/musica.py`.
   - `tools/audio/musica.py` preparado para os 17 IDs de `MusicDirector` (`src/shared/music_director.gd`) e `tools/audio/posproc.py` criado para loop crossfade e normalização BS.1770-4.
2. **Graça (`graca_*`) — APROVADO no ACE-Step 1.5 (2026-12-05 — Leonardo):**
   - `graca_luz_01..03.wav` (sinos cristalinos limpos, ruído −58,94 dB) aprovado para os stems/efeitos de Graça e stingers musicais.
3. **Ambiência pura, Clima e SFX / Foley secos (Fases 2–5) — Plano B ativado (com direção dieselpunk):**
   - O spike confirmou que o ACE-Step 1.5 insere violão/música em camas de ambiência (mesmo com `no instruments` e `thinking=false`) e gera groove de bateria/rock em foley seco de espada (`ataque_lamina_pesada`).
   - Para **ambiências puras, clima, eventos soltos 3D e foley/SFX secos**, adotar o **Plano B**: modelo local dedicado de **Text-to-Audio / SFX & Ambience** rodando na RTX 5090 + `tools/audio/posproc.py`, seguindo a mesma direção **dieselpunk degradada** também nas ambiências (ex.: `amb_vila` com vento em telhado de zinco/sucata, mecanismos/oficina abafados, ferro rangendo e textura de fronteira pós-guerra, sem excesso de passarinhos/pastoral).

---

## Resumo Executivo (Estado pós-PR #198)

O código de runtime do áudio (**`src/autoload/musica.gd`**, **`src/shared/music_director.gd`**, **`src/autoload/sfx.gd`** com camadas/clima/prioridades, **`tools/audio/niveis.py`** e **`tools/audio/checar_graca_carga.py`**) **já está implementado em `main`**. O trabalho agora é **produção dos assets finais na GPU** substituindo os ausentes (música) e os procedurais (`sfx.py`).

| Bloco | Épico | IDs no catálogo | Arquivos alvo | Estado atual em disco | Motor de geração alvo |
|---|---|---:|---:|---|---|
| **A. Música** (zonas, combate, chefe, stingers) | `#22` | **17** | **17 OGG** (~27 min) | **17/17 `DEF` ✅** (`assets/audio/musica/` + `musica_manifest.json`, `niveis.py` 0 falhas) | **ACE-Step 1.5** (`xl-sft` + `lm-4B`) |
| **B. Ambiência & Clima (camas)** | `#22` | **20** | **20 OGG** | **20/20 `DEF` ✅** (`assets/audio/amb/`, ~30 s loop −26 LUFS-I) | **EzAudio `s3_xl`** (MIT) |
| **B2. Eventos Soltos 3D & Avisos de Clima** | `#22` | **21** (16 amb + 5 clima) | **42 WAV** | **21/21 `DEF` ✅** (`assets/audio/sfx/{ambiente,clima}/`, pico ≤ −1 dBTP) | **EzAudio `s3_xl`** (MIT) |
| **C. Combate, Jogador, Rendição & Autômatos** | `#18` | **18** (cat. `jogador`) | **46 WAV** | **18/18 `DEF` ✅** (`assets/audio/sfx/jogador/`, pico ≤ −1 dBTP) | **EzAudio `s3_xl`** (MIT) |
| **D. Graça × Carga, Circuitos & Exposição** | `#18` | **16** (5 `graca` + 11 `carga`) | **36 WAV** | **16/16 `DEF` ✅** (`checar_graca_carga.py` = **0 falhas**) | **Híbrido:** ACE-Step (`graca_*`) + EzAudio (`carga_*`) |
| **E. Foley de Passos & Armadura** | `#18` | **6** (+ `passo_grama`) | **24 WAV** | **6/6 `DEF` ✅** (`assets/audio/sfx/passos/`, 5 pisos + placa/tecido) | **EzAudio `s3_xl`** (MIT) |
| **F. Fauna, Lobo & Pets** | `#18`, `#6`, `#12`, `#13` | **45** (30 `fauna` + 6 `lobo` + 9 `pets`) | ~110 WAV | 45 IDs procedurais (`PROV` via `sfx.py`) | **Plano B** (Text-to-SFX na RTX 5090) |
| **G. UI, Itens & Progresso** | `#18`, `#7`, `#10`, `#11` | **18** (12 `ui` + 6 `itens`) + ofícios | ~45 WAV | 18 IDs procedurais (`PROV` via `sfx.py`) | **Híbrido:** ACE-Step (stingers) + **Plano B** (cliques madeira/latão) |
| **Total** | **`#18` + `#22`** | **162 IDs ativos** (+ lacunas de ofícios/V5/V6) | **~400 arquivos** | **0 músicas · 144 IDs (289 arq.) procedurais** | — |

---

## Bloco A — Música (17 faixas · `src/shared/music_director.gd` & `tools/audio/musica.py`)

`ESTILO` global (`som.md` §3.10): `"dark medieval fantasy game soundtrack, instrumental, no vocals, period acoustic instruments with sparse industrial war textures, muted and weathered, warm analog recording, seamless loop"`.

| ID | Zona / Uso | Guerra | BPM | Tom | Comp. | Duração | Loop | Seed | Estado |
|---|---|---|---:|---|---|---:|---|---:|---|
| `menu` | Tela de menu | — | 72 | D minor | 4 | 90 s | Sim | 1101 | `SEM` |
| `vila_dia` | Vila de Pedravale (dia) | 90/10 | 92 | G major | 3 | 120 s | Sim | 1201 | `SPIKE OK` |
| `vila_noite` | Vila de Pedravale (noite) | 90/10 | 64 | E minor | 3 | 120 s | Sim | 1301 | `SEM` |
| `taverna` | Taverna (interior) | 90/10 | 120 | D major | 6 | 90 s | Sim | 1401 | `SEM` |
| `campos_rio` | Campos e Rio Claro | 90/10 | 84 | F major | 4 | 120 s | Sim | 1501 | `SEM` |
| `orla_raizes` | Orla das Raízes | 75/25 | 88 | A minor | 4 | 120 s | Sim | 1601 | `SEM` |
| `floresta_bruxas` | Floresta das Bruxas (dia) | 60/40 | 78 | E minor | 4 | 120 s | Sim | 1701 | `SEM` |
| `floresta_bruxas_noite` | Floresta das Bruxas (noite) | 60/40 | 60 | E minor | 4 | 120 s | Sim | 1801 | `SEM` |
| `clareira_lua` | Clareira da Lua (subzona) | 60/40 | 70 | D dorian | 4 | 90 s | Sim | 1901 | `SEM` |
| `pinheiral_cinzas` | Pinheiral das Cinzas | 40/60 | 62 | C minor | 4 | 120 s | Sim | 2001 | `SEM` |
| `colinas_mirante` | Colinas do Norte e Mirante | 40/60 | 96 | B minor | 4 | 120 s | Sim | 2101 | `SEM` |
| `combate_campos` | Combate (oeste) | 90/10 | 140 | D minor | 4 | 90 s | Sim (contínuo) | 2201 | `SEM` |
| `combate_leste` | Combate (floresta/leste) | 40/60 | 150 | E minor | 4 | 90 s | Sim (contínuo) | 2301 | `SEM` |
| `chefe_cinzento` | Chefe: O Cinzento | 40/60 | 138 | C minor | 4 | 120 s | Sim (contínuo) | 2401 | `SEM` |
| `vitoria` | Stinger: chefe morto | — | 120 | C major | 4 | 12 s | Não | 2501 | `SEM` |
| `derrota` | Stinger: morte local | — | 66 | A minor | 4 | 12 s | Não | 2601 | `SEM` |
| `evolucao` | Stinger: classe escolhida | — | 90 | D major | 4 | 15 s | Não | 2701 | `SEM` |

---

## Blocos B–G — Catálogo Ativo em `assets/audio/sfx_manifest.json` (144 IDs procedurais a substituir)

- **Ambiência & Clima (20 OGG):** `amb_vila`, `amb_vila_noite`, `amb_campos_dia`, `amb_campos_noite`, `amb_orla_dia`, `amb_orla_noite`, `amb_floresta`, `amb_floresta_noite`, `amb_pinheiral_dia`, `amb_pinheiral_noite`, `amb_colinas_dia`, `amb_colinas_noite`, `amb_guerra`, `amb_clima_garoa`, `amb_clima_chuva`, `amb_clima_vento`, `amb_clima_neblina`, `amb_clima_cinza`, `lanterna_crepitar`, `poco_agua`.
- **Eventos soltos 3D (`ambiente`, 16 IDs) & Clima (`clima`, 5 IDs):** `evt_poco_manivela`, `evt_martelo`, `evt_sino`, `evt_carroca`, `evt_chapa`, `evt_moinho`, etc. + `trovao`, `clima_aviso_chuva`, `clima_aviso_neblina`, `clima_aviso_vento`, `clima_aviso_cinza`.
- **Jogador / Combate (`jogador`, 18 IDs):** passos base, famílias de arma (`golpe_espada`, `antecipa_contundente`, `ataque_contundente`, `disparo_flecha`, ...), acertos (`ataque_acerto`, `acerto_pelo`, `acerto_carne`, `acerto_grave`, `abate_confirma`), dano/morte/retorno.
- **Graça × Carga (`graca` 5 IDs + `carga` 11 IDs):** `graca_{centelha,alento,fogo,luz,sombra}` (limpos, validados em `checar_graca_carga.py`) e `carga_{ganho,pronta}`, `circuito_{encaixe,lamina,descarga,vaso}`, `cristal_absorver`, `exposicao_*`, `queima_*`.
- **Passos & Armadura (`passos`, 6 IDs + `passo_grama`):** `passo_{grama,terra,folhas,pedra,agua}`, `foley_placa`, `foley_tecido`.
- **Fauna, Lobo & Pets (45 IDs):** `fauna` (30 IDs), `lobo` (6 IDs), `pets` (9 IDs: `pet_{lobo,javali,veado}_{alegre,alerta,dor}`).
- **UI & Itens (18 IDs):** `ui` (12 IDs incluindo `ui_missao_concluida`, etc.) e `itens` (6 IDs: `pocao_*`, `item_drop`, `xp_ganho`, `level_up`, `classe_escolhida`).

---

## Plano de Execução em Fases

1. **Fase 0 — Pipeline ACE-Step 1.5 & Spike Técnico ✅ CONCLUÍDA:**
   - RTX 5090 validada (32 GB VRAM); `acestep-v15-xl-sft` e `acestep-5Hz-lm-4B` baixados e configurados em `.env`; `tools/audio/musica.py` e `tools/audio/posproc.py` prontos; spike auditivo concluído em `production/qa/evidence/audio-spike-f0/` confirmando ACE-Step para Música/Stingers/Graça e **Plano B** para Ambiência pura e Foley/SFX secos.
2. **Fase 1 — Música Completa (Épico `#22` · 17 faixas no ACE-Step 1.5) ✅ CONCLUÍDA (2026-12-06):**
   - Todas as 17 faixas geradas no estilo **Opção A (folk industrial dieselpunk degradado)** com `acestep-v15-xl-sft` + `acestep-5Hz-lm-4B` (48 passos), loop crossfade sem emenda nas 14 faixas de loop, normalizadas entre **−18,2 e −17,6 LUFS-I** (`tools/audio/niveis.py` = **0 falhas**) e catalogadas em `assets/audio/musica_manifest.json` para o autoload `Musica`.
3. **Fase 2 — Modelo Text-to-Audio/SFX (`EzAudio s3_xl` MIT) & Ambiência + Clima (41 IDs / 62 arquivos) ✅ CONCLUÍDA (2026-12-06):**
   - `EzAudio s3_xl` (licença MIT, sem gate de token) instalado em `~/workspace/pessoal/EzAudio` (CUDA 12.8 / RTX 5090) e validado em spike (`production/qa/evidence/audio-spike-f2/`).
   - Criado `tools/audio/gerar_ambiencia.py` e regeradas todas as **20 camas de ambiência/clima** (`assets/audio/amb/*.ogg`, 4 takes costurados em loop sem emenda de ~30 s a −26 LUFS-I) e os **21 eventos soltos 3D e avisos de clima** (42 WAVs mono 44,1 kHz 16 bits, pico ≤ −1 dBTP) na direção dieselpunk degradada, validados com `tools/audio/niveis.py` (**0 falhas**). Épico `#22` (`musica-e-ambiencia`) com **100% dos assets finais gerados na GPU**.
4. **Fase 3 — Combate, Foley de Passos & Graça × Carga (40 IDs / 106 WAVs) ✅ CONCLUÍDA (2026-12-06):**
   - Criado `tools/audio/gerar_sfx_f3.py` e regerados todos os **35 IDs (96 WAVs)** de `jogador`, `passos` e `carga` via `EzAudio s3_xl` (MIT) + os **5 IDs (10 WAVs)** limpos de `graca` via `ACE-Step 1.5` (`acestep-v15-xl-sft`).
   - Validados com `tools/audio/checar_graca_carga.py` (**0 falhas**) e `tools/audio/niveis.py` (**0 falhas**).
5. **Fase 4 — Fauna, Bestiário, Pets, Rendição (V5) & Autômatos (V6) (~54 IDs):**
   - Regerar os 45 IDs de fauna/lobo/pets + completar eventuais IDs pendentes de rendição/autômatos.
6. **Fase 5 — UI, Itens, Ofícios & QA Final (`som.md` §8):**
   - Regerar UI (madeira e latão), stingers de progresso/itens e ofícios, rodar `niveis.py`, `checar_graca_carga.py`, testes de carga/anti-repetição e fechar evidência em `production/qa/evidence/`.
