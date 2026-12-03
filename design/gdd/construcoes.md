---
title: Construções — arquitetura de Pedravale e do mundo, e estruturas de acampamento (D12)
status: em revisão (decisões de visão fechadas, 2026-12-03)
date: 2026-12-03
owner: level-designer
base: docs/design/regiao-inicial.md (layout), docs/design/sistemas-de-personagem.md D12/D20 (não reabertos)
---

# Construções

## 0. Diagnóstico: o que está duro hoje

1. **Uma casa só, 32 vezes.** `House3D.build` monta sempre o mesmo bloco 2 × 1,9 × 1,45 com a
   mesma porta, a mesma janela, a mesma chaminé no mesmo canto (`src/world/house3d.gd:12-15`,
   `:31-71`); a única variação é a rotação da fachada. O próprio arquivo diz "provisória até o
   kit modular" (`house3d.gd:6`).
2. **Vila em grade.** As casas estão em passos fixos: x 100/109/118/127/136/145 em z 191/200,
   x 96–146 de 10 em 10 em z 222/236, x 40/56 de 12 em 12 (`assets/mapa/pedravale/entidades.json:18-146`).
   Lê-se como loteamento, não como vila de periferia que cresceu torta.
3. **Todas as janelas acendem juntas.** Um material único para as janelas de todas as casas
   (`house3d.gd:79-86`), mudado em bloco pelo ciclo (`src/client/atmosphere.gd:279`).
4. **Lanterna e barril em toda casa.** `_lantern` em toda `H` (`src/world/world_visuals.gd:307`) e o
   barril do índice 0 sempre sai (`world_visuals.gd:359-361`); a decoração tem 5 posições fixas.
5. **Nenhum prédio com função existe.** Forja, estufa, serraria, capela, paliçada, guarita, sino,
   moinho, posto de vigia (`docs/design/regiao-inicial.md` §4) não têm peça nem tipo no mapa:
   o único edifício da paleta é `H` (`src/shared/map_palette.gd:25`).
6. **Nada fala de classe social, da Corrente nem da guerra na arquitetura.** Runa no poço e no
   portão (`regiao-inicial.md` §0.1) e máquinas de circuito (`docs/arte/GUIA_DE_ESTILO.md:30-33`)
   não aparecem.
7. **D12 não existe no código.** Não há estrutura de acampamento; o cabeçalho "Construção" em
   `src/client/hud.gd:145` é sobra (só estilo de painel).

## 1. Overview

Dois blocos. **(A) Arquitetura do mundo:** um kit modular de construções (base, corpo,
telhado, anexos, estado) com três "sotaques" sociais (povo sem Graça, Império/Graça, militar
da guerra) e um conjunto de prédios-marco com função, colocados dentro do layout aprovado.
**(B) Estruturas de acampamento (D12):** fogueira, bancada de campanha, baú e lona, montadas
pelo jogador fora da vila, temporárias, validadas pelo servidor, que reagem ao clima e ao
dia/noite de `design/gdd/cenario-e-mapa.md`.

## 2. Player Fantasy

- **Vila:** "Pedravale foi feita de pedra e madeira e consertada com o que voltou da guerra:
  chapa de trincheira no telhado, lona na janela, arame no lugar da corda. Dá para ler quem
  mora em cada casa." O poço e o portão ainda pedem uma Graça que ninguém tem; o povo pôs
  manivela.
- **Front:** "As construções do Império são iguais, numeradas e abandonadas. Entrar numa
  casamata vazia é sentir o peso de quem ficou."
- **Acampamento:** "Montei minha fogueira na beira da clareira, a chuva começou, puxei a lona.
  Outro jogador sentou do lado. Aquele canto do mapa foi meu por meia hora."

## 3. Detailed Rules

### 3.1 Kit modular de construções (substitui `House3D`)

- Definição em dados: `data/cenario/construcoes.tres`, um registro por **tipo** com
  `pegada` (tiles), `corpo`, `telhado`, `anexos`, `sotaque`, `luz`, `funcao`.
- Peças:
  - **Base:** pedra seca, pedra argamassada (Império), estacas de madeira (barraco).
  - **Corpo:** reboco com enxaimel, tábua vertical, pedra aparente, lona sobre armação.
  - **Telhado:** telha, palha, tábua, **chapa de ferro rebitada** (remendo de guerra), lona.
  - **Anexos:** alpendre, puxado lateral, chaminé (posição sorteada), cisterna, escada externa,
    varal, horta cercada, sacos de areia (militar).
  - **Estado:** `inteira`, `remendada` (1–3 remendos de chapa/lona sorteados), `ruina` (sem
    telhado ou meio telhado, paredes cortadas, entulho; janela nunca acesa).
