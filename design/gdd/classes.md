---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
system: classes
depends-on: docs/design/sistemas-de-personagem.md (D5, D6, D15, D21, D22, D24), design/gdd/habilidades-e-efeitos.md
---

# Classes: Vagante (sem Graça / com Graça) e as cinco evoluções

## 0. Diagnóstico: o que está duro hoje

- **As classes são tabelas de números.** Fora `heal_on_attack` do Curador (`src/shared/game_classes.gd:80`), nenhuma classe tem uma regra própria; Guerreiro, Mago e Invocador diferem só em vida, ataque, alcance e recarga (`game_classes.gd:37-92`). Na mão, todas fazem "clique, espera a recarga, clique".
- **A estamina não acaba, então o sem Graça não sente o corpo.** Regeneração de 10/s (`game_classes.gd:126`) contra o custo do básico: Vagante gasta 6 a cada 0,6 s = 10/s (`game_classes.gd:34`), empate exato; Arqueiro gasta 8,75/s. O sem Graça ataca para sempre, sem fôlego nem cansaço, o oposto da fantasia de quem luta com o próprio corpo.
- **A mana acaba rápido e volta devagar, sem ritmo.** 3/s (`game_classes.gd:125`) contra 10/s do Mago (`game_classes.gd:56`): ~14 s de ataque e depois espera. Não há "jeito certo" de gerir mana, só esperar.
- **O Vagante não tem escolha de rank.** Pontos = nível (`src/shared/skills.gd:239-240`); o sem Graça tem 3 skills × 5 ranks = 15 pontos e chega ao nível 14 com 14: no fim da fase Vagante já subiu quase tudo. Os 14 primeiros níveis, que são a sessão inteira (brief: "sessão completa = evoluir no 15"), não têm decisão de build.
- **Graça × sem Graça só muda a barra.** Os dois Vagantes têm o mesmo ataque (8 +1/nível), a mesma recarga quase igual (0,6 × 0,8 s) e o mesmo golpe instantâneo (`src/entities/player.gd:395-412`). O nascimento, o tema central do universo, não se sente no dedo.
- **A arma não muda o ritmo.** `Combat.PATTERNS` (`src/shared/combat.gd:9-22`) muda alcance e ângulo, mas a cadência vem da classe (`cooldown`), então machado e adagas batem no mesmo tempo.

## 1. Overview

Cada classe passa a ter três camadas de identidade: (1) um **ritmo de recurso** que vem do nascimento (o sem Graça cansa e se recupera; o com Graça flui e se acalma), (2) uma **mecânica-assinatura** por classe, uma regra pequena e legível que muda como se joga, e (3) a **cadência da arma**, que define o peso de cada golpe. Os números de atributo continuam em `GameClasses.DEFS`; as regras novas são campos de dados, não código por classe. As listas de skills (D5) e o caminho travado (D21) não mudam.

## 2. Player Fantasy

Estética MDA principal: **Challenge** e **Sensation**, com **Fantasy** de classe social.

- **Sem Graça: o corpo como ferramenta.** "Eu luto com o que tenho, até o fôlego acabar." Golpes imediatos e pesados, pausas para respirar, e picos de poder que vêm da Corrente roubada dos mortos (Carga) e cobram no corpo (Exposição). Força que custa.
- **Com Graça: o privilégio que flui.** "A Graça me obedece, desde que eu tenha calma." Cada magia tem um instante de preparo (o brilho na mão) e alcance maior; errar custa tempo, nunca o corpo. Quem tem Graça raramente fica sem nada, mas é punido por pressa.
- Guerreiro: a muralha que ganha **ímpeto** a cada golpe. Arqueiro: o caçador que **firma o pé** e acerta onde quer. Mago: o erudito que **combina** fogo e gelo. Curador: quem **guarda** a Graça do que fere para devolver como cura. Invocador: quem **escolhe a Presa** e deixa o espírito terminar.

SDT: Autonomia pela escolha de arma e de ranks; Competência pelo ritmo legível (sei por que fiquei sem fôlego); Relação pelas assinaturas que se completam em grupo (o Arqueiro prende, o Guerreiro aproveita a brecha).

## 3. Detailed Rules

### 3.1 Ritmo por nascimento

