---
title: Interface e componentes comuns
status: rascunho (brainstorm rodada 1)
date: 2026-12-03
owner: ux-designer
scope: HUD, janelas (inventário, skills, conserto, criação, login), minimapa, rastreador, nameplates, texto flutuante, tooltips, diálogo com NPC; biblioteca de componentes
---

# Interface e componentes comuns

## 0. Diagnóstico: o que está duro hoje

**Estados e tempo (nada se move, só liga e desliga)**
- Janelas aparecem e somem num quadro: `inventory_window.gd:114`, `skill_book.gd:49`, `repair_window.gd:47`. Só o diálogo do Mestre tem som (`hud.gd:135,141`); I e K abrem em silêncio.
- Botão muda só por `modulate` fixo, sem transição; `focus` é igual a `normal` (`ui_kit.gd:96-97`). Quem joga no teclado não sabe onde está o foco.
- Barras saltam para o valor novo (`hud.gd:107-111`). Levar 40 de dano e 4 de dano parecem iguais; não há aviso de vida baixa.
- Mensagens: duração fixa de 3 s seja qual for o tamanho do texto, e a 5ª mensagem apaga a 1ª com `free()` (`hud.gd:118-122`). A boas-vindas (`client_main.gd:98`) passa da largura e some atrás do inventário (`hud_inferior.png`).
- Número de dano: mesmo tamanho, mesma subida e mesma curva para tudo (`floating_text.gd:13-20`); só duas cores (`wolf.gd:277`, `player.gd:1687`); não há cura, crítico, errou nem XP.

**Duas linguagens visuais e widgets crus**
- O kit de madeira (`ui_kit.gd:56`) convive com `StyleBoxFlat` arredondado no diálogo do Mestre (`hud.gd:147-154`) e no login (`login_panel.gd:19-25`). Botões do diálogo (`hud.gd:464`) e do login (`login_panel.gd:49`), o `OptionButton` do livro (`skill_book.gd:98`), o `LineEdit` e o tooltip usam o tema padrão do Godot (`login.png`, `skills.png`).
- Sem fonte própria (`assets/fonts/` só tem `.gitkeep`); tamanhos soltos de 11 a 22 px espalhados em cada arquivo (ex.: `inventory_window.gd:76` com 11 px).

**Informação como texto corrido**
- Classe, nível, Exposição e Carga num só rótulo (`hud.gd:58-67`). Exposição e Carga, os sistemas que definem o sem Graça, não têm forma visual.
- Rastreador de missão é um `Label` (`hud.gd:60,414-421`): sem progresso visível, sem destaque ao avançar ou concluir.
- Barra de peso reaproveita a arte de vida/XP para dizer "pesado/travado" (`inventory_window.gd:136-147`): a barra vermelha cheia no topo do inventário lê como vida (`hud_inferior.png`).
- Equipamento quebrado é só tinta vermelha (`inventory_window.gd:244`); skill travada só alfa 0,45 (`skill_book.gd:84`); poção indisponível só alfa 0,35 (`hud.gd:83`). Tudo depende de cor/opacidade.

**Resposta à mão do jogador**
- Slots não têm hover, nem destaque de "pode soltar aqui"; a prévia de arrasto é um `Label` cru (`inventory_window.gd:270-272`).
- Barra de skills: recarga é alfa + número por cima das iniciais, que se sobrepõem ("TF2" em `skills.png`; `skill_bar_view.gd:55-58`). Não há varredura nem "pronto!".
- Livro de skills e conserto apagam e recriam todas as linhas a cada mudança (`skill_book.gd:69-70`, `repair_window.gd:53-54`): pisca e perde o foco; subir rank não tem resposta além da mensagem no topo.
- Esc fecha diálogo e conserto, mas não inventário nem livro (`client_main.gd:194-200`).
- Criação: a escolha de nascimento (com/sem Graça), definitiva e central na história, tem o mesmo peso visual que a cor dos olhos (`creation_window.gd:51,127-129`).
- Fala de NPC entra como mensagem de sistema no topo (`client_main.gd:258,262,269`): sem nome, sem retrato, indistinguível de "Conectando...".
- Nameplates: só copiam texto e cor (`nameplates.gd:62-67`); amigo, inimigo, NPC de serviço e item no chão têm o mesmo tratamento.

## 1. Overview

