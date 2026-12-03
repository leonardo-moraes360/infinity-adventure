---
status: aprovado em visão (2026-12-03), números provisórios
date: 2026-12-03
owner: game-designer
fontes: docs/design/sistemas-de-personagem.md D3, D17, D21, D24, D25 (aprovados; não reabertos); bestiario-e-ecologia.md §3.2–3.6, §4; habilidades-e-efeitos.md §3.3–3.5, §3.8; personagens-e-animacao.md §3.1–3.2; decisões V3, V6, V9, V12, V27, V28
---

# Pets: vida, personalidade, comandos e vínculo

## 0. Diagnóstico: o que está duro hoje

- **Imune e fora do mundo.** `src/entities/pet.gd:5` ("o pet não leva dano") e `pet.gd:34`: só entra no grupo "pets", nunca em "targets"; não há `server_take_damage`. Nada o ameaça, então nada nele importa.
- **Não reage ao dono.** `pet.gd:52-55`: se o dono morre ou se afasta, o pet é teleportado e para. Não há saudação, luto nem procura.
- **Parado = quadro 0 congelado.** `pet.gd:122-127` pausa o sprite; só existem "andar" e "atacar" (`pet.gd:119`). Sem respiração, idle, deitar ou reação a dano.
- **Um som para todos.** `pet.gd:116` toca `lobo_mordida` também no veado e no javali.
- **Sem nome.** `pet.gd:112` mostra "Lobo de J1 · Nv 3"; o estado gravado (`src/shared/pets.gd:6`, `pets.gd:60-61`) é só `{species, level, xp, hunger}`.
- **Sem comando.** `pet.gd:77-92`: o alvo vem só do último golpe do dono ou de quem o ataca, até `HUNT_RADIUS` 7 m (`pet.gd:12`). Não dá para segurar o pet nem mandá-lo.
- **Espécies iguais.** `pets.gd:16-23` diferencia só números de ataque; D17 pede "habilidades próprias" por espécie.
- **Fome invisível.** `pets.gd:32-33` só corta o dano pela metade abaixo de 30; o único sinal é um aviso de texto (D25).
- **Utilidade mínima.** `pets.gd:37` (+5 kg) é a única; recolher loot (D17) não existe.
- **Soltar não existe** (D25), o que travou o contrato de domar do curral (revisão C24).
- **Cego ao mundo.** Nenhuma regra de clima, autômato, Marcado ou nascimento do dono. `pets.gd:93` aceita qualquer `Wolf` como "lobo", inclusive um futuro Lobo Marcado (não domável pelo bestiário §3.4).

## 1. Overview

O pet deixa de ser uma arma que segue o dono e passa a ser **um bicho com humor**. Ele tem **nome**, **vida** (leva dano e **desmaia**, nunca morre), **fome visível** no corpo, **reações** ao dono e ao mundo (alegria quando o dono volta, medo dos autômatos, tristeza perto de Marcados, sacudir a chuva), **quatro comandos simples** (Segue, Ataca, Fica, Recolhe), **uma passiva e uma ativa por espécie**, **recolhe o loot do dono** respeitando a reserva de D3, e cria **vínculo**, que muda o comportamento mas nunca o dano. O dono pode **soltar** o pet. Todos os números de D25 (doma, dano, XP, fome, +5 kg) continuam valendo; este documento só acrescenta.

## 2. Player Fantasy

"Ele é meu, e ele sabe disso." Ao entrar no jogo, o lobo vem correndo e dá um salto curto. Quando o dono cai, ele deita ao lado e gane. Com fome, fareja a mochila e anda de orelha baixa, e o jogador entende antes de ler qualquer número. Perto de uma sentinela de trincheira, o bicho se encolhe atrás das pernas do dono: a guerra assusta até os animais. Diante de um Marcado, gane baixo em vez de rosnar.

Estéticas MDA: **Fantasy** e relação (SDT **Relatedness**) em primeiro lugar, **Expression** pelo nome e pela escolha da espécie, **Challenge** leve (proteger o pet e usar a Investida do javali para abrir Brecha). Os comandos dão **Autonomia** sem exigir microgestão.

## 3. Detailed Rules

### 3.1 Estado gravado

