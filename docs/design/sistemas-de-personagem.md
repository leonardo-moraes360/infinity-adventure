# Sistemas de personagem e progressão

- **Status:** aprovado em 2026-12-02 (rodadas 1 a 4)
- **Atualizado:** 2026-12-03 (D21: classes por nascimento, universo Magicless)
- **Escopo:** ofícios (construção, forja, alquimia, pesca, coleta), skills e seu gerenciamento,
  slots rápidos, inventário, drop no chão, pets, equipamento visível, sexo, customização e armas.

Documento de design (não de implementação). Cada decisão registra a opção escolhida, as
descartadas e as implicações para o servidor autoritativo.

## Ponto de partida (código em `main`, a4864b9)

- Sem persistência: o personagem some ao desconectar. Pré-requisito de quase tudo abaixo;
  terá um ADR próprio.
- Itens = 3 poções fixas em `src/shared/items.gd`; o drop do lobo entra direto no personagem.
- Visual = um spritesheet por classe (32×48, 8 direções, `andar_*`/`atacar_*`).
- Combate = um ataque básico por classe, alvo automático (lobo mais próximo no alcance).

## Fundações necessárias

1. **Modelo de item genérico:** definição (dados estáticos, compartilhados) + instância
   (id único gerado pelo servidor, quantidade, atributos rolados, durabilidade). O id único
   permite rastrear e impedir duplicação.
2. **Persistência no servidor** (ADR a escrever): só o servidor grava; operações de item
   (pegar, mover, trocar, craftar) são transações atômicas.

## Decisões

### D1. Equipamento visível: híbrido (aprovado em 2026-12-02)

- Camadas: **corpo base** (por sexo), **cabeça** (cabelo ou elmo) e **arma**.
- Armadura muda por **conjunto/tier**, com variação de cor por troca de paleta em shader.
- Descartadas: paper-doll completo (custo de arte por peça × 8 direções × animações) e visual
  fixo por classe (equipamento sem leitura visual).
- Implicação: o contrato de sprites ganha camadas alinhadas pelo pivô nos pés, com as mesmas
  tags e frames do corpo base; o cliente compõe as camadas, o servidor só replica ids.

#### Formato das camadas (proposto pela arte, branch `feat/arte-96`)

- Frame 64×96, pivô (32,89), `pixelsPerUnit` 64. Tags `andar_<dir>` e `atacar_<dir>`, 4 frames
  cada, 8 direções, nos mesmos índices em todas as camadas.
- `personagens/corpo/<classe>_<m|f>.png`: corpo com a roupa/armadura da classe, sem cabeça e sem
  arma (6 classes × 2 sexos).
- `personagens/cabeca/`: `cabelo_curto`, `cabelo_longo`, `elmo`, `chapeu_mago`, `capuz_verde`,
  `capuz_roxo`, já recortadas para a oclusão.
- `personagens/arma/`: `porrete`, `espada_escudo`, `cajado_orbe`, `arco_aljava`, `cajado_folha`,
  `livro_orbe`.
- Composição corpo → arma → cabeça, juntada pelo cliente numa sheet com cache
  (`SpriteLayers.compose`), incluindo o normal map.
- Tier por paleta: a armadura usa só as rampas `metal` e `capa_vermelha` (7 tons cada),
  remapeadas por shader. NPCs continuam em sheet única.
- Pontos de atenção do design:
  - Ordem fixa: em `n`/`no`/`nl` a arma tende a ficar atrás do corpo; pode exigir ordem por
    direção (ex.: arma antes do corpo nessas tags).
  - Pele e cabelo também deveriam ser rampas remapeáveis, para a customização (rodada 4) não
    multiplicar sheets.
  - Armas viram itens (rodada 4): a camada deve ser por **tipo de arma**, não por classe, e
    aceitar variação de tier por paleta como a armadura.
  - Um conjunto de armadura com outro formato (não só cor) exige nova sheet de corpo por
    classe × sexo.

### D2. Sexo: escolhido na criação, alterável num NPC da vila (aprovado em 2026-12-02)

- Troca paga em ouro num NPC da vila (barbeiro/espelho). Puramente cosmético, sem efeito em
  atributos.
- Implicação: dobra o corpo base por classe (6 classes × 2). Ouro passa a existir como moeda.

### D3. Drop no chão com reserva temporária (aprovado em 2026-12-02)

