---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: art-director
system: Personagens e animação (apresentação)
---

# Personagens e animação: leitura e movimento solto

## 0. Diagnóstico: o que está duro hoje

1. **O ciclo de andar inclui a pose parada e só tem uma passagem.** `tools/art/manequim.py:29-34`: `ANDAR` = parado, contato E, passagem, contato D, e a tag `andar_*` cobre os 4 quadros em loop (`CONTRATO_DE_SPRITES.md:42`). A perna direita nunca passa: o corpo "volta a ficar em pé" a cada ciclo. É o principal motivo do passo mancar e travar.
2. **Braços não balançam na caminhada.** A pose só tem pernas e sobe-desce (`manequim.py:27`); `relaxar()` aplica uma torção fixa de 0,5 (`pseudo_px.py:290`). No GIF `vagante_m_andar_s.gif` os braços ficam colados no corpo.
3. **Timing uniforme.** Todo quadro dura 160 ms (`pseudo_px.py:382`), 140 ms no lobo (`assets/art/monstros/lobo.json`), 150 ms no gerador antigo (`sprites.py:734`). O motor já aceita duração por quadro (`sprite_sheet.gd:49`), mas nenhum gerador usa.
4. **Parado = estátua.** Sem movimento, todos fazem `pause()` e `frame = 0` (`player.gd:1680-1682`, `wolf.gd:272-274`, `animal.gd:349-351`, `villager.gd:152-153`). Não há respiração nem idle. Os NPCs da praça nunca se movem.
5. **Ritmo do passo não acompanha a velocidade.** Lento, carga pesada (`player.gd:334-336`) e a perseguição do lobo tocam o ciclo no mesmo ritmo: o pé desliza.
6. **Virada reinicia o passo no jogador.** `player.gd:1674-1675` chama `play()` ao trocar de direção; lobo e animais usam `DirAnim.switch` (`dir_anim.gd:34-42`), que preserva o quadro.
7. **Ataque sem antecipação nem peso.** `ATACAR` tem 4 poses de duração igual (`manequim.py:35`), sem segurar no impacto; o avanço é linear, 0,06 s para frente e 0,1 s para trás (`player.gd:1743-1748`). Lobo e animais usam tempo fixo de 0,4/0,45 s (`wolf.gd:261`, `animal.gd:336`).
8. **Reação a dano é só cor.** Lobo e animais multiplicam por vermelho por 0,2 s (`wolf.gd:278-280`), o que escurece o sprite. O jogador não reage, só aparece o número (`player.gd:1686-1687`). Não há hit-stop.
9. **A morte some de uma vez.** `visible = not is_dead()` (`player.gd:1683`, `wolf.gd:255`, `animal.gd:324`).
10. **Sem movimento secundário.** Capote, barra, cabelo e capa são renderizados rígidos com o corpo (`manequim.py:165-173`); a sombra de contato é fixa (`sprite_sheet.gd:227-248`).
11. **Leitura de nascimento.** O Vagante com Graça usa o corpo do Vagante (D21). Hoje só a arma (cajado × porrete) separa os dois a distância.

## 1. Overview

Esta frente define como os personagens se leem (silhueta por classe, nascimento, NPCs, variedade dentro de D18/D19) e como se movem. O registro é **cartum de trincheira** (decisão V9): antecipação e overshoot marcados, squash & stretch visível, smears nos golpes, reações exageradas porém legíveis, sempre com peso (mais achatar do que esticar) e dentro de limites que preservam o rosto e o detalhe da pseudo pixel art. A animação passa a ser feita em três camadas: (A) **movimento no motor**, sem sprite novo: respiração, inclinação, squash & stretch, mola de partida e parada com overshoot, recuo e vibração no acerto, hit-stop, flash, queda e dissolução na morte, sombra viva e follow-through de capote/cabelo por máscara; (B) **retiming no gerador**: durações por quadro e poses corrigidas com a mesma contagem de quadros; (C) **ciclos novos** só onde (A) e (B) não bastam. Tudo é cosmético e roda no cliente, derivado do que já é replicado (`moving`, `facing`, `attack_seq`, `hp`, `status_mask`).

## 2. Player Fantasy

"Meu personagem tem peso e fôlego, e cada gesto é dito com vontade." Parado, ele respira e o capote mexe com o vento. Ao arrancar, inclina e o capote fica para trás; ao parar, passa um pouco do ponto, assenta e o capote chega depois. O golpe se encolhe, estica num borrão, estala e segura um instante quando acerta; o lobo atingido é jogado para trás e se achata. Quem nasceu sem Graça golpeia na hora, pesado e baixo, e ofega quando o fôlego acaba; quem nasceu com Graça se recolhe num preparo curto, ereto, e solta. A vila não é um diorama: o ferreiro respira, a camponesa olha para quem passa. Exagerado como um cartum, mas de trincheira: nada quica à toa, nada vira borracha, a morte não tem graça.

