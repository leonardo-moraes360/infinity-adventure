# Bill of materials de arte

Levantamento de **toda** a arte que o jogo precisa, com o que já existe e o que falta,
cruzando o planejamento (`production/epics/`, 22 épicos e suas stories), os GDDs
(`design/gdd/`, `design/ux/interface-e-componentes.md`, `docs/design/`), o roteiro
(`/mnt/project-files/roteiro/`, fora do repo) e o estado real de `assets/art/`, `data/` e `src/`.

- Data: 2026-12-04 · base: `main` em `48d8f6c` (PR #110).
- Feito com os agents de arte do Claude Code Game Studios (art-director, um por área),
  conferido contra os arquivos em disco. Só leitura: nenhum asset ou GDD foi alterado.
- Regras de estilo e formato: `docs/arte/GUIA_DE_ESTILO.md`, `CONTRATO_DE_SPRITES.md`,
  `CONTRATO_CENARIO_3D.md`. Esta BOM não cria regra nova; onde as fontes divergem, a
  divergência está na §19 para decisão.

## Como ler

**Estado**

| Código | Significa |
|---|---|
| `DEF` | Definitiva no estilo novo: pseudo pixel art detalhada, 128 px por unidade (classes do PR #59, corvo/coruja/raposa do PR #97). |
| `ANT` | Arte antiga: 96 px / 64 px por unidade, ou anterior (tiles 32×32, ícones 16×16, kit de madeira). Funciona no jogo, precisa ser refeita no estilo novo. |
| `PROV` | Provisória: gerada em código (malha, cor lisa, `pixel_textures.gd`), reaproveita outro asset, ou billboard provisório onde o contrato pede outra coisa. |
| `SEM` | Não existe arte nenhuma. |
| `MOTOR` | Não é asset: o efeito é do motor/shader (listado para fechar a conta, fora dos totais de arte). |

**Prioridade** (ordem de `production/epics/index.md`)

| Código | Significa |
|---|---|
| `P0` | Slice 1 "o golpe que pesa" (stories S1-*). |
| `P1` | Core: combate (#3), classes (#4), fauna (#6), estados e skills (#5). |
| `P2` | Feature: itens (#7) → economia (#8) → NPCs (#9) → missões (#10) → ofícios (#11) → pets (#12) → bestiário novo (#13) → arco do Cinzento (#14) → acampamento (#15) → troca (#16). |
| `P3` | Presentation (corre em paralelo à Feature): interface (#19) → animação (#17) → cenário visual (#20) → arquitetura da vila (#21). |
| `P4` | Fora do brief atual (depois do nível 15, outras regiões) ou sem épico. |

**Qtd** = número de arquivos de arte (sheet, ícone, textura) que o item representa;
`m/f` e variações contam separado. Normal map `_n.png` e JSON acompanham cada sprite e
não entram na contagem. **Origem** usa `#N` para o épico do índice e `sN` para a story.

**Especificações-base** (valem para toda linha que não diga outra coisa)

- Personagem humano (jogador e NPC): 128×224, pivô (64, 208), 128 ppu, 8 direções
  desenhadas (`s sl l nl n no o so`), tags `parado_*` (1), `andar_*` (4), `atacar_*` (4).
- Criatura: mesmo tamanho no mundo da arte de 96 px, densidade 128 ppu; `andar_*` com o
  quadro 0 = parado; ações extras por tag; normal map OpenGL no mesmo layout; alfa binário.
- Cenário construído = geometria 3D com textura de material a 64 px por unidade, sem
  emenda, com `_n.png`. Árvore, arbusto, marco e prop pequeno = billboard frontal a 35°.
- Ícone de inventário: hoje 16×16; o UX pede 40 px num slot de 52 (ver §19, escala).

---

## 1. Personagens jogáveis: camadas

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| PJ-01 | Corpo das 6 classes (vagante, guerreiro, arqueiro, mago, curador, invocador) × m/f | 12 | PR #59; #4; #17 | DEF | 72 quadros: parado/andar/atacar × 8 dir. Sem Graça = trincheira; com Graça = sobrecasaca ornamentada | — (feito) |
| PJ-02 | Cabeça: cabelo_curto, cabelo_longo, elmo, chapeu_mago, capuz_verde, capuz_roxo × m/f | 12 | PR #59 | DEF | mesmo layout do corpo; pele/cabelo nas rampas remapeáveis | — (feito) |
| PJ-03 | Arma: porrete, espada_escudo, cajado, arco, cajado_folha, livro, machado, lanca, besta, adagas, orbe × m/f | 22 | PR #59; #4 s002 | DEF | uma camada por tipo; tier por paleta | — (feito) |
| PJ-04 | Campos novos no JSON das 46 sheets: `pescoco_y`, `contato:[0,2]`, `impacto` | — | #17 s001–s003 | SEM | metadado gerado por `pseudo_px.py`, sem pixel novo; não conta arquivo | P0 |
| PJ-05 | Novo conjunto de animação nas 46 sheets: andar retemporizado (150/130/150/130 ms, braço oposto à perna), atacar corpo a corpo em 5 quadros (antecipa, golpe com smear, impacto, acompanha, recupera) e atacar à distância/conjurar em 5 quadros (prepara, solta, segura, acompanha, recupera) | 46 | #17 Camada B e fase C; personagens §3.4; classes §3.1 | SEM | regerar corpo, cabeça e arma; Graça ereta (stretch) e sem Graça baixa (squash) saem do mesmo quadro, com perfil de motor diferente | P3 |
| PJ-06 | Máscara de ondulação `_m.png` (capote, barra, capa, cabelo longo) | 14 | #17; personagens §3.2–3.3 | SEM | canal R = peso; 12 corpos + cabelo_longo m/f | P3 |
| PJ-07 | Reagir a dano ("tranco") do jogador | 46 | personagens P4, V27 | MOTOR | agora só motor (hit-stop, flash `#fff1d6`, recuo); quadro próprio fica para depois | P4 |
| PJ-08 | Morrer ("tomba" + "caído") do jogador | 46 | personagens P4, V27 | MOTOR | agora motor (queda, rebote, dissolução); 2 quadros × 8 depois | P4 |
| PJ-09 | Coletar / pescar (2 quadros em loop) | 46 | #11; personagens §3.4 fase 2 | SEM | ferramenta na mão não especificada (§19) | P2 |
| PJ-10 | Idle com gesto por classe (4–6 quadros, a cada 8–14 s) | 12 | #17 fase 2; V28 | SEM | só corpo; agora micro-gestos do motor | P4 |
| PJ-11 | Pose curvada do Pacto (0,3 s) | 2 | habilidades §3.7 | SEM | quadro ou cisalhamento do motor: indefinido | P1 |
| PJ-12 | Esquiva (Rolamento) | — | habilidades §3.1 | MOTOR | deslocamento 0,18 s + squash; sem quadro pedido, girar sprite proibido | P0 |

## 2. Equipamento visível e customização

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| EQ-01 | Tier de arma (ferro/aço, curto/longo, leve/pesada, carvalho/teixo, cristal/arcano, grimório/antigo, porrete/cravejado) | — | sistemas D15–D16 | MOTOR | troca de paleta da camada; sem sheet nova | P2 |
| EQ-02 | Armadura de corpo por tier (rampas `metal`, `capa_vermelha`) | — | sistemas D1, D16 | MOTOR | shader de paleta; só vira sheet se mudar o formato | P2 |
| EQ-03 | Camada de corpo para peças vestidas: gibão de couro, cota de malha | 24 | #7; itens §3.11 | SEM | hoje o corpo é da classe e a peça não aparece; decidir se vira camada (12 corpos × peça) ou só paleta (§19) | P2 |
| EQ-04 | Capa encerada (capa de clima, peça de corpo V30) | 12 | #7 s005; itens §3.14 | SEM | só tem ícone; capa é a peça que mais pede silhueta; sobreposta aos 12 corpos, com `_m.png` | P2 |
| EQ-05 | Capuz de pele de lobo (cabeça de clima) | 2 | #7 s005; itens §3.14 | SEM | só tem ícone; sem `look`, o jogo mostra o cabelo; camada de cabeça m/f | P2 |
| EQ-06 | Relíquias no corpo: Baioneta do 3º batalhão, Lanterna de patrulha, Couraça de quem voltou | 3 | #7 s003; itens §3.7 | PROV | usam a camada do tipo base (espada_escudo, orbe, nada); a Lanterna não se parece com orbe | P2 |
| EQ-07 | Corpo T1 da Academia; couraça de pele (forja) | 2 | itens §3.8, §3.12; economia §3.3 | SEM | citados sem id no código | P2 |
| EQ-08 | Customização de cor: cabelo (5), pele (5), olhos (6) | — | sistemas D18 | MOTOR | rampas remapeáveis; conferir que todas as sheets isolam as rampas | — |
| EQ-09 | Estilos de cabelo além de curto/longo | — | sistemas D18 | SEM | GDD não pede mais; só 2 hoje | P4 |
| EQ-10 | Ferramentas na mão: machado de lenhador, foice, vara de pesca | 6 | #11; personagens §3.4 | SEM | camada de arma m/f para a animação de coleta; fontes não confirmam (§19) | P2 |
| EQ-11 | Recolor do acumulador para quem tem Graça (`cristal` → `latao`) | — | personagens §3.5 | MOTOR | exige rampa `cristal` separada na sheet do Vagante | P1 |

## 3. NPCs e retratos

Sprites de NPC: personagem humano (128×224, 8 dir) com `parado`, `andar`, e onde indicado
2 quadros de ofício (`OFÍCIO`) e âncoras de rotina (trabalhar, sentar, andar; npcs §3.2).
Retrato: 96×96 na moldura de latão da caixa de papel (V15); expressões não definidas (§19).

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| NPC-01 | Bruno, ferreiro | 1 | #9; npcs §3.1 | ANT | `aldeao_ferreiro` 64×112, só andar; refazer + OFÍCIO martelar (squash 6%) | P2 |
| NPC-02 | Ilsa, curandeira | 1 | #9; npcs §3.1; sistemas D22 | PROV | o código pede `aldeao_curandeira`, que não existe, e cai na camponesa; + OFÍCIO tratar | P2 |
| NPC-03 | Otávio, mercador (loja) | 1 | #8 s003; #9 | ANT | `aldeao_mercador`; + OFÍCIO balcão | P2 |
| NPC-04 | Rosa, barbeira (troca de visual) | 1 | #9; npcs §3.1 | ANT | `aldeao_barbeira`; + OFÍCIO tesoura e espelho | P2 |
| NPC-05 | Marta, camponesa | 1 | #9; #10; missões §3.8 | ANT | `aldeao_camponesa`; + OFÍCIO varrer | P2 |
| NPC-06 | Lia, criança | 1 | #9; #10 | ANT | `aldeao_crianca` (escala 0,68); gesto "se afasta" | P2 |
| NPC-07 | Guarda do portão | 1 | #9; #10; missões §3.4 | ANT | `aldeao_guarda`; rota, sino | P2 |
| NPC-08 | Mestre de Classes | 1 | #4 s004; #14; história §3.7 | ANT | 1 quadro estático 64×112; vira aldeão com sprite completo | P2 |
| NPC-09 | Herbolária / alquimista | 1 | #9; #11 | SEM | estufa de ervas; OFÍCIO | P2 |
| NPC-10 | Pescador | 1 | #9; #11 | SEM | cais; OFÍCIO vara | P2 |
| NPC-11 | Carpinteiro | 1 | #9; #11 | SEM | serraria; OFÍCIO serrar | P2 |
| NPC-12 | Sentinela do Mirante | 1 | #14; história §3.4 | SEM | abre o cap. 3 | P2 |
| NPC-13 | Viúva do moleiro | 1 | #10; missões §3.5 | SEM | | P2 |
| NPC-14 | Coveiro | 1 | #9; npcs §3.3 | SEM | âncora cavar | P2 |
| NPC-15 | Ex-soldado do posto (escolta) | 1 | #10; missões §3.8 | SEM | ciclo de andar limpo | P2 |
| NPC-16 | Lenhadores (2) | 2 | #14; história §3.4 | SEM | OFÍCIO machado; escolta | P2 |
| NPC-17 | Bruxa da Clareira da Lua | 1 | #14; história §3.4–3.5 | SEM | só à noite; fora do Império ("seiva"); OFÍCIO ritual | P2 |
| NPC-18 | Treinadores das classes evoluídas (Vila de Cima) | 5 | região §4 | SEM | quantidade não definida (estimado 1 por classe evoluída) | P4 |
| NPC-19 | Passantes: soldado dispensado, refugiado, mascate | 3 | #9; npcs §3.1 | SEM | só balão; troca de paleta e escala ±4% | P2 |
| NPC-20 | Wenna | 1 | história §3.8 | SEM | depois do 15 | P4 |
| RET-01 | Retratos dos NPCs com caixa (Bruno, Ilsa, Otávio, Rosa, Marta, Lia, Guarda, Mestre, Herbolária, Pescador, Carpinteiro, Sentinela, Viúva, Coveiro, Ex-soldado, Lenhador, Bruxa) | 17 | #9; ux §3.3 (V15) | PARC | 15/17 `DEF` (`assets/art/retratos/*.png`, 96×96 Síntese 5, todos os NPCs ativos); faltam Sentinela/Ex-soldado/Lenhador quando entrarem em `data/npcs/` | P2 |
| RET-02 | Retrato genérico por povo rendido (Espinho, goblins, orcs) | 3 | #13; missões §3.9 | PARC | 2/3 `DEF` (`rendido_espinho.png`, `rendido_goblins.png` em 96×96 Síntese 5); `rendido_orcs.png` cai na silhueta `RET-03` até gerar após reset de cota | P2 |
| RET-03 | Silhueta carimbada de fallback | 1 | npcs §3.3; ux §3.3 | DEF | `assets/art/retratos/_silhueta.png` (96×96) | P2 |

## 4. Fauna

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| FAU-01 | Corvo | 1 | PR #203; #6 | DEF | 72×72 (72 ppu, 8 dir): `parado_*`, `andar_*`, `voar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-02 | Coruja (bufo) | 1 | PR #203; #6 | DEF | 72×72 (72 ppu, 8 dir): `parado_*`, `andar_*`, `voar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-03 | Raposa | 1 | PR #203; #6 s005 | DEF | 104×80 (72 ppu, 8 dir): `parado_*`, `andar_*`, `atacar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-04 | Raposa: `atacar_*` (5q × 8) e `comer_*` (2q × 8) | 1 | #6 s005; `especies.json` `caca:coelho` | DEF | integradas em `animais/raposa.png` (136q · 32t · 72 ppu · pixely 0 defeitos) | — (feito) |
| FAU-05 | Lobo | 1 | PR #203; #6 s001 | DEF | `monstros/lobo` 120×96 (72 ppu, 8 dir): `parado_*`, `andar_*`, `atacar_*`, `tranco_*`, `tomba_*`, `caido_*`, `galope_*`, `comer_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-06 | Lobo: `parado_*` | 1 | PR #203; personagens §3.4 | DEF | 4 quadros × 8 dir em `monstros/lobo.png` (`0 px diff` em `SL`) | — (feito) |
| FAU-07 | Lobo: `tranco`, `tomba`, `caído` (24 quadros) | 1 | #17 s003; V27 | DEF | 24 quadros (`tranco_*`, `tomba_*`, `caido_*` × 8 dir) em `monstros/lobo.png` + ligado em `wolf.gd`/`pet.gd` | — (feito) |
| FAU-08 | Lobo: galope (4 × 8) e comer carcaça (2 × 8) | 1 | personagens §3.4 fase C; bestiário §3.5 | DEF | `galope_*` (32q) e `comer_*` (16q) em `monstros/lobo.png` + galope ligado em `wolf.gd` | — (feito) |
| FAU-09 | Coelho | 1 | PR #203; #6 | DEF | 64×64 (72 ppu, 8 dir): `parado_*`, `andar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-10 | Esquilo | 1 | PR #203; #6 | DEF | 64×64 (72 ppu, 8 dir): `parado_*`, `andar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-11 | Pássaro | 1 | PR #203; #6 | DEF | 64×64 (72 ppu, 8 dir): `parado_*`, `andar_*`, `voar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-12 | Veado | 1 | PR #203; #6 | DEF | 112×132 (72 ppu, 8 dir): `parado_*`, `andar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-13 | Cobra | 1 | PR #203; #6 s001 | DEF | 88×72 (72 ppu, 8 dir): `parado_*`, `andar_*`, `atacar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-14 | Javali | 1 | PR #203; #6 s001 | DEF | 108×88 (72 ppu, 8 dir): `parado_*`, `andar_*`, `atacar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-15 | Urso | 1 | PR #203; #6 s001 | DEF | 136×116 (72 ppu, 8 dir): `parado_*`, `andar_*`, `atacar_*` + `_n.png`; pixely 0 defeitos | — (feito) |
| FAU-16 | Galinha (Campos, neutra) | 1 | PR #203; #6 s006; bestiário §3.5, §6 | DEF | 64×64 (72 ppu, 8 dir): `parado_*`, `andar_*` + `_n.png` + cadastrada em `especies.json` e `drops.json` | — (feito) |
| FAU-17 | Pose "dormir"/abrigado (urso, veado, javali, coelho, esquilo) | 5 | #6 s004; bestiário §3.2 | DEF | `dormir_*` (2q × 8 dir) integrado em `urso`, `veado`, `javali`, `coelho`, `esquilo` + ligado em `pet.gd` | — (feito) |
| FAU-18 | Fauna das regiões 15–40: cães de trincheira, sapo-boi, enguia-de-lodo, garça, cabra-das-pedras, águia, lodo vivo, pedra-eco | 8 | bestiário §3.9 | SEM | fora do brief | P4 |

## 5. Inimigos, autômatos, chefes e variantes

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| INI-01 | Lobo alfa (+30 % de vida) | 1 | PR #203; bestiário §3.1 | DEF | `monstros/lobo_alfa` 124×104 (72 ppu, 8 dir, 120q + `_n.png`); ligado em `wolf.gd` | — (feito) |
| INI-02 | Lobo jovem (nv 2–3) | 1 | PR #203; #6 s006; V21 | DEF | `monstros/lobo_jovem` 92×80 (72 ppu, 8 dir, 120q + `_n.png`); ligado em `wolf.gd` | — (feito) |
| INI-03 | Quebrado pelo Estilhaço (Grau 1 · antigo Marcado) | 3 | PR #203; #13; bestiário §3.4 (V4) | DEF | `monstros/{lobo,javali,corvo}_quebrado` (72 ppu, 8 dir + `_n.png`, seco/mumificado sem sangue); ligado em `wolf.gd` e `animal.gd` | — (feito) |
| INI-04 | Estilhaçados (Grau 2): lobo, javali, corvo | 3 | PR #203; #13; bestiário §3.4, §3.7 | DEF | `monstros/{lobo,javali,corvo}_estilhacado` (72 ppu, 8 dir + `_n.png`, ossos secos + cristais cianos); ligado em `wolf.gd` e `animal.gd` | — (feito) |
| INI-05 | Cindidos (Grau 3): lobo, javali, corvo | 3 | PR #203; #13; bestiário §3.4, §3.7 | DEF | `monstros/{lobo,javali,corvo}_cindido` (72 ppu, 8 dir + `_n.png`, esqueleto fendido + núcleo ciano); ligado em `wolf.gd` e `animal.gd` | — (feito) |
| INI-06 | Rastejante de arame | 1 | #13; bestiário §3.6 | SEM | sair da cerca, andar, corte, runas acendendo | P2 |
| INI-07 | Sentinela de trincheira | 1 | #13; bestiário §3.6, §8.11 | SEM | dormente, acordar, girar, runas 0,8 s, arpão (preparo 1,0 s) | P2 |
| INI-08 | Andador de cerco (elite de grupo) | 1 | #13 | SEM | grande; investida; núcleo de cristal exposto 3 s | P2 |
| INI-09 | Mula de carga (autômato de transporte) | 1 | #13; bestiário §3.6 | SEM | andar, fugir, largar carga | P2 |
| INI-10 | Eco de trincheira | 1 | #13; bestiário §3.7 | SEM | padrão repetido; dispersar e voltar | P2 |
| INI-11 | Enxame de estilhaços | 1 | #13; bestiário §3.7 | SEM | flutuar em grupo | P2 |
| INI-12 | O Cinzento (chefe, nv 15) | 1 | PR #203; #14; bestiário §3.5 | DEF | `monstros/cinzento` 168×128 (72 ppu, 8 dir, 120q + `_n.png`); ligado em `wolf.gd` | — (feito) |
| INI-13 | Lobo chamuscado (contorno de cinza) | 1 | PR #203; #14; missões §3.6 | DEF | `monstros/lobo_chamuscado` 120×96 (72 ppu, 8 dir, 120q + `_n.png`); ligado em `wolf.gd` | — (feito) |
| INI-14 | Goblins (pântano) | 1 | #13; bestiário §3.8 (V5) | SEM | parado, andar, atacar, **render-se** (ajoelha, larga a arma), fugir | P2 |
| INI-15 | Orcs (montanha) | 1 | #13 (V5) | SEM | idem | P2 |
| INI-16 | Bruxas hostis (Filhas do Espinho) | 1 | #13 (V5) | SEM | idem; só depois do 15 | P4 |
| INI-17 | Humanos hostis: soldado desertor, saqueador, contrabandista | 3 | bestiário §3.8–3.9 | SEM | não se rendem | P4 |

## 6. Pets

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| PET-01 | Lobo pet (caçador) | — | #12; pets §3.2–3.4 | ANT | quadros do lobo (FAU-05..07) + motor: saudação, luto, medo, farejar, sacudir chuva | P2 |
| PET-02 | Javali pet (tanque) | — | #12 | ANT | quadros do javali + pose de investida (0,6 s) | P2 |
| PET-03 | Veado pet (batedor) | — | #12 | ANT | quadros do veado + bufar | P2 |
| PET-04 | Pet "caído" e "deitar" para javali e veado | 2 | #12; pets §3.2; V28 | DEF | `caido_*` (1q × 8) e `dormir_*` (2q × 8) em `javali.png` e `veado.png` + ligado em `pet.gd` | — (feito) |
| PET-05 | Item na boca do pet | — | pets §3.4 | MOTOR | ícone do item sobre o pet | P2 |

## 7. Flora e árvores

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| FLO-01 | Carvalho | 3 | #20; cenário §3.4 | DEF | 3/3 Síntese 5 72 ppu em jogo (`props/arvore_carvalho{,_2,_3}.png`) | P3 |
| FLO-02 | Pinheiro | 3 | #20 | DEF | 3/3 Síntese 5 72 ppu em jogo (`props/arvore_pinheiro{,_2,_3}.png`) | P3 |
| FLO-03 | Frutífera (maçã) | 3 | #20; #11 | DEF | 3/3 Síntese 5 72 ppu + estado colhido em jogo (`props/arvore_frutifera{,_2,_3,_esgotado}.png`) | P3 |
| FLO-04 | Árvore seca | 3 | #2 s003; #20; `biomas.json` | DEF | 3/3 Síntese 5 72 ppu em jogo (`props/arvore_seca{,_2,_3}.png`, ligado em `Biomes`/`WorldVisuals`) | P3 |
| FLO-05 | Árvore queimada | 3 | #2 s003; #20 | DEF | 3/3 Síntese 5 72 ppu em jogo (`props/arvore_queimada{,_2,_3}.png`, zona 4) | P3 |
| FLO-06 | Salgueiro | 3 | #20; `biomas.json` zona 5 | DEF | 3/3 Síntese 5 72 ppu em jogo (`props/arvore_salgueiro{,_2,_3}.png`, zona 5) | P3 |
| FLO-07 | Pinheiro gigante (marco) | 1 | #2 s004; cenário §3.3 | DEF | Síntese 5 72 ppu em jogo (`props/marca_pinheiro_gigante.png`, 224×340); visível a ≥ 20 tiles | P3 |
| FLO-08 | Arbusto | 3 | #20; #11 | DEF | 3/3 Síntese 5 72 ppu + estado esgotado em jogo (`props/arbusto{,_2,_3,_esgotado}.png`) | P3 |
| FLO-09 | Arbusto frutífero | 2 | #11 | DEF | 2/2 Síntese 5 72 ppu em jogo (`props/arbusto_frutifero{,_esgotado}.png`) | P2 |
| FLO-10 | Moita fechada | 1 | #20; cenário §3.4 | DEF | Síntese 5 72 ppu em jogo (`props/moita_fechada.png`, orla da mata em `WorldVisuals`) | P3 |
| FLO-11 | Capim (tufo) | 2 | #20 | DEF | 2/2 Síntese 5 72 ppu em jogo (`cenario/capim.png` e `cenario/capim_seco.png` nas zonas 4 e 6) | P3 |
| FLO-12 | Flores (tufo) | 1 | #20 | DEF | Síntese 5 72 ppu em jogo (`cenario/flores.png`) | P3 |
| FLO-13 | Raízes e pedras na beira do paredão (fora da vila) | 2 | #20; cenário §3.4 | DEF | 2/2 Síntese 5 72 ppu em jogo (`props/beira_raizes.png` e `props/beira_pedras.png`, substituem cerca no mato) | P3 |

## 8. Chão, texturas de material e decalques

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| CHA-01 | Grama (3 variações) | 3 | #2 s003; #20 | ANT | 32×32 hoje; refazer a 64 ppu, neutra e clara para receber a `tinta` por bioma | P3 |
| CHA-02 | Chão de floresta (3) | 3 | #20 | ANT | idem | P3 |
| CHA-03 | Trilha / terra batida (3) | 3 | #20 | ANT | também visual da rampa de terra | P3 |
| CHA-04 | Pedra / calçamento (3) | 3 | #20 | ANT | vila e ruínas imperiais | P3 |
| CHA-05 | Água (2) + margem com junco | 3 | #20 | ANT | brilho molhado do shader; margem não existe | P3 |
| CHA-06 | Decalque de chão escurecido/queimado | 1 | #2 s003 (cicatriz ≥ 0,55) | SEM | alfa por cima do chão | P3 |
| CHA-07 | Cratera rasa | 1 | #2 s004 | PROV | `marca_cratera` em billboard; pede decalque/relevo | P3 |
| CHA-08 | Pegadas grandes / marcas de rastro | 2 | #10; missões §3.3 | SEM | decalque com estado revelado | P2 |
| TEX-01 | Reboco, madeira, telha, pedra, paredão, beirada | 6 | #21; contrato 3D | ANT | 64 ppu com `_n`, em uso; refazer no acabamento novo | P3 |
| TEX-02 | Paredão de terra (trincheira) | 1 | #2 s004; cenário §3.5 | SEM | | P3 |
| TEX-03 | Revestimento de tábuas de trincheira | 1 | #21; cicatriz ≥ 0,75 | SEM | | P3 |
| TEX-04 | Pedra seca, pedra argamassada, pedra lavrada (3 sotaques) | 3 | #21; construções §3.1–3.2 | SEM | povo, militar, Império | P3 |
| TEX-05 | Tábua vertical, palha, chapa de ferro rebitada, lona, sacos de areia | 5 | #21; construções §3.1, §6 | SEM | | P3 |
| TEX-06 | Vitral (ciano apagado), runa gravada, tinta vermelha lascada, número pintado/placa militar | 4 | #21; construções §3.2 | SEM | acentos | P3 |
| TEX-07 | Janela emissiva com `acesa` 0–1 | 1 | #21; construções §3.5 | PROV | material único em `house3d.gd`; acendem todas juntas | P3 |

## 9. Construções (geometria 3D)

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| CON-01 | Kit casa do povo (base, corpo, telhado) | 1 | #21; construções §3.1–3.2 | PROV | `house3d.gd`, um modelo só; pegadas 2×2 a 4×3; estados inteira/remendada/ruína | P3 |
| CON-02 | Anexos: alpendre, puxado, chaminé sorteada, cisterna, escada externa, varal, horta, sacos de areia | 8 | #21 | PROV | só a chaminé fixa existe | P3 |
| CON-03 | Estado ruína (sem telhado, paredes cortadas, entulho) | 1 | #21 | SEM | | P3 |
| CON-04 | Portão Leste + paliçada + guarita + sino | 4 | #21; #10 | SEM | runa morta, manivela e contrapeso; elemento alto | P3 |
| CON-05 | Forja do Bruno | 1 | #21; #11 | SEM | 3×3; chaminé alta com fumaça, bigorna | P2 |
| CON-06 | Oficina de circuitos | 1 | #21; #11 | SEM | máquina da Corrente, acumulador ciano | P2 |
| CON-07 | Casa de cura da Ilsa | 1 | #21; #9 | SEM | varal de lençóis, macas | P3 |
| CON-08 | Estufa de ervas | 1 | #21; #11 | SEM | vidros remendados com lona | P2 |
| CON-09 | Serraria / carpinteiro | 1 | #21; #11; #1 s005 | SEM | guarda-volumes | P2 |
| CON-10 | Capela (sotaque Império, vitral) | 1 | #21 | SEM | | P3 |
| CON-11 | Torre baixa e salão do Mestre | 1 | região §4 | SEM | sotaque Império; GDD não detalha | P3 |
| CON-12 | Poço da praça | 1 | #21 | PROV | `props/poco` em billboard; contrato pede geometria; runa que "pede Graça" | P3 |
| CON-13 | Moinho (pás animadas) | 1 | #21 | SEM | | P3 |
| CON-14 | Cemitério (área 8×6) | 1 | #21; #9 | SEM | marcos sem nome, capacetes em estacas | P3 |
| CON-15 | Galinheiro, curral, bancas do mercado e loja do Otávio | 4 | #10; #8; região §4 | SEM | | P2 |
| CON-16 | Ponte de Pedra, Cais do Pescador (com barcos) | 2 | região §4 | SEM | | P3 |
| CON-17 | Posto de suprimento abandonado | 1 | #21; #14 | SEM | 2 barracões de lona caída, bancada pública quebrada | P3 |
| CON-18 | Torre de vigia de madeira | 1 | #2 s004; #21 | PROV | `marca_torre_vigia` billboard; contrato pede geometria | P3 |
| CON-19 | Posto de vigia imperial (Mirante) | 1 | #21; #14 | SEM | luneta, número pintado | P3 |
| CON-20 | Casamata | 1 | #21 | SEM | meio enterrada, interior visível | P3 |
| CON-21 | Trincheira revestida (zigue-zague, degraus de tiro) | 1 | #2 s004; #21 | SEM | | P3 |
| CON-22 | Ruínas de fazenda | 1 | #21 | SEM | | P3 |
| CON-23 | Escada de pedra | 1 | #2 | PROV | 5 caixas com `pedra` | P3 |
| CON-24 | Rampa de terra; ponte de tábuas sobre trincheira | 2 | #2 s004 | SEM | | P3 |
| CON-25 | Boca de mina com escoras; pedreira abandonada | 2 | região §4 | SEM | | P4 |

## 10. Props (vila, guerra, missão e marcos)

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| PRO-01 | Barril, caixote (+ carimbado), lenha, toco, pedra solta | 6 | #21; cenário §3.1 | PROV | geometria em `props3d.gd` com cor lisa | P3 |
| PRO-02 | Varal (roupa/lençóis) | 1 | #21 | PROV | roupa em cor lisa | P3 |
| PRO-03 | Cerca de madeira | 1 | #20 | PROV | geometria; só zona 1 ou onde `marcas.png` pedir | P3 |
| PRO-04 | Horta cercada, tambor e peças de oficina, capacete-vaso, bigorna | 4 | #21 | SEM | | P3 |
| PRO-05 | Poste de lanterna e lanterna de porta | 2 | #20; #21 | PROV | só `OmniLight`, sem malha | P3 |
| PRO-06 | Galho, osso, lata, trapo espalhados | 4 | #20; cicatriz ≥ 0,15 | SEM | | P3 |
| PRO-07 | Estaca | 1 | #2 s004 | ANT | `marca_estaca` | P3 |
| PRO-08 | Cerca de espinho caída | 1 | #2 s004 | ANT | `marca_cerca_espinho` | P3 |
| PRO-09 | Carroça quebrada (+ variante com garras) | 2 | #2 s004; #10 | ANT | `marca_carroca`; variante não existe | P2 |
| PRO-10 | Estandarte rasgado do Império | 1 | #2 s004 | ANT | `marca_estandarte` | P3 |
| PRO-11 | Arame, caixote de munição vazio | 2 | #20; #21 | SEM | | P3 |
| PRO-12 | Máquina da Corrente (prensa, cabos, acumulador) | 1 | #21; #11 | SEM | único acento forte da rua | P2 |
| PRO-13 | Amuleto de galho (marco nas árvores e pista de missão) | 1 | #2 s004; #10; #14 | SEM | em `marcas.png` mas sem sprite em `MARK_SPRITES` | P2 |
| PRO-14 | Marco de cemitério (madeira sem nome) | 1 | #2 s004 | SEM | idem | P3 |
| PRO-15 | Quadro de avisos (×2 instâncias) | 1 | #10; missões §3.5 | SEM | interativo | P2 |
| PRO-16 | Manivela do portão (com estado), sino de alerta | 2 | #10; missões §3.8 | SEM | | P2 |
| PRO-17 | Pedra do Uivo (afloramento), 3 pedras de vigília, Círculo do Rito | 3 | #14; cenário §3.8 | PROV | só relevo; props com estado ativa/concluída | P2 |
| PRO-18 | Clareira da Lua: círculo das bruxas, fogueira do coração | 2 | #14 | SEM | | P2 |
| PRO-19 | Carroça dos lenhadores (evento "defender") | 1 | #10; #14 | SEM | | P2 |
| PRO-20 | Colmeia | 1 | #10; #11 | SEM | também ponto de coleta (fora do slice) | P2 |
| PRO-21 | Toca do Urso, Toco Grande, ninho de lobo | 3 | região §4 | SEM | âncoras sem visual | P3 |
| PRO-22 | Despacho imperial (papel com selo, leitura) | 1 | #14; história §3.2 | SEM | | P2 |
| PRO-23 | Cristal partido, chão escurecido do Pinheiral | 2 | #14; história §3.4 | SEM | mostrar efeito, nunca autoria | P2 |
| PRO-24 | Caixa de suprimento (intacta / quebrada) | 2 | #13; bestiário §3.6 | SEM | | P2 |
| PRO-25 | Cartazes da Igreja / boatos do herói | 2 | história §3.1, §3.8 | SEM | nível 30+ | P4 |

## 11. Coleta, produção e acampamento

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| COL-01 | Estado cortado/esgotado de árvore e arbusto (3 cargas, recarga 90 s) | 5 | #11; ofícios §3.2 | DEF | Síntese 5 72 ppu em jogo (`props/toco_cortado.png`, `props/arvore_frutifera_esgotado.png`, `props/arbusto_esgotado.png`, `props/arbusto_frutifero_esgotado.png`, troca dinâmica em `World`/`ChunkStreamer`/`WorldVisuals`) | P2 |
| COL-02 | Raiz-de-bruxa, flor-da-lua (brilho noturno), musgo-de-veio (ciano), trigo | 4 | #11; bestiário §3.10; `nos.json` | DEF | Síntese 5 72 ppu em jogo (`props/no_raiz_de_bruxa.png`, `props/no_flor_da_lua.png`, `props/no_musgo_de_veio.png`, `props/no_trigo.png`, ligados em `World._spawn_flora_marks`) | P2 |
| COL-03 | Cardo-cinza, junco | 2 | bestiário §3.10 | DEF | Síntese 5 72 ppu prontos e ligados em `World.FLORA_NODE_SPRITES` (`props/no_cardo_cinza.png`, `props/no_junco.png`); fora do slice | P4 |
| COL-04 | Nós de pedra e minério (ferro, cobre) | 3 | região §4 | SEM | pedreira e mina | P4 |
| COL-05 | Pesca: boia e fisgada | 2 | #11; ofícios §3.2.4 (V36) | SEM | boia afunda; feedback de peixe graúdo | P2 |
| COL-06 | Pontos de interação das estações (forja, oficina, estufa, serraria) | — | #11 | SEM | cobertos por CON-05/06/08/09 | P2 |
| ACA-01 | Fogueira (pilha → pronta → fogo baixo; reage à chuva) | 3 | #15; construções §3.6 | SEM | luz raio 6 | P2 |
| ACA-02 | Lona-abrigo 2×2 (+ caída) | 2 | #15 | SEM | | P2 |
| ACA-03 | Bancada de campanha 2×1 | 1 | #15 | SEM | | P2 |
| ACA-04 | Baú de acampamento 1×1 | 1 | #15; #1 s005 | SEM | | P2 |
| ACA-05 | Braseiro de circuito (cristal ciano, não apaga) | 1 | #15 (ramo > 50) | SEM | | P2 |
| ACA-06 | Lona de grupo 3×3 | 1 | #15 (ramo > 50) | SEM | | P2 |
| ACA-07 | Pilha de material (montagem) | 1 | #15 | SEM | genérica ou uma por tipo | P2 |

## 12. Céu, fundos e ambiente

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| AMB-01 | Fundos de serra e mata (parallax) | 2 | #20 | ANT | iguais em todo o mapa | P3 |
| AMB-02 | Fundos por zona | 4 | #20; cenário §3.1 | SEM | estimado: 1 par por faixa além da atual | P3 |
| AMB-03 | Céu em gradiente por zona e fase | — | #20 | MOTOR | código | P3 |
| AMB-04 | Fumaça no horizonte leste; clarões ciano à noite; estacas do Campo de Cinzas | 3 | #20; cenário §3.6 | SEM | | P3 |
| AMB-05 | Partículas por zona: poeira, pólen, folhas, poeira de pedra | 4 | #20 | PROV | partícula genérica em `atmosphere.gd` | P3 |
| AMB-06 | Vaga-lume (zonas 2, 3, 5 à noite) | 1 | #20 | PROV | aparece em todo lugar | P3 |
| AMB-07 | Cinza caindo | 1 | #2 s002; #20 | SEM | zona 4 e clima `cinza` | P1 |
| AMB-08 | Garoa e chuva (+ brilho molhado) | 2 | #2 s002; #5 s004 | SEM | 30 % em qualidade baixa | P1 |
| AMB-09 | Neblina densa | 1 | #2 s002; #5 s004 | PROV | só névoa de profundidade fixa | P1 |
| AMB-10 | Vento (capim, folhas) | 1 | #2 s002 | PROV | só vento base do capim | P1 |
| AMB-11 | Fumaça de chaminé (a da forja alta) | 1 | #21 | SEM | | P3 |
| AMB-12 | Fogo, brasa e luz das estruturas (normal, baixo, apagando) | 3 | #15 | SEM | | P2 |
| AMB-13 | Sombra de contato | 1 | contrato de sprites | ANT | `fx/sombra.png`; ok para o estilo novo | — |

## 13. VFX de combate, projéteis e telegrafia

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| VFX-01 | Arco de golpe (smear) por família de arma | 6 | #17 s002; personagens §3.4 | PROV | 3 quadros (40/40/60 ms) × 8 dir; ~6 famílias não listadas; paliativo = arco do `skill_fx` | P0 |
| VFX-02 | Garra do lobo e do urso | 2 | #17 s002 | SEM | mesma regra do arco | P0 |
| VFX-03 | Flash, vibração, recuo, hit-stop, squash no alvo | — | #3 s002; #17 s003 | MOTOR | shader e motor | P0 |
| VFX-04 | Marcador de área (anel que enche) + clarão | — | #3 s005, s008 | PROV | disco `CylinderMesh` por cor em `SkillFx.COLORS`; arte opcional | P1 |
| VFX-05 | Brilho na mão/cajado da Graça (0,18 s) | 1 | #4; habilidades §3.4 | SEM | | P1 |
| VFX-06 | Faíscas no braço dos circuitos (0,1 s); faísca do acumulador com Carga; pulso ciano do Queimado | 3 | #4; personagens §3.5 | SEM | | P1 |
| VFX-07 | Projéteis: flecha, virote, básico de cajado, orbe, livro | 5 | #3; #4 s002 | PROV | hoje `SphereMesh` colorido por classe | P1 |
| VFX-08 | Projéteis de skill: Centelha, Tiro perfurante, Raio gélido, Bola de fogo (+ explosão) | 5 | #5 s002 | PROV | idem | P1 |
| VFX-09 | Flechas caindo (Chuva de flechas) | 1 | #5 | SEM | | P1 |
| VFX-10 | Rastro do Teleporte; estouro do Escudo arcano; aura da Fúria do Urso; dreno do Drenar vida | 4 | #5 | SEM | | P1 |
| VFX-11 | Contornos de buff (Defesa, Ataque, Escudo, Regenera) | — | #5 s005 | MOTOR | shader | P1 |
| VFX-12 | Armadilha armada e disparada | 2 | #5; habilidades §3.7 | PROV | hoje `TorusMesh` | P1 |
| VFX-13 | Espírito lobo (invocação) + surgir/sumir | 1 | #5; habilidades §3.7 | PROV | reaproveita o lobo; translúcido | P1 |
| VFX-14 | Leitura de estado no alvo: Atordoado (amarelo), Preso (correntes no chão), Em brasa (fumaça), sinal de Presa sobre a cabeça | 4 | #5 s001, s005 | SEM | estrelas no Atordoado em conflito (§19) | P1 |
| VFX-15 | Arco "brilha" do Pé firme (Arqueiro) | 1 | #4 s003 | SEM | | P1 |
| VFX-16 | Estouro de Estilhaçado (aviso 0,8 s) e runas acendendo de autômato | 2 | #13 | SEM | | P2 |

## 14. Ícones de item

**100 ícones definitivos em 40×40 px** (`assets/art/itens/*.png` + `.json`), gerados por
`tools/art/itens_lib.py` (`tools/art/itens_catalogo.json`) e publicados como componentes
reutilizáveis na biblioteca Paprika `Magicless · Biblioteca de Itens` (`jysbht3scc`, v2,
101 componentes com `Slot de Item · 52px`). Todos os 100 passaram na auditoria `pixely`
(`checar=OK`, 0 defeitos confirmados).

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| ICI-01 | Armas T1/T2 (porrete, cravejado, espada ferro/aço, machado ferro/aço, lança ferro/aço, besta leve/pesada, adagas ferro/aço, arco curto/longo, cajado carvalho/teixo, cajado folha/antigo, orbe cristal/arcano, grimório/antigo) | 22 | #7 | DEF | 40×40 px (1:1 no slot 52 px) | P2 |
| ICI-02 | Cabeça e corpo (elmo_ferro, chapeu_mago, capuz_cacador, capuz_sombrio, capuz_pele_lobo, gibao_couro, capa_encerada, cota_malha) | 8 | #7 s005 | DEF | 40×40 px | P2 |
| ICI-03 | Consumíveis (poções vida/mana/estamina, unguento de resina, carne assada, peixe na brasa, atadura de couro) | 7 | #7 s007; #8 s003 | DEF | 40×40 px | P2 |
| ICI-04 | Materiais (cristal da Corrente, carne, couro, peles lobo/urso/raposa, presa de javali, pena, lambari, truta, fruta silvestre, maçã, bolota, erva, madeira) | 15 | #6 s006; #11 | DEF | 40×40 px | P2 |
| ICI-05 | Ferramentas (foice, vara de pesca, machado de lenhador) | 3 | #8 s003; #11 | DEF | 40×40 px | P2 |
| ICI-06 | Circuitos (lâmina, descarga, vaso) | 3 | #7 s004 | DEF | 40×40 px | P2 |
| ICI-07 | Ouro; livro da Fúria do Urso | 2 | #8; #5 | DEF | 40×40 px | P2 |
| ICI-08 | Relíquias próprias (baioneta, lanterna, couraça) | 3 | #7 s003, s006 | DEF | 40×40 px; `Items.icon(def, data)` | P2 |
| ICI-09 | Materiais novos: raiz-de-bruxa, flor-da-lua, resina de pinheiro, musgo-de-veio, sucata de trincheira, cristal rachado | 6 | #6 s006; #11; itens §3.8 | DEF | 40×40 px (arte pronta; aguarda id no código) | P2 |
| ICI-10 | Drops de autômato e eco: arame, engrenagem, núcleo de andador, pó de eco | 4 | #13 | DEF | 40×40 px | P2 |
| ICI-11 | Objetos pessoais de rendidos: amuleto, presa, insígnia | 3 | #13 (V5) | DEF | 40×40 px | P2 |
| ICI-12 | Itens de missão: pelo chamuscado, amuleto de galho, amuleto de seiva, Coração de Cinza (+ drop no chão), isolante velho, carta do filho, trigo, desenho da Lia, amuleto da bruxa | 9 | #10; #14 | DEF | 40×40 px | P2 |
| ICI-13 | Ícone genérico de item de missão | 1 | itens §6; economia §3.8 | DEF | 40×40 px (`item_missao_generico.png`) | P2 |
| ICI-14 | Corpo T1 da Academia, couraça de pele, penacho de rastreio | 3 | itens §3.8, §3.12 | DEF | 40×40 px (arte pronta; aguarda id no código) | P2 |
| ICI-15 | Drops cortados do slice: pele de coelho, pena negra, olho de coruja, galhada, glândula, veia de Corrente; mel, cardo-cinza, junco, cogumelo-de-trincheira | 10 | bestiário §3.5, §3.10 | DEF | 40×40 px | P4 |
| ICI-16 | Item no chão (ícone em billboard, trouxinha de reserva) | 1 | #7; ux nameplates | DEF | 40×40 px (`item_chao.png`, fallback em `ground_item.gd`) | P2 |

## 15. Ícones de skill

32×32 em `assets/art/skills/`, arte antiga (gerador `skills.py`). Catálogo revisado: habilidades §3.7.

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| ICS-01 | Básicas: Golpe firme, Rolamento, Fôlego | 3 | #5 s002 | ANT | | P1 |
| ICS-02 | Guerreiro: Investida, Giro, Grito de guerra, Golpe esmagador | 4 | #5 | ANT | | P1 |
| ICS-03 | Arqueiro: Tiro perfurante, Chuva de flechas, Armadilha, Recuo | 4 | #5 | ANT | | P1 |
| ICS-04 | Mago: Bola de fogo, Raio gélido, Teleporte, Escudo arcano | 4 | #5 | ANT | | P1 |
| ICS-05 | Curador: Cura, Luz sagrada, Bênção, Purificar | 4 | #5 | ANT | | P1 |
| ICS-06 | Invocador: Espírito lobo, Correntes sombrias, Drenar vida, Pacto | 4 | #5 | ANT | | P1 |
| ICS-07 | Especial: Fúria do Urso | 1 | #5 | ANT | | P1 |
| ICS-08 | Graça: Centelha, Alento | 2 | #5 s002 | SEM | | P1 |
| ICS-09 | Circuitos como skill: Lâmina carregada, Descarga, Vaso | 3 | #5 s002 | SEM | só existe o ícone de item | P1 |
| ICS-10 | Variantes da escolha no rank 3 | 10 | #5 s003 | SEM | não exigidos explicitamente; estimado 1 por variante | P1 |

## 16. Ícones de estado, clima e HUD

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| ICE-01 | Estados: Atordoado, Preso, Lento, Desequilibrado, Em brasa, Presa | 6 | #5 s001, s005 | SEM | 7×7 no HUD hoje desenhado em código (`status_view.gd`) | P1 |
| ICE-02 | Buffs: Defesa, Ataque, Escudo, Regenera | 4 | #5 s005 | SEM | idem | P1 |
| ICE-03 | Clima: limpo, nublado, neblina, garoa, chuva, vento, cinza | 7 | #5 s005; ux §3.3 (V12) | SEM | também no canto das barras; hoje só `Label` | P1 |
| ICE-04 | Assinaturas de classe: Ímpeto (0–3), Pé firme, Afinidade/Trinca, Graça guardada (0–5), Presa | 5 | #4 s003 | SEM | marcador ao lado da barra de recurso | P1 |
| ICE-05 | Mostradores Carga (tubo de cristal) e Exposição (agulha, 3 faixas) | 2 | #4; ux §3.3 | SEM | só sem Graça | P1 |
| ICE-06 | Medalhão de nível; faixa de subir de nível | 2 | #19; ux §3.3 | SEM | | P3 |
| ICE-07 | Barras vida/mana/estamina/XP + moldura + ícones | 9 | #19 | ANT | conferir paleta (vida `#c8402e`); falta ícone de aviso | P3 |
| ICE-08 | Marcadores de missão "!" e "?" (sobre o NPC e no minimapa) | 2 | #10; ux §3.3 | SEM | cor `corrente` | P2 |
| ICE-09 | Ícones de serviço nas nameplates (Consertar, Tratar, Comprar, Cortar cabelo, Evoluir, Treinar) | 6 | #9; ux §3.3 | SEM | | P2 |
| ICE-10 | Minimapa: moldura, máscara, seta, céu, sol, lua, ícones | 7 | #19 | ANT | atlas de 5 ícones 5×5; faltam missão rastreada e NPC de serviço | P3 |
| ICE-11 | Ícones de sistema: ⊘, rachadura (quebrado), ponto "novo", rebites de raridade, lixeira, bigorna, aviso | 7 | #7 s004, s006; ux §3.2 | SEM | | P2 |

## 17. UI e tema (couro, latão e papel de ofício)

| ID | Item | Qtd | Origem | Estado | Especificação | Prio |
|---|---|---|---|---|---|---|
| UI-01 | Fonte pixel de corpo (acentos do pt-BR) | 1 | #19; ux §3.1 (V14) | DEF | `PixelOperator.ttf` + `PixelOperator-Bold.ttf` (CC0 1.0, 16 px, 1-bit sem AA/subpixel) | P0 |
| UI-02 | Fonte de título (≥ 18 px) | 1 | #19 (V14) | DEF | `PixelOperatorHB.ttf` (CC0 1.0, 24/32 px, 1-bit sem AA/subpixel) | P3 |
| UI-03 | Painel 9-slice de couro com costura e cantoneiras de latão | 1 | #19; ux §3.2 (V13) | DEF | `assets/art/ui/kit_painel.png` (`64×64`, `NEAREST` + `TILE`) | P3 |
| UI-04 | Plaquinha de título de latão rebitada | 1 | #19 | DEF | `assets/art/ui/kit_titulo.png` (`40×14`, `NEAREST` + `TILE`) | P3 |
| UI-05 | Botão e botão principal (5 estados) | 2 | #19 | DEF | `kit_botao.png`, `kit_botao_pri.png`, `kit_botao_perigo.png` (`32×12`) | P3 |
| UI-06 | Slot e slot de equipamento (bolso de couro, aro de latão) | 2 | #19; #7 s006 | DEF | `kit_slot.png`, `kit_slot_equip.png` (`18×18`); slot 52, ícone 40 | P3 |
| UI-07 | Aros de raridade + selo de cera da Relíquia | 4 | #7 s001, s006 (V17) | DEF | 4 aros de raridade + selo de cera em `UiKit` / `InventoryWindow` | P2 |
| UI-08 | Aba (marcador de pano, ativa/inativa) | 2 | #19 | DEF | abas estilizadas em `UiKit` / janelas | P3 |
| UI-09 | Tooltip em papel de ofício (9-slice) com ▲/▼ | 1 | #7 s006 | DEF | `kit_papel.png` (`48×48`, `NEAREST` + `TILE`) + `TooltipPanel` global | P2 |
| UI-10 | Toast em tira de papel | 1 | #19 | DEF | tira em `kit_papel.png` com carimbo e duração F1 (`Hud`) | P3 |
| UI-11 | Carimbos: RENDIDO, POUPADO, ABATIDO, CUMPRIDO, CONSERTADO, EFEITO, Definitivo, AVISO, RECEBIDO, ALERTA | 10 | #19; #10; #13 | DEF | `UiKit.stamp()` pixelado (`anti_aliasing=false`) com batida `UiAnim` | P3 |
| UI-12 | Seletor ‹ › (setas de latão) | 1 | #19 | DEF | seletores estilizados em `CreationWindow` / `OptionsWindow` | P3 |
| UI-13 | Balão de fala (papel recortado, bico) | 1 | #9; ux §3.3 (V15) | DEF | balões de papel em `Nameplates` (F4/F8/F9) | P2 |
| UI-14 | Caixa de diálogo com moldura de retrato de latão 96×96 + plaquinha de nome | 1 | #9; #10 | DEF | `NpcDialog` + diálogo do Mestre em papel V15 com moldura 96×96 | P2 |
| UI-15 | Cartão de rendição (etiqueta + barbante-barra de tempo, lâmina, anel de segurar) | 1 | #13 (V5) | DEF | `NpcDialog` (`rendido:*`) com carimbo RENDIDO e barra de segurar | P2 |
| UI-16 | Plaquinha do indicador de clima | 1 | #5 s005 | DEF | aro circular integrado do minimapa (`120×120 @2×`: `minimapa_aro_inferior`, `minimapa_medalhao`, `clima_icones`) + tooltip Papel de Ofício | P1 |
| UI-17 | Rastreador de missão (tira de papel, mini-barra) | 1 | #10 | DEF | `kit_papel.png` + tinta `TINTA_900` em `Hud` | P2 |
| UI-18 | Inventário: alça de mochila (barra de peso 100/120 %), linha de ouro | 1 | #7; #8 | DEF | `InventoryWindow` Onda 4 (`barra_peso*`, drag/drop e raridade V17) | P2 |
| UI-19 | Livro de skills (caderneta 2 colunas, pips, cadeado, botão +) | 1 | #5 s003 | DEF | `SkillBook` Onda 4 em 2 colunas com atualização no lugar | P1 |
| UI-20 | Conserto (barra de durabilidade por linha) | 1 | #7 s004 | DEF | `RepairWindow` Onda 4 com carimbo CONSERTADO | P2 |
| UI-21 | Criação: 2 cartões de nascimento, selo "Definitivo" | 2 | #4; ux §3.3 | DEF | `CreationWindow` Onda 4 (Nascimento + Barbeira) | P3 |
| UI-22 | Login (campos de papel) | 1 | #19 | DEF | `LoginPanel` em `kit_painel` + `LineEdit` papel de ofício | P3 |
| UI-23 | Loja (preço, ouro, avisos de cota) | 1 | #8 s003 | DEF | `ShopWindow` Onda 5 | P2 |
| UI-24 | Troca (6 slots por lado + ouro, travado/confirmado) | 1 | #16 | DEF | `TradeWindow` Onda 5 | P2 |
| UI-25 | Registro de falas; opções | 2 | #19; V31 | DEF | `SpeechLog` (V31) e `OptionsWindow` (Onda 3) | P3 |
| UI-26 | Número flutuante por tipo (dano, crítico, errou, cura, "!" da Brecha) | — | #19 s001 (slice) | DEF | `FloatingText` com `PixelOperator` | P0 |
| UI-27 | Cursores | 2 | — | DEF | `assets/art/ui/cursor_padrao.png` + `cursor_interacao.png` (`32×32`, nativo `16×16 @2×`, `UiKit.apply_cursors()`) | P3 |

---

## 18. Totais

Contagem automática das tabelas acima (linhas `MOTOR` ficam fora: não são arquivos de
arte). "Itens" = linhas da BOM; "Arquivos" = soma de Qtd.

| Categoria | DEF | ANT | PROV | SEM | Total |
|---|---|---|---|---|---|
| Personagens jogáveis: camadas | 3 (46) | 0 (0) | 0 (0) | 6 (120) | 9 (166) |
| Equipamento visível e customização | 0 (0) | 0 (0) | 1 (3) | 6 (46) | 7 (49) |
| NPCs e retratos | 0 (0) | 7 (7) | 1 (1) | 15 (40) | 23 (48) |
| Fauna | 3 (3) | 8 (8) | 0 (0) | 7 (17) | 18 (28) |
| Inimigos, autômatos, chefes e variantes | 0 (0) | 0 (0) | 4 (0) | 13 (17) | 17 (17) |
| Pets | 0 (0) | 3 (0) | 0 (0) | 1 (2) | 4 (2) |
| Flora e árvores | 10 (26) | 1 (1) | 0 (0) | 2 (3) | 13 (30) |
| Chão, texturas de material e decalques | 0 (0) | 6 (21) | 2 (2) | 7 (17) | 15 (40) |
| Construções (geometria 3D) | 0 (0) | 0 (0) | 5 (12) | 20 (29) | 25 (41) |
| Props (vila, guerra, missão e marcos) | 0 (0) | 4 (5) | 5 (13) | 16 (30) | 25 (48) |
| Coleta, produção e acampamento | 1 (3) | 0 (0) | 0 (0) | 12 (22) | 13 (25) |
| Céu, fundos e ambiente | 0 (0) | 2 (3) | 4 (7) | 6 (14) | 12 (24) |
| VFX de combate, projéteis e telegrafia | 0 (0) | 0 (0) | 6 (19) | 8 (18) | 14 (37) |
| Ícones de item | 16 (100) | 0 (0) | 0 (0) | 0 (0) | 16 (100) |
| Ícones de skill | 0 (0) | 7 (24) | 0 (0) | 3 (15) | 10 (39) |
| Ícones de estado, clima e HUD | 0 (0) | 2 (16) | 0 (0) | 9 (41) | 11 (57) |
| UI e tema (couro, latão e papel de ofício) | 0 (0) | 4 (6) | 6 (7) | 16 (31) | 26 (44) |
| **Total** | **33 (178)** | **44 (91)** | **34 (64)** | **147 (462)** | **258 (795)** |

Células: itens (arquivos). Linhas `MOTOR` fora da conta: 12.

Trabalho pendente por prioridade (tudo que não é `DEF`):

| Prioridade | Itens | Arquivos |
|---|---|---|
| P0 | 7 | 12 |
| P1 | 45 | 112 |
| P2 | 88 | 231 |
| P3 | 73 | 222 |
| P4 | 11 | 39 |

Leitura rápida:

- **Pronto no estilo novo:** camadas das classes (46 sheets), 3 aves/raposa e todos os 100 ícones de item em 40×40 px. É ~19 % dos arquivos.
- **Funciona, mas é arte antiga:** 108 arquivos, concentrados em ícones de skill/estado, NPCs, bichos, árvores, chão e o kit de UI de madeira.
- **Provisório em código ou reaproveitado:** 64 arquivos, concentrados em construções, props de geometria lisa, projéteis/marcadores e janelas com tema padrão.
- **Sem arte:** 474 arquivos. Os blocos maiores são o conjunto novo de animação das classes (PJ-05, PJ-06, PJ-09), NPCs e retratos, ícones de estado/clima, construções da vila e o tema de UI.
- **Slice 1 (P0) precisa de pouco:** lobo a 128 ppu com `parado` e os 24 quadros de tranco/tomba/caído, garra e arco de golpe, a fonte pixel e os campos novos no JSON das sheets.

## 19. Divergências e decisões pendentes

Não resolvidas aqui; cada uma bloqueia ou muda a quantidade de arte de alguma linha.

1. **Estrelas no Atordoado.** Habilidades §3.5 e a story estados/005 pedem "amarelo +
   estrelas"; personagens §3.1.9 proíbe estrelas e pássaros na tontura (VFX-14).
2. **Equipamento de corpo invisível.** A camada de corpo é a da classe: gibão, cota de
   malha, Capa encerada e a Couraça-relíquia não aparecem no boneco, e o Capuz de pele de
   lobo mostra o cabelo. Itens §3.11 fala em "rampa metal da camada". Decidir se peça de
   corpo vira camada própria (EQ-03/04, até 12 sheets por peça) ou só paleta.
3. **Tamanho do ícone (RESOLVIDA em 2026-12-04).** Todos os 100 ícones de item foram
   redesenhados em **40×40 px nativos** (1:1 no slot de 52 px do UX e na barra rápida do
   HUD), eliminando o fator 2,5×.
4. **Quadros × motor.** Não há fonte para: quadros de dormir/deitar (fauna e pets), "caído"
   de javali e veado pets (V27 só cobre o lobo), esquiva, pose do Pacto, ferramenta na mão
   ao coletar e estado visual de árvore/arbusto esgotado.
5. **Escala misturada.** Só classes, corvo, coruja e raposa estão a 128 ppu; todo o resto de
   sprite está a 64 ppu e o chão a 32 px. A raposa definitiva tem só `andar`, mas os dados
   a fazem caçar (`caca:coelho`, comer 20 s).
6. **Contrato de cenário desatualizado.** Poço, torre de vigia e cratera são billboards,
   mas o contrato pede geometria (e decalque para a cratera); o contrato ainda diz que a
   beirada usa `grama.png` e não lista os materiais novos de construções §6.
7. **Ids e nomes.** Faltam no código: corpo T1 da Academia, couraça de pele, penacho de
   rastreio, 6 materiais novos, ícones de Relíquia, item de missão genérico, galinha em
   `especies.json`, Lobo Marcado/Cinzento/autômatos em `especies.json` e `drops.json`;
   `aldeao_curandeira` é pedido pelo código e não existe. Sistemas D1 ainda usa nomes
   antigos de camada (`cajado_orbe`, `arco_aljava`, `livro_orbe`).
8. **Sem especificação.** Expressões de retrato, roupa Graça × sem Graça dos NPCs, número de
   treinadores de classe, as ~6 famílias de arco de golpe, sprites de projétil, cursores,
   telas de Loja e Troca no UX, carimbo desenhado × texto, marca visual do lobo alfa.
9. **Cores de raridade.** Itens §3.2 (texto claro, ocre apagado, aço azulado) diverge do UX
   §3.1 V17 (`tinta_900`, oliva `#4f5a2e`, ardósia `#3d5670`); o UX §6 diz que vale o UX.
10. **Clima e estações.** Os 7 estados de clima não incluem neve nem estações; nenhuma
    variante sazonal entra na BOM sem decisão de design.
11. **Textos antigos.** Região-inicial §1–8 e o rascunho do roteiro ainda falam em nível 10,
    "lobo alfa" e nomes antigos de lugares; os GDDs vigentes usam nível 15 e o Cinzento.

## Fontes consultadas

`production/epics/index.md` e os 22 `EPIC.md` com suas 53 stories; `design/game-brief.md`;
`design/gdd/*.md` (16 GDDs); `design/ux/interface-e-componentes.md`;
`docs/design/regiao-inicial.md`, `docs/design/sistemas-de-personagem.md`;
`docs/arte/*.md`; `data/{fauna,itens,skills,cenario,economia}/*.json`, `data/clima.json`;
`assets/art/**` (tamanho de frame, tags e pivô lidos dos JSON); `src/` para o que hoje é
geometria, malha ou fallback (`house3d.gd`, `props3d.gd`, `world_visuals.gd`,
`skill_fx.gd`, `projectile.gd`, `trap.gd`, `villager.gd`, `items.gd`, `player.gd`);
roteiro em `/mnt/project-files/roteiro/` (busca por nomes).
