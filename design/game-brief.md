---
status: reverse-documented
source: src/ (commit e1ca681) + roteiro Magicless v2.3
date: 2026-12-03
verified-by: Leonardo Moraes
---

# Game Brief: Infinity Adventure — Magicless

> **Reverse-documented from implementation** — gerado por `/reverse-document`
> a partir de `src/` em 2026-12-03, no commit `e1ca681`, e do roteiro "Magicless" v2.3.
> Registra o que o código **faz** mais as decisões de Leonardo de 2026-12-03; o que está
> marcado *(guessed)* ou *(provisional)* não foi confirmado. Onde este brief e o código
> divergem, não assuma que o brief é o requisito.

## In your words
"Na realidade quero um mundo ambientado no universo que este roteiro descreve." (2026-12-03, sobre o roteiro Magicless v2.3)

Formato escolhido: MORPG no universo. Jogadores criam personagens próprios no Império pós-guerra; Lucien, Helvra, a cria e os demais viram NPCs e eventos do mundo.

1. "Concordo, faz sentido com o universo." (classes como caminhos de nascimento: com Graça × sem Graça)
2. "Concordo, mas poderíamos designar que a vila e a floresta são próximas do principal campo de batalha."
3. "Concordo, muda apenas o nível para 15." (morte aumenta a Exposição; sessão completa = evoluir de classe, agora no nível 15)
4. "Sim, por hora só PvE"
5. "Um ponto sobre design, muda o estilo do jogo para 2.5D com pseudo pixel art detalhada." (2026-12-03)

**Pitch:** Um MORPG 2.5D em pseudo pixel art detalhada no Império pós-guerra de Auralis, onde ter magia define quem manda, e cada jogador vive da Graça com que nasceu ou aprende a ler a Corrente com as próprias mãos. *(guessed)*

**Genre:** MORPG de ação 2.5D, só PvE, servidor autoritativo.

**Controls:** WASD anda; Espaço/J/clique ataca; Q/E/R/F skills na direção do cursor (Shift = 2ª página); 1/2/3 poções; I inventário; K livro de skills; G interagir.

**Question:** O mundo do Magicless (Graça × Corrente, a Queima, a paz armada) sustenta um MORPG em que jogadores com e sem magia caçam juntos perto do antigo front? *(guessed)*

**Hooks:** A magia é critério de classe social, não só classe de personagem. Quem nasce sem Graça luta com estamina e circuitos e paga com a Exposição (a Queima); quem nasce com Graça usa mana. *(guessed)*

**Intent:**

## Look and references
- Look: 2.5D com pseudo pixel art detalhada: arte com leitura de pixel art, mas em alta resolução e rica em detalhe, sem a grade e a paleta restritas da pixel art estrita. Cenário 3D com personagens em sprite. *(você disse)* Diretriz de mundo medieval + dieselpunk: trincheira da 1ª Guerra com armadura de placas, máquinas de circuito movidas pela Corrente (`docs/arte/GUIA_DE_ESTILO.md`). *(você disse, 2026-12-03)* Luz e pós-processamento quentes; marcas da guerra na paisagem perto do front. *(guessed)*
- References: técnica 2.5D com sprites sobre cenário 3D (sem copiar obras); cuidados de originalidade da §7 do roteiro (Fullmetal Alchemist, Witch Hat Atelier, Fate, Stormlight).
- View: 2.5D · Camera: perspectiva frontal-isométrica, mais próxima.

## First minute
O personagem, um Vagante sem Graça, chega a Pedravale, vila da periferia do Império próxima ao principal campo de batalha da Grande Guerra, conversa na praça e segue a trilha para a floresta das bruxas, onde enfrenta o primeiro lobo. *(guessed, a partir do fluxo atual e da resposta 2)*

## Challenge
Os lobos da floresta atacam quem chega perto (hoje 30 HP, 7 de dano, aggro 5,5 m, respawn 15 s). Morrer custa 3 s de respawn, 10% da durabilidade máxima do equipamento e, para quem é sem Graça, sobe a Exposição. *(resposta 3; valor da Exposição a definir)*

## Core loop
- Sair da vila, caçar e coletar na floresta → XP, drops no chão (reserva de 30 s), ouro.
- Voltar à vila → consertar, trocar visual, subir ranks de skill, tratar a Exposição.
- Evoluir de classe no nível 15 e avançar para zonas mais perto do front.

## Goal & fail state
- Sessão completa: chegar ao nível 15 e escolher a classe definitiva com o Mestre de Classes.
- Falha: a morte não encerra nada, mas custa durabilidade e, para quem é sem Graça, Exposição.

## Features
- [x] Servidor autoritativo ENet com contas e personagens em SQLite
- [x] Progressão 1–50 (XP próx. nível = 100×nível)
- [x] Combate com skills (23), árvore de ranks e barra rápida
- [x] Inventário com slots e peso, equipamento visível com durabilidade e conserto
- [x] Drop no chão com reserva, ouro, poções
- [x] Customização de aparência na criação e no NPC
- [x] Evolução de classe no nível 15
- [x] Classes como caminhos de nascimento: todos começam Vagante; com Graça (mana e magias básicas → Mago, Curador, Invocador) × sem Graça (estamina → Guerreiro, Arqueiro; depois circuitos) (docs/design/sistemas-de-personagem.md D21)
- [x] Exposição para quem é sem Graça, subindo com a morte; curandeira trata por ouro (docs/design/sistemas-de-personagem.md D22)
- [x] Pedravale e a floresta reambientadas como vila da periferia e floresta das bruxas, perto do principal campo de batalha (texto, zonas e roteiro: docs/design/regiao-inicial.md seção 0; props de guerra pendentes da arte)

## Your systems
- classes e evolução · in the slice
- skills e barra rápida · in the slice
- inventário, peso e equipamento · in the slice
- Exposição (a Queima) · thin stand-in *(guessed)*
- circuitos, Carga e cristais · in the slice (D24)
- ofícios, coleta e pesca · coleta e pesca in the slice (D23); produção later
- pets · in the slice (D25: doma, combate, fome)
- missões e história do mundo · primeiras 5 missões in the slice (D26); arco do Cinzento later

## Keep
-

## Avoid
- PvP (por enquanto só PvE).
- Copiar obras de referência (ver §7 do roteiro).
- Termos modernos no texto do jogo ("engenharia", "física", "ciência") (roteiro §1).
- Herói fixo sem classes (a §5 do roteiro não vale para o MORPG).

## Out of scope
- [-] PvP · cut: só PvE por enquanto (2026-12-03)
- [-] Casa de leilão · cut: **Decidido (Leonardo, 2026-12-03; V32):** a troca direta de itens e ouro entre dois jogadores entra no escopo (regras em `gdd/economia.md` §3.8); leilão e venda assíncrona ficam fora
- Monetização *(guessed)*
- Ramos de romance e finais do roteiro *(guessed)*
- Capital (Solenne, Academia, Fosso), pântano, montanha e fronteira: depois da região inicial *(guessed)*
- Nômades do deserto e povo das marés (expansão, roteiro §1.7)

## Build order
1. Evolução no nível 15 e classes como caminhos de nascimento (com Graça × sem Graça). *(provisional)*
2. Exposição para quem é sem Graça, ligada à morte. *(provisional)*
3. Reambientar Pedravale e a floresta como vila da periferia e floresta das bruxas, perto do campo de batalha; ADR do mapa em chunks. *(provisional)*
4. Circuitos e Carga, depois ofícios, pets e missões. *(provisional)*

---
**Kill condition:** —

**Who it's for / what they feel:** —

**Games you love / don't:** —