`{species, name, level, xp, hunger, hp, bond, mode, loot_on}` em `pet_json`. Os campos novos têm padrão na sanitização: `name` = nome da espécie, `hp` = máximo, `bond` = 0, `mode` = "segue", `loot_on` = true. **Nome:** ao domar, o jogo abre uma caixa com o nome pré-preenchido (sorteado de uma lista por espécie) e o jogador pode editar: até 14 caracteres, com o mesmo filtro de nome de personagem. O rótulo passa a "Nome · Nv N".

### 3.2 Humor e reações

O servidor replica `mood` (enum) e um contador `react_seq`. O cliente desenha com as técnicas da Camada A (`personagens-e-animacao.md` §3.2), um perfil `SpriteMotion` por espécie, sempre dentro dos limites de §3.1 de lá (exagero legível, nunca cômico; V9). Com prioridade de cima para baixo:

| Humor | Gatilho (servidor) | Leitura (cliente) |
| --- | --- | --- |
| `caido` | vida 0 (§3.5) | morte só por motor até a queda, sem dissolver; fica deitado; quadros "tomba/caído" do lobo (V27) |
| `luto` | dono morto | anda até o corpo, deita ao lado, ganido a cada 6 s; não luta |
| `medo` | autômato acordado a ≤ 6 m do pet | se põe do lado do dono oposto ao autômato, squash de 4% contínuo (encolhido), rosnado baixo; não ataca autômato sozinho (§3.3) |
| `triste` | Marcado a ≤ 8 m | orelhas/cabeça baixas (cisalhamento de 2 px no topo), ganido; luta normalmente |
| `faminto` | fome 0 | anda 2 m mais longe do dono, respiração rápida (T 1,6 s), cheira o chão a cada 8 s |
| `com_fome` | fome < 30 | cabeça baixa; a cada 20 s para e fareja a mochila do dono (vira para ele 1 s) |
| `alegre` | saudação (abaixo), pulso de 3 s | corre até o dono, salto curto: antecipação com squash 8%, stretch 8%, assenta com um rebote; rabo com follow-through |
| `contente` | padrão | respiração (T de §4 de personagens), olhar para o dono; parado 20 s (10 s à noite) → deita (V28: gesto de motor agora, quadro depois) |

**Saudação** dispara quando o dono: entra no jogo; volta de mais de `TELEPORT_DIST`; levanta da morte; ou dá comida ao pet. No máximo 1 vez a cada 60 s, para não virar ruído.

**Sons por espécie** (ids para `som.md`): mordida, rosnado, ganido e saudação separados para lobo, javali e veado.

### 3.3 Comandos

Tecla própria abre uma roda com 4 opções; atalhos diretos são da UX. Um comando por 0,5 s.

- **Segue** (padrão): o comportamento de hoje (`pet.gd:77-92`).
- **Ataca:** o alvo sob o cursor (ou o último que o dono acertou) até 12 m do dono. O pet o persegue até ele morrer, sair de 12 m ou o dono dar outro comando, e então volta a Segue.
- **Fica:** para no lugar e só revida o que o atacar. Não teleporta enquanto o dono estiver a até 30 m; além disso, volta a Segue.
- **Recolhe** (liga/desliga): o loot automático (§3.7).

**Hesitação:** com vínculo < 25 (Arisco), todo comando leva 1,0 s antes de valer. **Medo:** contra autômato, Ataca só vale com vínculo ≥ 50 (Leal); abaixo disso o pet rosna e fica, e o ícone do comando pisca "com medo".

### 3.4 Habilidades por espécie

Passiva desde a doma, ativa a partir do nível 8. O pet usa a ativa sozinho, quando a condição vale e a recarga acabou. Sem botão novo.

| Espécie | Papel | Passiva | Ativa (nível 8) |
| --- | --- | --- | --- |
| Lobo | caçador | **Faro:** marca com um ícone animais dormindo ou abrigados a até 10 m | **Bote no tendão:** recarga 12 s; mordida normal que aplica **Lento** 0,3 por 2 s |
| Javali | tanque | **Couro grosso:** vida ×1,4, dano recebido ×0,8 | **Investida:** recarga 10 s; preparo 0,6 s com pose; empurra 1,5 m e aplica **Desequilibrado** 1,5 s, que dá Brecha ao dono (habilidades §3.3/§3.5) |
| Veado | batedor | **Lombo de carga:** +5 kg a mais sobre o +5 de D25 (total +10); velocidade 4,8 (já em `pets.gd:22`) | **Sentinela:** recarga 15 s; ao ver um hostil acordado a até 12 m fora da tela ou atrás do dono, bufa e mostra seta de direção por 2 s |