Uma camada de apresentação única para toda a interface: um **Tema** do Godot gerado pelo `UiKit` (cores, fontes, caixas, tooltip, foco) aplicado na raiz do HUD e do login, mais um ajudante de animação (`UiAnim`) com tempos padronizados. Em cima dela, cada tela ganha estados (hover, apertado, foco, desativado, inválido), transições curtas e respostas ao jogador (barra que "sangra", número que pesa, slot que aceita o item). A linguagem visual passa de "madeira com cravos" para o **ofício de guerra**: couro escuro, latão gasto, papel de ofício e carimbos. Nada disso muda regra de jogo; o servidor continua decidindo tudo.

## 2. Player Fantasy

"Estou mexendo no equipamento de um soldado do Império." O inventário é uma mochila de lona com fivelas de latão; o livro de skills é uma caderneta de campanha; ordens e missões chegam em papel timbrado com carimbo. A interface é seca e sóbria como a paleta do mundo, e só a **Corrente** (ciano) brilha: foco, pronto para usar, coisa nova. Cada toque responde: o botão afunda, o slot acende quando aceita o item, o golpe forte pesa no número. O jogador nunca se pergunta "isso funcionou?".

## 3. Detailed Rules

### 3.1 Tokens

Ficam em `UiKit` como constantes (e num `ui_tokens.tres` *(provisório)* quando houver tema em recurso). Nenhum arquivo de tela usa número literal de cor, tamanho ou tempo.

**Cores** (derivadas de `tools/art/paleta.py`)

| Token | Valor | Uso |
| --- | --- | --- |
| `couro_900` | `#281d17` | fundo de janela, trilho de barra |
| `couro_700` | `#3e2c21` | fundo de slot, linha alternada |
| `couro_500` | `#5a402e` | borda interna, separador |
| `latao_300` | `#d8bc7c` | título, número importante, hover de texto |
| `latao_500` | `#a98a4c` | aro, moldura, borda de botão |
| `latao_700` | `#76602f` | aro apagado, desativado |
| `ferro_500` | `#6d706c` | rebite, ícone neutro |
| `papel_100` | `#e9dfc6` | papel de ofício (tooltip, diálogo, missão) |
| `papel_300` | `#cbbd9a` | dobra/sombra do papel |
| `tinta_900` | `#2a1e16` | texto sobre papel |
| `texto_claro` | `#f4ecdc` | texto sobre couro (já existe) |
| `texto_mudo` | `#a89a84` | ajuda, legenda, desativado |
| `corrente` | `#7ef0e0` / `#2fb8b4` | **único acento**: foco, pronto, novo, rastreado. Vermelho (`carimbo`) é perigo/hostil. Relíquia não usa nenhum dos dois: `latao_300` com selo/ícone próprio (revisão C32) |
| `carimbo` | `#a85a44` | carimbo, aviso, perigo (tinta vermelha lascada) |
| `vida` | `#c8402e` | barra de vida (mais quente e menos saturada que `#d8342c`) |
| `mana` | `#4a6ad0` | barra de mana |
| `estamina` | `#6fa83e` | barra de estamina |
| `xp` | `#d8bc7c` | XP = latão |
| `exposicao` | `#b87ad8` → `#e8e0ff` | Exposição (a Queima): violeta que clareia ao subir |
| `carga` | `corrente` | Carga dos circuitos |

Regras: no máximo **um** elemento em `corrente` pulsando por vez na tela; `carimbo` nunca é o único sinal de perigo (sempre com ícone ou palavra).

**Tipografia** — *Pergunta aberta P2.* Padrão do rascunho: uma fonte de corpo legível com leitura de pixel (bitmap 2× ou sans pixelada) e uma serifada condensada só para títulos e carimbos. Ambas com licença livre, em `assets/fonts/`.

| Token | Tamanho (a 720 p de altura) | Uso |
| --- | --- | --- |
| `fs_legenda` | 13 | tecla do slot, quantidade, ajuda |
| `fs_corpo` | 15 | texto de janela, tooltip |
| `fs_destaque` | 18 | toast, nome em diálogo, rastreador |
| `fs_titulo` | 22 | título de janela, plaquinha |
| `fs_tela` | 32 | "Nível 7!", título do login |

Mínimo absoluto 13 px (some o 11 e o 12 de hoje). Contorno 4 px `#000` a 85% em texto sobre o mundo; texto sobre couro/papel sem contorno.

**Espaçamento** (base 4): `sp_1`=4, `sp_2`=8, `sp_3`=12, `sp_4`=16, `sp_6`=24, `sp_8`=32. Margem interna de janela `sp_4`; entre linhas de lista `sp_2`; entre grupos `sp_4`; distância da janela à barra de baixo `sp_6`.

