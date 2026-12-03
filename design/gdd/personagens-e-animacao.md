---
status: rascunho (brainstorm rodada 1)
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

Esta frente define como os personagens se leem (silhueta por classe, nascimento, NPCs, variedade dentro de D18/D19) e como se movem. A animação passa a ser feita em três camadas: (A) **movimento no motor**, sem sprite novo: respiração, inclinação, mola de partida e parada, hit-stop, flash, dissolução na morte, sombra viva e ondulação de capote por máscara; (B) **retiming no gerador**: durações por quadro e poses corrigidas com a mesma contagem de quadros; (C) **ciclos novos** só onde (A) e (B) não bastam. Tudo é cosmético e roda no cliente, derivado do que já é replicado (`moving`, `facing`, `attack_seq`, `hp`, `status_mask`).

## 2. Player Fantasy

"Meu personagem tem peso e fôlego." Parado, ele respira e o capote mexe com o vento. Ao arrancar, inclina para a frente; ao parar, assenta. O golpe puxa para trás, estala e segura um instante quando acerta. Quem nasceu sem Graça anda pesado, de trincheira; quem nasceu com Graça anda mais ereto e leve. A vila não é um diorama: o ferreiro respira, a camponesa olha para quem passa.

*Pergunta aberta P1* (intensidade): **padrão do rascunho = "moderado"**: deformações de no máximo 2 a 3 px de arte, nada de borracha.

## 3. Detailed Rules

### 3.1 Princípios (valem para toda arte e todo código de animação)

1. **Nunca duas durações iguais seguidas** em ataque e reação; o andar pode ser regular.
2. **Antecipação → ação → segurar → recuperação** em todo golpe.
3. **Deformação em pixel inteiro de arte**: todo deslocamento do motor arredonda para px de arte (1/`pixelsPerUnit`), para não borrar a leitura de pixel.
4. **Alfa continua binário**: transparência só por dithering ordenado (morte, surgir).
5. **Dessincronizar**: toda entidade sorteia fase e ±8% de velocidade de idle ao nascer.
6. **O servidor nunca espera a animação.** Hit-stop e molas são só do cliente.

### 3.2 Camada A: técnicas no motor (sem sprite novo)

Implementação: technical-artist (shader) e gameplay-programmer (nó). Um nó cliente `SpriteMotion` por entidade, filho do `AnimatedSprite3D`, lê o estado replicado e escreve uniformes do material e `speed_scale`. Valores numa `Resource` de perfil por classe/espécie (data-driven).

| Técnica | Como | Onde |
| --- | --- | --- |
| Respiração | escala Y no vértice ancorada nos pés, X na metade inversa (preserva volume) | idle de todos |
| Inclinação | cisalhamento X no vértice proporcional à altura (pés fixos), segue a velocidade em tela com mola | andar, correr, arrancar, parar |
| Mola de partida/parada | alvo da inclinação salta ao arrancar/parar; mola subamortecida dá o *overshoot* | transições |
| Batida do passo | 1 px de achatamento nos quadros de contato (índices vêm do JSON, campo `contato`) | andar |
| Ritmo pelo passo | `speed_scale` = velocidade real / velocidade de referência da sheet | andar de todos |
| Virada | trocar direção mantém quadro (`DirAnim.switch` também no jogador e aldeão); 180° passa por uma direção intermediária por 50 ms | todos |
| Avanço do ataque | recua 2 px (60 ms, saída suave) → avança 0,2 (50 ms, `TRANS_BACK`) → segura → volta (120 ms, `EASE_OUT`) | ataque sem quadros novos |
| Hit-stop | `speed_scale = 0` no atacante e no alvo, molas congeladas | acerto confirmado |
| Flash de dano | uniforme `flash` mistura a cor para branco quente (não multiplica por vermelho); 1 px de recuo para longe do golpe | quem leva dano |
| Tontura/preso | atordoado: tremor X de 1 px a 12 Hz; preso: cisalhamento alternado lento (luta) | `status_mask` |
| Morte | flash, achata 3 px em 120 ms, dissolve por matriz Bayer 4×4 em 500 ms | todos |
| Sombra viva | escala da sombra segue respiração (inverso), alonga com a inclinação, encolhe com a altura do voo | todos |
| Ondulação de capote/cabelo | no fragment, desloca a UV em X por `máscara × seno(tempo, y)`, em px inteiros; amplitude cresce com a velocidade; o normal map lê a mesma UV | capote, barra, capa, cabelo longo, rabo do lobo |
| Olhar | NPC parado vira para o jogador a até 3 m (troca de direção, sem quadro novo) | aldeões |