Os estados aplicados pelo pet seguem o rendimento decrescente de controle das habilidades (§3.5, regra 1). Lento e Desequilibrado são controle leve e não contam.

### 3.5 Vida, dano e desmaio

- O pet entra no grupo "targets" **só para inimigos**. Jogadores, pets e efeitos de outros jogadores não o atingem.
- **Quem mira o pet:** um inimigo escolhe o pet se o pet o atacou nos últimos 4 s e está mais perto que o dono; efeitos em área o atingem sempre. **Autômatos** seguem a regra de alvo do bestiário §3.6: o pet conta como "sem Graça" (não tem núcleo), então só entra pela prioridade (b), quando os atacou.
- Recebe a resposta ao acerto de habilidades §3.3 (hit-stop, empurrão com massa, piscar branco, recuo).
- **Regeneração:** 2% da vida máxima por segundo após 8 s sem levar dano.
- **Desmaio (vida 0):** humor `caido`, sai dos alvos e solta o item que carregava (§3.7). Gasta 10 de fome. Depois de `T_DESMAIO` s levanta **mancando** (velocidade ×0,7), com 25% de vida, e não ataca nem usa a ativa por `T_CONVALESCENCA` s.
- **Socorro:** o dono a até 1,5 m segura E por 1,5 s com uma comida da dieta no inventário (a comida é gasta). O pet levanta na hora, com 50% de vida e sem convalescença (com vínculo ≥ 75: 75%).
- **Nunca morre.** Não perde XP, nível nem vínculo ao desmaiar.
- **Dono morre:** o pet entra em `luto` e não é alvo. Volta a lutar quando o dono levanta (com saudação). Com vínculo ≥ 75, antes do luto ele **defende o corpo** por 10 s (ataca quem estava batendo no dono).

### 3.6 Fome (D25 mantido, agora visível)

Taxa, limiar de 30 e dano pela metade ficam como em D25. Acrescenta: humores de §3.2; com fome 0 o pet não usa a ativa nem recolhe loot; comida assada vale +25% (`itens.md`). A fome não leva a desmaio nem a fuga. O clima não muda a fome.

### 3.7 Recolher loot (D17 + D3)

Com Recolhe ligado, fora de combate (nenhum alvo do pet e nenhum golpe no dono há 3 s) e fome > 0:

1. O servidor escolhe o item mais próximo do dono, a até `R_LOOT` m, **reservado ao dono ou ao grupo dele** (D3). Itens livres e reservados a outros são ignorados, para o pet nunca roubar loot.
2. O pet vai até lá. A posse é validada **ao morder**, com remoção atômica do chão (a mesma de D3). O item fica "na boca", replicado como ícone sobre o pet.
3. A até 1,5 m do dono, entrega: entra no inventário se couber em espaço e peso. Se não couber, o pet o larga aos pés do dono com a reserva restante e mostra o ícone "mochila cheia". Depois disso ele para de recolher até o dono abrir espaço.
4. Um item por viagem. Se o pet desmaiar ou o combate recomeçar, larga o item no lugar, com a reserva restante.
5. Velocidade ×0,5 com fome < 30. Vínculo < 25 (Arisco): não recolhe.

### 3.8 Vínculo

Vai de 0 a 100. **Só muda comportamento, nunca dano nem vida**: o poder vem do nível (D25). Assim o vínculo não vira farm de força.

| Faixa | Nome | Efeito |
| --- | --- | --- |
| 0–24 | Arisco | comandos hesitam 1,0 s; não recolhe |
| 25–49 | Manso | comandos imediatos; recolhe |
| 50–74 | Leal | obedece Ataca contra autômato; saudação maior (salto + volta em torno do dono) |
| 75–100 | Companheiro | defende o corpo do dono; socorro levanta com 75% |

Ganhos e perdas em F5. A faixa aparece no painel do pet como palavra, sem barra numérica.

### 3.9 Soltar o pet

No painel do pet: "Soltar", e o jogador segura o botão 1,5 s ("Soltar Nome? Ele não volta."). O pet caminha 6 m para longe, para, olha para trás 1 s e some correndo (dissolve). Ele não vira mob selvagem (nada de farm de doma e soltura). O estado do pet é apagado. Dá para domar outro em seguida, mas uma nova doma da **mesma espécie** só vale depois de 5 min, para não trocar de espécie a cada luta. Isso resolve a revisão C24.

