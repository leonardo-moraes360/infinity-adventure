---
title: Interface e componentes comuns
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: ux-designer
scope: HUD, janelas (inventário, skills, conserto, criação, login), minimapa, rastreador, nameplates, texto flutuante, tooltips, balão de fala e caixa de diálogo com NPC, cartão de rendição, indicador de clima; biblioteca de componentes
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

Uma camada de apresentação única para toda a interface: um **Tema** do Godot gerado pelo `UiKit` (cores, fontes, caixas, tooltip, foco) aplicado na raiz do HUD e do login, mais um ajudante de animação (`UiAnim`) com tempos padronizados. Em cima dela, cada tela ganha estados (hover, apertado, foco, desativado, inválido), transições curtas em **estilo cartum** (amassa e estica, antecipação, sobra), sem atrasar a leitura, e respostas ao jogador (barra que "sangra", número que pesa, slot que aceita o item). A linguagem visual passa de "madeira com cravos" para o **ofício de guerra**: couro escuro, latão gasto, papel de ofício e carimbos (V13). NPCs falam de dois jeitos: **balão** sobre a cabeça para fala solta e **caixa de papel com retrato** quando há serviço ou missão (V15). O HUD mostra o **clima** e o que ele faz no combate (V12), e o inimigo de um povo que se rende abre um **cartão de rendição** com Poupar/Matar (V5). Nada disso muda regra de jogo; o servidor continua decidindo tudo.

## 2. Player Fantasy

"Estou mexendo no equipamento de um soldado do Império." O inventário é uma mochila de lona com fivelas de latão; o livro de skills é uma caderneta de campanha; ordens e missões chegam em papel timbrado com carimbo. A interface é seca e sóbria como a paleta do mundo, e só a **Corrente** (ciano) brilha: foco, pronto para usar, coisa nova. A única outra cor viva é o vermelho de capa da **Relíquia**, raro o bastante para fazer o coração bater (V17). Quando um goblin derrotado larga a arma e ergue as mãos, a decisão pesa nas mãos do jogador, não num menu. Cada toque responde: o botão afunda, o slot acende quando aceita o item, o golpe forte pesa no número. O jogador nunca se pergunta "isso funcionou?".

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
| `corrente` | `#7ef0e0` / `#2fb8b4` | **acento da interface**: foco, pronto, novo, rastreado. Vermelho (`carimbo`) é perigo/hostil. A Relíquia tem vermelho próprio (`rar_reliquia`, abaixo), nunca ciano |
| `carimbo` | `#a85a44` | carimbo, aviso, perigo (tinta vermelha lascada) |
| `vida` | `#c8402e` | barra de vida (mais quente e menos saturada que `#d8342c`) |
| `mana` | `#4a6ad0` | barra de mana |
| `estamina` | `#6fa83e` | barra de estamina |
| `xp` | `#d8bc7c` | XP = latão |
| `exposicao` | `#b87ad8` → `#e8e0ff` | Exposição (a Queima): violeta que clareia ao subir |
| `carga` | `corrente` | Carga dos circuitos |

Regras: no máximo **um** elemento em `corrente` pulsando por vez na tela; `carimbo` nunca é o único sinal de perigo (sempre com ícone ou palavra).

**Raridade** — **Decidido (Leonardo, 2026-12-03, V17):** tons apagados; só a Relíquia em vermelho. Isto substitui a saída da revisão C32 (Relíquia em `latao_300`). Cada raridade tem um tom para texto sobre papel (tooltip) e um para o aro do slot sobre couro; a **palavra** da raridade sempre aparece no tooltip e a Relíquia sempre leva o **selo** (lacre de cera), então nenhuma raridade depende só de cor.

| Raridade (`itens.md` §3.2) | Sobre papel (nome no tooltip) | Aro do slot / marcador no chão | Sinal além da cor |
| --- | --- | --- | --- |
| Simples | `tinta_900` | `latao_700` (aro comum) | palavra "Simples" |
| Notável | `rar_notavel` `#4f5a2e` (oliva apagado) | `#7d8a52` | palavra + 1 rebite no canto do slot |
| Raro | `rar_raro` `#3d5670` (ardósia apagada) | `#6f8aa6` | palavra + 2 rebites |
| Relíquia | `rar_reliquia` `#7e1f2a` (vermelho de capa) | `#a8323e` | palavra + **selo de cera** no canto do slot, no tooltip e no marcador do chão |

Regras da Relíquia para não ler como "hostil": o vermelho de raridade aparece **só em superfícies de item** (slot, tooltip, selo, prévia de arrasto). Nunca colore texto de nameplate, barra, toast ou número flutuante; o nameplate de Relíquia no chão continua em `papel_100` e ganha só o selo. `rar_reliquia` é mais escuro e mais frio que `carimbo` (`#a85a44`) e `vida` (`#c8402e`) e nunca pulsa. Valores *(provisórios)*: conferir contraste ≥ 4,5:1 sobre `papel_100` e distinção em simulação de daltonismo antes de fechar.