**Decidido (Leonardo, 2026-12-03, V9):** intensidade **expressiva, estilo cartum**: squash & stretch e antecipação marcados, amplitude acima dos 2–3 px do rascunho. Os limites que mantêm a leitura estão em §3.1 e §4.

## 3. Detailed Rules

### 3.1 Princípios (valem para toda arte e todo código de animação)

1. **Nunca duas durações iguais seguidas** em ataque e reação; o andar pode ser regular.
2. **Antecipação → ação (smear) → segurar → follow-through → recuperação** em todo golpe. A antecipação vai no sentido contrário da ação (encolhe e recua antes de esticar e avançar).
3. **Overshoot com um rebote só.** Toda mola de transição passa do alvo uma vez (15–25%) e assenta; nunca dois rebotes visíveis (`ζ` ≥ 0,35). Rebote múltiplo é borracha, fora do tom.
4. **Squash & stretch por faixa** (limites em escala e em px de arte; personagem de 64×96, cerca de 60 px de corpo abaixo do pescoço):

   | Faixa | Quando | Squash máx. (Y) | Stretch máx. (Y) | Em px de corpo | Duração máx. no pico |
   | --- | --- | --- | --- | --- | --- |
   | Sustentada | respiração, andar, idle | 3% | 3% | ≤ 2 px | contínua |
   | Ação | antecipação, golpe, conjurar, bote, recuo | 8% | 8% | ≤ 5 px | 200 ms |
   | Pico | acerto pesado, queda na morte, aterrissagem | 15% | 10% | ≤ 9 px (squash) / ≤ 6 px (stretch) | 120 ms |

   O eixo perpendicular compensa o volume (§4). **Peso de trincheira:** o squash pode ir mais longe que o stretch; nada estica além de 10%.
5. **Cabeça rígida.** Acima de `pescoco_y` (campo novo do JSON) o sprite só se desloca, não deforma: rosto, olhos ancorados e capacete ficam intactos. Squash & stretch é do tronco e das pernas.
6. **Sem rotação de pixel art.** Rotação com amostragem nearest serrilha o detalhe; inclinar é só cisalhamento. Queda e tombo exigem quadros novos (§3.4), nunca girar o sprite.
7. **Deformação em pixel inteiro de arte**: todo deslocamento do motor arredonda para px de arte (1/`pixelsPerUnit`), para não borrar a leitura de pixel.
8. **Alfa continua binário**: transparência só por dithering ordenado (morte, surgir, smear de VFX).
9. **Exagero legível, nunca cômico.** Proibido no registro: olhos saltando, estrelas ou pássaros na tontura, rodopio na morte, quique de bola, membros que dobram fora das articulações (o rig 3D do gerador não dobra ossos; a deformação do motor é global e limitada pela tabela acima).
10. **Dessincronizar**: toda entidade sorteia fase e ±8% de velocidade de idle ao nascer.
11. **O servidor nunca espera a animação.** Hit-stop, molas, squash e quedas são só do cliente; tempos de preparo de inimigo são do bestiário (contrato, §3.4).

### 3.2 Camada A: técnicas no motor (sem sprite novo)

Implementação: technical-artist (shader) e gameplay-programmer (nó). Um nó cliente `SpriteMotion` por entidade, filho do `AnimatedSprite3D`, lê o estado replicado e escreve uniformes do material e `speed_scale`. Valores numa `Resource` de perfil por classe/espécie (data-driven).