### 3.10 Graça × sem Graça

O pet **sente** o nascimento do dono, só na leitura e **sem número nenhum**. Assim não empilha punição em nenhum dos lados (V6):

- **Com Graça:** quando o dono usa Graça, o pet vira a cabeça para a luz e levanta as orelhas (som limpo, V3).
- **Sem Graça:** com Carga ≥ 50, o pet se mantém 0,5 m mais longe e eriça o pelo quando o dono usa um circuito (som sujo, V3). Com o dono Queimado (D22) e parado, o pet deita encostado nele.
- Os autômatos não miram o pet por causa do dono, e o medo é o mesmo para os dois nascimentos.

### 3.11 Clima (V12)

O pet usa a tabela de percepção da espécie (bestiário §3.2.1) e os efeitos simétricos de habilidades §3.8; na neblina, todo pet percebe a ×0,75 (habilidades F6, dono; o Faro não é exceção). O pet **não se abriga** (acompanha o dono). Leitura: na garoa e na chuva, ao parar, ele se sacode (tremor X de 2 px por 0,4 s, gotas por VFX); no vento, o veado olha em volta; na cinza, espirra 1 vez a cada 30 s.

## 4. Formulas

- **F1. Dano (D25, sem mudança).** `dmg = max(1, round((d0 + dpl·(L−1)) · f))`, com `f` = 0,5 se fome < 30, senão 1. `L` de 1 a 20; `d0` 4–6; `dpl` = 1. Ex.: lobo nível 10: 5 + 9 = 14; com fome, 7.
- **F2. Vida.** `hp_max = round(hp0 · k_esp · (1 + 0,10·(L−1)))`. `hp0` = 40 lobo, 40 javali, 30 veado *(provisório)*; `k_esp` = 1,4 no javali (Couro grosso), 1,0 nos outros. Faixa: 30 (veado nível 1) a 154 (javali nível 20). Ex.: lobo nível 10 = 40 × 1,9 = 76. Um lobo inimigo nível 10 bate ~10 (bestiário §4): o pet lobo aguenta ~8 golpes; o javali (106 de vida, dano ×0,8 → 8) aguenta ~13.
- **F3. Dano recebido.** `dano = max(1, round(dano_inimigo · r))`, com `r` = 0,8 no javali e 1,0 nos outros. O dano do inimigo vem de habilidades F1 / bestiário §4.
- **F4. Regeneração.** `hp += 0,02 · hp_max` por s após 8 s sem dano. Ex.: 76 de vida → 1,52/s, cheio em 50 s.
- **F5. Vínculo** (inteiro, limitado a [0, 100]). Ganho: +1 a cada 10 min com o dono online e fome ≥ 30; +2 por comida dada com fome < 50; +1 por socorro. Perda: −1 a cada 10 min com fome 0. Ex.: jogando 1 h por dia com o pet alimentado (≈ 6 + 2 a 4 por dia), Manso no 3º dia, Leal em ~6 dias, Companheiro em ~9 dias.
- **F6. Desmaio.** Fome −10; levanta em `T_DESMAIO` = 6 s com 25% de vida; convalescença `T_CONVALESCENCA` = 45 s, velocidade ×0,7. Socorro: 50% (75% se Companheiro), sem convalescença.
- **F7. Loot.** Tempo por item ≈ `2·d / v_pet + 0,3 s` (mordida), com `d` ≤ `R_LOOT` = 6 m. Ex.: lobo (4,4) a 4 m: 2,1 s. Com fome < 30, `v_pet` ×0,5.
- **F8. Ativas.** Bote: Lento força 0,3 por 2 s. Investida: preparo 0,6 s, empurrão 1,5 m, Desequilibrado 1,5 s. Sentinela: raio 12 m. Recargas 12 / 10 / 15 s.

## 5. Edge Cases

