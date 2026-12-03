# Sistemas de personagem e progressão

- **Status:** rascunho em discussão
- **Atualizado:** 2026-12-02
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

### D4. Inventário: slots + peso (aprovado em 2026-12-02)

- Grade de slots com pilhas **e** limite de peso. Detalhes em aberto (ver Q8).

## Em aberto

- Rodada 2: aquisição de skills, mira, slots rápidos, efeito do peso.
- Rodada 3: ofícios (coleta, pesca, alquimia, forja, construção).
- Rodada 4: armas, armaduras, pets, customização (cabelo, pele, cores).
