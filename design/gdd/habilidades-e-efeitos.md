---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
system: habilidades-e-efeitos
depends-on: design/gdd/classes.md, docs/design/sistemas-de-personagem.md (D5, D7, D8, D24)
---

# Habilidades e efeitos: estrutura, catálogo, estados e sensação de combate

## 0. Diagnóstico: o que está duro hoje

- **Tudo é instantâneo.** Nenhuma skill tem preparo nem recuperação; o efeito sai no mesmo tick do comando (`src/entities/player.gd:485-533`). Sem antecipação não há leitura, nem cancelamento, nem combo.
- **Rolamento e Investida são teletransportes.** `_dash` percorre toda a distância num laço dentro de um único tick (`player.gd:754-758`): o personagem some e aparece 3 m adiante.
- **Acerto sem peso.** Dano sempre igual, sem variação (`player.gd:507`, `:541`), sem hit-stop nem empurrão em lugar nenhum de `src/`. O alvo só pisca vermelho 0,2 s (`src/entities/wolf.gd:278-280`).
- **O som de acerto mente.** `ataque_acerto` toca num temporizador do cliente mesmo quando o golpe erra (`player.gd:1750-1758`).
- **A telegrafia some antes do impacto.** O disco de área dura 0,5 s (`src/client/skill_fx.gd:12`) e é criado no lançamento (`player.gd:603`), mas a Chuva de flechas cai com 0,6 s (`src/shared/skills.gd:88`): o aviso acaba antes do dano. Descarga, Raio gélido, Centelha e Bola de fogo não têm cor (`skill_fx.gd:6-11`, cai no branco).
- **Inimigo ataca sem aviso.** O lobo morde no tick em que entra no alcance (`wolf.gd:139-142`), então esquivar é sorte, não leitura.
- **Estados são binários e empilham sem limite.** Reaplicar fica com o maior tempo (`src/shared/status_effects.gd:21-23`), sem rendimento decrescente: Investida + Golpe esmagador + Correntes travam um lobo quase o tempo todo. Só 3 estados negativos; nenhum dano ao longo do tempo; o jogador não tem cor de estado (só monstros, `wolf.gd:295-302`).
- **Áreas não carregam efeito.** `drop_area` recebe `{}` (`player.gd:602`): Luz sagrada e Descarga não podem atordoar nem empurrar.

## 1. Overview

Toda skill e todo ataque básico passam a ter três fases (**preparo, ativo, recuperação**) com janelas de cancelamento, e todo acerto confirmado pelo servidor produz uma resposta em camadas: **hit-stop, empurrão, piscar, número e som de acerto**. Áreas mostram o marcador pelo tempo todo até cair. Estados ganham duração com **rendimento decrescente** e três tipos novos (Em brasa, Desequilibrado, Presa). O catálogo D5 mantém nomes e níveis; cada skill ganha uma intenção clara e ajustes para servir à assinatura da classe (classes.md §3.3).

## 2. Player Fantasy

Estéticas MDA: **Sensation** (o golpe pesa), **Challenge** (leio o inimigo e respondo), **Expression** (meu jeito de encadear). O jogador deve sentir que **cada acerto chega**: a arma para um instante na carne, o lobo recua, o som confirma. Errar deve ser legível: sem som de acerto, sem parada. A Graça deve parecer luz controlada, com preparo e brilho; a Corrente dos circuitos deve parecer um choque mal contido, com faísca e tremor.

## 3. Detailed Rules

### 3.1 Estrutura de uma skill

Novos campos em `Skills.DEFS` (e equivalentes por arma em `Combat.PATTERNS` para o básico):

| Campo | Significado |
|---|---|
| `windup` | s de preparo antes do efeito. O recurso é pago no fim do preparo. |
| `active` | s em que o efeito acontece (golpe: 1 tick; dash: duração do deslocamento). |
| `recover` | s depois do efeito em que não se pode andar nem atacar. |
| `cancel` | Em qual fase dá para cancelar com Rolamento: `none`, `windup`, `recover`, `any`. |
| `move` | Se pode andar durante o preparo (`true` para magias, `false` para golpes pesados). |
| `knockback` | metros de empurrão no alvo. |
| `hitstop` | peso do acerto (`leve`, `medio`, `pesado`); vira ms pela F2. |
| `telegraph` | `self` (brilho no personagem), `ground` (marcador no chão até o efeito) ou `none`. |