A ondulação precisa de uma **máscara** `<nome>_m.png` (canal R = peso 0 a 1), gerada pelo próprio gerador a partir das peças (`capa`, `manto`, `saia`, `barra`, `cabelo`, `rabo`). Não é arte nova: é um terceiro passe do mesmo render. Sem máscara, a ondulação fica desligada. Como a sheet é uma linha só (contrato), a coordenada local do quadro é `fract(UV.x × n_quadros)`, `UV.y`.

### 3.3 Camada B: gerador (mesma contagem de quadros, ou +1 por direção)

- `parado_<dir>`: 1 quadro (a pose `PARADO` em contraposto, que já existe). Sai do loop de andar.
- `andar_<dir>`: 4 quadros **contato E, passagem D, contato D, passagem E**, com braço oposto à perna (±14° no ombro, ±10° no cotovelo *(provisório)*) e balanço de quadril.
- Duração por quadro emitida no JSON (tabela 3.4). Campo novo opcional por tag: `contato: [0, 2]` e `impacto: 2`.
- O contrato vira v3 (`parado_*`, durações livres, `_m.png`). O código continua aceitando v2: sem `parado_*`, usa `andar_*` quadro 0.

### 3.4 Lista de animações por entidade *(todos os tempos provisórios)*

**Jogador (6 classes × 2 sexos, em camadas)**

| Ação | Quadros | Durações (ms) | Camada |
| --- | --- | --- | --- |
| parado | 1 | — (respiração no motor, 3,6 s/ciclo) | B + A |
| andar | 4 | 150, 130, 150, 130 (ciclo 560) | B + A |
| atacar corpo a corpo | 5 | antecipa 140 · golpe 50 · impacto 90 · acompanha 80 · recupera 120 (480) | C |
| atacar à distância/conjurar | 5 | prepara 160 · solta 60 · segura 100 · acompanha 80 · recupera 100 (500) | C |
| reagir a dano | 0 | motor: flash 90, recuo 1 px, hit-stop | A |
| morrer | 0 | motor: 120 + dissolve 500 | A |
| coletar/pescar (D23) | 2 em loop | 300, 300 | C, fase 2 |
| idle com gesto | 4 | uma vez a cada 8–14 s | C, fase 2 (P3) |

Regra: a duração total do ataque é no máximo 85% da recarga da classe; se a recarga for menor, o motor encurta só antecipação e recuperação, nunca o impacto.

**Exceção do básico do sem Graça (revisão C5):** o servidor aplica o dano no quadro do comando (classes §3.1 regra 3), então a antecipação é só visual e fica comprimida a **≤ 40 ms no 1º e 2º elos**; a antecipação longa (140) vale só no fecho da cadeia e em skills com `windup` > 0 (habilidades §3.2).

**Inimigos (revisão C1):** este GDD define só as **poses**; o tempo de preparo de cada ataque é de `bestiario-e-ecologia.md` §4. O quadro de preparo é **segurado até `windup_until`** em vez de ter duração fixa.