**Sem Graça (estamina)** (o nome "Fôlego" fica só para a skill de D5; revisão N3)
1. Gastar estamina pausa a regeneração por `stamina_regen_delay` (0,6 s *(provisório)*). Depois a estamina volta a 14/s *(provisório; hoje 10/s)*.
2. Chegar a 0 de estamina causa **Exausto** por 1,2 s *(provisório)*: movimento ×0,7 e o próximo básico sai sem custo, mas não pode usar skill de estamina (exceção: o Rolamento, ver §5). É um aviso, não uma punição longa.
3. O 1º e o 2º elo do básico do sem Graça **não têm preparo de regra** (o servidor aplica o dano no quadro em que o comando chega): "ataca na hora" (V3). O **fecho** (3º elo) tem preparo de regra de 0,12 s, para caber a antecipação marcada do estilo cartum (V9). O peso vem do hit-stop, do empurrão e do follow-through na recuperação (habilidades §3.2, §3.3). A antecipação visual dos 1º e 2º elos continua comprimida a ≤ 40 ms (personagens §3.4; revisão C5); a expressividade cartum desses elos vai para o contato e a recuperação, nunca para antes do dano.
4. Carga e circuitos (D24) seguem iguais. Novo: circuito usado com a Carga em 100 ganha +25% de efeito ("transbordar") *(provisório)*, para dar uma razão de guardar Carga em vez de gastar assim que dá.

**Com Graça (mana, "fluxo")**
1. Toda magia, incluindo o básico, tem **preparo** de 0,18 s *(provisório; era 0,15 s, subiu para caber antecipação com squash marcado, V9)* com brilho na mão (telegrafia do próprio jogador). Durante o preparo o personagem entra na **postura de foco** (V3: "outra postura"; pose de personagens §3.4): pode andar a ×0,8 da velocidade; tomar dano não cancela (a Graça é estável). Rolamento cancela o preparo sem custo (habilidades §3.1 regra 2).
2. Regeneração de mana em dois degraus: 3/s base; depois de `calm_delay` (1,5 s *(provisório)*) sem gastar mana, entra em **Calma**: 9/s *(provisório)*.
3. Não existe "sem mana" com punição; o básico de Graça custa a metade quando a mana está abaixo de 20% (o cajado ainda bate fraco) *(provisório)*.
4. Não acumula Exposição nem Carga (D21, D22, D24 continuam).

Resultado na mão: o sem Graça alterna **rajada de ~6 s / respiro de ~4 s**; o com Graça alterna **cadência regular / pausa curta de reposição**, e ganha alcance e precisão.

### 3.2 Vagante: a fase 1–14

- **Sem Graça:** armas porrete e adagas. Básico em **cadeia de 3 golpes** (ver habilidades §3.2): o 3º golpe empurra. A lista D5 não muda; para a fase 1–14 ter decisão, cada básica ganha **escolha no rank 3** entre duas variantes (ver habilidades §3.6), e o circuito encaixado (D24) passa a ser a segunda fonte de escolha do sem Graça.
- **Com Graça:** cajado e orbe. Básico é projétil com preparo; Centelha e Alento como hoje, com o ritmo de Calma e a mesma escolha no rank 3. Sente-se "mais lento para começar, mais seguro de longe".
- **Decidido (Leonardo, 2026-12-03; V3):** Graça × sem Graça aparece em tudo. Sem Graça ataca na hora e o fôlego acaba (§3.1 sem Graça); com Graça tem preparo curto, mais alcance e outra postura (§3.1 com Graça, postura de foco). No feedback, a Graça soa **limpa** e a Carga/circuito soa **suja** (habilidades §3.4; dono do som: `som.md`). A desconfiança educada da vila com quem tem Graça é regra de reputação/NPC (`npcs.md`), não de classe.

### 3.2b Graça diante dos autômatos (V6)

**Decidido (Leonardo, 2026-12-03; V6):** autômatos da guerra atacam **primeiro** quem tem Graça (regra de alvo: `bestiario-e-ecologia.md`, dono da IA). Para isso virar papel tático, e não punição extra para um lado:
1. **Runa hesitante** (com Graça): dano recebido de autômato ×0,85 *(provisório)*. As runas do autômato reconhecem a Graça e o golpe hesita. Só contra autômatos.
2. **Flanco** (qualquer um, pensado para o sem Graça): acertar um autômato cujo alvo atual é **outro** jogador conta como **Brecha** (+20%, habilidades F1). Não soma com outra Brecha (B é 0 ou 1).
3. Sem ninguém com Graça em alcance, o autômato escolhe alvo pelo padrão do bestiário: o sem Graça sozinho enfrenta o mesmo autômato de sempre, sem penalidade nova.
4. Resultado em grupo misto: quem tem Graça "puxa" e aguenta; o sem Graça flanqueia. Sozinho com Graça: todo autômato vem em você, mas toma 15% menos.