Regras:
1. Comando recebido durante preparo/recuperação de outra ação fica num **buffer de 0,2 s** e sai assim que possível (só o último comando).
2. **Rolamento cancela** a recuperação de qualquer ação e o preparo de ações com `cancel` em `windup`/`any`. Cancelar no preparo **não** paga o custo e não inicia a recarga.
3. Tomar dano não interrompe preparo (sem "interrupção" nesta rodada; fica para inimigos de elite).
4. Deslocamentos (Rolamento, Investida, Recuo, Teleporte) acontecem ao longo de `active` (0,18 s *(provisório)*), em passos por tick no servidor; o cliente interpola. Invulnerabilidade do Rolamento cobre `active` + 0,1 s. Rolamento tem `recover` 0,08 s (aterrissagem com squash) e esse é o único `recover` que o próprio Rolamento não cancela.
5. **Guarda da esquiva (V9, animação cartum).** A animação expressiva (antecipação e squash marcados; `personagens-e-animacao.md` §3.4) cabe **dentro** dos tempos de regra; nunca os alonga. Para a esquiva contra o preparo mais curto do bestiário continuar possível: (a) toda ação com `windup` > 0,15 s tem `cancel` = `windup` ou `any`; (b) todo `recover` é cancelável por Rolamento (regra 2); (c) o trecho não cancelável mais longo de qualquer ação do jogador é ≤ 0,15 s; (d) **compensação de latência da esquiva** *(novo, balanceamento 2026-12-03, `design/balance/relatorio-balanceamento-2026-12-03.md`)*: o cliente manda o Rolamento com o carimbo do tick local; o servidor aceita a esquiva contra um golpe cujo fim de preparo caiu até `R_ESQUIVA` = 150 ms antes de o comando chegar, desde que o carimbo seja anterior ao fim do preparo (o servidor volta no tempo só para esse teste; dano já aplicado não volta). Motivo: sem isso o aviso precisa ir e o comando voltar, e com 100 ms de ida o preparo de 0,45 s do lobo deixa ≈ 0,23 s de margem, e o Rolamento sai a tempo em só ≈ 31–45% das vezes (reação média de 0,24 s); com a compensação, ≈ 86–97%. Margens com 100 ms de ida e compensação (pior caso com trava de 0,15 s): enxames 0,40 s (bestiário §4) → 0,28 s (0,13 s); lobo 0,45 s → 0,33 s (0,18 s).
6. **Hit-stop não prende o jogador:** comando recebido durante o hit-stop local entra no buffer; Rolamento encerra o hit-stop do atacante na hora (o servidor nunca pausa, §3.3).

### 3.2 Cadeia do ataque básico

- **Corpo a corpo:** 3 golpes. Se o próximo básico chega até 0,8 s *(provisório)* após o anterior, avança na cadeia; senão volta ao 1º.
  - 1º e 2º: `windup` 0, `recover` 0,10 s, dano ×1,0, hit-stop leve, empurrão 0,2 m.
  - 3º (**fecho**): `windup` 0,12 s (`cancel` = `any`), `recover` 0,22 s (follow-through cartum), dano ×1,4, recarga ×1,4, hit-stop médio, empurrão da arma (F3), aplica **Desequilibrado** 1,0 s.
  - **Preparo de regra × antecipação visual (revisão C5; V9):** o 1º e o 2º elo do sem Graça têm `windup` = 0 (o servidor aplica o dano no quadro do comando; classes §3.1 regra 3). A antecipação deles é só visual e comprimida a ≤ 40 ms; o exagero cartum desses elos vai para o contato (squash no alvo) e a recuperação. O fecho e as skills com `windup` > 0 usam a antecipação longa, que agora tem tempo de regra para caber (`personagens-e-animacao.md` §3.4 define os quadros).