**Tipografia** — **Decidido (Leonardo, 2026-12-03, V14):** corpo em fonte pixel legível (bitmap em 2× ou sans pixelada, com altura-x generosa e acentos do português completos) e títulos em **serifada condensada** (plaquinhas, títulos de janela, carimbos, "Nível N"). Ambas com licença livre, em `assets/fonts/`. A serifada nunca é usada abaixo de `fs_destaque` (18); texto corrido, tooltip, balão e números flutuantes são sempre a pixel. A pixel só é usada em múltiplos inteiros do seu tamanho de desenho (ver F7) para não borrar.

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
| `t_hover` | 0,08 | realce de hover/foco; slot cresce a 1,04 |
| `t_press` | 0,05 desce / 0,14 volta | botão e slot apertados: amassa (escala x 1,06 / y 0,90) e desce 4 px; volta com sobra (`TRANS_BACK`, y 1,04 → 1) |
| `t_abrir` | 0,18 | janela: antecipação 0,03 s (escala 0,96), depois alfa 0→1, escala 0,90→1,04→1, sobe 12 px (`TRANS_BACK`) |
| `t_fechar` | 0,10 | janela: alfa 1→0, escala 1→0,94, sem sobra |
| `t_balao` | 0,16 | balão nasce do bico: escala 0,6→1,08→1 a partir da ponta; some em 0,12 só com alfa |
| `t_batida` | 0,14 | carimbo e indicador de clima: escala 1,4→0,92→1, girando ±4° |
| `t_toast_in` | 0,18 | toast desce 12 px e aparece |
| `t_toast_out` | 0,40 | toast some |
| `t_barra` | 0,15 | barra principal até o valor novo |
| `t_sangria_espera` | 0,35 | atraso da barra fantasma |
| `t_sangria` | 0,45 | barra fantasma alcança |
| `t_numero` | 0,25 | contador de número (ouro, XP, peso) |
| `t_pulso` | 0,6 | pulso de "pronto"/"novo" (1 ciclo) |
| `t_tremor` | 0,20 | tremor de "não pode" (3 oscilações, 6 px, amortecidas) |
| `t_segurar` | 0,8 | segurar para confirmar ação irreversível (Matar no cartão de rendição) |

**Movimento em estilo cartum** — **Decidido (Leonardo, 2026-12-03, V9):** expressivo, com amassa e estica, antecipação e sobra marcadas, amplitude acima de 2–3 px. Regras para não atrapalhar a leitura:
- Só **molduras, ícones e slots** amassam e esticam. **Texto nunca** é deformado: escala apenas uniforme, e já legível (alfa ≥ 0,9, escala ≥ 0,95) ao fim do primeiro terço de qualquer animação de entrada.
- Interação frequente (hover, aperto, recarga pronta, número flutuante) dura no máximo 0,2 s; antecipação no máximo 0,03 s e só em ação do próprio jogador, nunca antes de mostrar informação do servidor (dano, recusa, fala).
- Nada fica em laço parado: o único movimento contínuo permitido é o pulso `corrente` (um por tela, regra acima) e o pulso da barra baixa.
- Amplitude máxima: deslocamento 12 px, escala 0,90–1,08 (carimbo 1,4 só na batida), rotação ±4°.
- Números flutuantes nascem com estalo (escala 1,25→1 em 0,08 s) e depois só sobem; não balançam.

Opção **Reduzir movimento**: escalas, amassa e estica, batidas, subidas e tremores viram só alfa; pulsos viram contorno fixo; `t_*` mantidos. O anel de `t_segurar` continua (é informação, não enfeite), mas enche sem tremer.

### 3.2 Componentes

Cada componente é uma função ou classe em `UiKit` que já sai com estados, som e animação. Telas montam componentes; não estilizam nada à mão.