- O item cai no chão reservado para quem matou (ou o grupo) por ~30 s; depois fica livre;
  some em ~2 min.
- O servidor valida distância, posse e espaço no inventário ao pegar; o item é uma entidade
  replicada com id único, removida atomicamente ao ser pego (sem duplicar com dois cliques).
- Descartadas: livre desde o início (roubo de loot) e loot individual (menos mundo compartilhado).
- Implementação: reserva de 30 s para quem abateu (grupo entra quando existir), some em 120 s.
  Pegar com E (tem prioridade sobre conversar); se o inventário não comporta tudo, o resto
  fica no chão. Largar pelo inventário põe o item no chão livre para qualquer um. Itens no chão
  vivem só na memória do servidor: um reinício os apaga (já expirariam em 2 min).

### D4. Inventário: slots + peso (aprovado em 2026-12-02)

- Grade de slots com pilhas **e** limite de peso. Efeito do peso em D9.
- Valores iniciais (implementação, a balancear): 30 slots; carga máxima 30 kg + 1 kg por
  nível; poção 0,3 kg (pilha 20), carne 1 kg, couro 1,5 kg, pele de lobo 2,5 kg (pilha 10),
  pele de urso 6 kg (pilha 5), pena 0,05 kg (pilha 50). Lento = 60% da velocidade.
- Largar um item (área de baixo da janela) o põe no chão (D3): é a saída para quem ficou
  travado por peso.

### D5. Aquisição de skills: árvore com pontos + skills especiais (aprovado em 2026-12-02)

- Árvore por classe: skills liberam por nível; cada nível dá 1 ponto para subir rank (1 a 5).
  Refazer os pontos custa ouro no Mestre de Classes.
- Skills **especiais** fora da árvore, aprendidas só com um treinador específico, um livro ou
  uma missão.
- Implicação: o servidor guarda a lista de skills conhecidas e ranks; aprender é sempre uma
  ação validada no servidor (NPC ao alcance, item consumido, missão concluída).

- Lista aprovada em 2026-12-03:
  - Básicas de todos (D6), também do Iniciado: Golpe firme, Rolamento, Fôlego (níveis 1, 3 e 6).
  - Guerreiro: Investida, Giro, Grito de guerra, Golpe esmagador.
  - Arqueiro: Tiro perfurante, Chuva de flechas, Armadilha, Recuo.
  - Mago: Bola de fogo, Raio gélido, Teleporte curto, Escudo arcano.
  - Curador: Cura, Luz sagrada, Bênção, Purificar.
  - Invocador: Espírito lobo, Correntes sombrias, Drenar vida, Pacto.
  - Skills das classes nos níveis 15, 18, 22 e 26 (eram 10, 12, 15 e 20; mudou com D21). Especial de exemplo: "Fúria do Urso", por
    livro raro do urso. Refazer os pontos no Mestre de Classes custa 100 de ouro.
- Implementação: pontos = nível; ranks 1 a 5; dados em `src/shared/skills.gd`. Efeitos no
  servidor: atordoar, prender e deixar lento valem para lobos e animais (cor no sprite);
  defesa, escudo, regeneração e ataque são buffs do jogador (`StatusEffects`). Projéteis e
  áreas no `ShotSystem`; Armadilha e Espírito lobo são entidades replicadas. O livro da Fúria
  do Urso cai do urso (10%), é negociável e some ao ser lido (D14).

### D6. Skills do Vagante permanecem após evoluir (aprovado em 2026-12-02)

- 2 ou 3 skills básicas comuns a todas as classes; as da nova classe se somam.

### D7. Mira livre na direção do cursor (aprovado em 2026-12-02)

- Ataques e skills saem na direção do cursor (estilo action); corpo a corpo acerta em arco.
- Implicações: o cliente envia a direção (não o alvo); o servidor simula projéteis e áreas e
  decide os acertos. Com latência, o cliente prevê a animação e o servidor confirma; pode
  exigir compensação de lag para projéteis rápidos. Substitui o alvo automático atual.
- Implementação: clique ataca na direção do cursor; a tecla de ataque (Espaço/J) mira no alvo
  mais próximo ao alcance (assistida). O padrão vem do tipo de arma (`Combat.PATTERNS`): corpo
  a corpo acerta todos os alvos dentro de um arco (lança estreita e longa, machado largo);
  arco, besta, cajados, livro e orbe disparam um projétil que o servidor simula
  (`ShotSystem`) e que para no primeiro alvo. Ainda sem compensação de lag.