- **Distância (arco, besta, cajado, orbe, livro):** sem cadeia. A identidade vem do Pé firme (Arqueiro), do preparo da Graça e das combinações do Mago.
- Pular a cadeia com uma skill não reinicia: a skill corpo a corpo conta como um elo (Golpe firme como 3º elo vira fecho com o bônus do fecho).

### 3.3 Impacto (resposta ao acerto)

Só acontece quando o servidor confirma o acerto (o servidor manda `hit_seq` com alvo, peso e posição):
1. **Hit-stop:** atacante e alvo congelam a animação por F2 ms. É só visual no cliente; o servidor não pausa nada.
2. **Empurrão:** servidor desliza o alvo `knockback / massa` metros na direção do golpe ao longo de 0,12 s, respeitando colisão. Alvo atordoado ou preso recebe metade.
3. **Piscar:** branco (não vermelho), depois a cor do estado; cor e duração são de `personagens-e-animacao.md` §4 (revisão C4). Vermelho fica para o jogador ferido.
4. **Número:** tamanho por faixa: normal; **Brecha** e **Trinca** (combo do Mago; nome provisório, revisão N2) em número maior com cor de acento.
5. **Som:** `ataque_acerto` só na confirmação; erro toca `ataque_erro` (já existe).
6. **Tremor de câmera** só para o jogador local, só em hit-stop pesado e quando ele mesmo é atingido forte (≥ 15% da vida), amplitude baixa.
7. **Variação de dano:** ±8% uniforme. Sem acerto crítico aleatório; o "crítico" do jogo é a **Brecha**: acertar alvo Atordoado, Preso ou Desequilibrado causa +20%.

8. **Squash no alvo (V9):** durante o hit-stop o alvo mostra o quadro de impacto achatado na direção do golpe e volta com stretch ao começar o empurrão. Só visual; quadros e amplitude são de `personagens-e-animacao.md` §3.4/§4.

**Decidido (Leonardo, 2026-12-03; V10):** impacto **pesado e legível**: hit-stop curto de 40 a 140 ms (F2, teto 140 confirmado), empurrão e tremor leve de câmera nas condições do item 6. O teto do C3 está fechado.

### 3.4 Telegrafia

- **Áreas do jogador:** marcador no chão no ponto e raio exatos, do lançamento até o dano, com anel que se fecha (enche) no tempo do `delay`; some 0,15 s depois do impacto com um clarão. Cor por skill; todas as skills ganham cor (§3.7).
- **Graça:** brilho na mão durante o preparo (0,18 s; classes §3.1), na cor da skill, com a postura de foco. Som **limpo** (V3).
- **Circuitos:** faíscas no braço durante o preparo (0,1 s) e um estalo seco, som **sujo** (V3); o personagem treme 1 quadro no fim (a Corrente cobra). Ids e mixagem: `som.md`.
- **Inimigos (contrato com a frente de IA):** todo ataque de inimigo tem preparo com pose clara; ataques que tiram ≥ 20% da vida têm preparo longo e marcador no chão. **Os tempos por criatura são de `bestiario-e-ecologia.md` §4** (dono; revisão C1); este GDD não os repete. Sem isso Rolamento, Guarda e Pé firme não têm valor.

### 3.5 Estados

| Estado | Tipo | Efeito | Leitura |
|---|---|---|---|
| Atordoado | controle duro | não age nem anda | amarelo + estrelas |
| Preso | controle duro | não anda; ataca se em alcance | roxo + correntes no chão |
| Lento | controle leve | velocidade × (1 - força) | azul |
| **Desequilibrado** (novo) | controle leve | recebe Brecha; empurrão ×1,5 | inclinação do sprite |
| **Em brasa** (novo; revisão N4) | dano no tempo | 15% do ataque do autor por s, 3 s | laranja + fumaça |
| **Presa** (novo; revisão N1, nome provisório) | marcador | alvo do Invocador (classes §3.3) | sinal sobre a cabeça |
| Defesa, Ataque, Escudo, Regenera | buffs | como hoje | **contorno colorido no jogador** + ícone no HUD |