### 3.3 Mecânicas-assinatura

Cada uma é uma regra só, mostrada no HUD como um marcador pequeno ao lado da barra de recurso.

| Classe | Assinatura | Regra |
|---|---|---|
| Guerreiro | **Ímpeto** | Cada acerto do básico ou de skill corpo a corpo dá 1 Ímpeto (máx. 3). Cada Ímpeto: +6% de dano e +10% de resistência a empurrão. Perde tudo após 2,5 s sem acertar. Golpe esmagador **consome** o Ímpeto: +0,25 s de atordoar por Ímpeto. |
| Arqueiro | **Pé firme** | Ficar sem andar por 0,5 s arma o Pé firme (o arco brilha). O próximo disparo (básico ou skill de projétil) sai com +30% de dano e +40% de velocidade, e consome. Rolamento e Recuo **não** quebram o Pé firme já armado (recompensa quem reposiciona e para). |
| Mago | **Afinidade** | Bola de fogo deixa **Em brasa**; Raio gélido deixa **Lento**. Acertar um alvo Em brasa com gelo, ou Lento com fogo, causa **Trinca** (nome provisório; revisão N2): +40% de dano nesse acerto e remove os dois efeitos. |
| Curador | **Graça guardada** | Substitui `heal_on_attack`. Cada acerto do básico guarda 1 carga (máx. 5) em vez de curar na hora. Cura e Bênção consomem as cargas: +15% de efeito por carga. Sem grupo, o Curador ainda se cura bem; em grupo, decide quando devolver. |
| Invocador | **Presa** (nome provisório; revisão N1) | O básico põe Presa no alvo atingido por 4 s (um alvo por vez). O Espírito lobo prioriza o alvo com Presa e causa +35% de dano nele. Correntes sombrias em alvo com Presa dura +50%. |

### 3.4 Cadência da arma

A recarga do básico deixa de ser só da classe: `cooldown_efetivo = cooldown_classe × cadência_arma` (Fórmula F2). Faixas *(provisórias)*: adagas 0,75; espada e escudo 1,0; porrete 1,05; lança 1,1; machado 1,3; arco 1,0; besta 1,35; cajado 1,0; orbe 0,85; livro 1,1; cajado de folha 0,95. Armas mais lentas batem mais forte (F2) e empurram mais (habilidades §3.3). Espada e escudo ganha **Guarda**: parado e sem atacar por 0,4 s, recebe 15% menos dano de frente *(provisório)*.

### 3.5 Evolução no 15

**Decidido (Leonardo, 2026-12-03; V33):** evoluir custa ouro, pago ao Mestre de Classes: **500** (faixa 300–700; o dono do valor é `economia.md` §4.8, que o mede contra o saldo no 15: ≈ 1 265 na simulação de 2026-12-03; o 300 daqui estava desatualizado). Sem o ouro, o Mestre mostra "Faltam N de ouro" e o jogador segue Vagante, sem perder XP. O respec (100) continua à parte.

Ao evoluir, o marcador de assinatura aparece com um aviso de uma linha ("Ímpeto: acerte em sequência para bater mais forte"). As assinaturas são passivas da classe, não ocupam slot nem ponto.

## 4. Formulas

**F1. Estamina (sem Graça).** Por tick: se `t_desde_gasto ≥ regen_delay`, `estamina += regen × dt`. Vagante: 60 de estamina, básico 6 a cada 0,6 s → rajada de 10 golpes ≈ 6,0 s; recuperação de 0 a 60 = 0,6 + 60/14 ≈ 4,9 s. Guerreiro com espada (80, custo 8, 0,7 s): 10 golpes ≈ 7,0 s; volta em ≈ 6,3 s. Alvo de desenho: razão rajada:respiro entre 1:0,6 e 1:1.