### D8. Slots rápidos: letras para skills, números para troca rápida (aprovado em 2026-12-02)

- Skills em Q, E, R, F, e Shift + a mesma tecla para mais 4. Números 1 a 0 para consumíveis e
  troca do conjunto de arma. Preenchidos arrastando do livro de skills ou do inventário.
- Interação com NPCs sai do E e passa para clique no NPC ou tecla G.
- Implementação: G interage (pegar item e falar com NPC; o clique no NPC ainda não), Q/E/R/F
  usam a barra e Shift + a tecla usa a segunda página; a skill sai na direção do cursor. O
  livro de skills (K) sobe ranks e escolhe o atalho. Os números continuam com as 3 poções
  fixas (1 a 3); arrastar consumíveis para 1 a 0 e a troca de arma ficam para depois.
- O slot só guarda uma referência; o servidor valida posse, recarga e recurso ao usar.

### D9. Peso (aprovado em 2026-12-02)

- Até 100%: normal. De 100% a 120%: mais lento e sem regenerar estamina. Acima de 120%: travado
  no lugar até largar itens. Pegar um item pode levar acima de 120% (o jogador fica travado).

### D10. Ofícios por uso, com especialização (aprovado em 2026-12-02)

- Cada ação dá XP no ofício (nível 1 a 100). Coleta e pesca são livres; só 2 ofícios de
  produção (forja, alquimia, construção) passam do nível 50.
- Especializações dentro de cada ofício: ver D20.
- Implicação: o servidor guarda XP por ofício e valida o limite ao ganhar XP.

### D11. Pontos de coleta e pesca compartilhados (aprovado em 2026-12-02)

- Cada ponto tem algumas cargas e renasce após um tempo. O servidor exige ferramenta,
  distância e tempo de ação (canalização interrompida por movimento ou dano), o que também
  dificulta bots.

### D12. Construção: estruturas de acampamento (aprovado em 2026-12-02)

- Fogueira, bancada, baú etc. em qualquer lugar permitido, temporárias. Casa própria e
  construção permanente ficam fora por ora.
- Implicação: o servidor valida o local (fora da vila, sem sobreposição) e limita quantas
  estruturas por jogador; o baú de acampamento some com o conteúdo devolvido ao dono ou
  dropado (a definir).

### D13. Itens feitos por ofício com qualidade variável (aprovado em 2026-12-02)

- Qualidade de comum a obra-prima, conforme o nível do ofício e os materiais; o item leva o
  nome do artesão. A rolagem é feita no servidor.

### D14. Livros de skill especial negociáveis (aprovado em 2026-12-02)

- O livro é um item negociável; ao ser lido, é consumido e a skill fica presa ao personagem.

### D15. Armas restritas por classe (aprovado em 2026-12-02)

- Cada classe usa 2 ou 3 tipos de arma. O tipo define alcance e padrão do golpe (arco em
  linha, espada em arco, cajado em projétil) e algumas skills exigem um tipo específico.
- Exemplos iniciais (a balancear): Vagante com armas simples (porrete, adaga); Guerreiro com
  espada e escudo, machado de duas mãos ou lança; Arqueiro com arco, besta ou adagas; Mago com
  cajado ou orbe; Curador com cajado ou livro; Invocador com livro ou orbe.
- Implicação: a camada visual de arma é por tipo de arma (não por classe); o servidor recusa
  equipar tipo não permitido.
- Implementação (a balancear): Vagante: porrete, adagas; Guerreiro: espada e escudo, machado,
  lança, porrete; Mago: cajado, orbe; Arqueiro: arco, besta, adagas; Curador: cajado de folha,
  cajado, livro; Invocador: livro, orbe. Dois tiers por tipo. O alcance e
  o padrão do golpe continuam por classe até a mira livre (D7). Ao evoluir, o personagem
  recebe o kit da classe (arma e, quando há, cabeça) e o que sai vai para o inventário.

### D16. Atributos por tier, bônus aleatórios e durabilidade (aprovado em 2026-12-02)

- Base por tier; drops raros rolam bônus aleatórios; itens feitos por ofício usam a qualidade
  do artesão (D13).
- Durabilidade cai com uso e morte; conserto pago no ferreiro (NPC ou jogador forjador). Item
  com durabilidade zero não quebra, mas perde os atributos até ser consertado.