Regras:
1. **Rendimento decrescente de controle duro:** quando Atordoado ou Preso termina num alvo, ele fica 4 s em **Resistência**. Novo controle duro nesse período dura ×0,5; um terceiro dura 0 (imune) até a Resistência acabar. Lento e Desequilibrado não contam.
2. Reaplicar o mesmo estado: tempo = maior; força = maior (como hoje). Em brasa reaplicado só renova o tempo.
3. Mais de um estado: sprite mostra o de maior prioridade (Atordoado > Preso > Em brasa > Lento > Desequilibrado); os outros aparecem como ícones pequenos.
4. `drop_area` passa a levar `fx` (atordoar, empurrar, lento) como os projéteis.

### 3.6 Escolha no rank 3 das básicas

No rank 3, a básica pede uma escolha entre duas variantes (refazer pontos reabre a escolha):

| Skill | Variante A | Variante B |
|---|---|---|
| Golpe firme | **Quebra-guarda:** aplica Desequilibrado 1,5 s | **Arremesso:** empurrão 2,5 m |
| Rolamento | **Longo:** +1 m | **Contra-passo:** próximo básico em 1 s é fecho da cadeia |
| Fôlego | **Fundo:** +50% de recuperação | **Rápido:** recarga −40%, recupera −30% |
| Centelha | **Fagulha:** atravessa 1 alvo | **Faísca densa:** atordoa 0,4 s |
| Alento | **Firme:** cura +30% | **Brando:** vira Regenera 6 s com o mesmo total +20% |

### 3.7 Catálogo revisado (nomes e níveis do D5 mantidos)

Valores de preparo/recuperação em s *(provisórios)*. "Mantém" = números atuais de `skills.gd`.

**Básicas e Graça**
- Golpe firme: o "fecho" na hora. Preparo 0,12, rec. 0,2, médio, empurrão 1,0 m.
- Rolamento: a única fuga universal e o cancelamento. Ativo 0,18; cancela recuperação de tudo. Em **Exausto** (estamina vazia, classes §3.1) o Rolamento **sai com custo zero e a recarga cheia** (revisão C7).
- Fôlego: mantém; sem preparo.
- Centelha: preparo 0,18 (o mesmo do básico com Graça), leve; cor branco-dourada.
- Alento: preparo 0,3 (único com preparo longo: curar exige se expor), cancelável.

**Guerreiro (Ímpeto)**
- Investida: abre a luta. Ativo 0,2 (deslocamento visível), atordoa 1,0 s, médio, dá 1 Ímpeto.
- Giro: limpa grupo. Preparo 0,2 sem andar, empurrão 1,2 m em todos, médio.
- Grito de guerra: + Defesa e **resistência a empurrão** 10 s; aliados a 4 m (hoje só em si, sem raio).
- Golpe esmagador: o finalizador. Preparo 0,35 (pose erguida, `ground`), pesado, empurrão 2,0 m, consome Ímpeto (+0,25 s de atordoar cada).

**Arqueiro (Pé firme)**
- Tiro perfurante: recompensa linhas de inimigos. Preparo 0,25 sem andar; leve por alvo atravessado; conta Pé firme.
- Chuva de flechas: zona. Marcador `ground` de 0,6 s, aplica Lento 30% 2 s.
- Armadilha: mantém; ao prender aplica Desequilibrado (abre Brecha para o grupo).
- Recuo: salto 0,18 s e disparo; **arma Pé firme** ao pousar.

**Mago (Afinidade)**
- Bola de fogo: aplica Em brasa na explosão; preparo 0,2; médio; empurrão 0,6 m no raio.
- Raio gélido: mantém o Lento; preparo 0,18; leve.
- Teleporte curto: mantém; ao chegar, 0,3 s de rastro que aplica Lento 20% em quem cruza.
- Escudo arcano: mantém; quando o escudo quebra, empurra em volta 1,5 m (recompensa ficar na luta).

**Curador (Graça guardada)**
- Cura: consome cargas de Graça guardada; preparo 0,25, cancelável.
- Luz sagrada: marcador `ground` 0,35 s; atordoa 0,5 s; **cada acerto guarda 1 carga** (revisão N1).
- Bênção: consome cargas; mantém o resto.
- Purificar: também tira Em brasa e dá 2 s de imunidade a controle duro aos aliados.