| Componente | Visual | Estados | Som |
| --- | --- | --- | --- |
| **Painel** | couro `couro_900` com costura e cantoneiras de latão; fivela no topo segura a plaquinha de título | aberto/fechando | `ui_abrir` / `ui_fechar` |
| **Plaquinha de título** | placa de latão rebitada, texto `tinta_900` gravado | — | — |
| **Botão** | faixa de couro com borda `latao_500` | normal; hover (borda `latao_300`, texto `latao_300`); apertado (amassa e afunda 4 px conforme `t_press`, escurece 15%); foco (aro `corrente` 2 px); desativado (borda `latao_700`, texto `texto_mudo`, padrão de risco diagonal discreto) | `ui_clique`; desativado clicado: tremor + `ui_erro` + tooltip com o motivo |
| **Botão principal** | igual, com fundo `latao_500` e texto `tinta_900` | idem | idem |
| **Slot** | bolso de couro afundado; equipamento com aro de latão | vazio; cheio; hover (aro `latao_300`); arrastando (origem a 40%); destino válido (aro `corrente`); destino inválido (aro `carimbo` + ícone ⊘); quebrado (ícone de rachadura no canto + texto "quebrado" no tooltip); novo (ponto `corrente` até o 1º hover) | pegar / soltar (`ui_clique` em tom mais grave *(provisório)*) |
| **Barra** | trilho `couro_900`, moldura de latão; preenchimento + **barra fantasma** clara por trás | normal; baixa (<25%: moldura pulsa `carimbo`, ícone de aviso); cheia (brilho curto) | baixa: 1 batida, uma vez por queda |
| **Aba** | marcador de pano costurado no topo do painel | ativa (alta, texto `latao_300`); inativa (baixa, `texto_mudo`); hover | `ui_clique` |
| **Tooltip** | **papel de ofício** (`papel_100`) com texto `tinta_900`; 1ª linha em `fs_destaque`; comparação com o equipado em ▲/▼ e palavra | atraso 0,35 s, aparece em `t_hover` | nenhum |
| **Toast** | tira de papel com carimbo de tipo | entra, fica, sai; empilha até 3, os de cima sobem | por tipo |
| **Carimbo** | selo redondo/retangular em `carimbo`, levemente torto (±4°) | aplica com batida (`t_batida`) | `ui_carimbo` *(novo, provisório)* |
| **Seletor ‹ ›** | substitui `OptionButton` e as setas da criação; aceita ←/→ e roda do mouse | foco, desativado | `ui_clique` |
| **Balão de fala** | papel `papel_100` recortado à mão, contorno `tinta_900` 2 px, bico apontando para a cabeça de quem fala; texto `tinta_900` em `fs_corpo`; largura máx. 240 px, 3 linhas | nasce (`t_balao`); fica (F8); recuado (F9: 60% de alfa, escala 0,9); some | `npc_murmurio` curto por voz *(provisório; dono: `som.md`)* |
| **Caixa de diálogo** | papel de ofício com retrato à esquerda e plaquinha de nome; ver 3.3 | aberta; escrevendo; aguardando G; fechando | `ui_abrir` / `ui_fechar` |
| **Cartão de rendição** | etiqueta de papel presa por barbante acima do rendido, carimbo "RENDIDO"; ver 3.3 | fechado (só etiqueta); aberto (Poupar/Matar); segurando (anel enche); decidido | `ui_carimbo` ao abrir |
| **Indicador de clima** | plaquinha de latão sob o minimapa com ícone + palavra; ver 3.3 | só visual; com efeito de combate (carimbo pequeno "EFEITO"); trocando | `ui_carimbo` só quando o novo clima tem efeito de combate |

Implementação: `UiKit.theme() -> Theme` cobre `Button`, `PanelContainer`, `Label`, `LineEdit`, `OptionButton`, `ProgressBar`, `TooltipPanel`, `TooltipLabel` e foco; aplicado na raiz do `Hud`, do login e das janelas. Tooltip rico de item por `_make_custom_tooltip`. `UiAnim` (estático) com `abrir(c)`, `fechar(c)`, `apertar(c)`, `tremer(c)`, `pulsar(c)`, `contar(label, de, para)`. Conferir a API de `Theme`/`Tween` em `docs/engine-reference/godot/` antes de codar.

### 3.3 Telas

**Barra de baixo (HUD)**
- Esquerda: medalhão com nível (número grande) + nome da classe; barras de vida e recurso com barra fantasma.
- Exposição e Carga saem do texto e viram **mostradores**: Carga = tubo de cristal vertical (enche em `corrente`); Exposição = medidor de agulha com faixas Estável/Exposto/Queimado (rótulo sempre escrito). Só aparecem para quem nasceu sem Graça.
- Atalhos: ícone ou iniciais no centro; tecla em plaquinha no canto de cima; quantidade embaixo à direita; recarga = **varredura** escura no sentido horário com número só nos últimos 3 s, no rodapé, sem cobrir as iniciais; ao ficar pronta: pulso `corrente` (`t_pulso`). Apertar a tecla anima o slot (`t_press`) mesmo antes da resposta do servidor; recusa do servidor = tremor + `ui_erro`.
- XP: ganho mostra um "+N XP" que sobe da faixa; subir de nível = faixa enche, brilho de latão e "Nível N" em `fs_tela` no centro (1,6 s), som próprio.

**Toasts e mensagens**: três tipos, cada um com carimbo: **Sistema** (cinza, "AVISO"), **Recompensa** (latão, "RECEBIDO"), **Perigo** (`carimbo`, "ALERTA"). Duração pela fórmula F1. Fala de NPC **não** vai para o toast.

**Fala de NPC: balão e caixa** — **Decidido (Leonardo, 2026-12-03, V15):** os dois. Este GDD é dono da aparência e dos controles (revisão C30); qual fala aparece e sob que condições é de `npcs.md`, e oferta, aceitar/recusar e escolhas de missão são de `missoes.md` §3.4.

*Quando cada um* (decidido pelo cliente pelo tipo da fala; `npcs.md` marca cada fala como `solta` ou `conversa`):