| Técnica | Como | Onde |
| --- | --- | --- |
| Respiração | escala Y no vértice ancorada nos pés, X compensado (§4), cabeça só desloca; 2 px | idle de todos |
| Inclinação | cisalhamento X no vértice proporcional à altura (pés fixos), segue a velocidade em tela com mola; até 4 px (sem Graça 5) | andar, correr, arrancar, parar |
| Mola de partida/parada | alvo da inclinação salta ao arrancar/parar; mola subamortecida dá overshoot de ~25% com um rebote; na parada, squash de 4% por 80 ms (assentar) | transições |
| Squash & stretch | uniforme `squash` (−1 a 1) × limite da faixa (§3.1), eixo vertical ou na direção do golpe projetada na tela; envelope por evento (§4) | antecipação, golpe, bote, recuo, queda, passo |
| Batida do passo | squash de 3% nos quadros de contato e stretch de 2% na passagem (índices no JSON, campo `contato`) | andar |
| Ritmo pelo passo | `speed_scale` = velocidade real / velocidade de referência da sheet | andar de todos |
| Virada | trocar direção mantém quadro (`DirAnim.switch` também no jogador e aldeão); 180° passa por uma direção intermediária por 50 ms com squash de 3% | todos |
| Avanço do ataque | antecipa: recua 3 px + squash 6% (saída suave) → golpe: avança 0,2 m + stretch 8% na direção (`TRANS_BACK`) → segura no impacto → volta com overshoot (mola) | ataques, com ou sem quadros novos |
| Arco de golpe (smear de VFX) | sprite de arco por família de arma, 3 quadros (40 · 40 · 60 ms), 8 direções, desaparece por dithering; tocado no quadro de golpe | corpo a corpo de jogador; garra do lobo e do urso |
| Hit-stop | `speed_scale = 0` no atacante e no alvo, molas e squash congelados no valor atual (a pose de pico fica segura) | acerto confirmado |
| Vibração no acerto | durante o hit-stop, o alvo treme em X ±1 px (leve/médio) ou ±2 px (pesado) a 30 Hz; o atacante não treme | quem leva o acerto |
| Flash de dano | uniforme `flash` mistura a cor para branco quente (não multiplica por vermelho) | quem leva dano |
| Recuo de dano | após o hit-stop, o sprite é jogado 3/4/6 px (leve/médio/pesado) para longe do golpe com squash de 8% (pesado 12%) e volta por mola; independe do empurrão do servidor (habilidades F3), que move a entidade | quem leva dano |
| Tontura/preso | atordoado: tremor X de 1 px a 12 Hz e cabeça pendendo (cisalhamento de 2 px no topo, lento); preso: cisalhamento alternado de 3 px (luta) | `status_mask` |
| Morte (só motor) | hit-stop → arremesso de 6 px com stretch 10% (80 ms) → bate no chão com squash 15% (100 ms) → um rebote de 2 px (120 ms) → segura 400 ms → dissolve por Bayer 4×4 em 500 ms | todos, até haver quadros de queda |
| Sombra viva | escala da sombra segue respiração e squash (inverso), alonga com a inclinação, encolhe com a altura do voo e no arremesso | todos |
| Follow-through de capote/cabelo | no fragment, desloca a UV em X por `máscara × (seno(tempo, y) + atraso)`, em px inteiros; o termo `atraso` segue a inclinação com 90 ms de atraso e passa do ponto ao parar (overshoot próprio); amplitude cresce com a velocidade; o normal map lê a mesma UV | capote, barra, capa, cabelo longo, rabo do lobo |
| Olhar | NPC parado vira para o jogador a até 3 m (troca de direção, sem quadro novo) | aldeões |

A ondulação precisa de uma **máscara** `<nome>_m.png` (canal R = peso 0 a 1), gerada pelo próprio gerador a partir das peças (`capa`, `manto`, `saia`, `barra`, `cabelo`, `rabo`). Não é arte nova: é um terceiro passe do mesmo render. Sem máscara, a ondulação fica desligada. Como a sheet é uma linha só (contrato), a coordenada local do quadro é `fract(UV.x × n_quadros)`, `UV.y`.

### 3.3 Camada B: gerador (mesma contagem de quadros, ou +1 por direção)

- `parado_<dir>`: 1 quadro (a pose `PARADO` em contraposto, que já existe). Sai do loop de andar.
- `andar_<dir>`: 4 quadros **contato E, passagem D, contato D, passagem E**, com braço oposto à perna (±14° no ombro, ±10° no cotovelo *(provisório)*) e balanço de quadril.
- Duração por quadro emitida no JSON (tabela 3.4). Campo novo opcional por tag: `contato: [0, 2]` e `impacto: 2`. Campo novo por sheet de corpo: `pescoco_y` (linha do frame acima da qual nada deforma).
- **Smear no quadro de golpe:** o gerador renderiza o quadro "golpe" com o rig em 3 subtempos entre antecipação e impacto e une as silhuetas da arma e do antebraço; as cópias de trás saem no tom de sombra profunda da rampa, sem contorno interno. Mesma contagem de quadros; é código do gerador, não arte nova.
- O contrato vira v3 (`parado_*`, durações livres, `_m.png`, `pescoco_y`). O código continua aceitando v2: sem `parado_*`, usa `andar_*` quadro 0.

### 3.4 Lista de animações por entidade *(todos os tempos provisórios)*

**Jogador (6 classes × 2 sexos, em camadas)**

| Ação | Quadros | Durações (ms) | Camada |
| --- | --- | --- | --- |
| parado | 1 | — (respiração no motor, 3,4 s/ciclo, 2 px) | B + A |
| andar | 4 | 150, 130, 150, 130 (ciclo 560); squash 3% no contato, stretch 2% na passagem | B + A |
| atacar corpo a corpo | 5 | antecipa 140 (squash 6%, recua 3 px) · golpe/smear 40 (stretch 8% na direção + arco de VFX) · impacto 100 (segura; congela no hit-stop) · acompanha 80 (overshoot) · recupera 110 (470) | C + smear do gerador |
| atacar à distância/conjurar | 5 | prepara 160 (com Graça: stretch 5% para cima, ereto; sem Graça: squash 5%, baixo) · solta 50 (squash 6% de coice) · segura 100 · acompanha 80 · recupera 100 (490) | C |
| reagir a dano | 0 (+1 "tranco", fase C) | motor: hit-stop, vibração, flash 90, recuo 3/4/6 px com squash 8/8/12% | A (+ C) |
| morrer | 0 (+2 "tomba" e "caído", fase C) | motor: arremesso 80 · bate 100 · rebote 120 · segura 400 · dissolve 500 (≈1,2 s) | A (+ C) |
| coletar/pescar (D23) | 2 em loop | 300, 300 | C, fase 2 |
| idle com gesto | 4–6 | uma vez a cada 8–14 s | C, fase 2 (P3) |

