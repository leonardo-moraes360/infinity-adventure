# ADR 0002 — Persistência no servidor

- **Status:** aceito (decisões 1 a 4 e escopo confirmados pelo Leonardo em 2026-12-03)
- **Data:** 2026-12-03
- **Relacionado:** ADR 0001 (stack), `docs/design/sistemas-de-personagem.md` (fundação 2)

## Contexto

Hoje o personagem some ao desconectar e não existe conta: o servidor identifica jogadores
só pelo peer id do ENet. Quase todos os sistemas aprovados (inventário, drop com reserva,
equipamento, skills, ofícios, pets) precisam de estado durável e de operações de item que
não dupliquem nem percam itens.

Requisitos:

- Só o servidor grava; o cliente nunca envia estado para ser salvo, só intenções.
- Operações de item e de moeda (pegar, mover, trocar, craftar, consertar) são atômicas.
- Funciona no servidor dedicado headless (Linux, sem GPU) e no listen server do modo solo.
- Esquema evolui com o jogo sem apagar personagens.

## Opções consideradas

### Armazenamento

| Opção | Prós | Contras |
|---|---|---|
| **SQLite via addon godot-sqlite (GDExtension, MIT)** | Transações ACID, `BEGIN IMMEDIATE`/`COMMIT`; consultas; um arquivo só; WAL aguenta escrita frequente | Binário nativo por plataforma no repo |
| Arquivos JSON por conta, escrita atômica (temporário + rename) | Zero dependência; legível | Atomicidade só dentro de um arquivo; troca entre dois jogadores exige journal próprio; sem consultas |
| Postgres externo | Escala, backups maduros | Serviço a mais para operar; Godot sem driver nativo; exagero para a fase atual |

### Identidade

| Opção | Prós | Contras |
|---|---|---|
| **Conta com nome + senha (hash PBKDF2-HMAC-SHA256 no servidor)** | Personagem preso a alguém; base para vários personagens por conta | Senha trafega em claro no ENet até ligar DTLS |
| Só nome do personagem | Simples | Qualquer um entra no personagem de outro; só serve para desenvolvimento |

## Decisão

1. **SQLite** através do addon godot-sqlite, isolado atrás de `Store`
   (`src/server/persistence/store.gd`). Nenhum outro código fala SQL; trocar o backend depois
   afeta só essa camada.
2. **Contas com nome e senha.** Senha guardada como PBKDF2-HMAC-SHA256 (600 000 iterações,
   recomendação OWASP) com sal aleatório de 16 bytes por conta e o número de iterações gravado
   junto ao hash (para poder subir depois). O hash roda no `WorkerThreadPool` para não travar
   o servidor (~0,5 s). Personagens pertencem a uma conta (um por conta por enquanto).
   - A conta é criada no primeiro login com um nome livre (cadastro implícito).
   - Nome: 3 a 16 letras, números ou `_`, único sem diferenciar maiúsculas. Senha: 6 a 72.
   - Recusa conta já em jogo; 5 tentativas erradas ou 60 s sem entrar desconectam o peer.
   - Modo solo (listen server): o jogador do próprio processo entra direto na conta `solo`
     (ou `--account=`), sem senha; se ela não existe, é criada com um hash aleatório, de modo
     que ninguém entra nela pela rede.
   - O personagem só é criado no `World` depois do login (`Session.authenticated`).
3. **Local:** `user://server/world.db` por padrão; a flag `--data-dir=<caminho>` sobrepõe
   (servidor dedicado, container com volume). O listen server do modo solo usa o mesmo código.
4. **Quando grava:**
   - Imediato, numa transação: tudo que muda item, ouro, XP, ranks de skill, nível de ofício.
   - Periódico (a cada 30 s) e ao desconectar: posição, vida, mana, estamina.
   - Ao desligar o servidor: salva todos os conectados antes de fechar o banco.