**Tamanhos**: slot 52 (como hoje), atalho 52, ícone de item 40 dentro do slot, alvo mínimo de clique 32×32 (o "+" do livro hoje é ~16 px de largura).

**Tempos** (segundos; `TRANS_QUAD` + `EASE_OUT` ao entrar, `EASE_IN` ao sair, salvo indicação)

| Token | Valor | Uso |
| --- | --- | --- |
| `t_hover` | 0,08 | realce de hover/foco |
| `t_press` | 0,05 desce / 0,12 volta | botão e slot apertados (escala 0,96 e 2 px para baixo) |
| `t_abrir` | 0,14 | janela: alfa 0→1, escala 0,96→1, sobe 8 px; `TRANS_BACK` leve |
| `t_fechar` | 0,10 | janela: alfa 1→0, escala 1→0,98 |
| `t_toast_in` | 0,18 | toast desce 12 px e aparece |
| `t_toast_out` | 0,40 | toast some |
| `t_barra` | 0,15 | barra principal até o valor novo |
| `t_sangria_espera` | 0,35 | atraso da barra fantasma |
| `t_sangria` | 0,45 | barra fantasma alcança |
| `t_numero` | 0,25 | contador de número (ouro, XP, peso) |
| `t_pulso` | 0,6 | pulso de "pronto"/"novo" (1 ciclo) |
| `t_tremor` | 0,18 | tremor de "não pode" (3 oscilações, 4 px) |

Opção **Reduzir movimento**: escalas, subidas e tremores viram só alfa; pulsos viram contorno fixo; `t_*` mantidos.

### 3.2 Componentes

Cada componente é uma função ou classe em `UiKit` que já sai com estados, som e animação. Telas montam componentes; não estilizam nada à mão.

| Componente | Visual | Estados | Som |
| --- | --- | --- | --- |
| **Painel** | couro `couro_900` com costura e cantoneiras de latão; fivela no topo segura a plaquinha de título | aberto/fechando | `ui_abrir` / `ui_fechar` |
| **Plaquinha de título** | placa de latão rebitada, texto `tinta_900` gravado | — | — |
| **Botão** | faixa de couro com borda `latao_500` | normal; hover (borda `latao_300`, texto `latao_300`); apertado (afunda 2 px, escurece 15%); foco (aro `corrente` 2 px); desativado (borda `latao_700`, texto `texto_mudo`, padrão de risco diagonal discreto) | `ui_clique`; desativado clicado: tremor + `ui_erro` + tooltip com o motivo |
| **Botão principal** | igual, com fundo `latao_500` e texto `tinta_900` | idem | idem |
| **Slot** | bolso de couro afundado; equipamento com aro de latão | vazio; cheio; hover (aro `latao_300`); arrastando (origem a 40%); destino válido (aro `corrente`); destino inválido (aro `carimbo` + ícone ⊘); quebrado (ícone de rachadura no canto + texto "quebrado" no tooltip); novo (ponto `corrente` até o 1º hover) | pegar / soltar (`ui_clique` em tom mais grave *(provisório)*) |
| **Barra** | trilho `couro_900`, moldura de latão; preenchimento + **barra fantasma** clara por trás | normal; baixa (<25%: moldura pulsa `carimbo`, ícone de aviso); cheia (brilho curto) | baixa: 1 batida, uma vez por queda |
| **Aba** | marcador de pano costurado no topo do painel | ativa (alta, texto `latao_300`); inativa (baixa, `texto_mudo`); hover | `ui_clique` |
| **Tooltip** | **papel de ofício** (`papel_100`) com texto `tinta_900`; 1ª linha em `fs_destaque`; comparação com o equipado em ▲/▼ e palavra | atraso 0,35 s, aparece em `t_hover` | nenhum |
| **Toast** | tira de papel com carimbo de tipo | entra, fica, sai; empilha até 3, os de cima sobem | por tipo |
| **Carimbo** | selo redondo/retangular em `carimbo`, levemente torto (±4°) | aplica com "batida": escala 1,4→1 em 0,12 s | `ui_carimbo` *(novo, provisório)* |
| **Seletor ‹ ›** | substitui `OptionButton` e as setas da criação; aceita ←/→ e roda do mouse | foco, desativado | `ui_clique` |
| **Diálogo de NPC** | ver 3.3 | — | — |