**Lobo:** parado 1 (respiração mais rápida, 2,2 s, ofegante) · andar 4 (140, 120, 140, 120) · correr: mesmo ciclo com `speed_scale` 1,5 e inclinação maior (galope dedicado de 4 quadros fica para C) · atacar 4 (agacha **segurado até `windup_until`** (preparo do bestiário), bote 60, morde 100, volta 120) · rabo com máscara.
**Animais:** parado com respiração; coelho e esquilo com "tique" de orelha/cabeça via cisalhamento de 1 px a cada 2–5 s; pássaro voa com sombra que encolhe; veado com pausa de alerta (para, olha o jogador 400 ms, depois foge).
**Aldeões:** parado + respiração + olhar; os que têm ofício recebem 2 quadros de trabalho (ferreiro martela, camponesa varre) na fase C.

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
- **Corpo:** sem Graça inclina 1 px a mais à frente, batida do passo mais forte (2 px), respiração mais funda. Com Graça fica ereto, batida de 1 px, capote ondula 30% mais (leveza). *Pergunta aberta P2.*
- **Exposição (D22):** Exposto (≥ 50): respiração 15% mais curta. Queimado (100): a cada 6–10 s, um tremor de 150 ms e um pulso ciano fraco no acumulador. Some ao tratar.

**Variedade dentro de D18/D19:** sem corpo nem rosto novos para jogadores (D19: o equipado é o que aparece). A variedade vem de paleta (D18), cabelo curto/longo (o longo ganha máscara de ondulação, então se lê diferente em movimento) e do perfil de movimento por nascimento. **NPCs** podem variar mais: escala ±4% por NPC (a criança já usa 0,68 em `manequim.py:512`), troca de paleta de roupa e fase própria de idle.

## 4. Formulas

Todos os valores em px de arte são convertidos por `px / pixelsPerUnit` e arredondados para o inteiro mais perto antes de aplicar.

- **Respiração:** `s(t) = A · sin(2π·t/T + φ)`; `escala_y = 1 + s`, `escala_x = 1 − s/2`. `A` = 1,5 px / altura do sprite em px; `T` = 3,6 s (lobo 2,2); `φ` sorteado em [0, 2π).
- **Inclinação (mola):** `alvo = clamp(v_tela_x / v_ref, −1, 1) · L_max`; `a = ω²·(alvo − x) − 2ζω·v`; `ω` = 18 rad/s, `ζ` = 0,55 (dá ~10% de overshoot). `L_max` = 2 px no topo (sem Graça 3 px). Cisalhamento por vértice: `dx = x · (altura_vértice / altura_sprite)`.
- **Velocidade da caminhada:** `speed_scale = clamp(v_real / v_ref, 0,6, 1,6)`; `v_ref` = velocidade base da classe/espécie (`GameClasses`/`Fauna`). `v_real` é suavizado: `v ← v + (medido − v)·(1 − e^(−12·dt))`.
- **Hit-stop:** a duração vem pronta em `hit_seq`, calculada pela fórmula única de `habilidades-e-efeitos.md` F2 (revisão C3); este GDD só a aplica (congela atacante e alvo). O teto final depende da pergunta "peso do impacto" (habilidades P2).
- **Flash:** `flash(t) = 1 − t/90 ms`, cor `#fff1d6`, mistura no albedo (não multiplica).
- **Dissolução:** pixel some quando `bayer4(px) / 16 < t / 500 ms`.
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
- **Morte e respawn:** dissolução invertida ao renascer (300 ms); o rótulo some junto.
- **Muitas entidades:** `SpriteMotion` é matemática por quadro, sem criar `Tween` por evento contínuo; acima de 40 entidades visíveis, ondulação e sombra viva desligam nas mais distantes.
- **Acessibilidade:** opção "reduzir movimento" zera inclinação, ondulação e tremor, mantém flash e hit-stop.

## 6. Dependencies