Regra: a duração total do ataque é no máximo 85% da recarga da classe; se a recarga for menor, o motor encurta só antecipação e recuperação, nunca o impacto nem o quadro de smear.

**Exceção do básico do sem Graça (revisão C5, reforçada por V3):** o servidor aplica o dano no quadro do comando (classes §3.1 regra 3), então a antecipação é só visual e fica comprimida a **≤ 40 ms no 1º e 2º elos**, só com squash de 4% e sem recuo; o exagero vai para o golpe e o impacto. A antecipação longa (140) vale só no fecho da cadeia e em skills com `windup` > 0 (habilidades §3.2).

**Inimigos (revisão C1, contrato):** este GDD define só as **poses** e a intensidade; o tempo de preparo de cada ataque é de `bestiario-e-ecologia.md` §4 (lobo **0,45 s**). O quadro de preparo é **segurado até `windup_until`**; o exagero cartum se distribui dentro desse tempo, nunca o encurta nem o alonga.

**Lobo:** parado 1 (respiração ofegante, 2,2 s, 2 px) · andar 4 (140, 120, 140, 120) · correr: mesmo ciclo com `speed_scale` 1,5 e inclinação de 5 px (galope dedicado de 4 quadros fica para C) · atacar 4: agacha **segurado até `windup_until`** (0,45 s do bestiário) com squash crescendo de 0 a 10% e recuo de 4 px ao longo do preparo, mais tremor de 1 px nos últimos 100 ms (telegrafia mais clara, mesmo tempo) · bote 60 (stretch 10% na direção) · morde 100 (segura; congela no hit-stop) · volta 120 (mola com overshoot) · rabo com máscara e follow-through · dano: recuo 6 px + squash 12% (pico) · morte: a sequência do motor (quadros "tomba"/"caído" na fase C).
**Animais:** parado com respiração; coelho e esquilo com "tique" de orelha/cabeça via cisalhamento de 2 px a cada 2–5 s; coelho foge em saltos (squash 8% ao tocar, stretch 8% no ar); pássaro voa com sombra que encolhe; veado com pausa de alerta (stretch 4% para cima ao erguer, olha o jogador 400 ms, depois foge).
**Pet** (`pets.md` §3.2, V27): usa os quadros do lobo/animal acima mais a Camada A; humores e gestos do pet são poses do motor dentro dos limites de §3.1.
**Aldeões:** parado + respiração + olhar; os que têm ofício recebem 2 quadros de trabalho (ferreiro martela, camponesa varre) na fase C, com squash de 6% no golpe do martelo.

**O que é só motor e o que pede quadros novos** (custo de quadros = poses × 8 direções × camadas; o jogador tem 12 corpos (6 classes × 2 sexos) mais as camadas de arma e cabeça; poses saem do rig do gerador, então o custo real é definir a pose, renderizar e revisar):

| Elemento | Onde mora | Quadros novos | Custo |
| --- | --- | --- | --- |
| Respiração, inclinação, overshoot, squash & stretch, recuo, vibração, flash, tontura, morte do motor, sombra viva | motor (`SpriteMotion` + `sprite_lit.gdshader`) | 0 | 1 nó + uniformes no shader (technical-artist); serve a todas as entidades |
| Follow-through de capote/cabelo/rabo | shader + máscara `_m.png` | 0 (terceiro passe do render) | baixo: código do gerador + shader |
| Cabeça rígida | shader + `pescoco_y` no JSON | 0 | baixo |
| Arco de golpe (smear de VFX) | sprite em `fx/`, via SkillFx | 3 quadros × 8 direções por família de arma (procedural) | baixo; ≈ 6 famílias = 144 quadros pequenos |
| Smear no quadro de golpe | gerador | 0 (substitui o quadro "golpe") | médio: subamostragem do rig e revisão por classe |
| Ataques de 5 quadros (já previstos) | gerador | 5 por ataque × 8 × camadas | alto, já orçado na fase C |
| "Tranco" (reação a dano) | gerador | 1 × 8 × camadas (jogador: 96 de corpo + armas + cabeças; lobo: 8) | médio |
| "Tomba" + "caído" (morte) | gerador | 2 × 8 × camadas (jogador: 192 de corpo + armas + cabeças; lobo: 16) | médio a alto |
| Gestos de idle | gerador | 4–6 × 8 × camadas por classe | alto (P3) |
| Galope do lobo | gerador | 4 × 8 | baixo |

