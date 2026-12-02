# Infinity Adventure

MORPG 2.5D de ambientação medieval, feito com a [Godot Engine](https://godotengine.org/).

## Requisitos

- Godot **4.7.x** (versão de referência: 4.7.2, a mesma usada no CI)

## Como rodar

Abra a pasta no editor do Godot (`Importar` → selecione `project.godot`) e pressione **F5**.

Pela linha de comando:

```bash
# Cliente
godot --path .

# Servidor dedicado (sem janela), porta padrão 7777
godot --headless --path . -- --server

# Servidor em outra porta
godot --headless --path . -- --server --port=7878
```

## Estrutura

```
addons/            Plugins do editor/terceiros
assets/            Arte, áudio e fontes (binários; ver .gitattributes)
docs/adr/          Decisões de arquitetura
scenes/            Cenas (.tscn): main, client/, server/
src/
  autoload/        Singletons (ex.: Network)
  client/          Código exclusivo do cliente (render, input, UI)
  server/          Código exclusivo do servidor (simulação autoritativa)
  shared/          Regras e constantes usadas pelos dois lados
tests/             Testes automatizados
```

## Arquitetura

- **2.5D:** mundo em 3D com câmera ortográfica isométrica.
- **Rede:** servidor autoritativo com ENet (API de alto nível do Godot). O mesmo projeto
  gera cliente e servidor dedicado.

Detalhes e justificativas em [docs/adr/0001-stack-inicial.md](docs/adr/0001-stack-inicial.md).

## Convenções

- GDScript com tipagem estática.
- Indentação com tab em `.gd`; LF em todos os arquivos (`.editorconfig`).
- Commits pequenos e coesos; PRs para `main` passam pelo CI.