**F2. Cadência e dano da arma.** `recarga = cooldown_classe × c`; `dano_basico = ataque × (0,6 + 0,4 × c)` (é o fator `arma(c)` da fórmula única de dano, habilidades F1; F4–F7 abaixo só dão o valor de cada multiplicador; revisão C6). Assim o dano por segundo cai devagar com armas lentas (machado c=1,3: dano ×1,12, recarga ×1,3, DPS ×0,86) e o que compensa é empurrão, arco largo e hit-stop. Adagas c=0,75: dano ×0,9, DPS ×1,2, arco estreito, quase sem empurrão.

**F3. Fluxo (com Graça).** `regen = calma ? 9 : 3` mana/s. Mago (100, custo 10/1,0 s): 10 magias seguidas, depois 1,5 s + 100/9 ≈ 12,6 s para encher do zero; reposição parcial típica de 3 s entre grupos de lobos rende ≈ 1,5×3 + 1,5×9 = 18 mana.

**F1b/F3b. Clima no recurso (V12).** `regen_efetiva = regen × k_clima_recurso`, com `k_clima_recurso ∈ [0,8; 1,0]` dado por habilidades §3.8/F6 (estamina em garoa; mana em vento/cinza; a chuva, desde a rodada 2, abafa o som e não toca recurso). Ex.: Vagante sem Graça sob garoa (×0,9, habilidades §3.8): 14 × 0,9 = 12,6/s; respiro de 0 a 60 = 0,6 + 60/12,6 ≈ 5,4 s (razão 1:0,89, ainda dentro do alvo 1:0,6–1:1). Pior caso (×0,8): 0,6 + 60/11,2 ≈ 6,0 s = 1:1, o teto do alvo. O teto ×0,8 existe para isso.

**F4. Ímpeto.** `dano × (1 + 0,06 × impeto)`; máx. +18%.

**F5. Pé firme.** `dano × 1,3`, `velocidade × 1,4`. Arqueiro alternando "para, atira, rola, para" ≈ 1 disparo firme a cada 1,3 s.

**F6. Trinca.** `dano × 1,4` no acerto que fecha a combinação.

**F7. Graça guardada.** `cura × (1 + 0,15 × cargas)`; com 5 cargas, ×1,75.

**F8. Runa hesitante.** `dano_recebido = dano_autômato × 0,85` quando o alvo tem Graça; aplicado depois da fórmula de dano (habilidades F1) e antes do mínimo 1. Ex.: golpe de autômato de 40 num Mago → 34. Faixa do knob: 0,75–0,95.

**F9. Ataque e recarga base por classe** *(novo; balanceamento 2026-12-03, `design/balance/relatorio-balanceamento-2026-12-03.md`; antes só em `game_classes.gd`)*. `ataque(L) = round(ataque_1 + por_nível × (L − 1))` (o código passa a aceitar `attack_per_level` fracionário). Vida, recurso, alcance e custo ficam como em `game_classes.gd`. Alvo: no nível 15, no Pinheiral, o tempo para abater (TTK) de cada evolução fica a ±20% da média das cinco.

| Classe | ataque_1 | por nível | Ataque no 15 (sem arma) | Recarga do básico | TTK no 15 vs média (antes → depois) |
|---|---|---|---|---|---|
| Vagante sem Graça | 8 | 1 | 22 | 0,6 | — |
| Vagante com Graça | 8 | 1 | 22 | **0,75** (era 0,8) | (vs sem Graça nas mesmas zonas: +18–28% → +12–17%) |
| Guerreiro | **12** (era 14) | **1,5** (era 2) | 33 (era 42) | 0,7 | −34% → −15% |
| Arqueiro | 11 | **1,25** (era 1) | 29 (era 25) | 0,8 | +13% → +10% |
| Mago | 16 | 2 | 44 | 1,0 | −12% → +2% |
| Curador | **16** (era 8) | **1,5** (era 1) | 37 (era 22) | 0,8 | +64% → +17% |
| Invocador | 12 | 2 | 40 | 0,9 | −30% → −13% (com o Espírito lobo a 35%, habilidades §3.7) |

O Curador continua o de menor dano (Graça guardada não bate), mas deixa de levar 1,6× mais tempo para matar sozinho; se a intenção é "dano baixo" de verdade, ver a pergunta aberta no relatório.

## 5. Edge Cases