- `src/client/sprite_sheet.gd` (durações, tags `parado_*`, máscara `_m.png`, campos `contato`/`impacto`).
- `src/client/dir_anim.gd` (`switch` em todas as entidades; fallback `parado` → `andar` quadro 0).
- `src/client/sprite_lit.gdshader` (uniformes de respiração, cisalhamento, flash, dissolução, ondulação): technical-artist.
- `src/entities/player.gd`, `wolf.gd`, `animal.gd`, `villager.gd` (trocar o bloco de visual por `SpriteMotion`).
- `tools/art/manequim.py`, `pseudo_px.py`, `arte_96.py` (poses, durações, máscara); `docs/arte/CONTRATO_DE_SPRITES.md` (v3).
- `Appearance.recolor_map` (acumulador apagado para com Graça), `Exposure` (D22), `StatusEffects`, `SkillFx`, `GameClasses`/`Fauna` (velocidade de referência).
- Opção de acessibilidade "reduzir movimento" (ux-designer).

## 7. Tuning Knobs

Num recurso de perfil por classe/espécie (`assets/data/motion_profiles` *(provisório)*):

| Knob | Padrão | Faixa segura |
| --- | --- | --- |
| `breath_px` / `breath_period` | 1,5 px / 3,6 s | 0–3 px / 2–5 s |
| `lean_max_px` | 2 (sem Graça 3) | 0–4 |
| `spring_omega` / `spring_zeta` | 18 / 0,55 | 10–30 / 0,4–1,0 |
| `step_squash_px` | 1 (sem Graça 2) | 0–3 |
| `walk_speed_scale_min/max` | 0,6 / 1,6 | — |
| hit-stop | ver `habilidades-e-efeitos.md` F2/§7 (dono) | — |
| `flash_ms` / `flash_color` | 90 / `#fff1d6` | — |
| `death_dissolve_ms` | 500 | 300–900 |
| `cloth_amp_px` / `cloth_freq` | 1 px (2 correndo) / 1,4 Hz | 0–3 / 0,5–3 |
| `idle_speed_jitter` | 8% | 0–15% |
| `npc_look_radius` | 3 m | 0–6 |
| `attack_max_fraction_of_cooldown` | 0,85 | 0,6–1,0 |

## 8. Acceptance Criteria

1. Parado, nenhuma entidade viva fica com pixels idênticos por mais de 2 s (respiração ativa), e dois aldeões lado a lado não respiram em fase.
2. O ciclo `andar_*` não contém a pose parada; contato E e D aparecem uma vez cada por ciclo; os braços oscilam em oposição às pernas.
3. Com Lento ou carga pesada, o ritmo do passo cai na mesma proporção da velocidade (medir: passos por metro constantes ±10%).
4. Virar 90° andando não volta ao quadro 0 (jogador, aldeão, lobo, animal).
5. Um fecho de cadeia corpo a corpo mostra antecipação visível antes do avanço (1º e 2º elos do sem Graça: ≤ 40 ms) e congela atacante e alvo pelo tempo recebido em `hit_seq` (habilidades F2); o lobo segura "agacha" até `windup_until`; o servidor registra o mesmo tempo de dano com e sem o efeito.
6. Levar dano clareia o sprite (não escurece) e o jogador também reage.
7. Morrer não faz o sprite sumir em um quadro: dissolve em ≥ 300 ms.
8. Teste de silhueta: as 6 classes preenchidas de preto a 64 px se distinguem por 3 pessoas sem legenda; Vagante com e sem Graça se distinguem parados (acento) e andando (postura).
9. Nenhum deslocamento do motor cai fora da grade de px de arte (captura ampliada sem pixel meio deslocado).
10. "Reduzir movimento" ligado: sem inclinação, ondulação nem tremor.
11. Evidência: GIFs/capturas de parado, andar, ataque, dano e morte por entidade em `production/qa/evidence/`.

## Perguntas abertas

- **P1. Intensidade do movimento.** Contido (1 px, quase imperceptível) · **Moderado (2–3 px, padrão)** · Expressivo (squash forte, estilo cartum).
- **P2. Graça × sem Graça no corpo.** **Postura e ritmo diferentes (padrão)** · Só pelo figurino e acento · Postura + efeito de luz contínuo em quem tem Graça.
- **P3. Idle com gestos.** **Só respiração e olhar agora, gestos de 4 quadros depois (padrão)** · Gestos por classe já na próxima rodada de arte · Nunca, manter idle mínimo.