Implementação: `UiKit.theme() -> Theme` cobre `Button`, `PanelContainer`, `Label`, `LineEdit`, `OptionButton`, `ProgressBar`, `TooltipPanel`, `TooltipLabel` e foco; aplicado na raiz do `Hud`, do login e das janelas. Tooltip rico de item por `_make_custom_tooltip`. `UiAnim` (estático) com `abrir(c)`, `fechar(c)`, `apertar(c)`, `tremer(c)`, `pulsar(c)`, `contar(label, de, para)`. Conferir a API de `Theme`/`Tween` em `docs/engine-reference/godot/` antes de codar.

### 3.3 Telas

**Barra de baixo (HUD)**
- Esquerda: medalhão com nível (número grande) + nome da classe; barras de vida e recurso com barra fantasma.
- Exposição e Carga saem do texto e viram **mostradores**: Carga = tubo de cristal vertical (enche em `corrente`); Exposição = medidor de agulha com faixas Estável/Exposto/Queimado (rótulo sempre escrito). Só aparecem para quem nasceu sem Graça.
- Atalhos: ícone ou iniciais no centro; tecla em plaquinha no canto de cima; quantidade embaixo à direita; recarga = **varredura** escura no sentido horário com número só nos últimos 3 s, no rodapé, sem cobrir as iniciais; ao ficar pronta: pulso `corrente` (`t_pulso`). Apertar a tecla anima o slot (`t_press`) mesmo antes da resposta do servidor; recusa do servidor = tremor + `ui_erro`.
- XP: ganho mostra um "+N XP" que sobe da faixa; subir de nível = faixa enche, brilho de latão e "Nível N" em `fs_tela` no centro (1,6 s), som próprio.

**Toasts e mensagens**: três tipos, cada um com carimbo: **Sistema** (cinza, "AVISO"), **Recompensa** (latão, "RECEBIDO"), **Perigo** (`carimbo`, "ALERTA"). Duração pela fórmula F1. Fala de NPC **não** vai para o toast.

**Diálogo com NPC** — *Pergunta aberta P3.* Este GDD é dono da aparência e dos controles da janela de conversa (revisão C30); qual fala aparece e sob que condições é de `npcs.md`, e oferta, aceitar/recusar e escolhas de missão são de `missoes.md` §3.4. Padrão: caixa de papel ancorada acima da barra de baixo, com nome do NPC numa plaquinha, retrato quando houver (silhueta até lá), texto que se escreve a 60 caracteres/s (clique ou G completa; outro G avança), e botões de serviço (Consertar, Tratar, Missão) quando o NPC tiver. Some sozinho 4 s após a última linha se o jogador se afastar mais de 4 m.

**Rastreador de missão**: tira de papel por missão, título + "3/5 lobos" com mini-barra; avanço = número conta (`t_numero`) e a linha pisca `corrente` uma vez; objetivo cumprido = carimbo "CUMPRIDO" e a linha indica o NPC de entrega ("Fale com Marta"). Máx. 3 visíveis: a de história sempre + 2 escolhidas pelo jogador entre as ativas (revisão C25; o limite de ativas é de `missoes.md` §3.1).

**Inventário**: abas futuras (Mochila / Ofícios) já previstas no layout. Barra de peso própria: **alça de mochila** em couro com marcas em 100% e **120%** (D9: Pesado de 100% a 120%, travado acima de 120%; valores lidos de `Inventory.LOAD_*`; revisão C31), cor `latao` → `carimbo`, e o texto "Pesado"/"Travado" com ícone de bigorna. Ouro sai da barra de peso para uma linha própria com ícone. Prévia de arrasto = o ícone do item a 80% com a quantidade. A lixeira só aparece realçada durante o arrasto.

**Livro de skills**: caderneta com duas colunas (Básicas / da Classe). Cada linha: ícone, nome, pips de rank (●●○○○), botão "+" de 32 px, seletor de atalho ‹Q›. Skill travada mostra cadeado + "Nível 9". Atualiza **no lugar** (sem recriar linhas). Subir rank: pip enche com batida + som. Arrastar o ícone para Q/E/R/F também vincula (D8).

**Conserto**: cada linha mostra barra de durabilidade; consertar = barra enche (`t_barra`) + carimbo "CONSERTADO" + contador de ouro descendo. Sem recriar linhas.

**Criação**: nascimento vira a **primeira página**, sozinha: dois cartões grandes ("Com Graça" / "Sem Graça") com uma frase do mundo e o que muda (recurso, caminhos, Exposição), selo "Definitivo". A aparência vem na segunda página. Seletores aceitam ←/→.