- **Exausto e Rolamento:** em Exausto, o Rolamento **sai com custo zero e a recarga cheia** (habilidades §3.7; revisão C7). Contra matilha com preparo curto, travar a única fuga seria frustração, não decisão; o custo fica na recarga.
- **Fôlego (skill) durante o atraso de regeneração:** Fôlego não conta como gasto (custo 0) e não reinicia o atraso.
- **Ímpeto com Giro:** Giro acertando 4 alvos dá 1 Ímpeto, não 4 (um ganho por ação), para o Giro não encher o medidor sozinho.
- **Pé firme e mira assistida (Espaço):** vale igual; o bônus é de parar, não de mirar.
- **Trinca em grupo:** vale entre jogadores diferentes (Mago A queima, Mago B gela). É bom: cria jogo em grupo.
- **Graça guardada ao morrer ou trocar de mapa:** as cargas zeram.
- **Presa e alvo morto:** a Presa some; o espírito volta a seguir `last_hit_target`.
- **Arma trocada no meio da rajada:** a nova cadência vale no próximo golpe; a recarga corrente não é recalculada.
- **Personagens antigos sem arma (soco):** c = 0,9.
- **Degenerado: Arqueiro parado o tempo todo.** Pé firme exige 0,5 s parado e os lobos se aproximam; com ataque telegrafado dos inimigos (habilidades §3.4), ficar parado tem custo. Monitorar.
- **Dois ou mais com Graça perto do autômato:** o bestiário decide entre eles (dono da IA); a Runa hesitante vale para todos com Graça.
- **Flanco quando o alvo do autômato morre ou sai do alcance:** a Brecha de flanco vale só enquanto o alvo atual do autômato for outro jogador, conferido no tick do acerto.
- **Degenerado: com Graça parado como isca eterna enquanto o grupo flanqueia.** É o papel pretendido (Relação, SDT); o freio é a vida do isca (×0,85 não é imunidade) e o Curador precisar gastar Graça guardada nele. Monitorar o TTK de autômato em grupo misto contra grupo só sem Graça: o misto não deve ser mais de ~25% mais rápido.
- **Clima e Exausto:** o clima só reduz a regeneração; nunca alonga o Exausto nem encarece o Rolamento.
- **Degenerado: Curador guardando 5 cargas para cura gigante.** Teto em 5 e custo normal de mana; cura máxima ≈ 1,75× (ver F7), aceitável.

## 6. Dependencies

- `GameClasses.DEFS`: novos campos `stamina_regen`, `stamina_regen_delay`, `mana_regen`, `mana_regen_calm`, `calm_delay`, `cast_windup`, `signature`.
- `Combat.PATTERNS`: novo campo `cadence`, `knockback` por arma.
- `CharacterStats.tick`: atraso de regeneração e Calma; estado "Exausto".
- `StatusEffects`: novos tipos Em brasa, Ímpeto (contador), Pé firme, Graça guardada, Presa (ver habilidades §3.5).
- `Player.server_attack`, `server_cast`: aplicar assinatura no acerto.
- HUD (ux): marcador da assinatura ao lado do recurso; aviso de Exausto. Ofício de UX decide o desenho.
- habilidades-e-efeitos.md: cadeia do básico, hit-stop, empurrão, telegrafia.
- IA dos inimigos (outra frente): ataques com preparo, necessários para Pé firme e Guarda terem custo e valor.
- `bestiario-e-ecologia.md`: alvo dos autômatos (Graça primeiro, V6; dono) e expor o alvo atual do autômato para o Flanco (§3.2b).
- habilidades §3.8: multiplicadores de clima sobre `stamina_regen` e `mana_regen` (V12).
- `som.md`: Graça limpa × Carga suja (V3). `npcs.md`: desconfiança da vila com Graça (V3).
- `economia.md` §3.3/§4.4/§4.8: preço da Ilsa (Exposição, D22), do respec (100) e da evolução (500, V33; era 300 antes da meta de 10 h, 2026-12-03) como sumidouros.
- `itens.md` §3.4/§4.2: viés de classe no drop usa as armas por classe (D15).
- `personagens-e-animacao.md`: ofegar do sem Graça (estamina) e tremor sujo da Carga.

## 7. Tuning Knobs

