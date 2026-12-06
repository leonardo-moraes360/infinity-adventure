#!/usr/bin/env python3
"""Gera as trilhas musicais do Infinity Adventure pela API local do ACE-Step 1.5.

Segue design/gdd/som.md §3.1, §3.2, §3.8 e §3.10 + direção dieselpunk degradada
(Opção A aprovada em 2026-12-06: folk industrial degradado com guitarra resonator,
guitarra elétrica eventual, bateria seca abafada, harmônio gasto e textura de fita).

Só usa a biblioteca padrão do Python (+ `sox` para conversão OGG via tools/audio/posproc.py).
O ACE-Step roda fora do repositório (~/workspace/pessoal/ACE-Step-1.5); este script
conversa com a API HTTP dele.

Antes de rodar, suba a API (porta 8001 por padrão):
    cd ~/workspace/pessoal/ACE-Step-1.5 && uv run acestep-api

Uso:
    python3 tools/audio/musica.py                                # gera as trilhas que faltam
    python3 tools/audio/musica.py vila_dia taverna               # só os ids pedidos
    python3 tools/audio/musica.py --forcar vila_dia              # regera mesmo se existir
    python3 tools/audio/musica.py --listar                       # mostra as 17 trilhas e sai
    python3 tools/audio/musica.py --modelo acestep-v15-xl-sft --passos 48

Variáveis de ambiente:
    ACESTEP_URL      endereço da API (padrão http://127.0.0.1:8001)
    ACESTEP_API_KEY  chave, se a API foi iniciada com uma
    ACESTEP_MODELO   modelo DiT padrão (ex.: acestep-v15-xl-sft)

Saída:
    assets/audio/musica/<id>.ogg        trilha normalizada (-18 LUFS-I)
    assets/audio/musica_manifest.json   catálogo lido pelo autoload Musica
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "musica"
MANIFEST = ROOT / "assets" / "audio" / "musica_manifest.json"

sys.path.insert(0, str(Path(__file__).resolve().parent))
import posproc  # noqa: E402

URL_PADRAO = "http://127.0.0.1:8001"
INTERVALO_CONSULTA = 2.5  # segundos entre consultas de status
TEMPO_MAXIMO = 20 * 60  # desiste de uma trilha depois disso
ALVO_LUFS = -18.0
CROSSFADE_LOOP_S = 2.5

# Estilo global (Opção A — dieselpunk pós-guerra degradado / folk industrial).
ESTILO = (
    "gritty dieselpunk post-war folk soundtrack, instrumental, no vocals, "
    "degraded dusty analog tape texture, subtle tape saturation and grit, "
    "weathered acoustic and electric instruments, sparse rusty metallic percussion, "
    "muted and worn out, seamless loop"
)

ESTILO_JINGLE = (
    "gritty dieselpunk post-war folk soundtrack, instrumental, no vocals, "
    "degraded dusty analog tape texture, subtle tape saturation, "
    "weathered instruments, clean resonant ending"
)

# ---------------------------------------------------------------------------
# 17 trilhas de design/gdd/som.md §3.10 + MusicDirector (src/shared/music_director.gd).
# Prompts em inglês sem BPM/tom no texto (vão nos metadados dedicados).

TRILHAS: list[dict] = [
    {
        "id": "menu",
        "zona": "menu",
        "periodo": "qualquer",
        "modo": "menu",
        "guerra": "gradiente",
        "prompt": (
            "solemn post-war main theme, dusty resonator guitar opening then slow bowed cello, "
            "weathered reed harmonium, occasional warm overdriven electric guitar swells, "
            "distant muffled marching snare and muted brass horn, nostalgic and weary"
        ),
        "duracao": 90, "bpm": 72, "tom": "D minor", "compasso": "4", "seed": 1111, "loop": True,
    },
    {
        "id": "vila_dia",
        "zona": "Vila de Pedravale",
        "periodo": "dia",
        "modo": "exploracao",
        "guerra": "90/10",
        "prompt": (
            "post-war survivor village theme, dusty resonator acoustic guitar and occasional warm "
            "overdriven electric guitar notes, weathered reed harmonium, dry muffled brushed snare "
            "drum and subtle rusty iron scrap percussion, low bowed cello, tired grounded frontier "
            "town mood, dark industrial folk"
        ),
        "duracao": 120, "bpm": 88, "tom": "D minor", "compasso": "4", "seed": 1211, "loop": True,
    },
    {
        "id": "vila_noite",
        "zona": "Vila de Pedravale",
        "periodo": "noite",
        "modo": "exploracao",
        "guerra": "90/10",
        "prompt": (
            "quiet night post-war village theme, sparse dusty acoustic resonator guitar picking, "
            "soft wheezing reed harmonium drone, faint warm clean electric guitar harmonics, "
            "very sparse low cello, distant soft iron rattle, safe and exhausted lullaby"
        ),
        "duracao": 120, "bpm": 64, "tom": "E minor", "compasso": "3", "seed": 1311, "loop": True,
    },
    {
        "id": "taverna",
        "zona": "Taverna de Pedravale",
        "periodo": "qualquer",
        "modo": "interior",
        "guerra": "90/10",
        "prompt": (
            "rowdy gritty dieselpunk tavern jig, raspy fiddle, hurdy-gurdy, dusty resonator guitar "
            "strumming, driving stomping drum kit with dry snare and tambourine, weathered accordion, "
            "lively worn-out working class folk dance"
        ),
        "duracao": 90, "bpm": 118, "tom": "D major", "compasso": "6", "seed": 1411, "loop": True,
    },
    {
        "id": "campos_rio",
        "zona": "Campos e Rio Claro",
        "periodo": "dia",
        "modo": "exploracao",
        "guerra": "90/10",
        "prompt": (
            "weathered pastoral frontier fields theme, dusty acoustic guitar arpeggios, warm clean "
            "slide electric guitar swells, soft cello and gentle reed harmonium, light brushed snare "
            "pulse, open dusty sky, calm and quietly resilient"
        ),
        "duracao": 120, "bpm": 84, "tom": "F major", "compasso": "4", "seed": 1511, "loop": True,
    },
    {
        "id": "orla_raizes",
        "zona": "Orla das Raízes",
        "periodo": "dia",
        "modo": "exploracao",
        "guerra": "75/25",
        "prompt": (
            "gritty forest edge exploration theme, nylon and resonator guitar arpeggios, low bowed "
            "cello, dry muffled snare and hollow wooden clicks, subtle rusty metallic chimes, "
            "sparse gritty electric guitar echoes, curious and wary"
        ),
        "duracao": 120, "bpm": 88, "tom": "A minor", "compasso": "4", "seed": 1611, "loop": True,
    },
    {
        "id": "floresta_bruxas",
        "zona": "Floresta das Bruxas",
        "periodo": "dia",
        "modo": "exploracao",
        "guerra": "60/40",
        "prompt": (
            "melodic dark folk forest exploration theme, rich rhythmic low bowed cello ostinato, "
            "dusty fingerpicked resonator guitar, warm hurdy-gurdy drone, subtle dry frame drum "
            "and muffled marching snare, occasional gritty overdriven electric guitar swells, "
            "distant muted horn, mysterious and tense"
        ),
        "duracao": 120, "bpm": 78, "tom": "E minor", "compasso": "4", "seed": 1712, "loop": True,
    },
    {
        "id": "floresta_bruxas_noite",
        "zona": "Floresta das Bruxas",
        "periodo": "noite",
        "modo": "exploracao",
        "guerra": "60/40",
        "prompt": (
            "eerie night dark dieselpunk forest theme, bowed metal and psaltery textures, distant "
            "breathy wordless hum, low wheezing harmonium drone, sparse eerie clean electric guitar "
            "notes with analog delay, very sparse, cold shadows"
        ),
        "duracao": 120, "bpm": 60, "tom": "E minor", "compasso": "4", "seed": 1811, "loop": True,
    },
    {
        "id": "clareira_lua",
        "zona": "Clareira da Lua",
        "periodo": "qualquer",
        "modo": "exploracao",
        "guerra": "60/40",
        "prompt": (
            "ancient ruined ritual circle theme, haunting breathy low wood flute, slow heartbeat "
            "frame drum, weathered harmonium and subtle wordless choir pads, sparse glassy electric "
            "guitar harmonics, hypnotic and solemn"
        ),
        "duracao": 90, "bpm": 70, "tom": "D dorian", "compasso": "4", "seed": 1911, "loop": True,
    },
    {
        "id": "pinheiral_cinzas",
        "zona": "Pinheiral das Cinzas",
        "periodo": "qualquer",
        "modo": "exploracao",
        "guerra": "40/60",
        "prompt": (
            "desolate burned forest trench aftermath theme, heavy low bowed cello, wheezing reed "
            "harmonium drone, slow muffled war snare drum, sparse struck iron plates and distant "
            "industrial clanks, gritty slow overdriven electric guitar chords, grief and ash"
        ),
        "duracao": 120, "bpm": 62, "tom": "C minor", "compasso": "4", "seed": 2011, "loop": True,
    },
    {
        "id": "colinas_mirante",
        "zona": "Colinas do Norte",
        "periodo": "qualquer",
        "modo": "exploracao",
        "guerra": "40/60",
        "prompt": (
            "rugged highland hills and war lookout theme, gritty low drone, steady muffled marching "
            "drums and iron anvil hits, dusty resonator guitar and gritty electric guitar riff, "
            "distant weathered brass bugle echo, windswept industrial folk"
        ),
        "duracao": 120, "bpm": 96, "tom": "B minor", "compasso": "4", "seed": 2111, "loop": True,
    },
    {
        "id": "combate_campos",
        "zona": "combate oeste",
        "periodo": "qualquer",
        "modo": "combate",
        "guerra": "90/10",
        "prompt": (
            "urgent dieselpunk skirmish battle theme, driving dry drum kit and frame drums, gritty "
            "overdriven electric guitar rhythm, aggressive staccato fiddle and cello, short muted "
            "brass stabs, raw and grounded"
        ),
        "duracao": 90, "bpm": 140, "tom": "D minor", "compasso": "4", "seed": 2211, "loop": True,
    },
    {
        "id": "combate_leste",
        "zona": "combate floresta/leste",
        "periodo": "qualquer",
        "modo": "combate",
        "guerra": "40/60",
        "prompt": (
            "brutal trench warfare combat theme, pounding war drums and tight military snare, heavy "
            "gritty distorted electric guitar chugs, aggressive staccato low strings, clanking "
            "metallic percussion hits, fierce low brass horns"
        ),
        "duracao": 90, "bpm": 150, "tom": "E minor", "compasso": "4", "seed": 2311, "loop": True,
    },
    {
        "id": "chefe_cinzento",
        "zona": "O Cinzento",
        "periodo": "qualquer",
        "modo": "chefe",
        "guerra": "40/60",
        "prompt": (
            "epic grim dieselpunk boss battle theme, thunderous timpani and industrial war drums, "
            "heavy overdriven electric guitar and low brass, dissonant bowed strings, clanking heavy "
            "iron chains and anvil impacts, relentless and terrifying"
        ),
        "duracao": 120, "bpm": 138, "tom": "C minor", "compasso": "4", "seed": 2411, "loop": True,
    },
    {
        "id": "vitoria",
        "zona": "jingle de vitória",
        "periodo": "qualquer",
        "modo": "stinger",
        "guerra": "—",
        "prompt": (
            "short weary victory fanfare, weathered brass trumpets, dry snare roll and warm "
            "overdriven electric guitar swell, resolving on a tired dignified major chord"
        ),
        "duracao": 12, "bpm": 116, "tom": "C major", "compasso": "4", "seed": 2511, "loop": False,
    },
    {
        "id": "derrota",
        "zona": "jingle de morte",
        "periodo": "qualquer",
        "modo": "stinger",
        "guerra": "—",
        "prompt": (
            "short dark defeat motif, mournful bowed solo cello, dusty resonator guitar note, "
            "single rusty iron bell toll, fading into tape hiss"
        ),
        "duracao": 12, "bpm": 64, "tom": "A minor", "compasso": "4", "seed": 2611, "loop": False,
    },
    {
        "id": "evolucao",
        "zona": "jingle de evolução de classe",
        "periodo": "qualquer",
        "modo": "stinger",
        "guerra": "—",
        "prompt": (
            "short rising triumphant post-war motif, warm bowed strings and harmonium swell, "
            "clear brass horn call, clean electric guitar shimmer, hopeful and resolute"
        ),
        "duracao": 15, "bpm": 90, "tom": "D major", "compasso": "4", "seed": 2711, "loop": False,
    },
]


# ---------------------------------------------------------------------------
# Cliente HTTP


class ErroApi(RuntimeError):
    pass


def _pedido(
    base: str,
    caminho: str,
    corpo: dict | None = None,
    chave: str | None = None,
    tempo: float = 60.0,
) -> bytes:
    url = base.rstrip("/") + caminho
    dados = None
    cabecalhos = {}
    if corpo is not None:
        dados = json.dumps(corpo).encode("utf-8")
        cabecalhos["Content-Type"] = "application/json"
    if chave:
        cabecalhos["Authorization"] = f"Bearer {chave}"
    req = urllib.request.Request(url, data=dados, headers=cabecalhos)
    try:
        with urllib.request.urlopen(req, timeout=tempo) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        detalhe = e.read().decode("utf-8", "replace")[:300]
        raise ErroApi(f"{caminho}: HTTP {e.code} {detalhe}") from e
    except urllib.error.URLError as e:
        raise ErroApi(f"não consegui falar com {url}: {e.reason}") from e


def _json(base: str, caminho: str, corpo: dict | None = None, chave: str | None = None):
    bruto = _pedido(base, caminho, corpo, chave)
    resp = json.loads(bruto)
    if isinstance(resp, dict) and resp.get("error"):
        raise ErroApi(f"{caminho}: {resp['error']}")
    return resp.get("data", resp) if isinstance(resp, dict) else resp


def checar_api(base: str, chave: str | None) -> None:
    try:
        _json(base, "/health", chave=chave)
    except ErroApi as e:
        sys.exit(
            f"API do ACE-Step indisponível ({e}).\n"
            "Suba com: cd ~/workspace/pessoal/ACE-Step-1.5 && uv run acestep-api"
        )


def gerar(
    base: str, chave: str | None, t: dict, modelo: str | None, passos: int
) -> tuple[bytes, dict]:
    estilo = ESTILO if t["loop"] else ESTILO_JINGLE
    corpo: dict = {
        "prompt": f"{t['prompt']}, {estilo}",
        "lyrics": "[Instrumental]",
        "thinking": True,
        "audio_duration": t["duracao"],
        "bpm": t["bpm"],
        "key_scale": t["tom"],
        "time_signature": t["compasso"],
        "use_random_seed": False,
        "seed": t["seed"],
        "batch_size": 1,
        "inference_steps": passos,
        "audio_format": "wav",
    }
    if modelo:
        corpo["model"] = modelo
    tarefa = _json(base, "/release_task", corpo, chave)
    task_id = tarefa["task_id"]

    inicio = time.monotonic()
    while True:
        if time.monotonic() - inicio > TEMPO_MAXIMO:
            raise ErroApi(f"{t['id']}: passou de {TEMPO_MAXIMO // 60} min sem terminar")
        time.sleep(INTERVALO_CONSULTA)
        itens = _json(base, "/query_result", {"task_id_list": [task_id]}, chave)
        item = itens[0] if itens else {}
        status = item.get("status")
        if status == 2:
            raise ErroApi(f"{t['id']}: geração falhou: {item.get('result') or item}")
        if status == 1:
            break

    resultados = item.get("result") or "[]"
    if isinstance(resultados, str):
        resultados = json.loads(resultados)
    if not resultados or not resultados[0].get("file"):
        raise ErroApi(f"{t['id']}: resposta sem arquivo: {resultados}")
    r = resultados[0]
    audio = _pedido(base, r["file"], chave=chave, tempo=300.0)
    return audio, r


# ---------------------------------------------------------------------------
# Arquivos & pós-processamento


def salvar(t: dict, wav_bytes: bytes, out_dir: Path = OUT) -> tuple[Path, dict]:
    out_dir.mkdir(parents=True, exist_ok=True)
    ext = "ogg" if shutil.which("sox") else "wav"
    destino = out_dir / f"{t['id']}.{ext}"
    with tempfile.TemporaryDirectory() as td:
        bruto = Path(td) / f"{t['id']}_raw.wav"
        bruto.write_bytes(wav_bytes)
        stats = posproc.process_track(
            bruto,
            destino,
            target_lufs=ALVO_LUFS,
            peak_ceiling_db=-1.0,
            loop=bool(t["loop"]),
            crossfade_s=CROSSFADE_LOOP_S,
        )
    return destino, stats


def arquivo_existente(tid: str, out_dir: Path = OUT) -> Path | None:
    for ext in ("ogg", "wav"):
        p = out_dir / f"{tid}.{ext}"
        if p.exists():
            return p
    return None


def ler_manifest() -> dict:
    if MANIFEST.exists():
        return json.loads(MANIFEST.read_text(encoding="utf-8"))
    return {"versao": 2, "alvo_lufs": ALVO_LUFS, "musica": {}}


def gravar_manifest(m: dict) -> None:
    m["versao"] = 2
    m["alvo_lufs"] = ALVO_LUFS
    m["musica"] = dict(sorted(m["musica"].items()))
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(json.dumps(m, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ids", nargs="*", help="ids das trilhas (padrão: todas)")
    ap.add_argument("--forcar", action="store_true", help="regera mesmo se o arquivo existir")
    ap.add_argument("--listar", action="store_true", help="lista as 17 trilhas e sai")
    ap.add_argument(
        "--modelo",
        default=os.environ.get("ACESTEP_MODELO"),
        help="DiT a usar (ex.: acestep-v15-xl-sft); padrão: o da API",
    )
    ap.add_argument(
        "--passos",
        type=int,
        default=48,
        help="inference_steps (turbo: 8; sft/xl-sft/base: 32 a 64; padrão 48)",
    )
    ap.add_argument("--url", default=os.environ.get("ACESTEP_URL", URL_PADRAO))
    ap.add_argument("--saida", type=Path, default=OUT, help="diretório de saída (padrão assets/audio/musica)")
    ap.add_argument("--sem-manifest", action="store_true", help="não grava musica_manifest.json (útil em spikes)")
    args = ap.parse_args()

    por_id = {t["id"]: t for t in TRILHAS}
    if args.listar:
        for t in TRILHAS:
            existe = "ok" if arquivo_existente(t["id"], args.saida) else "--"
            loop_s = "loop" if t["loop"] else "once"
            print(
                f"[{existe}] {t['id']:22} {t['duracao']:>4}s {t['bpm']:>3} bpm  "
                f"{t['tom']:9} {loop_s:4}  ({t['guerra']:>5})  {t['zona']}"
            )
        return

    desconhecidos = [i for i in args.ids if i not in por_id]
    if desconhecidos:
        sys.exit(f"ids desconhecidos: {', '.join(desconhecidos)} (veja --listar)")
    alvo = [por_id[i] for i in args.ids] if args.ids else TRILHAS
    if not args.forcar:
        alvo = [t for t in alvo if not arquivo_existente(t["id"], args.saida)]
    if not alvo:
        print("Nada a gerar (use --forcar para regerar).")
        return

    chave = os.environ.get("ACESTEP_API_KEY")
    checar_api(args.url, chave)
    manifest = ler_manifest() if not args.sem_manifest else {}

    falhas = 0
    for n, t in enumerate(alvo, 1):
        print(f"[{n}/{len(alvo)}] {t['id']} ({t['duracao']}s, passos={args.passos})...", flush=True)
        inicio = time.monotonic()
        try:
            wav, info = gerar(args.url, chave, t, args.modelo, args.passos)
        except ErroApi as e:
            print(f"  falhou: {e}", file=sys.stderr)
            falhas += 1
            continue
        for antigo in (args.saida / f"{t['id']}.ogg", args.saida / f"{t['id']}.wav"):
            antigo.unlink(missing_ok=True)
        destino, stats = salvar(t, wav, out_dir=args.saida)
        lufs = stats["after"]["lufs_i"]
        pico = stats["after"]["peak_dbfs"]
        if not args.sem_manifest:
            rel = destino.resolve().relative_to(ROOT.resolve()).as_posix()
            manifest["musica"][t["id"]] = {
                "arquivo": "res://" + rel,
                "zona": t["zona"],
                "periodo": t["periodo"],
                "modo": t["modo"],
                "guerra": t["guerra"],
                "loop": t["loop"],
                "duracao": stats["after"]["duration_s"],
                "bpm": t["bpm"],
                "tom": t["tom"],
                "compasso": t["compasso"],
                "seed": t["seed"],
                "lufs_i": lufs,
                "peak_dbfs": pico,
                "modelo": info.get("dit_model") or args.modelo or "",
                "lm": info.get("lm_model") or "",
                "prompt": t["prompt"],
            }
            gravar_manifest(manifest)
        print(
            f"  {destino} em {time.monotonic() - inicio:.0f}s "
            f"(LUFS-I={lufs}, pico={pico} dBFS)"
        )

    if falhas:
        sys.exit(f"{falhas} trilha(s) falharam.")


if __name__ == "__main__":
    main()