| Situação | Forma |
| --- | --- |
| Fala que não pede resposta: cumprimento ao passar, comentário de rotina, bark, fala de inimigo de povo, súplica de rendido, fala de jogador (quando houver chat local) | **Balão** sobre a cabeça |
| Jogador aperta G num NPC com serviço (Consertar, Tratar, Comprar) ou missão ("!" oferta, "?" entrega, passo de história); ou cena de história que o NPC inicia | **Caixa de papel com retrato** |
| G num NPC sem serviço nem missão | **Balão** com uma fala dele; nunca abre caixa vazia |

- Se o NPC está com balão e o jogador aperta G para a caixa, o balão some (só alfa, 0,12 s) e a caixa abre; a fala do balão não se repete.
- Com a caixa aberta, balões do mesmo NPC são suprimidos; os de outros continuam, recuados (60% de alfa).

*Caixa*: papel de ofício ancorado acima da barra de baixo; retrato 96×96 *(provisório)* numa moldura de latão à esquerda (silhueta até haver arte), nome na plaquinha (serifada), texto que se escreve a 60 caracteres/s (clique ou G completa; outro G avança), botões de serviço e de missão no rodapé. Não pausa o jogo nem prende o movimento; some sozinha 4 s após a última linha se o jogador se afastar mais de 4 m.

*Balão*: ancorado acima do nameplate de quem fala, bico para a cabeça; dura F8; uma fala por balão (texto longo vira páginas de até 3 linhas, cada página com sua duração). Visível até 14 m, com o alfa de F4.

*Empilhamento* (vários NPCs e jogadores falando; F9):
- **Um balão por falante.** Fala nova do mesmo falante troca o texto no lugar (estalo de 0,08 s), sem novo balão.
- **No máximo 4 balões** na tela *(provisório)*. Prioridade: (1) fala dirigida ao jogador (marca de `npcs.md`), (2) fala de jogador do grupo, (3) o mais perto. Balão excedente espera até 2 s; depois a fala é descartada, exceto as dirigidas ao jogador, que vão ao registro (abaixo).
- **Sobreposição**: o mais perto fica na sua âncora; o mais longe sobe até não sobrepor (F9). Se ainda sobrepõe, fica **recuado** (60% de alfa, escala 0,9, desenhado por trás).
- **Fora da tela**: fala solta não aparece; fala dirigida ao jogador aparece presa à borda da tela, com o bico apontando para o falante.
- **Registro de falas**: toda fala (balão ou caixa) entra num registro de até 50 linhas com nome de quem falou, aberto por tecla *(provisório: L; vira aba do chat quando houver)*. É a "legenda" do jogo: nenhuma fala só existe na tela por alguns segundos.

**Cartão de rendição** — **Decidido (Leonardo, 2026-12-03, V5):** goblin, orc ou bruxa hostil derrotado se rende e o jogador decide se mata ou poupa, com efeito na reputação. Quem se rende, o prazo e o tamanho do efeito são de `bestiario-e-ecologia.md` e `npcs.md` (reputação); aqui só aparência e controles.
- Ao render-se, o inimigo ajoelha (animação de `personagens-e-animacao.md`), sai de alvo e ganha uma **etiqueta** de papel com o carimbo "RENDIDO" (batida) acima do nameplate, que muda de `carimbo` para `papel_100`. A súplica vem em balão.
- Até 3 m e de frente, o nameplate mostra "[G] Decidir". G abre o cartão (não modal; o mundo segue): **Poupar** (botão principal, foco inicial) e **Matar** (borda `carimbo` + ícone de lâmina). Abaixo, uma linha `texto_mudo` com a facção afetada e a direção (▲/▼ + palavra, sem número), texto de `npcs.md`.
- **Poupar** confirma com um toque (G, Enter ou clique). **Matar** exige **segurar** G, Enter ou o botão por `t_segurar` (0,8 s): um anel `carimbo` enche em volta do botão; soltar antes cancela sem efeito. Ação irreversível nunca sai de um toque só.
- Prazo: a janela de `bestiario-e-ecologia.md` §3.8 (20 s na rodada 2); o barbante da etiqueta encurta como barra de tempo; ao fim conta como Poupar (regra de lá). `t_segurar` (0,8 s) é o tempo de executar que o bestiário cita.
- Resultado: carimbo "POUPADO" (latão) e o rendido foge; ou "ABATIDO" (`carimbo`), sem número de dano. Em seguida, um toast de Sistema com a reputação ("Goblins ▲ lembram do seu gesto"), texto de `npcs.md`.
- Vários rendidos: cada um tem sua etiqueta; G escolhe o da frente mais próximo (mesma regra de interação). Vários jogadores: vale a primeira decisão que o servidor aceitar; o cartão dos outros fecha mostrando o carimbo do resultado.