**Invocador (Presa)**
- Espírito lobo: prioriza a Presa; mordida leve com empurrão 0,3 m; mordida de **35% do ataque** a cada 1,1 s *(era 60% em `skills.gd`; balanceamento 2026-12-03: com a Presa (+35%) o Invocador matava 30% mais rápido que a média das evoluções no 15)*.
- Correntes sombrias: Preso como hoje; +50% em alvo com Presa.
- Drenar vida: em alvo com Presa, devolve 70% em vez de 50%.
- Pacto: mantém; efeito visual vermelho escuro com o personagem curvado 0,3 s.

**Circuitos (sem Graça, D24)**
- Lâmina carregada: preparo 0,1, pesado, empurrão 1,5 m, aplica Desequilibrado.
- Descarga: marcador `ground` 0,1 s, atordoa 0,6 s em volta, empurrão 1,0 m; cor de acento (o azul-elétrico da Corrente, a confirmar com a arte).
- Vaso: mantém; zera o atraso de regeneração da estamina.
- Fúria do Urso: mantém; durante o efeito, todo acerto corpo a corpo é hit-stop médio no mínimo.

**Decidido (Leonardo, 2026-12-03; V16):** as skills **mantêm os nomes do D5**; o vocabulário do mundo vai só na descrição (ex.: "a Graça arde na mão"). D5 não reabre.

### 3.8 Clima no combate (V12)

**Decidido (Leonardo, 2026-12-03; V12):** o clima também afeta o combate. Estados de clima e sorteio: `cenario-e-mapa.md` §3.7/§4.4 (dono); este GDD é o dono dos efeitos de combate. Números *(provisórios)*:

| Clima | Visão / percepção | Projéteis | Estamina | Graça (mana) e Corrente (circuitos) |
|---|---|---|---|---|
| limpo, nublado | — | — | — | — |
| neblina | percepção ×0,75 para todo mob e pet, sem exceção de faro ou de autômato (fechado em 2026-12-03; este GDD é o dono, bestiário e pets citam); nomes e barras de vida a mais de 8 m somem | alcance ×0,9 | — | — |
| garoa | — | — | regen ×0,9 | Em brasa dura ×0,75 |
| chuva | abafa o som: raio de percepção/alerta ×0,8 (jogador e inimigos) | — | — | — |
| vento | — | velocidade de projétil ×0,9 | — | `calm_delay` +0,5 s |
| cinza | percepção de inimigo ×0,85 | — | — | mana em Calma ×0,85; Lâmina carregada e Descarga efeito ×1,1 |

Regras:
1. **Simétrico:** valem para jogadores e inimigos (percepção, alcance e velocidade dos projéteis inimigos também).
2. **Tetos:** nenhum multiplicador de penalidade abaixo de ×0,75 nem bônus acima de ×1,2 por eixo (piso baixado de 0,8 para 0,75 em 2026-12-03 para caber a neblina e a garoa; os multiplicadores de comportamento ecológico do bestiário, como alarme entre bichos e abrigo, são do bestiário e ficam fora deste teto); o clima nunca muda preparo de inimigo, telegrafia (marcadores, poses, brilho de preparo e sons de aviso ficam sempre visíveis e audíveis), invulnerabilidade, custo ou recarga.
3. **Equilíbrio de nascimento (V3, V6):** cada clima penaliza no máximo um dos dois recursos; garoa pesa na estamina, vento e cinza na Graça, e a **chuva abafa o som** (rodada 2: raio de percepção/alerta ×0,8 para jogador e inimigos, igual para os dois nascimentos), para não empilhar castigo num lado só. Clima vale para jogador e inimigos; a telegrafia (avisos, antecipações) nunca muda com o clima. Este GDD é dono dos números de efeito; estados, frequência, duração e aviso (60 s) são de `cenario-e-mapa.md`.
4. O ícone do clima atual aparece no HUD com o efeito em uma linha (desenho: UX).
5. Transição de clima (`T_TRANSICAO`, cenário §4.4): o efeito muda de uma vez no meio da transição, nunca no meio de uma ação já iniciada (a ação usa o valor do seu início).