**Login**: mesmo kit (painel de couro, papel para os campos, botão principal). Campos com foco `corrente`; erro = tremor do painel + mensagem em `carimbo` com ícone. O HUD fica oculto até entrar (hoje aparece vazio por trás).

**Nameplates**: cor por relação (jogador `texto_claro`, NPC de serviço `latao_300` com ícone do serviço, hostil `carimbo`, item no chão `papel_100` menor); NPC com missão mostra "!" (aceitar) ou "?" (entregar) em `corrente`. Alfa cai com a distância (F4).

**Texto flutuante**: tipos — dano causado (latão claro), dano recebido (vida), Brecha/Trinca (maior, com "!"; não há crítico aleatório, revisão C8), cura (estamina, "+"), errou ("errou", `texto_mudo`), XP (latão, menor), Exposição (+1 violeta). Tamanho pela fórmula F2, leve arco para o lado, números próximos empilham (F3).

**Minimapa**: mantém arte; adiciona marcador de missão rastreada (borda do círculo quando fora do alcance) e "!" dos NPCs. Sem zoom nesta rodada.

**Esc**: fecha a janela de cima; com nenhuma aberta, abre o menu (quando existir). I, K e Esc sempre funcionam como alternância.

### 3.4 Acessibilidade básica

- Tudo navegável por teclado: foco visível (`corrente`), Tab/setas entre controles, Enter confirma, Esc volta. Controle de jogo (gamepad) fica para quando houver suporte de entrada.
- Nenhum estado só por cor: quebrado (ícone), travado (cadeado), indisponível (risco + motivo), perigo (ícone + palavra).
- Opções: **escala da interface** 80–150% em passos de 10%; **reduzir movimento**; **sem tremor de tela**; **velocidade do texto** (instantâneo/rápido/normal).
- Contraste mínimo 4,5:1 para texto de corpo (papel/tinta ≈ 12:1; `texto_claro` sobre `couro_900` ≈ 14:1).
- Godot 4.5+ tem AccessKit: dar `accessibility_name` *(conferir nome exato na referência)* a botões só com ícone.

## 4. Formulas

- **F1. Duração do toast**: `d = clamp(2,0 + 0,045 × caracteres, 3,0, 8,0)` s *(provisório)*. Perigo: `d + 1,0`.
- **F2. Tamanho do número flutuante**: `fs = fs_base × (1 + 0,6 × clamp(dano / vida_max_alvo, 0, 1))`, `fs_base` = 28 (equivale ao 36 × 0,008 atual em tela); Brecha/Trinca × 1,3. *(provisório)*
- **F3. Empilhamento**: o n-ésimo número no mesmo alvo dentro de 0,4 s nasce `n × 0,25` m mais alto e alterna ±0,15 m na horizontal; após 4, soma num único número "−N".
- **F4. Alfa do nameplate**: `a = 1` até 8 m; `a = lerp(1, 0, (dist − 8) / 6)` até 14 m; hostil em combate sempre 1.
- **F5. Barra fantasma**: ao cair de `v0` para `v1`, a principal vai a `v1` em `t_barra`; a fantasma fica em `v0` por `t_sangria_espera` e vai a `v1` em `t_sangria`. Ao subir, a principal anima e não há fantasma. Quedas seguidas reiniciam a espera, sem passar de 1,0 s acumulado.
- **F6. Vida baixa**: aviso quando `hp / hp_max < 0,25`; desliga ao passar de 0,30 (histerese).
- **F7. Escala da interface**: `escala = opção × clamp(altura_janela / 720, 1, 2)`, arredondada a 0,25 para manter o pixel inteiro nas molduras.

## 5. Edge Cases

- **Resposta do servidor atrasada**: o aperto do slot é local e imediato; o resultado (recarga, consumo) só aparece quando o estado chegar. Recusa chega como tremor, não como toast.
- **Janela aberta durante a animação de fechar**: a animação é cancelada e revertida a partir do estado atual (um tween por janela).
- **Atualização com a janela fechada**: livro e conserto atualizam ao abrir; nunca animam mudanças que o jogador não viu.
- **Muitos números**: limite de 24 números flutuantes vivos *(provisório)*; os mais velhos somem primeiro.
- **Toast repetido** (ex.: "Inventário cheio" 5×): soma num só com "×5" e reinicia a duração.
- **Morte**: barras param de sangrar, aviso de vida baixa desliga, janelas de serviço fecham.
- **Escala grande em 1280×720**: inventário + livro abertos não podem se sobrepor à barra de baixo; acima de 130% as janelas empilham no centro em vez de lado a lado.
- **Sem arte** (`kit_*.png` ausente): os `StyleBoxFlat` de reserva usam os tokens, não cores avulsas.
- **Reduzir movimento ligado**: nenhum componente depende de movimento para comunicar estado.
- **Nome longo/texto longo**: plaquinha corta com "…" e tooltip mostra o nome inteiro.