| Knob | Padrão | Faixa | Categoria | Por quê |
|---|---|---|---|---|
| stamina_regen | 14/s | 10–18 | curva | rajada:respiro perto de 1:0,8 |
| stamina_regen_delay | 0,6 s | 0,3–1,0 | feel | sente o gasto sem travar |
| exausto_tempo | 1,2 s | 0,8–2,0 | feel | aviso curto |
| mana_regen / calma | 3 / 9 /s | 2–5 / 6–12 | curva | premia pausas |
| calm_delay | 1,5 s | 1,0–2,5 | feel | |
| cast_windup (Graça) | 0,18 s | 0,12–0,25 | feel | cabe antecipação cartum (V9); acima de 0,25 s fica lento |
| foco_move (andar no preparo) | ×0,8 | 0,6–1,0 | feel | "outra postura" (V3) sem travar |
| runa_hesitante | ×0,85 | 0,75–0,95 | curva | Graça puxa autômato sem ser punida (V6) |
| fecho_windup (sem Graça) | 0,12 s | 0,08–0,16 | feel | antecipação do fecho (V9) |
| cadência por arma | ver §3.4 | 0,7–1,4 | curva | |
| impeto_max / bônus / janela | 3 / 6% / 2,5 s | 2–5 / 4–10% / 1,5–4 s | curva | |
| pe_firme_tempo / bônus | 0,5 s / 30% | 0,3–0,9 s / 20–45% | feel/curva | |
| trinca | 40% | 25–60% | curva | |
| graca_guardada máx / bônus | 5 / 15% | 3–6 / 10–20% | curva | |
| presa_tempo / bônus espírito | 4 s / 35% | 3–6 s / 20–50% | curva | |
| transbordar (Carga 100) | +25% | 0–40% | curva | |
| ataque base e por nível (F9) | tabela F9 | ±15% por classe | curva | TTK das evoluções no 15 a ±20% da média |

Todos em dados (`GameClasses.DEFS`, `Combat.PATTERNS`); nenhum valor no código de regra.

## 8. Acceptance Criteria

Funcionais (testes de unidade em `tests/unit/classes/`):
- Vagante sem Graça sem habilidade passiva extra esvazia a estamina em 10 golpes seguidos e não regenera durante a rajada; volta a 60 em ≤ 5,0 s.
- Ao chegar a 0 de estamina, o estado Exausto dura 1,2 s e reduz a velocidade a 70%; o Rolamento em Exausto sai sem custo e inicia a recarga cheia.
- Com Graça: mana sobe 3/s até 1,5 s sem gastar e 9/s depois; gastar reinicia o contador.
- Básico com Graça: dano aplicado 0,18 s após o comando; durante o preparo a velocidade é 80%.
- 1º e 2º elos sem Graça: dano no tick do comando; fecho: dano 0,12 s após o comando.
- Sob garoa (k = 0,85), a estamina sobe 11,9/s; sob chuva, 14/s (chuva não toca recurso); nenhum clima leva `k_clima_recurso` abaixo de 0,8.
- Autômato acerta um jogador com Graça: dano × 0,85; acerto num autômato cujo alvo é outro jogador tem +20% (Brecha) e não soma com outra Brecha.
- Guerreiro com 3 Ímpetos causa 118% do dano; o Ímpeto zera 2,5 s após o último acerto; Giro com 4 acertos dá +1.
- Arqueiro parado 0,5 s: próximo projétil com 130% de dano; andar antes de disparar cancela; Rolamento não cancela.
- Bola de fogo depois de Raio gélido no mesmo alvo causa ×1,4 e remove Lento e Em brasa.
- Machado: recarga = recarga da classe × 1,3 e dano × 1,12.

Experienciais (teste de jogo, 3 pessoas, 20 min cada, sem explicação prévia):
- Pergunta "qual a diferença de jogar com e sem Graça?": pelo menos 2 de 3 citam ritmo (fôlego, preparo, calma), não só "mana × estamina".
- Cada jogador que evoluiu consegue dizer, em uma frase, a regra da assinatura da própria classe.
- Ninguém relata "fico só clicando"; o sem Graça relata pausas deliberadas para recuperar o fôlego.
- Grupo misto contra 2 autômatos: o jogador com Graça percebe que "puxa" os autômatos e o sem Graça cita o flanco, sem que ninguém relate a fala "jogar com Graça aqui é castigo".
