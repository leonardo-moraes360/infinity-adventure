# Epics Index

Last Updated: 2026-12-03
Engine: Godot 4.7 (CI 4.7.2)
Fonte: os GDDs "aprovados em visão" de `design/gdd/` e `design/ux/interface-e-componentes.md` (índice `design/gdd/systems-index.md`). Épicos de **evolução** do código existente em `src/`, não do zero. Números de balanceamento: sempre o GDD vigente, por seção.

| # | Epic | Layer | System (systems-index §2) | GDD | Stories | Status |
|---|------|-------|---------------------------|-----|---------|--------|
| 1 | [estado-persistente-v2](estado-persistente-v2/EPIC.md) | Foundation | 2 | vários + ADR-0002 | 5 stories | Ready |
| 2 | [mapa-dados-e-relogio-do-mundo](mapa-dados-e-relogio-do-mundo/EPIC.md) | Foundation | 3, 28 (dados) | cenario-e-mapa | 4 stories | Ready (ADR-0005 e adendo A do ADR-0003 aceitos) |
| 3 | [combate-fases-e-impacto](combate-fases-e-impacto/EPIC.md) | Core | 8, 31 | habilidades-e-efeitos §3.1–3.4 | 8 stories (slice 1) | Ready (ADR-P1) |
| 4 | [classes-ritmo-e-assinatura](classes-ritmo-e-assinatura/EPIC.md) | Core | 6, 7, 16 | classes | Not yet created | Ready |
| 5 | [estados-e-catalogo-de-skills](estados-e-catalogo-de-skills/EPIC.md) | Core | 9, 10, 17 (ação) | habilidades-e-efeitos §3.5–3.8 | Not yet created | Ready |
| 6 | [fauna-comportamento-e-aviso](fauna-comportamento-e-aviso/EPIC.md) | Core | 12, 13 | bestiario-e-ecologia §3.1–3.5, 3.11 | 1 story (slice 1) | Ready (§3.3: ADR-P1) |
| 7 | [itens-raridade-e-feitios](itens-raridade-e-feitios/EPIC.md) | Feature | 5, 14, 15, 17 (objeto) | itens | Not yet created | Ready |
| 8 | [economia-e-loja](economia-e-loja/EPIC.md) | Feature | 23 | economia + itens §3.8/3.12/3.13 | Not yet created | Ready |
| 9 | [npcs-vivos-e-servicos](npcs-vivos-e-servicos/EPIC.md) | Feature | 24 | npcs | Not yet created | Ready |
| 10 | [missoes-cadeias-e-quadro](missoes-cadeias-e-quadro/EPIC.md) | Feature | 22 | missoes | Not yet created | Ready |
| 11 | [oficios-coleta-e-producao](oficios-coleta-e-producao/EPIC.md) | Feature | 18, 19 | oficios-e-producao (+ bug player.gd:1136) | Not yet created | Ready |
| 12 | [pets-com-humor](pets-com-humor/EPIC.md) | Feature | 21 | pets | Not yet created | Ready |
| 13 | [bestiario-novas-familias](bestiario-novas-familias/EPIC.md) | Feature | 12 (famílias novas) | bestiario-e-ecologia §3.6–3.8, 3.10 | Not yet created | Ready |
| 14 | [arco-do-cinzento-e-progressao](arco-do-cinzento-e-progressao/EPIC.md) | Feature | 11, 25 | historia-e-progressao | Not yet created | Ready |
| 15 | [acampamento](acampamento/EPIC.md) | Feature | 20 | construcoes (bloco B) | Not yet created | Ready (ADR-P4) |
| 16 | [troca-entre-jogadores](troca-entre-jogadores/EPIC.md) | Feature | 33 | economia §3.8 | Not yet created | Ready |
| 17 | [animacao-cartum](animacao-cartum/EPIC.md) | Presentation | 26, 27 | personagens-e-animacao | 3 stories (slice 1) | Ready |
| 18 | [som-golpe-e-manifesto-v2](som-golpe-e-manifesto-v2/EPIC.md) | Presentation | 30 | som §3.4–3.9 | 3 stories (slice 1) | Ready |
| 19 | [interface-tema-e-componentes](interface-tema-e-componentes/EPIC.md) | Presentation | 29, 31 | ux/interface-e-componentes | 1 story (slice 1) | Ready |
| 20 | [cenario-visual-e-clima](cenario-visual-e-clima/EPIC.md) | Presentation | 28 | cenario-e-mapa (visual) | Not yet created | Ready |
| 21 | [arquitetura-da-vila](arquitetura-da-vila/EPIC.md) | Presentation | — (construções A) | construcoes (bloco A) | Not yet created | Ready |
| 22 | [musica-e-ambiencia](musica-e-ambiencia/EPIC.md) | Presentation | 30 | som §3.1–3.3, 3.10–3.11 | Not yet created | Ready |