- Pegadas: 2×2, 3×2, 2×3, 3×3, 4×3 *(provisório)*. Altura de parede 1,2–1,8 por tipo; um
  ou dois pisos (2º piso só em prédio-marco).
- Variação fixa por hash do canto (como hoje): rotação, remendos, chaminé, anexos. Mesma casa
  volta igual ao recarregar o chunk.
- `entidades.json`, entrada `casas` ganha campos opcionais `tipo`, `estado`, `semente`
  (sem eles: `tipo = "casa_povo"`, `estado = "remendada"`). `objetos.png` continua marcando a
  pegada; o compilador valida que a pegada pintada bate com o tipo.

### 3.2 Três sotaques (classe social na pedra)

| Sotaque | Quem | Materiais e forma | Acento saturado (no máximo 1 por prédio) |
| --- | --- | --- | --- |
| **Povo** (sem Graça) | casas, oficinas, mercado | pedra seca, enxaimel, tábua; remendos de chapa e lona; telhados baixos e tortos | porta ou janela em `tinta_vermelha` lascada |
| **Império / Graça** | capela, salão do Mestre, runas do poço e do portão | pedra lavrada, arcos, vitral, runas gravadas, menos sujeira, telhado alto | vitral ou runa em `cristal` (ciano) apagada/fraca |
| **Militar** | posto de vigia, casamatas, depósito, guarita | pedra argamassada e ferro rebitado, padronizado, número pintado, sacos de areia, arame | placa pintada com número do posto |

- **Decidido (Leonardo, 2026-12-03, V2):** guerra em gradiente. A vila fica quase intacta, de
  enxaimel remendada com sucata de guerra (chapa, lona, capacete virado em vaso); máquina da
  Corrente só na oficina. Rumo ao leste cresce o metal: as construções do mundo (§3.4) seguem
  a cicatriz de `cenario-e-mapa.md` §3.2 (sotaque militar e ferro rebitado só com cicatriz
  ≥ 0,35; casamata e trincheira revestida só com ≥ 0,75). Dentro da vila, no máximo 1 remendo
  de sucata por fachada, para "quase intacta" não virar ruína.
- Regra de leitura: a 10 tiles de distância o jogador distingue os três pela silhueta (povo =
  baixo e irregular; Império = alto e simétrico; militar = baixo, quadrado e repetido).

### 3.3 Prédios-marco de Pedravale (dentro do layout de `regiao-inicial.md` §4)

| Prédio | Zona da vila | Pegada | Destaque |
| --- | --- | --- | --- |
| Portão Leste, paliçada e guarita | Portão Leste | portão 3×1, guarita 2×2 | runa do portão morta + manivela e contrapeso; sino em armação; postes de lanterna |
| Forja do Bruno | Rua do Ofício | 3×3 | chaminé alta com fumaça (elemento alto de marco), bigorna sob alpendre, capacetes amassados para conserto |
| Oficina de circuitos | Rua do Ofício | 3×2 | **máquina da Corrente**: prensa de manivela, cabos de cobre-claro, acumulador de cristal ciano (único acento forte da rua) |
| Casa de cura da Ilsa | Praça do Poço | 3×2 | lençóis no varal, macas de lona, frascos; luz acesa a noite toda |
| Estufa de ervas | Rua do Ofício | 3×2 | armação com vidros quebrados remendados com lona |
| Serraria / carpinteiro | Rua do Ofício | 4×3 | tora na roda, pilhas de tábua; NPC treinador de construção ensina D12 aqui |
| Capela | Vila de Cima | 3×3 | sotaque Império, vitral apagado; o único prédio da vila sem remendo |
| Poço | Praça | 1×1 (atual) | runa gravada que "pede Graça" + manivela e corda novas |
| Moinho | Campos | 3×3 | pás grandes (elemento alto), sacas com carimbo do exército |
| Cemitério | junto ao Portão Leste | área 8×6 | marcos de madeira sem nome, capacetes em estacas |

- **Traçado da vila:** a próxima edição do mapa desfaz a grade (§0.2): as casas seguem a rua
  (que pode curvar), com recuos de 0–2 tiles, rotação de fachada coerente com a rua e quintais
  de tamanhos diferentes. Densidade maior perto da praça, ralo perto da paliçada. Isto é
  edição de `entidades.json`/`objetos.png`, não mudança de layout macro.