## 4. Formulas

**F1. Dano de um acerto (fonte única; revisão C6).** Todos os multiplicadores, nesta ordem fixa:
`dano = round(A × arma(c) × m × e × g × v × (1 + 0,2·B) × (1 + 0,4·T))`
A = `attack_power()` (8 a ~80); arma(c) = `0,6 + 0,4 × c` no básico (c = cadência da arma, valores em classes §3.4/F2) e 1,0 em skills; m = multiplicador da skill (1,0 a 3,5); e = elo da cadeia (1,0 ou 1,4 no fecho); g = assinatura de classe (Ímpeto, Pé firme, transbordar; valores em classes F4, F5 e §3.1; 1,0 sem assinatura); v ∈ [0,92; 1,08]; B = 1 se Brecha; T = 1 se Trinca (combo do Mago, classes F6). Mínimo 1. Classes define o valor de cada multiplicador; a fórmula é só esta.
Ex.: Guerreiro nível 20 (A = 52), Golpe esmagador rank 1 (m = 2,5, arma 1,0, g = 1,0), alvo Desequilibrado, v = 1,0: 52 × 2,5 × 1,2 = 156.

**F2. Hit-stop (ms)** (fonte única; `personagens-e-animacao.md` só aplica o valor recebido em `hit_seq`; revisão C3; teto 140 decidido em V10). `hs = clamp(40 + 30 × (m × e − 1), 40, 140)`; leve fixa 40, médio piso 70, pesado piso 100. Ex.: fecho do básico (1,4) = 52 → médio = 70; Golpe esmagador 2,5 = 85 → pesado = 100; rank 5 (3,5) = 115.

**F3. Empurrão (m).** `kb = k_skill × k_arma ÷ massa`. k_arma *(provisório)*: adagas 0,6; espada 1,0; porrete 1,1; lança 0,9; machado 1,4; projéteis 0,5. massa: lobo 1,0; javali 1,6; urso 3,0. Ex.: fecho de machado (0,8 m base) num lobo = 1,12 m; num urso = 0,37 m.

**F4. Rendimento decrescente.** `dur_efetiva = dur × [1; 0,5; 0][n]`, n = controles duros aplicados durante a mesma Resistência (4 s).

**F5. Em brasa.** `dps = 0,15 × A_autor` por `3 × k_brasa` s. `k_brasa` = 1,0 em todo clima exceto garoa (0,75, §3.8); **a chuva não mexe no Em brasa** (fechado em 2026-12-03: a chuva só abafa o som, regra 3; o antigo 0,5 saiu). Total: 45% de A (k 1,0) a 33,75% de A (k 0,75). Bola de fogo rank 1 (m 1,4) + Em brasa = 1,85 A no alvo principal; na garoa, 1,4 + 0,3375 = 1,74 A (2,25 s de queima).

**F6. Clima.** `valor_efetivo = valor_base × k_clima[estado][eixo]`, com `k ∈ [0,75; 1,2]` (§3.8 regra 2); aditivos (`calm_delay` +0,5 s) ficam fora do multiplicador e têm teto de +0,5 s. Ex.: percepção do lobo 8 tiles na neblina = 6 tiles; alcance de flecha 10 m na neblina = 9 m.

## 5. Edge Cases