**Indicador de clima** — **Decidido (Leonardo, 2026-12-03, V12):** o clima também afeta o combate (visão, estamina etc.). Estados, efeitos e valores são de `cenario-e-mapa.md` §3.7 (lidos dos dados, nunca escritos aqui); a UX garante que todo efeito seja visível.
- Plaquinha de latão sob o minimapa: ícone + palavra (Limpo, Nublado, Neblina, Garoa, Chuva, Vento, Cinza). Limpo fica em `texto_mudo`.
- Se o estado atual tem efeito de combate, a plaquinha leva um carimbo pequeno "EFEITO" e o tooltip (hover ou foco) lista cada efeito numa linha, com ícone e valor dos dados ("Visão: inimigos aparecem a 10 m").
- Durante a transição (`T_TRANSICAO` de cenário), a plaquinha mostra "Garoa → Chuva". Na troca, batida (`t_batida`); se o novo estado tem efeito de combate, **um** toast de Sistema ("Neblina: visão reduzida"); troca só visual não gera toast.
- **Todo efeito aparece onde age**: estamina, vida ou recurso alterados pelo clima ganham o ícone do clima no canto da moldura da barra enquanto durar (tooltip explica); visão reduzida multiplica as distâncias de F4 por `fator_visao` (dado de cenário). Nenhum efeito de clima é só "sentido".
- Partículas de clima são desenhadas atrás do HUD e nunca baixam o contraste de texto da interface.

**Rastreador de missão**: tira de papel por missão, título + "3/5 lobos" com mini-barra; avanço = número conta (`t_numero`) e a linha pisca `corrente` uma vez; objetivo cumprido = carimbo "CUMPRIDO" e a linha indica o NPC de entrega ("Fale com Marta"). Máx. 3 visíveis: a de história sempre + 2 escolhidas pelo jogador entre as ativas (revisão C25; o limite de ativas é de `missoes.md` §3.1).

**Inventário**: abas futuras (Mochila / Ofícios) já previstas no layout. Barra de peso própria: **alça de mochila** em couro com marcas em 100% e **120%** (D9: Pesado de 100% a 120%, travado acima de 120%; valores lidos de `Inventory.LOAD_*`; revisão C31), cor `latao` → `carimbo`, e o texto "Pesado"/"Travado" com ícone de bigorna. Ouro sai da barra de peso para uma linha própria com ícone. Prévia de arrasto = o ícone do item a 80% com a quantidade. A lixeira só aparece realçada durante o arrasto.

**Livro de skills**: caderneta com duas colunas (Básicas / da Classe). Cada linha: ícone, nome, pips de rank (●●○○○), botão "+" de 32 px, seletor de atalho ‹Q›. Skill travada mostra cadeado + "Nível 9". Atualiza **no lugar** (sem recriar linhas). Subir rank: pip enche com batida + som. Arrastar o ícone para Q/E/R/F também vincula (D8).

**Conserto**: cada linha mostra barra de durabilidade; consertar = barra enche (`t_barra`) + carimbo "CONSERTADO" + contador de ouro descendo. Sem recriar linhas.

**Criação**: nascimento vira a **primeira página**, sozinha: dois cartões grandes ("Com Graça" / "Sem Graça") com uma frase do mundo e o que muda (recurso, caminhos, Exposição), selo "Definitivo". A aparência vem na segunda página. Seletores aceitam ←/→.

**Login**: mesmo kit (painel de couro, papel para os campos, botão principal). Campos com foco `corrente`; erro = tremor do painel + mensagem em `carimbo` com ícone. O HUD fica oculto até entrar (hoje aparece vazio por trás).

**Nameplates**: cor por relação (jogador `texto_claro`, NPC de serviço `latao_300` com ícone do serviço, hostil `carimbo`, rendido `papel_100` com etiqueta, item no chão `papel_100` menor, com selo de cera se for Relíquia e rebites se Notável/Raro); NPC com missão mostra "!" (aceitar) ou "?" (entregar) em `corrente`. Alfa cai com a distância (F4).

**Texto flutuante**: tipos — dano causado (latão claro), dano recebido (vida), Brecha/Trinca (maior, com "!"; não há crítico aleatório, revisão C8), cura (estamina, "+"), errou ("errou", `texto_mudo`), XP (latão, menor), Exposição (+1 violeta). Tamanho pela fórmula F2, leve arco para o lado, números próximos empilham (F3).

**Minimapa**: mantém arte; adiciona marcador de missão rastreada (borda do círculo quando fora do alcance) e "!" dos NPCs. Sem zoom nesta rodada.

**Esc**: fecha a janela de cima (inclui caixa de diálogo e cartão de rendição; fechar o cartão não decide nada); com nenhuma aberta, abre o menu (quando existir). I, K e Esc sempre funcionam como alternância.

### 3.4 Acessibilidade básica

- Tudo navegável por teclado: foco visível (`corrente`), Tab/setas entre controles, Enter confirma, Esc volta. Controle de jogo (gamepad) fica para quando houver suporte de entrada.
- Nenhum estado só por cor: quebrado (ícone), travado (cadeado), indisponível (risco + motivo), perigo (ícone + palavra), raridade (palavra + rebites/selo), clima (ícone + palavra).
- Legendas: toda fala, em balão ou caixa, fica no registro de falas; a velocidade de texto vale para os dois.
- Ação irreversível (Matar) pede segurar; o tempo de `t_segurar` é ajustável nas opções (0,5–1,5 s).
- Opções: **escala da interface** 80–150% em passos de 10%; **reduzir movimento**; **sem tremor de tela**; **velocidade do texto** (instantâneo/rápido/normal).
- Contraste mínimo 4,5:1 para texto de corpo (papel/tinta ≈ 12:1; `texto_claro` sobre `couro_900` ≈ 14:1).
- Godot 4.5+ tem AccessKit: dar `accessibility_name` *(conferir nome exato na referência)* a botões só com ícone.

