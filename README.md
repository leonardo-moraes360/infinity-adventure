# Infinity Adventure

MORPG 2.5D de ambientação medieval, feito com a [Godot Engine](https://godotengine.org/).

## Requisitos

- Godot **4.7.x** (versão de referência: 4.7.2, a mesma usada no CI)

## Como rodar

Abra a pasta no editor do Godot (`Importar` → selecione `project.godot`) e pressione **F5**.

Pela linha de comando, importe os recursos na primeira vez e depois de cada `git pull`
(abrir no editor também importa; `godot --path .` sozinho não):

```bash
godot --headless --import --path .

# Jogar sozinho (abre um servidor local e entra nele)
godot --path .

# Entrar num servidor dedicado
godot --path . -- --connect=127.0.0.1 --port=7777

# Servidor dedicado (sem janela), porta padrão 7777
godot --headless --path . -- --server

# Servidor em outra porta
godot --headless --path . -- --server --port=7878

# Qualidade gráfica (padrão: alta) e hora do dia fixa (0 = nascer, 0.25 = meio-dia,
# 0.5 = pôr do sol, 0.75 = meia-noite; sem a flag, segue o relógio, um dia a cada 20 min)
godot --path . -- --qualidade=baixa
godot --path . -- --hora=0.75
```

## Controles

| Tecla | Ação |
| --- | --- |
| WASD / setas | Andar |
| Espaço / J / clique | Atacar o inimigo mais próximo ao alcance |
| G | Pegar item do chão; falar com o Mestre de Classes ou aldeões |
| Q / E / R / F (Shift: 2ª página) | Skills da barra, na direção do cursor |
| K | Livro de skills: subir rank e escolher o atalho |
| 1 / 2 / 3 | Poção de vida / mana / estamina |
| I | Inventário: arrastar move (Shift: metade), botão direito usa, área de baixo larga no chão |
| F9 | (só em build de debug) +500 XP, para testar a evolução |

## Primeira área

- **Vila de Pedravale:** praça com poço e o Mestre de Classes, casas e lago.
- **Mata dos Lobos:** a leste, seguindo a trilha. Lobos atacam quem chega perto e renascem em 15 s.
- **Classes:** todo personagem começa como **Vagante**. Na criação escolhe nascer **sem Graça**
  (estamina) ou **com Graça** (mana e as magias básicas Centelha e Alento). No nível 15, o Mestre de Classes oferece Guerreiro ou Arqueiro a quem nasceu
  sem Graça, e Mago, Curador ou Invocador a quem nasceu com Graça. A escolha é definitiva. O HUD
  só mostra o recurso que a classe usa.
- **Exposição (a Queima):** quem nasceu sem Graça ganha 10 de Exposição a cada morte (cai 1 por
  minuto). Com 50 perde 10% da estamina máxima; em 100 fica Queimado (-25% de vida máxima) até
  baixar de 75. A Curandeira Ilsa, na praça, trata por 5 de ouro por ponto.
- **Poções:** vida +50, mana +40, estamina +40, recarga compartilhada de 1 s. Começa com 3 de
  cada; lobos têm 35% de chance de soltar uma.
- **Inventário:** 30 slots com pilhas e peso (30 kg + 1 kg por nível). Acima de 100% da carga o
  personagem fica lento e não recupera estamina; acima de 120%, travado até descartar algo.
  Animais e lobos soltam carne, couro, peles e penas no chão, reservados 30 s para quem abateu
  (nome em cinza para os outros); somem em 2 min.
- **Equipamento:** arma, cabeça e corpo, na janela do inventário (arrastar ou botão direito).
  Cada classe só usa certos tipos de arma; o que está equipado aparece no personagem. Arma e
  armadura gastam com o uso e com a morte; quebradas ficam sem atributos até o conserto.
- **Ouro e conserto:** lobos e animais maiores soltam moedas (viram ouro ao pegar; o total
  aparece no inventário). O Ferreiro Bruno, na vila, conserta o equipamento por ouro (E perto dele).
- **Aparência:** na primeira entrada você escolhe sexo, cabelo (estilo e cor), pele e olhos, com
  prévia no personagem. Depois, a Barbeira Rosa muda o visual por ouro.

Regras em `src/shared/` (`game_classes.gd`, `progression.gd`, `items.gd`, `inventory.gd`, `character_stats.gd`)
e o mapa em `src/shared/world_layout.gd` (ASCII, editável à mão).

## Testes

```bash
godot --headless --import --path .            # registra as classes (primeira vez)
godot --headless --path . -s tests/run_tests.gd
./tools/net_smoke.sh                          # servidor dedicado + cliente headless
```

## Contas e saves

O servidor grava contas e personagens em SQLite (addon `godot-sqlite`), em
`user://server/world.db` (no Linux, `~/.local/share/godot/app_userdata/Infinity Adventure/server/`).
Use `--data-dir=<pasta>` para outro lugar. Ao entrar num servidor, o cliente pede nome e senha
(a conta é criada no primeiro login; para testes, `--account=` e `--password=`); jogando sozinho,
entra direto na conta local `solo`. Decisões em [docs/adr/0002-persistencia.md](docs/adr/0002-persistencia.md).

## Arte

Pixel art feita no canvas Paprika (MCP local). Os sprites atuais são placeholders gerados por
`tools/art/sprites.py`; `tools/art/paprika_sync.py` envia ao canvas e exporta para
`assets/art/`. Formatos, tamanhos e caminhos que o código espera:
[docs/arte/CONTRATO_DE_SPRITES.md](docs/arte/CONTRATO_DE_SPRITES.md).

## Estrutura

```
addons/            Plugins do editor/terceiros
assets/            Arte, áudio e fontes (binários; ver .gitattributes)
docs/adr/          Decisões de arquitetura
docs/arte/         Contrato de sprites
scenes/            Cenas (.tscn): main, client/, server/, world/, entities/
src/
  autoload/        Singletons (ex.: Network)
  client/          Código exclusivo do cliente (render, input, HUD)
  entities/        Jogador e lobo: regras no servidor, visual no cliente
  server/          Código exclusivo do servidor dedicado
  shared/          Regras, mapa e constantes usadas pelos dois lados
  world/           Mundo (spawns, chão e cenário)
tests/             Testes automatizados (tests/run_tests.gd)
tools/             Scripts de arte e teste de fumaça de rede
```

## Arquitetura

- **2.5D (estilo HD-2D):** cenário em 3D com texturas de pixel art, personagens em sprites e câmera frontal em perspectiva.
- **Rede:** servidor autoritativo com ENet (API de alto nível do Godot). O mesmo projeto
  gera cliente e servidor dedicado.

Detalhes e justificativas em [docs/adr/0001-stack-inicial.md](docs/adr/0001-stack-inicial.md).

## Convenções

- GDScript com tipagem estática.
- Indentação com tab em `.gd`; LF em todos os arquivos (`.editorconfig`).
- Commits pequenos e coesos; PRs para `main` passam pelo CI.