### 3.5 Leitura dos personagens

**Silhueta por classe** (teste: preenchida de preto a 64 px de altura, as 6 se distinguem):

| Classe | Forma dominante | Elemento que quebra a silhueta |
| --- | --- | --- |
| Vagante sem Graça | capote aberto, ombreira num ombro | clava rebitada baixa, acumulador no quadril |
| Guerreiro | triângulo invertido, ombros largos | escudo e capacete de aba |
| Arqueiro | vertical esguio | arco alto acima da cabeça, aljava nas costas |
| Vagante com Graça | igual ao Vagante (D21) | cajado vertical acima da cabeça |
| Mago | sobrecasaca longa de oficial, cintura marcada | chapéu ou gola alta, cajado |
| Curador | sobrecasaca clara, barra reta | cajado de folha |
| Invocador | capuz em ponta | livro na mão, manga larga |

**Com Graça × sem Graça** (sem arte nova, por recolor e movimento):
- **Acento único** (guia de estilo): sem Graça = ciano da Corrente no acumulador. Com Graça = o acumulador recolorido para latão apagado (rampa `cristal` → `latao` no `recolor_map`), e o acento passa a aparecer só ao conjurar (brilho na mão/cajado, via SkillFx).
- **Corpo (decidido, V3):** postura e ritmo diferentes, sem efeito de luz contínuo.
  - **Sem Graça: baixo, imediato, achata.** Inclina 1 px a mais à frente (5 px de teto), batida do passo com squash de 3% (com Graça 2%), respiração mais funda. Golpe sem antecipação nos dois primeiros elos (≤ 40 ms, §3.4); o exagero cai no squash do impacto. **Fôlego acabando** (estamina < 25%, classes §3.1): ofega (respiração 1,6 s), ombros caem (inclinação de repouso +1 px) até a estamina voltar a 40%. **Com Carga ativa:** tremor irregular de 1 px a cada 0,8–1,5 s e faísca no acumulador ("sujo").
  - **Com Graça: ereto, preparo curto, estica.** Sem inclinação de repouso, batida de 2%, capote ondula 30% mais (leveza). Todo ataque e conjuração tem preparo visível (o `windup` curto de habilidades §3.2) com stretch de 5% para cima e o brilho do acento na mão/cajado; o soltar é limpo, sem tremor.
  - Os dois perfis usam os mesmos quadros; muda só o perfil de movimento (§7).
  - **A vila desconfia (V3):** aldeão a até 3 m de quem tem Graça e reputação abaixo do limiar de `npcs.md` olha, recua 2 px e volta ao ofício depois de 1,5 s (em vez de seguir olhando). Some com a reputação. O limiar é do GDD de NPCs.
- **Exposição (D22):** Exposto (≥ 50): respiração 15% mais curta. Queimado (100): a cada 6–10 s, um tremor de 150 ms e um pulso ciano fraco no acumulador. Some ao tratar.

**Variedade dentro de D18/D19:** sem corpo nem rosto novos para jogadores (D19: o equipado é o que aparece). A variedade vem de paleta (D18), cabelo curto/longo (o longo ganha máscara de ondulação, então se lê diferente em movimento) e do perfil de movimento por nascimento. **NPCs** podem variar mais: escala ±4% por NPC (a criança já usa 0,68 em `manequim.py:512`), troca de paleta de roupa e fase própria de idle.

## 4. Formulas

Todos os valores em px de arte são convertidos por `px / pixelsPerUnit` e arredondados para o inteiro mais perto antes de aplicar.