## 4. Formulas

- **F1. Duração do toast**: `d = clamp(2,0 + 0,045 × caracteres, 3,0, 8,0)` s *(provisório)*. Perigo: `d + 1,0`. Faixa 3–8 s (perigo 4–9). Ex.: 40 caracteres → 2,0 + 1,8 = 3,8 s; perigo 4,8 s.
- **F2. Tamanho do número flutuante**: `fs = fs_base × (1 + 0,6 × clamp(dano / vida_max_alvo, 0, 1))`, `fs_base` = 28 (equivale ao 36 × 0,008 atual em tela); Brecha/Trinca × 1,3. *(provisório)* Faixa 28–44,8 (com ×1,3: até 58,2). Ex.: 30 de dano em 120 de vida → 28 × 1,15 = 32,2; com Brecha 41,9.
- **F3. Empilhamento**: o n-ésimo número no mesmo alvo dentro de 0,4 s nasce `n × 0,25` m mais alto e alterna ±0,15 m na horizontal; após 4, soma num único número "−N". Faixa 0,25–1,0 m. Ex.: 3º número → 0,75 m acima; o 5º funde todos num "−N".
- **F4. Alfa do nameplate e do balão**: com `k = fator_visao` (1 sem efeito de clima; valor de `cenario-e-mapa.md`), `a = 1` até `8k` m; `a = lerp(1, 0, (dist − 8k) / 6k)` até `14k` m; 0 depois. Hostil em combate sempre 1; fala dirigida ao jogador nunca abaixo de 0,6. Faixa `a` 0–1. Ex.: k = 1, 11 m → 0,5; k = 0,75, 8 m → 1 − 2/4,5 = 0,56.
- **F5. Barra fantasma**: ao cair de `v0` para `v1`, a principal vai a `v1` em `t_barra`; a fantasma fica em `v0` por `t_sangria_espera` e vai a `v1` em `t_sangria`. Ao subir, a principal anima e não há fantasma. Quedas seguidas reiniciam a espera, sem passar de 1,0 s acumulado. Ex.: 0,8 → 0,5: principal em 0,5 aos 0,15 s; fantasma parte aos 0,35 s e chega aos 0,80 s.
- **F6. Vida baixa**: aviso quando `hp / hp_max < 0,25`; desliga ao passar de 0,30 (histerese). Ex.: 24/100 liga; 28/100 segue ligado; 31/100 desliga.
- **F7. Escala da interface**: `escala = opção × clamp(altura_janela / 720, 1, 2)`, arredondada a 0,25 para manter o pixel inteiro nas molduras. Faixa: opção × [1, 2]. Ex.: opção 1, 900 px → 1,25; 1 600 px → 2,0.
- **F8. Duração do balão**: `d = clamp(1,5 + 0,05 × caracteres_da_página, 2,5, 7,0)` s *(provisório)*; respeita a velocidade de texto (instantâneo não muda a duração). Faixa 2,5–7 s. Ex.: 60 caracteres → 4,5 s.
- **F9. Empilhamento de balões**: ordenar por distância crescente; para cada balão `b`, enquanto o retângulo de `b` em tela cruzar o de um balão já posto, subir `b` por (sobreposição + `sp_1`); teto de subida = 2 × altura de `b`. Se ainda cruza no teto, `b` volta à âncora e fica recuado. Recalcula a cada 0,1 s *(provisório)*, com o deslocamento animado em `t_hover` para não saltar. Faixa de subida 0 a 2 × altura. Ex.: balão de 40 px cruzando 10 px → sobe 14 px; teto 80 px.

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
- **Balão de quem morre, se rende ou sai do alcance**: some só com alfa em 0,12 s; a fala já está no registro.
- **NPC fala em balão enquanto o jogador lê a caixa de outro NPC**: o balão aparece recuado e não toca som acima do volume da voz da caixa.
- **Multidão (festa da vila)**: mais de 4 falantes perto, só os 4 de maior prioridade ganham balão; os outros vão ao registro só se forem dirigidos ao jogador.
- **Cartão de rendição e combate**: atacar ou usar skill fecha o cartão e cancela o segurar; afastar-se mais de 4 m também. Reabre com G enquanto o rendido estiver lá.
- **Rendido some (prazo, outro jogador decidiu, desconexão)** com o cartão aberto: o cartão fecha mostrando o carimbo do resultado por 1 s; nenhum segurar em andamento é aplicado.
- **Matar segurado com atraso do servidor**: o anel cheio fica travado em cheio até a resposta; recusa = tremor + `ui_erro`, rendido continua.
- **Clima muda no meio do combate**: o toast não cobre o centro da tela; ícones de efeito nas barras aparecem na mesma hora da regra (estado vindo de `cenario-e-mapa`).
- **Qualidade baixa / sem partículas**: o indicador de clima e os ícones de efeito continuam; são a fonte da informação, não as partículas.
- **Relíquia e daltonismo**: o selo e a palavra continuam distinguindo a Relíquia de dano/hostil mesmo se o vermelho não for percebido.