- Implicação econômica: o conserto é um sumidouro de ouro. Todas as rolagens no servidor.
- Implementação (a balancear): slots arma, cabeça e corpo; tiers 1 e 2. Durabilidade máxima
  200 na arma (−1 por golpe que acerta) e 150 na cabeça e no corpo (−1 por golpe recebido);
  morrer tira 10% da máxima de tudo. Cada ponto de defesa tira 0,5 do dano (mínimo 1). Lobo
  4%, javali 5% e urso 15% de soltar um equipamento de tier 1 com bônus (+1 a +3 de ataque
  ou +1 a +2 de defesa).
- Conserto (implementado): com o Ferreiro Bruno na vila (E perto dele), 0,2 de ouro por ponto
  de durabilidade × tier, item a item ou tudo de uma vez; ouro e itens gravados na mesma
  transação. O conserto por jogador forjador fica para os ofícios.
- Ouro (implementado): moedas no chão ao abater (lobo 3 a 8, javali 5 a 12, urso 15 a 30,
  veado 1 a 4, cobra 1 a 3), que viram ouro do personagem ao pegar e não pesam.

### D17. Pets: combate e utilidade, obtidos por doma (aprovado em 2026-12-02)

- Pets lutam junto e têm utilidade (aumentam o peso máximo, recolhem loot do dono
  respeitando a reserva de D3). Cada espécie tem habilidades próprias.
- Obtidos só por doma no mundo: enfraquecer o animal e usar um item. Depois precisam ser
  **treinados** (sobem de nível) e **alimentados** (fome afeta desempenho).
- Diferença para o Invocador: o pet é único, persistente e cresce; as invocações são
  temporárias e escalam com as skills da classe. Um pet ativo por vez.
- Implicações: o pet é uma entidade do servidor com dono; dano do pet conta para o dono na
  reserva de loot e na XP; comida vira demanda para pesca e alquimia/culinária.

### D18. Customização por paleta (aprovado em 2026-12-02)

- Na criação: estilo e cor do cabelo, cor da pele e cor dos olhos. Cores por troca de paleta
  (pede rampas `pele`, `cabelo` e `olhos` no shader, além de `metal` e `capa_vermelha`).
- Alterável depois no mesmo NPC da troca de sexo (D2), por ouro.
- Implementação: a troca de cor é feita na composição das camadas no cliente
  (`SpriteSheet.compose_layers` + `Appearance.recolor_map`), trocando os 7 tons das rampas
  `pele` e `cabelo` e o tom dos olhos; nada muda no servidor além dos ids. Opções: cabelo
  curto ou longo; cabelo castanho, preto, loiro, ruivo ou grisalho; pele clara, rosada,
  oliva, morena ou escura; olhos escuros, castanhos, azuis, verdes, mel ou cinza. A criação
  aparece na primeira entrada (também para quem já existia) e é grátis; depois, a Barbeira
  Rosa (na vila) cobra 50 de ouro para trocar o sexo e 20 para o resto.

### D19. Sem aparência separada (aprovado em 2026-12-02)

- O que está equipado é o que aparece.

### D20. Especializações dos ofícios (aprovado em 2026-12-02)

- Ao passar do nível 50 num ofício de produção, o jogador escolhe um ramo:
  - Forja: armeiro (armaduras) ou ferreiro de armas.
  - Alquimia: poções e elixires, ou venenos e óleos para armas.
  - Construção: estruturas de acampamento, ou bolsas e baús.
- Coleta e pesca não têm ramo, só nível.
- Implicação: receitas acima do nível 50 exigem o ramo; o servidor valida ao craftar.

### D21. Classes por nascimento: com Graça × sem Graça (aprovado em 2026-12-03)

- Fonte: `design/game-brief.md` (universo Magicless). A Graça é de nascimento e não muda.
- Todo personagem começa como **Vagante**. Na criação escolhe o nascimento:
  - **Sem Graça:** Vagante de estamina; evolui para Guerreiro ou Arqueiro.
  - **Com Graça:** Vagante de mana, com acesso a magias básicas e simples; evolui para Mago,
    Curador ou Invocador. No código é a classe `VAGANTE_GRACA`, mostrada como "Vagante".
- A evolução é no **nível 15** (era 10), com o Mestre de Classes, e só para as classes do
  próprio caminho. Skills de classe nos níveis 15, 18, 22 e 26.