- **Squash & stretch:** `e = 1 + k · P_faixa`, com `k ∈ [−1, 1]` (negativo achata) e `P_faixa` da tabela §3.1 (squash: 0,03 / 0,08 / 0,15; stretch: 0,03 / 0,08 / 0,10). Eixo perpendicular: `p = clamp(1/√e, 0,93, 1,08)` (meia compensação de volume, para o personagem não engordar demais). Aplicado só abaixo de `pescoco_y`; acima, o vértice só translada para acompanhar o topo do tronco. Eixo `e` = vertical, ou a direção do golpe projetada na tela (golpe, bote, recuo). Ex.: squash de pico (k = −1): 60 px de corpo × 0,15 = 9 px mais baixo; tronco de 28 px × (1/√0,85 = 1,085 → teto 1,08) = 2 px mais largo. Stretch de ação (k = 1, 0,08): +5 px de altura, −1 px de largura.
- **Envelope por evento:** `k` vai de 0 ao alvo em `t_entrada` (antecipação 60–140 ms, golpe 40 ms, queda 100 ms) e volta por mola com `ω` = 22 rad/s, `ζ` = 0,4 (overshoot ~25%, um rebote visível). Várias fontes somam e o resultado é cortado no limite da faixa mais alta ativa.
- **Recuo de dano:** `r = 3 / 4 / 6 px` (leve/médio/pesado, o peso de habilidades F2), para longe do atacante em tela, aplicado após o hit-stop e devolvido pela mola de envelope.
- **Respiração:** `s(t) = A · sin(2π·t/T + φ)`; `escala_y = 1 + s`, `escala_x = 1 − s/2`, cabeça rígida. `A` = 2 px / altura do corpo abaixo de `pescoco_y` (≈ 3%, teto da faixa sustentada); `T` = 3,4 s (lobo 2,2; sem Graça com fôlego acabando 1,6); `φ` sorteado em [0, 2π).
- **Inclinação (mola):** `alvo = clamp(v_tela_x / v_ref, −1, 1) · L_max`; `a = ω²·(alvo − x) − 2ζω·v`; `ω` = 18 rad/s, `ζ` = 0,4 (dá ~25% de overshoot, um rebote). `L_max` = 4 px no topo (sem Graça 5 px). Cisalhamento por vértice: `dx = x · (altura_vértice / altura_sprite)`.
- **Follow-through de pano:** `atraso(t) = x(t − 90 ms) − x(t)` (diferença entre a inclinação atrasada e a atual), somado à ondulação e multiplicado pela máscara; teto `cloth_amp_px` + 2 px.
- **Velocidade da caminhada:** `speed_scale = clamp(v_real / v_ref, 0,6, 1,6)`; `v_ref` = velocidade base da classe/espécie (`GameClasses`/`Fauna`). `v_real` é suavizado: `v ← v + (medido − v)·(1 − e^(−12·dt))`.
- **Hit-stop:** a duração vem pronta em `hit_seq`, calculada pela fórmula única de `habilidades-e-efeitos.md` F2 (revisão C3); este GDD só a aplica (congela atacante e alvo, mantém a pose de pico e faz o alvo vibrar). **Decidido (Leonardo, 2026-12-03, V10):** impacto pesado e legível: hit-stop curto, empurrão e tremor leve de câmera; os valores (40/70/100 ms, teto 140) e o tremor de câmera são de habilidades §3.3 e F2.
- **Vibração no acerto:** `dx(t) = ±a · sinal(sin(2π·30·t))`, `a` = 1 px (leve/médio) ou 2 px (pesado), só durante o hit-stop.
- **Flash:** `flash(t) = 1 − t/90 ms`, cor `#fff1d6`, mistura no albedo (não multiplica).
- **Dissolução:** pixel some quando `bayer4(px) / 16 < t / 500 ms`.
- **Morte (motor):** `T_morte = hit-stop + 80 (arremesso, stretch 10%, 6 px) + 100 (queda, squash 15%) + 120 (rebote de 2 px) + 400 (segura) + 500 (dissolve)` ≈ 1,2 s mais o hit-stop.
- **Sombra:** `escala = (1 − 0,5·s) · (1 + 0,15·|x|/L_max)`; em voo `escala = 1 / (1 + 0,6·altura)` e alfa × o mesmo fator.

## 5. Edge Cases

- **`moving` oscilando** (rede ou borda de colisão): histerese de 80 ms antes de trocar andar ↔ parado.
- **Jogador remoto com interpolação irregular:** inclinação usa a velocidade suavizada; nunca o delta cru de um quadro.
- **Hit-stop com vários acertos** (Descarga em área): um hit-stop por evento de ataque, não por alvo; não acumula.
- **Hit-stop e servidor:** o tempo congelado é só visual; o próximo ataque do servidor interrompe o hit-stop.
- **Recarga mais curta que o ataque:** 3.4, regra dos 85%.
- **Sheets legadas com espelhamento** (`flip_h`): o cisalhamento é calculado em espaço de tela, não depende do espelho.
- **Escala nearest sobre pseudo pixel:** sempre em px inteiros; se a câmera ficar com mais de 1 px de tela por px de arte, aparece degrau de 1 linha; aceitável, a alternativa é borrar.
- **Passe de sombra** (`sprite_lit.gdshader:38-49`): respiração e inclinação também entram no passe de sombra; a ondulação de capote não (só fragment), aceitável.
- **Atordoado + hit-stop:** o tremor para durante o hit-stop.
- **Morte e respawn:** dissolução invertida ao renascer (300 ms); o rótulo some no início da sequência de morte, não no fim.
- **Morte durante o hit-stop ou o recuo:** a sequência de morte começa quando o hit-stop termina; o recuo é substituído pelo arremesso (não somam).
- **Squash de várias fontes** (passo + recuo + respiração): somam e são cortados no limite da faixa mais alta ativa (§4); nunca passam de 15% de squash nem 10% de stretch.
- **Sheet sem `pescoco_y`** (legada v2, animais, lobo): o sprite deforma inteiro e os limites de pico caem para os da faixa de ação (8%), para não esmagar o rosto.
- **Preparo do lobo interrompido** (atordoado, empurrado ou morto antes de `windup_until`): o squash do "agacha" volta por mola em 120 ms, sem bote; se morreu, entra a sequência de morte.
- **`windup_until` já passado ao chegar** (latência alta): pula o preparo e toca o bote; o squash do agacha não é mostrado (o servidor manda, §3.1 regra 11).
- **Arco de golpe que erra:** o arco de VFX toca igual (é a ação, não o acerto); sem hit-stop nem vibração (habilidades §5).
- **Muitas entidades:** `SpriteMotion` é matemática por quadro, sem criar `Tween` por evento contínuo; acima de 40 entidades visíveis, ondulação, follow-through e sombra viva desligam nas mais distantes; squash e recuo continuam (são a leitura do combate).
- **Acessibilidade:** opção "reduzir movimento" zera inclinação, ondulação, follow-through, tremor, vibração e o rebote da morte, e limita squash & stretch a 3% em todas as faixas e o recuo a 2 px; mantém flash, hit-stop, smear do quadro de golpe (é arte) e dissolução. O arco de VFX fica, sem o dithering de saída.