Sem épico próprio: sistemas 1 (rede), 4 (movimento/câmera) e 32 (qualidade gráfica) — já "implementados" e sem pedido de mudança nos GDDs além do que os épicos acima tocam. Sprites das 6 classes: frente do PR #59, sem épico.

## Ordem sugerida (Foundation → Core → Feature → Presentation)

A ordem por camada é a das dependências; o **primeiro slice** (abaixo) corta camadas de propósito e vem antes de tudo menos dos ADRs que ele exige.

1. **ADRs**: ADR-P1 (bloqueia o slice); aceitar ADR-0001; ADR-P5 recomendado.
2. **Primeiro slice** (abaixo).
3. **Foundation**: 1 estado-persistente-v2 → 2 mapa-dados-e-relogio-do-mundo (ADR-P2 antes da parte de clima).
4. **Core**: 3 combate (resto) → 4 classes → 6 fauna (resto) → 5 estados/catálogo.
5. **Feature**: 7 itens → 8 economia → 9 npcs → 10 missões → 11 ofícios (o bug pode entrar a qualquer hora) → 12 pets → 13 bestiário novo → 14 arco → 15 acampamento (ADR-P4) → 16 troca.
6. **Presentation** (pode correr em paralelo a Feature, em outra frente): 19 interface (tema e componentes) → 17 animação (Camada B após PR #59) → 18 som (resto) → 20 cenário visual → 21 arquitetura da vila → 22 música e ambiência.

## Primeiro slice recomendado: "o golpe que pesa"

Objetivo: a maior redução de "duro" sentida na mão, o mais cedo possível. Um Vagante bate num lobo e a troca de golpes **se lê e pesa**. Stories tiradas de quatro épicos:

| Épico | Recorte | Seções |
|---|---|---|
| combate-fases-e-impacto | fases do ataque básico + evento de acerto confirmado; hit-stop, empurrão, piscar; dash por ticks; telegrafia até o impacto | habilidades §3.1–3.4 |
| fauna-comportamento-e-aviso | só o preparo publicado (`windup_until`) do lobo e dos animais | bestiário §3.3, §4 (tempos de preparo) |
| animacao-cartum | Camada A: segurar o preparo, squash no impacto, idle/respiração, ritmo do passo, virada sem reiniciar, morte com queda | personagens §3.2 |
| som-golpe-e-manifesto-v2 | som de acerto só na confirmação, por material e escala; anti-repetição e variação de volume; prioridade "o que acontece com você" | som §3.4, §3.5, §3.8 |
| interface-tema-e-componentes | número flutuante por tipo (dano, crítico, errou, cura) | ux §3.2 + F do texto flutuante |

Pré-requisito: **ADR-P1**. Validação: captura/vídeo em `production/qa/evidence/` de antes × depois do Vagante contra o lobo; os critérios §8 de habilidades (impacto e telegrafia) e de bestiário (preparo do lobo) passando. Sabemos que deu certo se um playtest disser que dá para esquivar do lobo por leitura, não por sorte.

### Slice 1 — ordem de execução

16 stories (`/create-stories`, modo autônomo, 2026-12-03; pedido do dono = aprovação). A espinha é o plano de migração do **ADR-0004** (`docs/adr/0004-acao-em-fases-e-confirmacao-de-acerto.md`, **aceito pelo Leonardo em 2026-12-03**): as stories governadas por ele estão `Ready` e seguem a ordem abaixo, com o spike S1-00 primeiro. Três stories não dependem do ADR e formam uma frente paralela (S1-A..C). Testes: `tests/test_*.gd` no runner `tests/run_tests.gd` (ele não lê subpastas, por isso não `tests/unit/`). QL-STORY-READY pulado — modo solo.

| Passo | Story | Tipo | Etapa ADR-0004 | Depende de | Status | Est. |
|---|---|---|---|---|---|---|
| S1-00 | [combate/000 Spike de rede 4.7.2 + captura "antes"](combate-fases-e-impacto/story-000-spike-rede-godot-472.md) | Integration | 0 | — | Ready | S |
| — | *Dono aceita (ou ajusta) o ADR-0004 com o resultado do spike; desbloqueia S1-01..S1-12* | — | — | S1-00 | decisão | — |
| S1-01 | [combate/001 Base pura: Ticks, ActionRunner, HitEvent, F1–F3](combate-fases-e-impacto/story-001-base-pura-ticks-runner-formulas.md) | Logic | 1 | S1-00 (ADR aceito) | Ready | L |
| S1-02 | [combate/002 Acerto confirmado: CombatResolver + CombatFeed](combate-fases-e-impacto/story-002-acerto-confirmado-combat-feed.md) | Integration | 2 | S1-01 | Ready | L |
| S1-03 | [combate/003 Deslocamento por ticks](combate-fases-e-impacto/story-003-deslocamento-por-ticks.md) | Logic | 3 | S1-02 | Ready | M |
| S1-04 | [combate/004 Fases do jogador + cadeia do básico](combate-fases-e-impacto/story-004-fases-do-jogador-e-cadeia-do-basico.md) | Logic | 4 (servidor) | S1-03 | Ready | L |
| S1-05 | [combate/005 Campo `action`, predição, telegrafia](combate-fases-e-impacto/story-005-campo-action-predicao-e-telegrafia.md) | Integration | 4 (cliente) | S1-04 | Ready | L |
| S1-06 | [fauna/001 Preparo publicado do lobo e animais](fauna-comportamento-e-aviso/story-001-preparo-publicado-lobo-e-animais.md) | Logic | 5 (mobs) | S1-05 | Ready | M |
| S1-07 | [combate/006 Esquiva compensada](combate-fases-e-impacto/story-006-esquiva-compensada.md) | Logic | 5 (jogador) | S1-06 | Ready | L |
| S1-08 | [interface/001 Número flutuante por tipo](interface-tema-e-componentes/story-001-numero-flutuante-por-tipo.md) | UI | 2 (consumidor) | S1-02 (pode subir para logo após S1-02) | Ready | M |
| S1-09 | [som/003 Acerto por material só na confirmação](som-golpe-e-manifesto-v2/story-003-acerto-por-material-so-na-confirmacao.md) | Integration | 2–5 (consumidor) | S1-C, S1-02, S1-05, S1-06 | Ready | M |
| S1-10 | [animação/002 Preparo segurado e golpe do atacante](animacao-cartum/story-002-preparo-segurado-e-golpe-do-atacante.md) | Visual/Feel | 6 | S1-A, S1-05, S1-06 | Ready | M |
| S1-11 | [animação/003 Reação ao acerto (hit-stop, flash, recuo)](animacao-cartum/story-003-reacao-ao-acerto-hitstop-flash-recuo.md) | Visual/Feel | 6 | S1-A, S1-02, S1-03 | Ready | L |
| S1-12 | [combate/007 Validação do slice (antes × depois, playtest)](combate-fases-e-impacto/story-007-validacao-do-slice.md) | Integration | Validação | todas | Ready | M |
| **Frente paralela (sem ADR; começa já)** | | | | | | |
| S1-A | [animação/001 SpriteMotion: respiração, passo, virada, morte](animacao-cartum/story-001-sprite-motion-vida-parada-passo-virada-morte.md) | Visual/Feel | — | — | Ready | L |
| S1-B | [som/001 Manifesto v2: variação e anti-repetição](som-golpe-e-manifesto-v2/story-001-manifesto-v2-variacao-e-anti-repeticao.md) | Logic | — | — | Ready | M |
| S1-C | [som/002 Prioridade, barramentos, limite de vozes](som-golpe-e-manifesto-v2/story-002-prioridade-e-limite-de-vozes.md) | Logic | — | S1-B | Ready | M |

Caminho crítico: S1-00 → S1-01 (ADR-0004 aceito em 2026-12-03) → 02 → 03 → 04 → 05 → 06 → 07 → 12 (7 L/M em série). Totais: 7 Logic, 5 Integration (com o spike), 3 Visual/Feel, 1 UI; 16 Ready. Sem histórico de velocidade (`production/sprints/` vazio): estimativas não calibradas.

## ADRs que faltam (pré-requisitos; nenhum foi escrito)

| Id provisório | Decisão | Bloqueia |
|---|---|---|
| **ADR-P1** | Ação em fases e confirmação de acerto no servidor autoritativo (`windup_until`, acerto confirmado → cliente, hit-stop, dash por ticks, latência) | slice; combate; fauna §3.3; golpe de animação e som |
| **ADR-P2** | Relógio do mundo e clima determinístico compartilhado (servidor + clientes, sem rede) | clima em mapa, estados §3.8, cenário, música, pets/fauna/acampamento no clima |
| **ADR-P3** | Formato de dados de conteúdo (espécies+traços, perfis de NPC, cadeias de missão, receitas, feitios, catálogo de skills) | stories de dados de fauna, npcs, missões, ofícios, itens, bestiário, arco |
| **ADR-P4** | Objetos colocados por jogador (posse, expiração, colisão, replicação por chunk, persistência de baú) | acampamento |
| **ADR-P5** (recomendado) | Decomposição de `src/entities/player.gd` (1758 linhas: combate, serviços, coleta, missões, pet) em componentes de servidor | reduz conflito entre quase todos os épicos |
| ADR-0001 | Está **proposto**; aceitar | cobertura formal de todo épico que o cita |
| ADR-0003 (atualização) | camada `marcas.png`, campos `tinta`/`tipo`/`estado` | mapa-dados, arquitetura-da-vila |

## Registro da execução (`/create-epics all`, modo autônomo)

- **Aprovação**: o pedido do dono ("Transforma em épicos") vale como aprovação do conjunto; nenhuma pergunta por épico foi feita (registro, não pergunta).
- **Desvios do procedimento da skill, e por quê**:
  - `workflow: minimal` manda tirar épicos do `design/game-brief.md`; o dono pediu os GDDs, então a fonte são os GDDs, e as tabelas de ADR ficaram (o pedido pediu ADRs como pré-requisito).
  - Não existe `docs/architecture/architecture.md` (a skill pararia em `standard`/`full`). Módulos tirados da coluna "Código" do `systems-index.md` §2 e de `src/`, sem inventar fronteira nova.
  - TR registry vazio: cada épico aponta para §8 do seu GDD como requisitos; rodar `/architecture-review` para ter TR-IDs.
  - Épicos por fatia de GDD, não um por GDD: habilidades (2), bestiário (2), som (2), construções (2), economia (2, troca separada); mais 1 Foundation transversal (estado persistente).
- **Fora de escopo de propósito**: §3.8 "Depois do 15" (história) e §3.9 "Próximas regiões" (bestiário) — o brief deixa outras regiões para depois; leilão e PvP (cortados no brief); sprites de classe (PR #59).
- **Engine Risk**: nenhum ADR traz risco próprio; todos marcados ALTO pelo `VERSION.md` (4.7 pós-corte; instalado "NOT DETERMINED").

## Revisão de producer (PR-EPIC)

PR-EPIC: CONCERNS

(Gate desligado pelo config — `review_mode: solo` — mas rodado a pedido do dono.)

- **Estrutura realista**: cada épico tem um dono de código claro, seções do GDD citadas e fora-de-escopo explícito; nenhum duplica outro. 22 épicos é muito para uma pessoa, mas o slice e a ordem permitem fechar um de cada vez.
- **Sem cronograma nem capacidade**: não há `production/milestones/` nem `team.size`; não dá para dizer se cabe numa data. Achado, não bloqueio: definir um marco (ex.: "região 1–15 sem duro") antes do `/sprint-plan`.
- **Ponto quente `player.gd`**: 1758 linhas tocadas por ~12 épicos. Sem ADR-P5, épicos em paralelo vão conflitar; recomendo uma story de extração antes da Feature.
- **ADRs**: 4 faltando + ADR-0001 proposto. Só ADR-P1 bloqueia o slice; os outros podem vir camada a camada.
- **Números em fluxo**: economia, ofícios e bestiário estão em simulação; stories devem implementar knobs como dados e ler o GDD, nunca fixar números.
- **Pendências de design abertas** que viram bloqueio de story: pesos de raridade sem faixa (itens), linha de clima do bestiário, coluna de efeito em habilidades, proposta de ofícios para construções (`design-review-2026-12-03.md` §3.2a/§3.3).
- **Escopo**: épicos de Feature escritos antes do Core estar perto de pronto (a skill avisa); reler o GDD de cada épico de Feature ao começá-lo.

## Next

`/create-stories combate-fases-e-impacto` (depois do ADR-P1). Foundation e Core prontos é o que `/gate-check production` vai pedir.
