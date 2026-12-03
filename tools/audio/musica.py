#!/usr/bin/env python3
"""Gera as trilhas musicais do Infinity Adventure pela API local do ACE-Step 1.5.

Só usa a biblioteca padrão do Python (e o `sox`, opcional, para converter em OGG).
O ACE-Step roda fora do repositório (~/workspace/pessoal/ACE-Step-1.5); este script
só conversa com a API HTTP dele.

Antes de rodar, suba a API (porta 8001 por padrão):
    cd ~/workspace/pessoal/ACE-Step-1.5 && uv run acestep-api

Uso:
    python3 tools/audio/musica.py                  # gera as trilhas que ainda não existem
    python3 tools/audio/musica.py vila taverna     # só os ids pedidos
    python3 tools/audio/musica.py --forcar vila    # regera mesmo se o arquivo existir
    python3 tools/audio/musica.py --listar         # mostra as trilhas e sai
    python3 tools/audio/musica.py --modelo acestep-v15-xl-sft --passos 50

Variáveis de ambiente:
    ACESTEP_URL      endereço da API (padrão http://127.0.0.1:8001)
    ACESTEP_API_KEY  chave, se a API foi iniciada com uma

Saída:
    assets/audio/musica/<id>.ogg        trilha (WAV se não houver sox)
    assets/audio/musica_manifest.json   catálogo lido pelo jogo

Cada trilha tem seed fixa e o manifest guarda seed, modelo e prompt. O resultado
depende do modelo e da GPU, então "mesma seed" reproduz a ideia, não os bytes.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "musica"
MANIFEST = ROOT / "assets" / "audio" / "musica_manifest.json"

URL_PADRAO = "http://127.0.0.1:8001"
INTERVALO_CONSULTA = 3.0  # segundos entre consultas de status
TEMPO_MAXIMO = 20 * 60  # desiste de uma trilha depois disso

# Estilo comum a todas as faixas, para a trilha soar como um só jogo.
ESTILO = (
    "medieval fantasy video game soundtrack, instrumental, no vocals, "
    "acoustic period instruments, warm analog recording, seamless loop"
)

# ---------------------------------------------------------------------------
# Trilhas. Zonas seguem docs/design/regiao-inicial.md.
# prompt: descrição em inglês (o modelo entende melhor); o resto vai como metadado.

TRILHAS: list[dict] = [
    {
        "id": "menu",
        "zona": "menu",
        "prompt": "slow heroic main theme, solo lute intro then soft strings and french horn, "
        "nostalgic and adventurous",
        "duracao": 90, "bpm": 76, "tom": "D minor", "compasso": "4", "seed": 1101, "loop": True,
    },
    {
        "id": "vila_pedravale",
        "zona": "Vila de Pedravale",
        "prompt": "peaceful village theme, lute, recorder, hand drum, light fiddle, "
        "cheerful and cozy, morning market",
        "duracao": 120, "bpm": 96, "tom": "G major", "compasso": "3", "seed": 1201, "loop": True,
    },
    {
        "id": "taverna",
        "zona": "Taverna de Pedravale",
        "prompt": "lively tavern jig, fiddle, hurdy-gurdy, bodhran, tambourine, "
        "warm crowd ambience, dance tune",
        "duracao": 90, "bpm": 120, "tom": "D major", "compasso": "6", "seed": 1301, "loop": True,
    },
    {
        "id": "campos_rio",
        "zona": "Campos, moinho e Rio Claro",
        "prompt": "pastoral fields theme, harp, wooden flute, soft strings, flowing river, "
        "open sky, calm and hopeful",
        "duracao": 120, "bpm": 84, "tom": "F major", "compasso": "4", "seed": 1401, "loop": True,
    },
    {
        "id": "orla_mata",
        "zona": "Orla da Mata",
        "prompt": "forest edge exploration theme, nylon guitar arpeggios, flute, light percussion, "
        "curious and gentle, birdsong mood",
        "duracao": 120, "bpm": 90, "tom": "A minor", "compasso": "4", "seed": 1501, "loop": True,
    },
    {
        "id": "mata_lobos",
        "zona": "Mata dos Lobos",
        "prompt": "dark forest theme, low cello ostinato, frame drum, distant horn, "
        "tense and mysterious, wolves lurking",
        "duracao": 120, "bpm": 80, "tom": "E minor", "compasso": "4", "seed": 1601, "loop": True,
    },
    {
        "id": "pinheiral_velho",
        "zona": "Pinheiral Velho",
        "prompt": "ancient pine forest theme, deep strings, choir pads without words, "
        "slow bells, cold and solemn, old magic",
        "duracao": 120, "bpm": 70, "tom": "C minor", "compasso": "4", "seed": 1701, "loop": True,
    },
    {
        "id": "colinas_mina",
        "zona": "Colinas do norte (pedreira, mina)",
        "prompt": "highland hills and mine theme, bagpipe drone, low drums, anvils, "
        "steady marching rhythm, rugged",
        "duracao": 120, "bpm": 100, "tom": "B minor", "compasso": "4", "seed": 1801, "loop": True,
    },
    {
        "id": "combate",
        "zona": "combate comum",
        "prompt": "energetic battle theme, driving war drums, staccato strings, brass stabs, "
        "fast and urgent",
        "duracao": 90, "bpm": 150, "tom": "D minor", "compasso": "4", "seed": 1901, "loop": True,
    },
    {
        "id": "chefe",
        "zona": "luta contra chefe",
        "prompt": "epic boss battle theme, full orchestra, taiko and timpani, low brass, "
        "dark choir pads without words, intense and heroic",
        "duracao": 120, "bpm": 140, "tom": "C minor", "compasso": "4", "seed": 2001, "loop": True,
    },
    {
        "id": "vitoria",
        "zona": "jingle de vitória",
        "prompt": "short victory fanfare, trumpets and timpani, triumphant ending",
        "duracao": 12, "bpm": 120, "tom": "C major", "compasso": "4", "seed": 2101, "loop": False,
    },
    {
        "id": "derrota",
        "zona": "jingle de morte",
        "prompt": "short sad defeat motif, solo cello and harp, somber ending",
        "duracao": 12, "bpm": 66, "tom": "A minor", "compasso": "4", "seed": 2201, "loop": False,
    },
]

# ---------------------------------------------------------------------------
# Cliente HTTP


class ErroApi(RuntimeError):
    pass


def _pedido(base: str, caminho: str, corpo: dict | None = None, chave: str | None = None,
            tempo: float = 60.0) -> bytes:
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


def gerar(base: str, chave: str | None, t: dict, modelo: str | None, passos: int) -> tuple[bytes, dict]:
    corpo = {
        "prompt": f"{t['prompt']}, {ESTILO}",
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
# Arquivos


def salvar(t: dict, wav: bytes) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    destino_wav = OUT / f"{t['id']}.wav"
    destino_wav.write_bytes(wav)
    if shutil.which("sox"):
        destino_ogg = OUT / f"{t['id']}.ogg"
        subprocess.run(["sox", str(destino_wav), "-C", "6", str(destino_ogg)], check=True)
        destino_wav.unlink()
        return destino_ogg
    return destino_wav


def arquivo_existente(tid: str) -> Path | None:
    for ext in ("ogg", "wav"):
        p = OUT / f"{tid}.{ext}"
        if p.exists():
            return p
    return None


def ler_manifest() -> dict:
    if MANIFEST.exists():
        return json.loads(MANIFEST.read_text(encoding="utf-8"))
    return {"versao": 1, "musica": {}}


def gravar_manifest(m: dict) -> None:
    m["musica"] = dict(sorted(m["musica"].items()))
    MANIFEST.write_text(json.dumps(m, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------------------


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ids", nargs="*", help="ids das trilhas (padrão: todas)")
    ap.add_argument("--forcar", action="store_true", help="regera mesmo se o arquivo existir")
    ap.add_argument("--listar", action="store_true", help="lista as trilhas e sai")
    ap.add_argument("--modelo", default=os.environ.get("ACESTEP_MODELO"),
                    help="DiT a usar (ex.: acestep-v15-xl-sft); padrão: o da API")
    ap.add_argument("--passos", type=int, default=8,
                    help="inference_steps (turbo: 8; sft/base: 32 a 64)")
    ap.add_argument("--url", default=os.environ.get("ACESTEP_URL", URL_PADRAO))
    args = ap.parse_args()

    por_id = {t["id"]: t for t in TRILHAS}
    if args.listar:
        for t in TRILHAS:
            existe = "ok" if arquivo_existente(t["id"]) else "--"
            print(f"[{existe}] {t['id']:16} {t['duracao']:>4}s {t['bpm']:>3} bpm  {t['zona']}")
        return

    desconhecidos = [i for i in args.ids if i not in por_id]
    if desconhecidos:
        sys.exit(f"ids desconhecidos: {', '.join(desconhecidos)} (veja --listar)")
    alvo = [por_id[i] for i in args.ids] if args.ids else TRILHAS
    if not args.forcar:
        alvo = [t for t in alvo if not arquivo_existente(t["id"])]
    if not alvo:
        print("Nada a gerar (use --forcar para regerar).")
        return

    chave = os.environ.get("ACESTEP_API_KEY")
    checar_api(args.url, chave)
    manifest = ler_manifest()

    falhas = 0
    for n, t in enumerate(alvo, 1):
        print(f"[{n}/{len(alvo)}] {t['id']} ({t['duracao']}s)...", flush=True)
        inicio = time.monotonic()
        try:
            wav, info = gerar(args.url, chave, t, args.modelo, args.passos)
        except ErroApi as e:
            print(f"  falhou: {e}", file=sys.stderr)
            falhas += 1
            continue
        for antigo in (OUT / f"{t['id']}.ogg", OUT / f"{t['id']}.wav"):
            antigo.unlink(missing_ok=True)
        destino = salvar(t, wav)
        manifest["musica"][t["id"]] = {
            "arquivo": "res://" + destino.relative_to(ROOT).as_posix(),
            "zona": t["zona"],
            "loop": t["loop"],
            "duracao": t["duracao"],
            "bpm": t["bpm"],
            "tom": t["tom"],
            "seed": t["seed"],
            "modelo": info.get("dit_model") or args.modelo or "",
            "lm": info.get("lm_model") or "",
            "prompt": t["prompt"],
        }
        gravar_manifest(manifest)
        print(f"  {destino.relative_to(ROOT)} em {time.monotonic() - inicio:.0f}s")

    if falhas:
        sys.exit(f"{falhas} trilha(s) falharam.")


if __name__ == "__main__":
    main()