## 6. Dependencies

- **Arte de UI** (`tools/art/ui_kit.py`): novas peças 9-slice de couro, latão e papel; carimbos; ícones de estado (rachadura, cadeado, bigorna, aviso). Não é sprite de personagem.
- **Fontes**: uma pixel de corpo e uma serifada condensada (V14), licença livre; escolha do arquivo pendente.
- **Áudio** (`assets/audio/sfx_manifest.json`): usa `ui_clique`, `ui_abrir`, `ui_fechar`, `ui_erro`, `ui_notificacao`; novos `ui_carimbo`, `ui_pegar`, `ui_soltar`, `nivel_subiu`, `vida_baixa`, `npc_murmurio` *(provisório)*.
- **`npcs.md`**: marca `solta`/`conversa` e "dirigida ao jogador" em cada fala; súplica de rendido; linha de reputação do cartão e do toast.
- **`bestiario-e-ecologia.md`**: quem se rende, prazo até fugir, regra com vários jogadores (V5); **reputação** em `npcs.md`.
- **`cenario-e-mapa.md` §3.7**: estado do clima, transição e lista de efeitos de combate com valores, incluindo `fator_visao` (V12).
- **`itens.md` §3.2**: cor de raridade passa a seguir a tabela de 3.1 (Relíquia em `rar_reliquia`, V17).
- **`personagens-e-animacao.md`**: pose de rendido (ajoelhado); retratos 96×96 para a caixa.
- **Servidor/estado**: tipo do golpe (Brecha/Trinca, errou, cura) e XP por abate no evento de dano, para o texto flutuante; progresso por objetivo em `missoes` (hoje é texto pronto); relação NPC↔missão para "!"/"?".
- **Regras**: D8 (barra), D9 (peso), D16 (durabilidade), D21 (nascimento), D22 (Exposição), D24 (Carga), D26 (missões). Nada aqui as altera.
- **Configurações**: um lugar para guardar escala, reduzir movimento e velocidade de texto (não existe menu de opções hoje).
- **`classes.md`**: marcador da assinatura ao lado do recurso e aviso de Exausto no HUD.
- **`economia.md`**: janela de loja e de venda; preço final, aviso de "0 de ouro" e de cota.
- **`habilidades-e-efeitos.md`**: ícone de clima com efeito em uma linha.
- **`historia-e-progressao.md`**: códex e janela de sonho.
- **`oficios-e-producao.md`**: janela de ofício; cue da fisgada e do achado.
- **`pets.md`**: roda de comandos, painel do pet, caixa de nome e ícones.

## 7. Tuning Knobs

Todos em `UiKit`/`ui_tokens`.

| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| cores, tamanhos, espaços, tempos | 3.1 | tempos ×0,5–×2; tamanhos ±25%; cores com contraste ≥ 4,5:1 | identidade e leitura geral |
| F1 base / por caractere / mín. / máx. | 2,0 / 0,045 / 3,0 / 8,0 s | 1,5–3 / 0,03–0,06 / 2–4 / 6–10 | tempo para ler um aviso |
| F2 base / fator / Brecha-Trinca | 28 / 0,6 / ×1,3 | 22–34 / 0,3–1,0 / ×1,1–1,5 | leitura do peso do golpe |
| F3 janela / passo / limite de soma | 0,4 s / 0,25 m / 4 | 0,2–0,8 / 0,15–0,4 / 3–6 | poluição de números em golpes rápidos |
| F4 distâncias | 8 / 14 m | 6–12 / +4–8 m | quantos nomes e balões se veem |
| F5 espera / duração / teto | 0,35 / 0,45 / 1,0 s | 0,2–0,6 / 0,3–0,8 / 0,8–1,5 | leitura do dano recebido |
| F6 limiares | 0,25 / 0,30 | 0,2–0,35, saída ≥ entrada + 0,05 | quando o perigo é anunciado |
| F7 arredondamento | 0,25 | 0,25 fixo (pixel inteiro) | nitidez das molduras |
| F8 base / por caractere / mín. / máx. | 1,5 / 0,05 / 2,5 / 7,0 s | 1–2,5 / 0,03–0,07 / 2–3,5 / 5–9 | tempo para ler um balão |
| F9 teto de subida / intervalo | 2 × altura / 0,1 s | 1–3 × / 0,05–0,25 s | sobreposição × balões saltando |
| máx. toasts / missões no rastreador / números vivos | 3 / 3 / 24 | 2–5 / 2–5 / 12–40 | poluição da tela |
| atraso do tooltip | 0,35 s | 0,2–0,8 s | tooltip intrusivo × lento |
| velocidade do texto | 60 car/s | 30–120 | ritmo do diálogo |
| cartum: deslocamento / escala / rotação / antecipação | 12 px / 0,90–1,08 / ±4° / 0,03 s | 6–16 / 0,85–1,12 / ±2–6° / 0,02–0,06 | quanto a interface "pula" |
| máx. balões / espera / alfa recuado / largura | 4 / 2 s / 60% / 240 px | 3–6 / 1–4 s / 40–80% / 200–320 | conversa legível em grupo |
| linhas do registro | 50 | 30–200 | histórico × memória |
| `t_segurar` | 0,8 s | 0,5–1,5 s | ação segurada acidental × lenta |
| alcance do cartão | 3 m abre / 4 m fecha | 2–5 m, fecha ≥ abre + 1 | quando o cartão de NPC aparece |
| retrato | 96 px | 64–128 (múltiplo de 32) | leitura do rosto |
| cores de raridade | 3.1 | distinguíveis em daltonismo | reconhecer raridade |