### 3.4 Construções do mundo (fora da vila)

- **Posto de suprimento abandonado** (Floresta das Bruxas): 2 barracões de lona caída, caixotes
  com carimbo, carroça; bancada pública quebrada (decoração).
- **Torre de vigia de madeira** (Orla, Floresta): 2×2, 3–4 unidades de altura, escada externa;
  serve de elemento alto de marco. Ruína com 50% de chance *(provisório)* na Floresta.
- **Posto de vigia imperial** (Mirante, Colinas): pedra argamassada, militar, número pintado;
  luneta voltada para o Campo de Cinzas.
- **Casamata** (Pinheiral das Cinzas): 3×2, meio enterrada no paredão da trincheira (aproveita o
  relevo de `cenario-e-mapa.md` 3.5), seteira, porta de ferro arrombada; interior visível pelo
  teto desabado (sem troca de cena).
- **Trincheira revestida:** paredão com tábuas, sacos de areia e degraus de tiro.
- **Ruínas de fazenda** (Orla): base de pedra e uma parede, cerca caída.
- Ruínas e casamatas nunca têm janela acesa nem lanterna; luz só por fogueira de jogador.

### 3.5 Luz e vida nas construções

- Janela por casa: o material passa a ler um parâmetro por instância (`acesa`, 0–1). Cada casa
  habitada tem um horário próprio, em **fase** do dia e nos períodos da tabela única de
  `cenario-e-mapa.md` §3.6 (revisão C26): acende numa fase sorteada dentro do **Crepúsculo
  (entardecer)** [0,50–0,55) e apaga numa fase sorteada em [0,63–0,79), da segunda metade da
  **Noite** ao começo da **Madrugada** (sorteio pela semente da casa). 20% *(provisório)* ficam
  escuras (casa vazia de soldado que não voltou). Casa de cura: acesa da entrada do Crepúsculo
  (entardecer) ao fim da Madrugada [0,50–0,95).
- Lanterna: só onde o tipo tem `luz = true` (portas de prédio-marco, postes da rua principal,
  portão); casas comuns têm 30% de chance *(provisório)*.
- Fumaça de chaminé em 50% das casas habitadas, mais forte nos períodos **Manhã** e **Noite**
  (`cenario-e-mapa.md` §3.6).
- Decoração do quintal: conjuntos por tipo (casa de lavrador: lenha, varal, horta; oficina:
  caixotes, tambor, peças; militar: sacos de areia, caixote de munição vazio), todos opcionais
  (o barril fixo some).

### 3.6 Estruturas de acampamento (D12)

**Tipos (ofício construção):**

| Estrutura | Pegada | Nível do ofício | Efeito | Duração base |
| --- | --- | --- | --- | --- |
| Fogueira | 1×1 | 1 | luz (raio 6); quem está a ≤ 4 tiles, sem dano há 5 s, regenera vida e estamina ×2 | 20 min |
| Lona-abrigo | 2×2 | 5 | debaixo dela: fogueira e bancada ignoram a chuva; é "abrigo": quem está debaixo não sofre o efeito de combate da `chuva` (V12; número em `habilidades-e-efeitos.md`, regra em `cenario-e-mapa.md` §3.7) | 40 min |
| Bancada de campanha | 2×1 | 10 | conserto de campo (D16) até 75% da durabilidade máxima; receitas de campo | 30 min |
| Baú de acampamento | 1×1 | 15 | 12 slots, só o dono abre | 60 min |
| *Ramo "estruturas de acampamento" (D20, > 50)* | | | | |
| Braseiro de circuito | 1×1 | 55 | fogueira com cristal: não apaga na chuva, raio 8 | 40 min |
| Lona de grupo | 3×3 | 60 | abrigo para o grupo; fogueira dentro dura ×1,5 | 60 min |

**Montagem:** canalização de 3 s (fogueira), 5 s (lona, bancada, baú), interrompida por
movimento ou dano (mesma regra de D11). Visual em duas etapas: pilha de material → estrutura
pronta, com som. Dá XP de construção (4.3).

**Validação no servidor (D12):** o local é aceito se **todas** valem:
1. Nenhum tile da pegada é da zona 1 (vila) e todos estão a ≥ `DIST_VILA` da zona 1.
2. Todos os tiles da pegada são andáveis, no mesmo nível, sem escada nem rampa, e não são
   trilha `=` nem calçamento `#` (a trilha fica livre).