- **Pet carregando item e dono desconecta:** o item volta ao chão com a reserva restante; o pet sai do mundo com o dono.
- **Teleporte por distância com item na boca:** o item é entregue (ou largado aos pés do dono) no teleporte, nunca perdido.
- **Pet desmaiado e dono se afasta mais de `TELEPORT_DIST`:** o pet continua desmaiado e reaparece ao lado do dono quando levantar.
- **Socorro sem comida da dieta:** o botão aparece cinza com "precisa de comida (dieta)". Nada é gasto.
- **Fica + dono entra em casa ou zona (`construcoes.md` §5):** sai de Fica e teleporta, como no Segue.
- **Ataca num rendido (bestiário §3.8):** inválido; rendido não é alvo e o pet não executa.
- **Ataca num autômato sem vínculo Leal:** o comando é recusado com aviso; o pet não vai sozinho.
- **Medo de autômato com o dono parado entre dois autômatos:** o pet fica colado no dono (0,6 m), sem lado.
- **Javali com Investida durante a Resistência do alvo:** Desequilibrado é leve e vale normalmente.
- **Doma de animal dormindo (bestiário §3.2):** igual a D25. A nova regra de 5 min vale só para a mesma espécie depois de soltar.
- **Lobo Marcado:** `species_of` precisa recusar Marcados (bestiário §3.4); a doma falha sem gastar isca.
- **Dois pets recolhendo o mesmo item:** a remoção atômica de D3 decide; o perdedor volta sem item.
- **Saudação em loop (entrar e sair):** limite de 1 por 60 s.
- **Vínculo vindo do banco fora da faixa:** limitado a [0, 100]; `hp` > máximo vira o máximo.
- **Degenerado: pet como tanque permanente.** O javali puxa aggro só depois de atacar e desmaia sem morrer. O custo é fome e convalescença, e o dono perde o dano do pet por 45 s. Aceitável.
- **Degenerado: soltar e domar para resetar fome ou vida.** Pet novo nasce no nível 1; os 5 min de espera só servem para trocar de espécie.

## 6. Dependencies

| Sistema | Este GDD precisa | Este GDD fornece | Reciprocidade pendente |
| --- | --- | --- | --- |
| D3 (loot) | reserva, remoção atômica | pet recolhe só itens reservados ao dono | anotar em D3 que o pet é um coletor delegado |
| D17/D25 | doma, dano, XP, fome, +5 kg | nome, vida, vínculo, comandos, soltar | D25 "fica para depois" aponta para cá |
| `bestiario-e-ecologia.md` | percepção por clima, regra de alvo dos autômatos (§3.6), Marcados não domáveis, Lento/rendição | pet "sem Graça" para autômatos; medo e tristeza como leitura | feita em 2026-12-03 (bestiário §6) |
| `habilidades-e-efeitos.md` | §3.3 resposta ao acerto, §3.5 estados, §3.8 clima | pet aplica Lento e Desequilibrado | §6 já cita `server_take_damage` do pet |
| `personagens-e-animacao.md` | Camada A, perfil `SpriteMotion`, quadros do lobo (V27) | lista de humores e gestos (§3.2) | feita em 2026-12-03 (§3.4 e §6) |
| `itens.md` | comidas, assados +25%, peso | consumo de comida no socorro | §3.x já cita o pet |
| `missoes.md` | crédito de dano do pet; `guiar` | soltar (resolve C24) | nenhuma |
| `som.md` | ids por espécie | lista de sons (§3.2) | citação feita em 2026-12-03 (som §3.5 e §6); criar os ids no manifesto |
| UX | roda de comandos, painel, caixa de nome, ícones | regras de exibição | spec de tela |
| `cenario-e-mapa.md` | estado de clima | — | nenhuma |
| `economia.md` | orçamento de comida (§3.7) | comida comprada como sumidouro: **0** (ninguém vende comida, V18; balanceamento 2026-12-03) | nenhuma (economia §6 já cita) |
| Código | `src/shared/pets.gd`, `src/entities/pet.gd`, `player.gd` (comandos, socorro), migração de `pet_json` | — | — |

## 7. Tuning Knobs

Tudo em `assets/data/pets/*.tres` (hoje constantes em `pets.gd:16-37`).