## 6. Dependencies

- `src/client/sprite_sheet.gd` (durações, tags `parado_*`, máscara `_m.png`, campos `contato`/`impacto`).
- `src/client/dir_anim.gd` (`switch` em todas as entidades; fallback `parado` → `andar` quadro 0).
- `src/client/sprite_lit.gdshader` (uniformes de respiração, cisalhamento, flash, dissolução, ondulação): technical-artist.
- `src/entities/player.gd`, `wolf.gd`, `animal.gd`, `villager.gd` (trocar o bloco de visual por `SpriteMotion`).
- `tools/art/manequim.py`, `pseudo_px.py`, `arte_96.py` (poses, durações, máscara); `docs/arte/CONTRATO_DE_SPRITES.md` (v3).
- `Appearance.recolor_map` (acumulador apagado para com Graça), `Exposure` (D22), `StatusEffects`, `SkillFx`, `GameClasses`/`Fauna` (velocidade de referência).
- Opção de acessibilidade "reduzir movimento" (ux-designer).
- `bestiario-e-ecologia.md` §4: tempos de preparo e `windup_until` (contrato; lobo 0,45 s). `habilidades-e-efeitos.md` §3.3/F2/F3: peso do acerto, hit-stop, empurrão e tremor de câmera (V10). `classes.md` §3.1: estamina do sem Graça (ofegar) e Carga (tremor sujo). `npcs.md`: limiar de reputação para a desconfiança com quem tem Graça (V3).
- SkillFx e `assets/art/fx/`: sheets do arco de golpe por família de arma; `CONTRATO_DE_SPRITES.md` v3 ganha `pescoco_y`.
- `itens.md`: escurecer a rampa `metal` por desgaste; camada por tipo de arma.
- `pets.md`: Camada A, perfil `SpriteMotion` e quadros do lobo (V27); lista de humores e gestos (pets §3.2) entra em §3.4.
- `som.md` (V9): consome o evento de primeiro quadro de antecipação e o quadro de maior estiramento por ataque.

## 7. Tuning Knobs

Num recurso de perfil por classe/espécie (`assets/data/motion_profiles` *(provisório)*):

| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| `breath_px` / `breath_period` | 2 px / 3,4 s | 0–2 px (teto da faixa sustentada) / 1,5–5 s | vida no personagem parado; cansaço |
| `lean_max_px` | 4 (sem Graça 5) | 0–6 | sensação de velocidade e peso ao andar |
| `spring_omega` / `spring_zeta` | 18 / 0,4 | 10–30 / 0,35–1,0 (abaixo de 0,35 aparece o segundo rebote: borracha) | rigidez × elasticidade da inclinação |
| `squash_max` por faixa (sustentada/ação/pico) | 0,03 / 0,08 / 0,15 | teto 0,04 / 0,10 / 0,18; acima disso o detalhe do tronco duplica linhas visivelmente | força do impacto e do cartum |
| `stretch_max` por faixa | 0,03 / 0,08 / 0,10 | teto 0,04 / 0,10 / 0,12 | leitura de ataque e salto |
| `volume_comp_min/max` | 0,93 / 1,08 | 0,9–1,0 / 1,0–1,12 | quanto o corpo engorda/afina no squash |
| `env_omega` / `env_zeta` (envelope) | 22 / 0,4 | 14–30 / 0,35–0,8 | rebote depois do golpe |
| `step_squash` | 0,03 (com Graça 0,02) | 0–0,04 | peso do passo; leveza da Graça |
| `hit_recoil_px` leve/médio/pesado | 3 / 4 / 6 | 0–4 / 0–6 / 0–8 | leitura do peso do acerto |
| `hit_shake_px` / `hit_shake_hz` | 1 (pesado 2) / 30 | 0–2 / 20–40 | impacto do acerto |
| `death_toss_px` / `death_hold_ms` | 6 / 400 | 0–10 / 200–800 | drama e clareza da morte |
| `cloth_lag_ms` | 90 | 40–150 | atraso do pano |
| `smear_subsamples` (gerador) | 3 | 2–4 | rastro do golpe × custo de geração |
| `low_stamina_threshold` (ofegar) | 25% (volta em 40%) | 10–40% | quando o sem Graça mostra cansaço |
| `walk_speed_scale_min/max` | 0,6 / 1,6 | 0,5–0,8 / 1,3–2,0 | pé deslizando × caminhada acelerada demais |
| hit-stop | ver `habilidades-e-efeitos.md` F2/§7 (dono) | — | — |
| `flash_ms` / `flash_color` | 90 / `#fff1d6` | 60–150 ms / cor quente clara, nunca vermelha | leitura de "levei dano" sem cegar |
| `death_dissolve_ms` | 500 | 300–900 | quanto o corpo fica na tela |
| `cloth_amp_px` / `cloth_freq` | 1 px (2 correndo) / 1,4 Hz | 0–3 / 0,5–3 | movimento de capote |
| `idle_speed_jitter` | 8% | 0–15% | NPCs dessincronizados |
| `npc_look_radius` | 3 m | 0–6 | NPC que olha para o jogador |
| `attack_max_fraction_of_cooldown` | 0,85 | 0,6–1,0 | ataque terminar antes da recarga |