3. Distância ≥ `DIST_SPAWN` de âncora de spawn ou ninho, ≥ `DIST_COLETA` de ponto de coleta
   ou pesca, ≥ 1 tile de outra estrutura de acampamento e de prop que bloqueia.
4. O jogador está a ≤ 2 tiles da pegada e fora de combate.
5. Limites: 1 de cada tipo por jogador, `MAX_POR_JOGADOR` no total, e no máximo
   `MAX_POR_AREA` estruturas (de todos) num quadrado de 16 × 16 tiles.

**Colisão:** fogueira e baú bloqueiam; lona e bancada não bloqueiam o centro (só os postes).
O servidor marca os tiles bloqueados numa camada dinâmica consultada por `is_walkable`; bichos
recalculam caminho.

**Uso compartilhado:** fogueira, lona e bancada servem a qualquer jogador; baú só ao dono.
Só o dono desmonta (devolve 50% do material).

**Duração e clima:** a duração cai mais rápido sob chuva (4.2). Com 25% restante, a estrutura
mostra desgaste (fogo baixo, lona caída). Ao zerar, some.

**Baú ao expirar ou o dono sair:** o baú não expira com itens enquanto o dono estiver online.
Se o dono ficar offline por `CARENCIA_BAU`, ou o tempo acabar, o conteúdo vai para o
**guarda-volumes do carpinteiro** na vila (retirada em até 7 dias, depois some). Fecha a
pendência de `sistemas-de-personagem.md` (baú ao expirar) sem dropar item de jogador ausente
no chão.

## 4. Formulas

**4.1 Regeneração na fogueira.** `regen_fogueira = regen_base_fora_de_combate · MULT_FOGO`,
`MULT_FOGO` = 2 *(provisório)*. Não acumula com outra fogueira. Ex.: regen base 2 vida/s →
4 vida/s perto do fogo.

**4.2 Desgaste.** A cada segundo: `restante -= 1 · k_clima`, com `k_clima` = 1,5 (garoa) e
2 (chuva) para fogueira e lona; 1 em qualquer outro estado (`limpo`, `nublado`, `neblina`,
`vento`, `cinza`); sempre 1 para bancada e baú. O estado é o do tile da estrutura, pela conta de
`cenario-e-mapa.md` 4.4. Sob lona ou para o
braseiro, `k_clima` = 1. Ex.: fogueira de 20 min sob chuva dura 10 min.

**4.3 XP de construção.** `xp = XP_BASE_tipo · (1 + 0,02 · nível_requerido)`; XP_BASE: fogueira
8, lona 15, bancada 20, baú 25, braseiro 40, lona de grupo 50 *(provisório; curva do ofício em
D10, a definir)*. Montar o mesmo tipo de novo no mesmo lugar antes de 5 min dá 0 XP
(anti-repetição).

**4.4 Custo de material** *(provisório)*: só materiais que já existem em `itens.md` §3.8
(revisão C16); tábua, ferro e afins são produtos de `oficios-e-producao.md` §3.4; a troca destes custos pelos custos com tábua (proposta de lá) está pendente.
Fogueira 6 madeira; lona 3 couro + 4 madeira; bancada 8 madeira + 2 couro; baú 10 madeira +
1 pele de urso; braseiro 6 madeira + 1 cristal; lona de grupo 2 pele de urso + 8 madeira.

## 5. Edge Cases

- **Dois jogadores tentam o mesmo tile ao mesmo tempo:** o servidor processa em ordem; o
  segundo recebe "lugar ocupado" e o material não é gasto (só se desconta ao concluir).
- **Estrutura montada e uma âncora de spawn renasce por perto:** a âncora tem prioridade de
  validação só na montagem; a estrutura já montada fica, e o bicho nasce no ponto livre mais
  próximo da âncora.
- **Jogador preso entre estruturas:** se um jogador ou pet fica sem tile andável vizinho após a
  montagem, a montagem é recusada (teste de vizinhança antes de bloquear).
- **Dono desconecta com fogueira acesa:** a fogueira continua até a duração acabar (serve a
  outros); lona e bancada idem; baú segue a regra de carência.
- **Baú cheio de itens e o carpinteiro também "cheio":** o guarda-volumes não tem limite de
  slots, só de tempo (7 dias).
- **Clima vira chuva com fogueira em 10% restante:** some quando zerar, sem efeito extra.
- **Casa em ruína com pegada pintada como casa inteira:** o compilador aceita; `estado` manda no
  visual, a colisão é a da pegada.