- **Comando durante preparo de outra skill:** vai para o buffer (0,2 s); se outro chegar, substitui. Nunca dois na fila.
- **Morrer no preparo:** cancela, não paga.
- **Alvo morre durante o preparo:** o golpe sai mesmo assim na direção travada no início do preparo (mira livre D7); se errar, toca erro.
- **Empurrão contra parede:** para na parede; o restante vira +0,2 s de Desequilibrado ("bateu na parede"). Nunca atravessa colisão (`WorldLayout.slide`).
- **Empurrão para fora do leash do lobo:** permitido; o leash só decide perseguição.
- **Empurrar para dentro de outro jogador:** jogadores não colidem entre si hoje; sem efeito.
- **Hit-stop em acertos múltiplos (Giro em 5):** um só hit-stop por ação, com o maior peso; não soma.
- **Latência:** hit-stop e números esperam a confirmação do servidor; a animação do golpe é prevista no cliente. Com RTT > 150 ms, hit-stop é reduzido à metade para não parecer travado.
- **Imune por Resistência:** mostra "Resiste" em cinza no lugar do estado, para o jogador entender por que não atordoou.
- **Teleporte sem espaço:** mantém "Não há onde aparecer." e não paga.
- **Degenerado: travar com controle em grupo.** F4 limita a ~1,5× a duração do primeiro controle a cada 4 s por alvo.
- **Rolamento em Exausto:** sai com custo zero e recarga cheia (6 s); contra matilha, travar a única fuga seria frustração, não decisão (revisão C7).
- **Degenerado: cancelar recuperação sempre com Rolamento.** Custa 15 de estamina/mana e tem recarga 6 s; aceitável e é expressão de habilidade (Sirlin: domínio saudável).
- **Esquiva no meio do fecho:** Rolamento no `windup` de 0,12 s do fecho cancela sem custo e a cadeia volta ao 1º elo.
- **Lobo começa o preparo durante um hit-stop de 140 ms:** o servidor não pausou; o Rolamento encerra o hit-stop local e sai (§3.1 regra 6), então o hit-stop não consome janela de esquiva.
- **Clima muda com Em brasa ativo:** o tempo restante não é recalculado; só novas aplicações usam o novo k.
- **Degenerado: lutar só sob chuva com Descarga (raio ×1,2).** O clima dura 900 s por janela e não é escolhido pelo jogador; aceitável como variação, não estratégia dominante.
- **Degenerado: puxar inimigos para a neblina para fugir.** A percepção de inimigo cai, mas o leash e a perseguição de quem já tem aggro não mudam; o efeito só vale para detectar novos alvos.
- **Degenerado: só usar o fecho via Golpe firme.** Golpe firme tem recarga 4 s; o fecho do básico continua mais frequente.

## 6. Dependencies

- `Skills.DEFS`, `Combat.PATTERNS`: campos de §3.1 e F3.
- `Player` (servidor): máquina de estados de ação (preparo/ativo/recuperação), buffer, cancelamento, deslocamento por tick, cadeia do básico, `hit_seq` replicado.
- `ShotSystem`: `drop_area` com `fx`; impacto informa peso e direção para empurrão.
- `StatusEffects`: Resistência, Desequilibrado, Em brasa (tick de dano com autor), Presa; prioridade de leitura.
- `bestiario-e-ecologia.md` §4: dono dos tempos de preparo de inimigo (este GDD só fixa o contrato).
- `personagens-e-animacao.md` §4: dono da cor e duração do piscar; consome F2 via `hit_seq`.
- Lobo, animais, espírito, pet: `server_take_damage` aceita empurrão e massa; IA com preparo de ataque (frente de IA).
- `SkillFx`: marcador com duração = `delay`, cores para todas as skills, clarão no impacto.
- `FloatingText`: tamanhos e cores para Brecha/Trinca; "Resiste".
- Sfx: `ataque_acerto` por peso (3 variantes), estalo de circuito.
- classes.md: assinaturas e ritmo de recurso consomem estes eventos; F1b/F3b consomem os multiplicadores de clima de §3.8.
- `cenario-e-mapa.md` §3.7/§4.4: dono do estado de clima (determinístico); a "Pergunta aberta P2 (peso do clima)" de lá é respondida por V12 e os efeitos de combate são deste GDD (§3.8).
- `bestiario-e-ecologia.md`: percepção e projéteis de inimigo aplicam F6; preparos não mudam com o clima.
- `personagens-e-animacao.md` §3.4: antecipação e squash cartum dentro de `windup`/`recover` (§3.1 regra 5); squash no alvo durante o hit-stop.
- UX: ícone de clima com efeito em uma linha.
- `construcoes.md`: a lona cancela o efeito de `chuva` (número deste GDD, §3.8).
- `itens.md`: feitios Ligeira e Rúnica, efeitos dos consumíveis, Exposição por circuito.
- `pets.md`: o pet aplica Lento e Desequilibrado e usa §3.3, §3.5 e §3.8.