| Knob | Padrão | Faixa segura | Categoria | Afeta |
| --- | --- | --- | --- | --- |
| `hp0` lobo/javali/veado | 40/40/30 | 25–60 | curva | quanto o pet aguenta |
| `hp_por_nivel` | 0,10 | 0,06–0,15 | curva | sobrevivência no fim da faixa |
| Couro grosso (vida; dano) | ×1,4; ×0,8 | ×1,2–1,6; ×0,7–0,9 | curva | papel de tanque do javali |
| regeneração; espera | 2%/s; 8 s | 1–4%; 5–12 s | feel | ritmo entre lutas |
| `T_DESMAIO`; `T_CONVALESCENCA` | 6 s; 45 s | 3–10; 20–90 | gate | custo do desmaio |
| custo de fome do desmaio | 10 | 0–20 | gate | ligação fome × combate |
| socorro (tempo; vida) | 1,5 s; 50/75% | 1–3 s; 30–100% | feel | valor de socorrer |
| `R_LOOT` | 6 m | 4–10 | feel | conforto × poluição visual |
| espera fora de combate p/ loot | 3 s | 2–6 | feel | pet não larga a luta |
| ganhos de vínculo | +1/10 min; +2 comida | +1/5–20 min; +1–4 | curva | dias até Leal/Companheiro |
| faixas de vínculo | 25/50/75 | ±10 | gate | quando cada efeito chega |
| raio de medo (autômato); tristeza (Marcado) | 6 m; 8 m | 4–10 | feel | frequência das reações |
| recarga das ativas | 12/10/15 s | 8–25 | curva | peso das habilidades |
| espera p/ redomar a mesma espécie | 5 min | 0–30 | gate | troca de espécie |
| limite da saudação | 60 s | 30–300 | feel | alegria × ruído |

## 8. Acceptance Criteria

1. Um lobo inimigo nível 10 que o pet mordeu passa a mirar o pet; o pet lobo nível 10 (76 de vida) desmaia após ~8 golpes de 10 (teste unitário F2/F3).
2. No desmaio: humor `caido`, item na boca cai com a reserva restante, fome −10; levanta em 6 s com 25% e não ataca por 45 s.
3. Socorro: segurar E 1,5 s com carne no inventário gasta 1 carne e levanta o pet com 50%. Sem comida da dieta, nada é gasto.
4. Com 3 itens reservados ao dono a até 6 m e nenhum combate há 3 s, os 3 chegam ao inventário; um item reservado a outro jogador fica no chão (teste de integração).
5. Com inventário cheio, o item fica aos pés do dono e aparece o ícone "mochila cheia".
6. Fica: o pet não sai do lugar com o dono a 25 m; a 31 m, volta a Segue.
7. Ataca sobre um alvo a 11 m vale; a 13 m é recusado. Com vínculo 10, o pet começa 1,0 s depois do comando.
8. Sentinela de trincheira acordada a 5 m: o pet vai para o lado oposto do dono e não a ataca sozinho; Ataca nela é recusado com vínculo 40 e aceito com 60.
9. Marcado a 7 m: humor `triste` replicado; o pet luta normalmente.
10. Dono morre: o pet anda até o corpo e deita; nenhum inimigo o mira; quando o dono levanta, há saudação.
11. Entrar no jogo dispara a saudação; sair e entrar 3 vezes em 60 s dispara só 1.
12. Javali nível 8 usa Investida a cada ≥ 10 s; o alvo fica Desequilibrado 1,5 s e o golpe seguinte do dono conta Brecha (+20%).
13. Soltar: segurar 1,5 s apaga `pet_json`; domar outro lobo antes de 5 min falha com aviso; outro javali na hora, vale.
14. Nenhum número de combate ou fome muda entre dono com Graça e sem Graça (teste unitário: mesmas entradas, mesmo dano, vida e fome).
15. Na neblina, o pet lobo e o pet veado percebem a 75% do raio normal (habilidades F6).
16. **Experiencial** (3 testadores, 20 min com pet): sem ler texto, pelo menos 2 de 3 dizem quando o pet "está com fome" e "está com medo"; nenhum descreve o pet como "estátua" ou "cômico demais".
17. Nenhum gesto do pet passa os limites de squash/stretch de `personagens-e-animacao.md` §3.1 (captura de 30 s).

## Perguntas abertas

- **G1. Medo de autômato:** **Decidido (Leonardo, 2026-12-03; V34):** o pet se esconde atrás do dono diante de autômatos (regra padrão deste documento; não rosna nem encara).
- **G2. Despedida ao soltar:** **Decidido (Leonardo, 2026-12-03; V35):** o pet solto some na mata; não fica no mundo como animal neutro.
- **Neblina:** a percepção do pet lobo segue a regra de faro de `habilidades-e-efeitos.md` F6 (lobo ×0,75 na neblina; fechado em 2026-12-03); este documento só cita.