- Magias básicas (só com Graça, continuam depois de evoluir): Centelha (nível 1, projétil
  130% do dano) e Alento (nível 4, cura 20 de vida em si). As três básicas de todos (Golpe
  firme, Rolamento, Fôlego) valem para os dois nascimentos.
- Vagante com Graça: vida 90 (+9/nível), mana 80 (+6), ataque 8 (+1), alcance 5, recarga
  0,8 s, custo 6, armas cajado e orbe, kit cajado de carvalho. Usa o corpo do Vagante.
- Personagens antigos: Vagantes contam como sem Graça; quem já evoluiu fica como está.
- Implicação: o id da classe gravado no banco já diz a Graça (sem coluna nova); o servidor
  recusa evolução fora do caminho e escolha de nascimento depois da criação.
- Leonardo (2026-12-03): "Começa como vagante com acesso a magias básicas e simples. Depois
  vira algo."; concordou com o caminho travado e com os níveis das skills. Números das magias
  básicas são provisórios.

### D22. Exposição (a Queima) de quem nasceu sem Graça (aprovado em 2026-12-03)

- Escala de 0 a 100. Cada morte soma 10; cai 1 ponto por minuto vivo (caído não cai).
- A partir de 50 (**Exposto**): estamina máxima -10%.
- Em 100 fica **Queimado**: vida máxima -25% até a Exposição baixar de 75.
- A **Curandeira Ilsa**, na praça de Pedravale, trata por 5 de ouro por ponto, com o ouro que
  o jogador tiver. Quem nasceu com Graça não acumula Exposição.
- O HUD mostra "Exposição N (Estável/Exposto/Queimado)" ao lado da classe quando há Exposição.
- Implementação: lógica pura em `src/shared/exposure.gd`; estado em `CharacterStats`
  (`exposure`, `burned`), gravado no banco (migração 8). A curandeira usa a arte da camponesa
  até ter a própria (`assets/art/personagens/aldeao_curandeira.png`).
- Leonardo concordou com os números em 2026-12-03 ("Concordo").

### D23. Coleta e pesca (2026-12-03, números provisórios)

- Implementa D10/D11 para os ofícios livres: **Coleta** e **Pesca**, níveis 1 a 100, XP para o
  próximo nível = 50 × nível. Forja, alquimia e construção vêm depois.
- Fontes são os objetos já pintados no mapa: carvalho e pinheiro dão **madeira** (machado de
  lenhador), arbusto dá **erva**, arbusto frutífero dá **fruta silvestre** e árvore frutífera dá
  **maçã** (foice); água dá peixe (vara de pesca): **truta** na floresta, **lambari** no resto.
  Pedra e minério esperam objetos novos no mapa.
- G perto de uma fonte começa a ação: 2 s (coleta) ou 4 s (pesca), cancelada ao andar ou levar
  dano. Coleta dá 8 a 10 XP; pesca, 12.
- Cada ponto tem 3 cargas, compartilhadas por todos, e enche de novo 90 s depois do primeiro
  uso. As cargas vivem só em memória no servidor.
- Ferramentas ficam no inventário (basta carregar). O mercador Otávio empresta as que faltam,
  de graça, até existir loja.
- Implementação: `src/shared/crafts.gd`, `src/shared/gathering.gd`, `World.gathering`,
  `Player.server_start_gather`; XP dos ofícios em `crafts_json` (migração 9).

### D24. Circuitos e Carga dos sem Graça (2026-12-03, proposta em teste)

- Fonte: roteiro Magicless §1.2–1.3 (quem não tem núcleo absorve a Corrente; circuitos;
  conduzir sem teia causa a Queima). Proposto ao Leonardo; implementado para teste.
- **Carga** 0 a 100, só para quem nasceu sem Graça: +5 por abate, +25 por **Cristal de
  Corrente** (item usado do inventário; cai de lobo 15%, javali 10%, urso 50%). Não volta sozinha.
- **Circuitos** são itens; usar do inventário **encaixa** o circuito (1 encaixe, 2º no nível
  15) e ele vira uma ação na barra, que gasta Carga em vez de estamina e soma **+1 de
  Exposição** por uso. Ficam encaixados ao refazer os pontos.
  - Lâmina carregada (lobo 4%): golpe de 200% do dano, 20 de Carga.
  - Descarga (urso 25%): 150% do dano em volta, até 2,5 m, 35 de Carga.
  - Vaso (javali 4%): recupera 30 de estamina, 25 de Carga.