## 8. Acceptance Criteria

1. Parado, nenhuma entidade viva fica com pixels idênticos por mais de 2 s (respiração ativa), e dois aldeões lado a lado não respiram em fase.
2. O ciclo `andar_*` não contém a pose parada; contato E e D aparecem uma vez cada por ciclo; os braços oscilam em oposição às pernas.
3. Com Lento ou carga pesada, o ritmo do passo cai na mesma proporção da velocidade (medir: passos por metro constantes ±10%).
4. Virar 90° andando não volta ao quadro 0 (jogador, aldeão, lobo, animal).
5. Um fecho de cadeia corpo a corpo mostra, quadro a quadro, squash de antecipação (≥ 4 px de altura a menos), stretch no golpe com smear ou arco visível e congela atacante e alvo pelo tempo recebido em `hit_seq` (habilidades F2), com o alvo vibrando; nos 1º e 2º elos do sem Graça a antecipação dura ≤ 40 ms; o servidor registra o mesmo tempo de dano com e sem os efeitos.
6. **Contrato do lobo:** do início do preparo ao bote passam 0,45 s ±1 quadro de render (medido na captura), igual ao valor do bestiário; o agacha cresce em squash até o bote; mudar os knobs de squash não altera esse tempo.
7. Levar dano clareia o sprite (não escurece), joga o sprite 3/4/6 px conforme o peso e volta com no máximo um rebote; o jogador também reage.
8. Morrer não faz o sprite sumir em um quadro: a sequência dura ≥ 1 s até o fim da dissolução, sem rotação do sprite.
9. **Limites do cartum:** em 30 s de captura de combate (lobo × Vagante, pegando acerto pesado e morte), nenhum quadro passa de 15% de squash ou 10% de stretch medidos na altura do corpo, e a região acima de `pescoco_y` é idêntica pixel a pixel ao quadro da sheet (só deslocada).
10. Nenhuma transição de mola mostra mais de um rebote (contar na captura a 60 fps).
11. Teste de silhueta: as 6 classes preenchidas de preto a 64 px se distinguem por 3 pessoas sem legenda; Vagante com e sem Graça se distinguem parados (acento) e andando (postura); em captura de ataque, 2 de 3 pessoas apontam qual dos dois "prepara" e qual "bate na hora".
12. Nenhum deslocamento do motor cai fora da grade de px de arte (captura ampliada sem pixel meio deslocado).
13. "Reduzir movimento" ligado: sem inclinação, ondulação, follow-through, tremor nem vibração; squash medido ≤ 3%.
14. Evidência: GIFs/capturas de parado, andar, ataque, dano e morte por entidade em `production/qa/evidence/`.

## Perguntas abertas

- **P1. Intensidade do movimento.** **Decidido (Leonardo, 2026-12-03, V9):** expressivo, estilo cartum. Aplicado em §2, §3.1, §3.2, §3.4, §4, §7 e §8.
- **P2. Graça × sem Graça no corpo.** **Decidido (Leonardo, 2026-12-03, V3):** postura e ritmo diferentes, sem luz contínua (§3.5).
- **P3. Idle com gestos.** **Decidido (Leonardo, 2026-12-03; V28):** micro-gestos do motor agora (troca de peso por cisalhamento, ajeitar o capote por follow-through); gestos de 4–6 quadros por classe ficam para depois (fase 2).
- **P4. Quadros de dano e de morte.** **Decidido (Leonardo, 2026-12-03; V27):** quadros novos de "tranco" e "tomba/caído" só do lobo agora (24 quadros, no slice); o jogador fica com dano e morte pelo motor (§3.2).