5. **Transações de item:** cada operação abre `BEGIN IMMEDIATE`, valida o estado *lido do
   banco* (não só do cache em memória), aplica e faz `COMMIT`; só depois do commit o servidor
   replica o resultado. Falha = `ROLLBACK` e o cliente recebe a recusa.
6. **Esquema versionado:** tabela `schema_version`; migrações numeradas em código, aplicadas
   em ordem na abertura, cada uma numa transação. Nunca editar uma migração já publicada.
7. **WAL ligado** (`PRAGMA journal_mode=WAL`, `synchronous=NORMAL`) e `foreign_keys=ON`.

### Esquema inicial (migração 1)

```sql
CREATE TABLE account (
  id            INTEGER PRIMARY KEY,
  name          TEXT NOT NULL UNIQUE COLLATE NOCASE,
  pass_hash     BLOB NOT NULL,
  pass_salt     BLOB NOT NULL,
  pass_iter     INTEGER NOT NULL,
  created_at    INTEGER NOT NULL
);

CREATE TABLE character (
  id            INTEGER PRIMARY KEY,
  account_id    INTEGER NOT NULL REFERENCES account(id),
  name          TEXT NOT NULL UNIQUE COLLATE NOCASE,
  class_id      INTEGER NOT NULL,
  level         INTEGER NOT NULL,
  xp            INTEGER NOT NULL,
  hp            REAL NOT NULL,
  mana          REAL NOT NULL,
  stamina       REAL NOT NULL,
  pos_x         REAL NOT NULL,
  pos_z         REAL NOT NULL,
  potions_json  TEXT NOT NULL,   -- temporário; vira itens no PR do modelo de item
  updated_at    INTEGER NOT NULL
);
```

### Itens (migração 2)

Tabela `item (id, character_id, container, slot, def, qty, data_json, created_at)`: o `id`
é o uid da instância. `container` = `inv` (baús e equipamento virão como outros valores).
`Store.write_slots` grava só os slots que mudaram, dentro da transação da operação; se
falhar, o servidor volta o inventário para o estado anterior. A migração converte o antigo
`potions_json` em itens nos slots 0 a 2 e remove a coluna.

Itens no chão (D3) não vão ao banco: ao largar, a linha sai do inventário na mesma transação;
ao pegar, entra como linha nova (uid novo). Um reinício do servidor apaga o que estava no chão.

## Consequências

- Primeira dependência binária do projeto: godot-sqlite **v4.9** (feito para Godot 4.7.1,
  SQLite 3.51.0, MIT), baixado de `github.com/2shady4u/godot-sqlite/releases/tag/v4.9`
  (`addons.zip`, sha256 `95e91b72…7c2cb0`). Mantidos só os binários desktop (Linux x86_64,
  Windows x86_64, macOS), ~20 MB; Android, iOS e Web foram retirados do `.gdextension`.
  Atualizar = baixar a release nova, repetir o recorte e registrar aqui.
- Nada de estado de jogo sai do `Store` em JSON exceto `potions_json`, que some quando as
  poções virarem itens.
- Fluxo de entrada muda: o cliente envia nome e senha logo após conectar (painel de login, ou
  `--account=`/`--password=` em testes); o servidor só cria o `Player` depois de autenticar.
- Gravação imediata usa o sinal `CharacterStats.progressed` (XP, nível, classe, poções),
  agrupado no fim do frame. Se o processo morrer sem fechar, perde-se no máximo 30 s de
  posição e recursos.
- Se o banco não abre, o servidor encerra em vez de rodar sem gravar.
- **Segurança:** ENet não criptografa. Até um PR próprio ligar DTLS
  (`ENetMultiplayerPeer` com `dtls_server_setup`/`dtls_client_setup`), não expor o servidor
  fora de rede confiável.
- Backup = copiar `world.db` com o servidor parado, ou `VACUUM INTO` com ele rodando.
- Escala: um arquivo SQLite atende uma instância de servidor. Vários processos de zona
  gravando no mesmo mundo exigiriam migrar para um banco servidor (fora do escopo).