- O HUD mostra "Carga N/100" ao lado da classe. Quem tem Graça não absorve nem encaixa.
- Implementação: `src/shared/circuits.gd`, skills `circuito_*` em `Skills.DEFS` (especiais com
  `circuit` e `carga`), coluna `charge` (migração 10). Desencaixar e montar circuitos na forja
  ficam para os ofícios de produção.

### D25. Pets: doma, combate, fome (2026-12-03, números provisórios)

- Implementa D17 na forma mínima. Domáveis: **lobo** (carnívoro), **veado** (herbívoro) e
  **javali** (onívoro).
- **Dieta** (pedido do Leonardo, 2026-12-03): carnívoro come carne crua, truta e lambari;
  herbívoro come maçã, fruta silvestre e erva; onívoro come os dois. A mesma comida é a isca.
- **Doma:** enfraquecer o animal até 30% da vida, chegar a 2,5 m e usar do inventário uma
  comida da dieta dele (60% de chance; a isca é gasta mesmo se falhar). O animal sai do mundo
  sem XP.
- Um pet por personagem, sempre em campo quando o dono está. Segue o dono, ataca o último alvo
  que o dono acertou ou quem está atacando o dono (até 7 m dele). Dano: lobo 5 (+1/nível),
  javali 6 (+1/nível); o dano conta para o dono (XP e reserva de loot). Nesta versão o pet não
  leva dano.
- **Nível** 1 a 20: ganha metade da XP de cada abate do dono; XP para o próximo = 60 × nível.
- **Fome** 100 → 0 em 30 min com o dono online; abaixo de 30 bate a metade (aviso uma vez).
  Comer (só da dieta): carne +40, truta +35, lambari +25, maçã +30, fruta silvestre +20,
  erva +10 (usar do inventário).
- Utilidade: **+5 kg** de carga máxima. Recolher loot do dono fica para depois.
- Implementação: `src/shared/pets.gd`, `src/entities/pet.gd` (cena em `MonsterSpawner`),
  coluna `pet_json` (migração 11). Soltar o pet e o pet levar dano ficam para depois.

### D26. Missões (2026-12-03, textos e números provisórios)

- Quem dá a missão é um aldeão. **G** com missão disponível aceita; com o objetivo cumprido,
  entrega. Enquanto houver missão a aceitar ou entregar, o G no aldeão é para a missão; depois
  volta ao serviço dele (conserto, ferramentas, tratamento). O rastreador fica no canto de
  cima à esquerda.
- Objetivos: **matar** (abates contados depois de aceitar) e **entregar** (itens conferidos e
  tirados na entrega). Missão pode exigir nível e missão anterior.
- Primeiras cinco (região inicial, roteiro §0):
  - Bruno: Lenha para a forja, 5 madeira → 60 XP, 20 ouro.
  - Ilsa: Ervas para os feridos, 6 ervas → 80 XP, 25 ouro, -10 de Exposição.
  - Otávio: Peixe para a estrada, 3 lambaris → 70 XP, 30 ouro.
  - Marta (nível 2): O galinheiro da Marta, 3 lobos → 120 XP, 30 ouro, 2 poções de vida.
  - Guarda (nível 5, depois da Marta): Rastros do Cinzento, 8 lobos → 300 XP, 60 ouro, 2 cristais.
- Implementação: `src/shared/quests.gd`, `Player.server_quest_talk`, coluna `quests_json`
  (migração 12). Quadro de missões, diálogo com escolha e o resto do arco do Cinzento ficam
  para depois.

## Pendências

- A definir na implementação: quantas cargas e tempos dos pontos de coleta, curva de XP dos
  ofícios, valores de peso por item, regras de morte e fome do pet, o que acontece com o baú
  de acampamento ao expirar.

## Ordem sugerida de implementação

1. ADR de persistência (servidor grava; transações de item).
2. Modelo de item genérico (definição + instância com id) e inventário com slots e peso.
3. Drop no chão com reserva (substitui o drop direto do lobo).
4. Equipamento e armas (camadas visuais, D15, D16) e customização (D18, D2).
5. Mira livre, skills e slots rápidos (D5 a D8).
6. Ofícios: coleta e pesca, depois produção e especializações.
7. Pets.