## 7. Tuning Knobs

| Knob | Padrão | Faixa | Categoria |
|---|---|---|---|
| buffer de comando | 0,2 s | 0,1–0,3 | feel |
| janela da cadeia | 0,8 s | 0,5–1,2 | feel |
| fecho: dano / recarga | ×1,4 / ×1,4 | 1,2–1,6 | curva |
| hit-stop leve/médio/pesado | 40/70/100 ms, teto 140 | 0–60 / 50–100 / 80–160 | feel |
| duração do empurrão | 0,12 s | 0,08–0,2 | feel |
| k_arma, massa | F3 | 0,3–2,0 | curva |
| variação de dano | ±8% | 0–15% | curva |
| Brecha | +20% | 10–35% | curva |
| Resistência | 4 s, ×0,5, ×0 | 3–6 s | gate |
| Em brasa | 15%/s, 3 s | 10–25%, 2–5 s | curva |
| ativo do deslocamento | 0,18 s | 0,12–0,3 | feel |
| preparo do inimigo | ver `bestiario-e-ecologia.md` §4/§7 (dono) | — | feel |
| fecho: windup / recover | 0,12 / 0,22 s | 0,08–0,16 / 0,15–0,3 | feel |
| recover 1º/2º elo; Rolamento | 0,10 / 0,08 s | 0,05–0,15 / 0–0,1 | feel |
| trecho não cancelável máx. | 0,15 s | 0,1–0,15 (teto) | gate |
| multiplicadores de clima | §3.8 | 0,75–1,2 (teto; §3.8 regra 2) | curva |
| calm_delay extra no vento | +0,5 s | 0–0,5 | curva |

## 8. Acceptance Criteria

Funcionais (`tests/unit/skills/`, `tests/unit/status_effects/`):
- Rolamento move o personagem ao longo de 0,18 s (posição intermediária num tick do meio ≈ metade da distância).
- Cancelar Golpe esmagador no preparo com Rolamento não gasta recurso nem inicia recarga.
- Três básicos corpo a corpo com intervalo ≤ 0,8 s: o 3º causa ×1,4 e aplica Desequilibrado; com intervalo de 1,0 s, o 3º é ×1,0.
- Segundo atordoar em 4 s dura metade; o terceiro não aplica e emite "Resiste".
- Chuva de flechas: o marcador existe do lançamento até o tick do dano (±1 tick).
- Áreas aplicam `fx`: Descarga atordoa 0,6 s todos no raio.
- Com semente fixa, a variação de dano fica em [0,92; 1,08] × base; sem crítico aleatório.
- Golpe que erra não toca `ataque_acerto` nem gera hit-stop.
- Empurrão contra parede nunca deixa o alvo em célula não andável.
- Varredura de `Skills.DEFS` e `Combat.PATTERNS`: toda ação com `windup` > 0,15 s tem `cancel` em `windup` ou `any`; nenhum trecho não cancelável passa de 0,15 s.
- Rolamento enviado durante hit-stop local sai no tick seguinte (o hit-stop não atrasa o comando).
- Tabela de clima em dados: todo multiplicador de combate está em [0,75; 1,2]; nenhum clima altera `windup` de inimigo, custo ou recarga.
- Sob chuva, Em brasa dura 3 s (igual ao tempo limpo) e o raio de percepção/alerta é 0,8 × base; na garoa, Em brasa dura 2,25 s; sob neblina, a percepção do lobo, do veado e do autômato = 0,75 × base.

Experienciais (teste de jogo; evidência em `production/qa/evidence/`):
- Gravação lado a lado antes/depois: 3 de 3 observadores dizem que o "depois" tem mais peso.
- Jogadores conseguem esquivar de pelo menos metade das mordidas de lobo depois de 5 min (exige preparo do lobo).
- Ninguém relata "não sei se acertei".
- Com a animação cartum ligada, a taxa de esquiva de mordida de lobo não cai em relação à versão sem cartum (mesmo teste de 5 min).
- Teste em cada clima (3 pessoas): todos percebem a mudança de clima no combate e ninguém relata "não consigo lutar com este tempo".