## 6. Dependencies

- **Arte de UI** (`tools/art/ui_kit.py`): novas peças 9-slice de couro, latão e papel; carimbos; ícones de estado (rachadura, cadeado, bigorna, aviso). Não é sprite de personagem.
- **Fontes**: escolha e licença (P2).
- **Áudio** (`assets/audio/sfx_manifest.json`): usa `ui_clique`, `ui_abrir`, `ui_fechar`, `ui_erro`, `ui_notificacao`; novos `ui_carimbo`, `ui_pegar`, `ui_soltar`, `nivel_subiu`, `vida_baixa` *(provisório)*.
- **Servidor/estado**: tipo do golpe (Brecha/Trinca, errou, cura) e XP por abate no evento de dano, para o texto flutuante; progresso por objetivo em `missoes` (hoje é texto pronto); relação NPC↔missão para "!"/"?".
- **Regras**: D8 (barra), D9 (peso), D16 (durabilidade), D21 (nascimento), D22 (Exposição), D24 (Carga), D26 (missões). Nada aqui as altera.
- **Configurações**: um lugar para guardar escala, reduzir movimento e velocidade de texto (não existe menu de opções hoje).

## 7. Tuning Knobs

Todos em `UiKit`/`ui_tokens`: as cores, tamanhos, espaços e tempos de 3.1; F1 (base, por caractere, mínimo, máximo); F2 (base, fator, Brecha/Trinca); F3 (janela, passo, limite de soma); F4 (distâncias); F5 (espera, duração, teto); F6 (limiares); máx. de toasts (3), de missões no rastreador (3), de números vivos (24); atraso do tooltip (0,35 s); velocidade do texto de diálogo (60 car/s).

## 8. Acceptance Criteria

1. Nenhum arquivo em `src/client/` usa `Color(...)`, tamanho de fonte ou duração literal para UI; tudo vem de `UiKit` (grep).
2. Nenhum controle exibe o tema padrão do Godot: captura de login, livro de skills (com seletor aberto) e tooltip de item em `production/qa/evidence/`.
3. Toda janela abre e fecha com animação de `t_abrir`/`t_fechar` e som; Esc fecha inventário, livro, conserto, criação (quando cancelável) e diálogo.
4. Com só o teclado: entrar, criar personagem, abrir o livro, subir um rank, vincular a Q e fechar, sempre com foco visível.
5. Levar dano mostra a barra fantasma; vida abaixo de 25% liga o aviso com ícone, e ele desliga acima de 30%.
6. Recarga de skill aparece como varredura sem sobrepor as iniciais; ao terminar, pulso de pronto.
7. Arrastar item acende destino válido em `corrente` e inválido com ⊘; a prévia mostra o ícone.
8. Subir rank e consertar atualizam a linha no lugar (o foco não se perde).
9. Fala de NPC aparece na caixa de diálogo com nome; toasts de sistema nunca passam de 600 px nem ficam atrás de janela.
10. Com "reduzir movimento", nenhuma escala/tremor/subida acontece e todo estado continua legível (captura).
11. A 1280×720 e a 1920×1080, em 80% e 150% de escala, nenhum texto fica abaixo de 13 px efetivos nem é cortado (capturas).
12. Exposição e Carga aparecem como mostradores, com rótulo escrito, só para personagens sem Graça.

### Perguntas abertas

- **P1. Material das janelas.** (a) Couro, latão e papel de ofício *(recomendado, adotado no rascunho)*; (b) manter a madeira com cravos de hoje e só refinar; (c) ferro rebitado escuro de trincheira.
- **P2. Tipografia.** (a) Corpo com leitura de pixel + serifada condensada nos títulos *(recomendado)*; (b) tudo em fonte pixel; (c) fonte limpa sem pixel.
- **P3. Fala de NPC.** (a) Caixa de papel acima da barra de baixo com nome e retrato *(recomendado)*; (b) balão sobre a cabeça do NPC; (c) os dois: balão para fala solta, caixa quando há serviço ou missão.