## 8. Acceptance Criteria

1. Nenhum arquivo em `src/client/` usa `Color(...)`, tamanho de fonte ou duração literal para UI; tudo vem de `UiKit` (grep).
2. Nenhum controle exibe o tema padrão do Godot: captura de login, livro de skills (com seletor aberto) e tooltip de item em `production/qa/evidence/`.
3. Toda janela abre e fecha com animação de `t_abrir`/`t_fechar` e som; Esc fecha inventário, livro, conserto, criação (quando cancelável) e diálogo.
4. Com só o teclado: entrar, criar personagem, abrir o livro, subir um rank, vincular a Q e fechar, sempre com foco visível.
5. Levar dano mostra a barra fantasma; vida abaixo de 25% liga o aviso com ícone, e ele desliga acima de 30%.
6. Recarga de skill aparece como varredura sem sobrepor as iniciais; ao terminar, pulso de pronto.
7. Arrastar item acende destino válido em `corrente` e inválido com ⊘; a prévia mostra o ícone.
8. Subir rank e consertar atualizam a linha no lugar (o foco não se perde).
9. Fala solta aparece em balão sobre o NPC; G num NPC com serviço ou missão abre a caixa com nome e retrato (ou silhueta); G num NPC sem nenhum dos dois mostra balão, nunca caixa vazia (capturas dos três casos). Nenhuma fala de NPC vira toast; toasts nunca passam de 600 px nem ficam atrás de janela.
10. Com "reduzir movimento", nenhuma escala/amassa/tremor/subida/batida acontece e todo estado continua legível (captura).
11. A 1280×720 e a 1920×1080, em 80% e 150% de escala, nenhum texto fica abaixo de 13 px efetivos nem é cortado (capturas).
12. Exposição e Carga aparecem como mostradores, com rótulo escrito, só para personagens sem Graça.
13. Cinco NPCs falando ao mesmo tempo a até 10 m: no máximo 4 balões, nenhum par de balões não recuados se sobrepõe, e todas as falas dirigidas ao jogador estão no registro (captura + leitura do registro).
14. Em captura quadro a quadro de abrir janela, apertar botão e carimbo: há antecipação/sobra visíveis (escala fora de 0,97–1,03 em algum quadro) e nenhum texto aparece deformado (escala x ≠ y) em quadro algum.
15. Rendição: Poupar confirma com um toque; Matar só com 0,8 s segurado, e soltar antes não muda nada (teste com toque curto repetido 10×: zero mortes). Ambos dão carimbo de resultado e toast de reputação.
16. Clima com efeito de combate: plaquinha mostra ícone + palavra + "EFEITO", tooltip lista os efeitos com valores lidos dos dados, e cada barra afetada mostra o ícone do clima; com `--clima=limpo` nenhum ícone de efeito aparece (capturas).
17. Relíquia: nome em `rar_reliquia` no tooltip, selo no slot e no marcador do chão, palavra "Relíquia" escrita; nenhum nameplate, barra ou toast usa `rar_reliquia` (grep + captura).

### Perguntas abertas

- **P1. Material das janelas.** **Decidido (Leonardo, 2026-12-03, V13):** couro, latão e papel de ofício, com carimbos (como 3.1–3.2).
- **P2. Tipografia.** **Decidido (Leonardo, 2026-12-03, V14):** corpo em fonte pixel legível, títulos em serifada condensada (3.1).
- **P3. Fala de NPC.** **Decidido (Leonardo, 2026-12-03, V15):** os dois, balão para fala solta e caixa de papel com retrato para serviço/missão (3.3, F8, F9).
- **P4. Raridade.** **Decidido (Leonardo, 2026-12-03, V17):** tons apagados, só a Relíquia em vermelho (3.1; substitui a saída de C32).
- **P5. Animação da UI.** **Decidido (Leonardo, 2026-12-03, V9):** expressiva, estilo cartum, com regras de leitura (3.1).
- **P6. Registro de falas.** **Decidido (Leonardo, 2026-12-03; V31):** tecla própria agora; vira aba do chat quando o chat existir.
- **P7 — Decidido (Leonardo, 2026-12-03; "concordo com o restante"):** Matar exige segurar 0,8 s (regra do bestiário §3.8).
