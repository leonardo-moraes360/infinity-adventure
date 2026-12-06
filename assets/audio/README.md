# Áudio do Infinity Adventure

Todos os efeitos desta pasta são **gerados por código** em `tools/audio/sfx.py` (síntese
procedural, só biblioteca padrão do Python; o `sox` converte os ambientes em OGG). Não há
gravações nem áudio de terceiros ou de outros jogos. Para regenerar:

```bash
python3 tools/audio/sfx.py            # tudo
python3 tools/audio/sfx.py lobo_uivo  # só alguns ids
```

Cada som tem seed fixa: rodar de novo gera os mesmos arquivos. Para mudar um som, edite a
receita no script e regenere; não edite os WAV à mão.

## Licença

Gerados para o projeto, sob a mesma licença do repositório. Se um dia entrar áudio de fonte
externa (só CC0), ele vai listado aqui com autor, link e licença.

## Contrato (áudio ↔ código)

O jogo lê `res://assets/audio/sfx_manifest.json`:

```json
{
  "versao": 1,
  "sfx": {
    "golpe_espada": {
      "categoria": "jogador",
      "arquivos": ["res://assets/audio/sfx/jogador/golpe_espada_01.wav", "..."],
      "volume_db": -6.0,
      "pitch_var": 0.06
    }
  },
  "amb": {
    "amb_floresta": { "arquivo": "res://assets/audio/amb/amb_floresta.ogg", "volume_db": -12.0, "loop": true }
  }
}
```

- Ao tocar um id, sorteie um dos `arquivos` e use `pitch_scale = 1 ± pitch_var` para não soar repetido.
- `volume_db` é o nível sugerido; o balanço final é no jogo (barramentos `SFX`, `Ambiente`, `UI`).
- Ambientes são OGG mono com loop sem emenda: ligue `AudioStreamOggVorbis.loop = true`
  (ou a opção *Loop* no import).
- Formato: mono, 44,1 kHz, 16 bits, pico em -1 dBFS (ambientes em -2 dBFS).

## Como o jogo toca

O autoload `Sfx` (`src/autoload/sfx.gd`) lê o manifesto e cria os barramentos `SFX`,
`Ambiente` e `UI` se ainda não existirem. Ele só age onde há visual
(`World.visuals_enabled()`), então o servidor dedicado não toca nada.

```gdscript
Sfx.play(&"golpe_espada", position)   # posicional (ouvinte no jogador, virado como a câmera)
Sfx.play(&"level_up")                 # sem posição: interface / só o jogador local
Sfx.set_ambience(&"amb_floresta")     # crossfade de 2 s
Sfx.attach_loop(no, &"lanterna_crepitar", posicao)
```

Sons que dependem de regra do servidor (ação recusada, ataque sem alvo, poção sem
estoque) chegam ao dono do personagem por `Player.cue()` → RPC `rpc_cue`. O resto é
deduzido no cliente do estado replicado (vida, nível, XP, classe, poções, `attack_seq`,
`aggro` do lobo).

## Ids e onde tocar

| Id | Quando |
| --- | --- |
| `passo_grama`, `passo_folhas`, `passo_terra`, `passo_pedra`, `passo_agua` | passo do jogador, conforme o tile sob os pés (som §3.7); `foley_placa` / `foley_tecido` a cada 2 passos |
| `golpe_espada` | ataque do Vagante e do Guerreiro |
| `disparo_flecha` | ataque do Arqueiro |
| `magia_fogo` / `magia_luz` / `magia_sombra` | ataque do Mago / Curador / Invocador |
| `ataque_acerto` | acerto confirmado em alvo sem material próprio |
| `acerto_pelo` / `acerto_carne` | acerto confirmado por material do alvo (lobo, urso, javali / coelho, veado); volume e altura pelo peso |
| `acerto_grave` | camada grave do acerto: peso ≥ 0,25 da vida do alvo ou Brecha/Trinca |
| `abate_confirma` | só para quem deu o golpe final |
| `antecipa_contundente` / `ataque_contundente` | antecipação (preparo do fecho) e swing do porrete |
| `lobo_aviso` | aviso no início do preparo da mordida (prioridade 0 se mira você); cortado no cancelamento |
| `ataque_erro` | ataque sem alvo ao alcance |
| `dano_jogador` | jogador levou dano |
| `morte_jogador` | jogador caiu |
| `retorno_vila` | respawn na vila |
| `lobo_uivo` | lobo ocioso, de vez em quando (posicional, longe) |
| `lobo_rosnado` | lobo escolheu um alvo |
| `lobo_mordida` | ataque do lobo |
| `lobo_dano` | lobo levou dano |
| `lobo_morte` | lobo morreu |
| `pocao_beber` | poção usada (teclas 1-3) |
| `pocao_vazia` | tentou usar poção sem ter |
| `item_drop` | lobo deixou cair item |
| `xp_ganho` | ganhou XP sem subir de nível |
| `level_up` | subiu de nível |
| `classe_escolhida` | evoluiu de classe com o Mestre |
| `ui_clique`, `ui_abrir`, `ui_fechar` | botões e diálogo do Mestre de Classes |
| `ui_erro` | ação recusada (fora de alcance, sem recurso) |
| `ui_notificacao` | aviso no HUD |
| `amb_vila`, `amb_floresta` | ambiente por região (crossfade ao trocar) |
| `lanterna_crepitar`, `poco_agua` | loops posicionais nas lanternas e no poço |

## Música (ACE-Step 1.5)

As trilhas em `assets/audio/musica/` são geradas por `tools/audio/musica.py`, que chama a
API local do [ACE-Step 1.5](https://github.com/ACE-Music/ACE-Step-1.5) (código e pesos sob
licença MIT). O ACE-Step fica fora do repositório. Para gerar:

```bash
cd ~/workspace/pessoal/ACE-Step-1.5 && uv run acestep-api   # em outro terminal
python3 tools/audio/musica.py --listar
python3 tools/audio/musica.py                               # gera o que falta
python3 tools/audio/musica.py --forcar --modelo acestep-v15-xl-sft --passos 50 chefe
```

Cada trilha tem prompt, BPM, tom e seed fixos no script. O catálogo fica em
`res://assets/audio/musica_manifest.json` (`versao`, `musica.<id>` com `arquivo`, `zona`,
`loop`, `bpm`, `seed`, `modelo` e `prompt`). A seed reproduz a ideia, não os bytes: o
resultado muda com o modelo e a GPU. Para mudar uma trilha, edite a receita e regere.

## Manifesto v2 (som.md §3.4, §3.8)

Cada id pode ter `vol_var` (dB, padrão 1,5), `sem_repetir` (saco por id), `prioridade` 0–4,
`max_instancias` (padrão 4) e `min_gap` (s, por fonte). Barramentos: `Master` ← `Musica`,
`Ambiente`, `SFX` (← `SFX_Local`, `SFX_Outros`), `UI`. Prioridade 0 abaixa `Musica` e
`SFX_Outros` em −4 dB por 0,5 s e nunca perde a voz.