- **Casa com fachada para o paredão:** o compilador avisa se a frente (+1 tile da porta) não é
  andável.
- **Qualidade baixa:** fumaça de chaminé e remendos extra desligam; silhueta e luz ficam.

## 6. Dependencies

- `docs/design/sistemas-de-personagem.md` D10, D11, D12, D16, D20 (ofício, canalização,
  acampamento, conserto, ramos).
- `design/gdd/cenario-e-mapa.md`: clima (4.4), cicatriz (onde ficam ruínas, casamatas e
  trincheiras), relevo (casamata no paredão), dia/noite (janelas pela tabela de períodos §3.6),
  regra de abrigo contra a `chuva` em combate (§3.7).
- `design/gdd/habilidades-e-efeitos.md`: número do efeito de `chuva` que a lona cancela.
- ADR 0003 / `tools/mapa/compilar.gd`: campos novos em `entidades.json` (`tipo`, `estado`,
  `semente`) e validação de pegada.
- `src/world/house3d.gd` (substituído pelo kit), `src/world/props3d.gd`, `world_visuals.gd`.
- Servidor: camada dinâmica de bloqueio consultada por `WorldLayout.is_walkable` e pelo
  caminho dos bichos; persistência dos baús e do guarda-volumes (ADR de persistência).
- Arte: texturas `chapa`, `lona`, `pedra_lavrada`, `sacos_de_areia`, vitral, máquina da
  Corrente (`CONTRATO_CENARIO_3D.md` ganha estas linhas).
- NPC novo: carpinteiro (treinador de construção e guarda-volumes), já previsto em
  `regiao-inicial.md` §4.
- `economia.md`: fogueira (cozinhar grátis) como alternativa à comida comprada.
- `itens.md`: fogueira (comida) e bolsas.
- `oficios-e-producao.md`: estações na vila (§3.3, §3.6); propõe que 4.3 adote `f_dif` e a curva de lá e que 4.4 adote custos com tábua (oficios §3.4).

## 7. Tuning Knobs

| Knob | Padrão | Faixa segura | Afeta |
| --- | --- | --- | --- |
| `DIST_VILA` | 12 tiles | 6–30 | quão perto da vila dá para acampar |
| `DIST_SPAWN` | 6 | 4–12 | abuso de fogueira em cima de ninho |
| `DIST_COLETA` | 3 | 2–6 | bloqueio de pontos de coleta |
| `MAX_POR_JOGADOR` | 4 | 2–6 | presença no mapa |
| `MAX_POR_AREA` (16×16) | 6 | 3–10 | poluição visual, desempenho |
| `MULT_FOGO` | 2 | 1,25–3 | valor da fogueira vs. poção |
| duração base por tipo | tabela 3.6 | ×0,5–×2 | frequência de remontar |
| `k_clima` | 4.2 | 1–3 | peso do clima |
| limite de conserto na bancada | 75% | 50–90% | relevância da forja da vila |
| `CARENCIA_BAU` | 10 min | 5–30 | risco de perder acesso ao baú |
| janelas escuras | 20% | 0–40% | tom da vila |
| lanterna em casa comum | 30% | 0–60% | leitura noturna das ruas |

## 8. Acceptance Criteria

1. Numa captura da Rua do Ofício (`--hora=0.3`), nenhuma casa visível é idêntica a outra em
   pegada + telhado + anexos.
2. Os três sotaques são reconhecidos por um testador em captura sem nomes: ≥ 8 de 10 acertos.
3. Na Noite (`--hora=0.6`), entre 10 casas habitadas visíveis, ao menos 1 está escura; em
   `--hora=0.7`, nem todas as acesas em 0,6 continuam acesas; em `--hora=0.85` (Madrugada)
   só a casa de cura e as lanternas seguem acesas.
4. Montar fogueira dentro da zona 1, numa trilha, numa escada ou a < 6 tiles de ninho é recusado
   pelo servidor (testes unitários em `tests/unit/construcao/`).
5. Com `MAX_POR_AREA` = 6, a 7ª estrutura no mesmo quadrado 16×16 é recusada.
6. Sob chuva, fogueira sem lona dura metade; com lona, a duração base (teste com clima fixo).
7. Baú com itens de dono offline por > `CARENCIA_BAU` transfere tudo ao guarda-volumes; nenhum
   item some ou duplica (teste de integração com a persistência).
8. Movimento ou dano durante a canalização cancela e não gasta material.
9. A forja do Bruno, o moinho e o portão aparecem como elementos altos visíveis de ≥ 20 tiles.
