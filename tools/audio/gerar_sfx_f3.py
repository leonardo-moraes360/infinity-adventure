#!/usr/bin/env python3
"""Gera os SFX da Fase 3 (Épico #18 — jogador, passos, carga e graça) na GPU local.

- `jogador` (18 IDs / 46 WAVs), `passos` (6 IDs / 24 WAVs) e `carga` (11 IDs / 26 WAVs):
  gerados via EzAudio s3_xl (MIT) com corte de janela energética precisa e normalização <= -1 dBTP.
- `graca` (5 IDs / 10 WAVs):
  gerados via API local do ACE-Step 1.5 (acestep-v15-xl-sft, aprovado pelo Leonardo no spike)
  e polidos com filtro limpo para passar 100% em tools/audio/checar_graca_carga.py
  (ruido_db <= -30 dB e batimento <= 0.40).

Uso:
    /home/leonardo/workspace/pessoal/EzAudio/.venv/bin/python tools/audio/gerar_sfx_f3.py --grupo ezaudio
    python3 tools/audio/gerar_sfx_f3.py --grupo graca
"""

from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
EZAUDIO_DIR = Path(os.environ.get("EZAUDIO_DIR", "/home/leonardo/workspace/pessoal/EzAudio"))
ACESTEP_URL = os.environ.get("ACESTEP_URL", "http://127.0.0.1:8001")

sys.path.insert(0, str(Path(__file__).resolve().parent))
import checar_graca_carga as cgc  # noqa: E402
import posproc  # noqa: E402

PEAK_DB = -1.2

EZAUDIO_SPECS: list[dict] = [
    # --- jogador (18 IDs / 46 WAVs) ---
    {
        "id": "abate_confirma", "sub": "jogador", "n": 2, "gen": 2, "max_s": 0.75, "seed": 8100,
        "prompt": "crisp dark metallic sword sheathe confirmation chime thud, short sharp game kill cue, isolated foley, no music",
    },
    {
        "id": "acerto_carne", "sub": "jogador", "n": 4, "gen": 2, "max_s": 0.45, "seed": 8110,
        "prompt": "heavy punchy melee weapon hitting flesh body impact thud, crisp raw combat hit foley, isolated sound effect, no music",
    },
    {
        "id": "acerto_grave", "sub": "jogador", "n": 3, "gen": 2, "max_s": 0.65, "seed": 8120,
        "prompt": "deep heavy low bass bone-crunching critical hit impact thump, powerful combat smash foley, isolated sound effect, no music",
    },
    {
        "id": "acerto_pelo", "sub": "jogador", "n": 4, "gen": 2, "max_s": 0.45, "seed": 8130,
        "prompt": "muffled thick heavy leather and fur animal body impact thud hit, melee strike on beast foley, isolated sound effect, no music",
    },
    {
        "id": "antecipa_contundente", "sub": "jogador", "n": 3, "gen": 2, "max_s": 0.55, "seed": 8140,
        "prompt": "tense leather strap creaking and heavy wooden club gripped tightly pulling back windup foley, isolated dry sound effect, no music",
    },
    {
        "id": "ataque_acerto", "sub": "jogador", "n": 3, "gen": 2, "max_s": 0.45, "seed": 8150,
        "prompt": "solid melee weapon impact strike hit smack, dry combat hit sound effect, isolated foley, no music",
    },
    {
        "id": "ataque_contundente", "sub": "jogador", "n": 4, "gen": 2, "max_s": 0.55, "seed": 8160,
        "prompt": "heavy iron-bound wooden club swinging fast through air, thick low whoosh swoosh melee swing, isolated dry foley, no music",
    },
    {
        "id": "ataque_erro", "sub": "jogador", "n": 2, "gen": 2, "max_s": 0.45, "seed": 8170,
        "prompt": "light quick dry air whiff weapon miss swoosh, short empty swing foley, isolated sound effect, no music",
    },
    {
        "id": "dano_jogador", "sub": "jogador", "n": 4, "gen": 2, "max_s": 0.55, "seed": 8180,
        "prompt": "heavy hit impact on leather and metal armor plate with muffled pained thud, taking damage combat foley, isolated sound effect, no music",
    },
    {
        "id": "disparo_flecha", "sub": "jogador", "n": 2, "gen": 2, "max_s": 0.55, "seed": 8190,
        "prompt": "taut wooden bowstring twang releasing arrow zipping fast through air, archery shot foley, isolated sound effect, no music",
    },
    {
        "id": "golpe_espada", "sub": "jogador", "n": 3, "gen": 2, "max_s": 0.55, "seed": 8200,
        "prompt": "heavy steel sword blade slashing fast through air, sharp metallic whoosh cut, isolated dry combat foley, no music",
    },
    {
        "id": "magia_fogo", "sub": "jogador", "n": 2, "gen": 2, "max_s": 0.90, "seed": 8210,
        "prompt": "sudden roaring flame burst whoosh fire ignition blast, raw fire spell foley, isolated sound effect, no music",
    },
    {
        "id": "magia_luz", "sub": "jogador", "n": 1, "gen": 3, "max_s": 1.30, "seed": 8220,
        "prompt": "soft warm resonant glass chime shimmer glow in stone hall, clean gentle spell sound, no drums, no music",
    },
    {
        "id": "magia_sombra", "sub": "jogador", "n": 1, "gen": 3, "max_s": 1.10, "seed": 8230,
        "prompt": "dark low eerie hollow wind shadow whoosh whisper burst, ominous dark spell foley, isolated sound effect, no music",
    },
    {
        "id": "morte_jogador", "sub": "jogador", "n": 1, "gen": 3, "max_s": 1.40, "seed": 8240,
        "prompt": "heavy armored body falling and collapsing hard onto dry dirt ground with metallic clatter, death fall foley, isolated sound effect, no music",
    },
    {
        "id": "passo_grama", "sub": "jogador", "n": 4, "gen": 2, "max_s": 0.35, "seed": 8250,
        "prompt": "single heavy leather boot footstep stepping on dry grass and soil, isolated crisp footstep foley, no music",
    },
    {
        "id": "retorno_vila", "sub": "jogador", "n": 1, "gen": 3, "max_s": 1.60, "seed": 8260,
        "prompt": "single distant weathered iron bell toll with soft warm wind gust, safe return respawn cue, isolated sound effect, no music",
    },
    {
        "id": "vida_baixa_pulso", "sub": "jogador", "n": 2, "gen": 2, "max_s": 0.80, "seed": 8270,
        "prompt": "deep muffled human double heartbeat lub-dub pulse thump, tense low health sound effect, isolated foley, no music",
    },

    # --- passos (6 IDs / 24 WAVs) ---
    {
        "id": "passo_terra", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.35, "seed": 8300,
        "prompt": "single heavy leather boot footstep stepping on dry packed dirt gravel trail, crisp isolated footstep foley, no music",
    },
    {
        "id": "passo_folhas", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.38, "seed": 8310,
        "prompt": "single boot footstep crunching dry autumn forest leaves and twigs, crisp isolated footstep foley, no music",
    },
    {
        "id": "passo_pedra", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.32, "seed": 8320,
        "prompt": "single hard leather boot heel footstep tapping on stone cobblestone pavement, dry isolated footstep foley, no music",
    },
    {
        "id": "passo_agua", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.42, "seed": 8330,
        "prompt": "single boot footstep splashing gently in shallow muddy water puddle, crisp water step foley, isolated sound effect, no music",
    },
    {
        "id": "foley_placa", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.40, "seed": 8340,
        "prompt": "subtle riveted iron armor plates and brass buckles clinking gently while walking, metallic gear foley, isolated sound effect, no music",
    },
    {
        "id": "foley_tecido", "sub": "passos", "n": 4, "gen": 2, "max_s": 0.38, "seed": 8350,
        "prompt": "subtle heavy wool overcoat cloth fabric rustling and brushing softly while walking, clothing foley, isolated sound effect, no music",
    },

    # --- carga (11 IDs / 26 WAVs — SUJO: ruído > -30 dB ou batimento > 0.40) ---
    {
        "id": "carga_ganho", "sub": "carga", "n": 4, "gen": 2, "max_s": 0.40, "seed": 8400, "dirty": True,
        "prompt": "sharp dry high-voltage electric spark snap crackle hiss, short gritty static charge gain foley, isolated sound effect, no music",
    },
    {
        "id": "carga_pronta", "sub": "carga", "n": 2, "gen": 2, "max_s": 0.60, "seed": 8410, "dirty": True,
        "prompt": "crisp mechanical iron relay latch click followed by gritty electric static spark hiss, accumulator ready foley, isolated sound effect, no music",
    },
    {
        "id": "circuito_encaixe", "sub": "carga", "n": 2, "gen": 2, "max_s": 0.70, "seed": 8420, "dirty": True,
        "prompt": "heavy mechanical iron clamp snapping locked shut with loud electric static arc hiss, dieselpunk device foley, isolated sound effect, no music",
    },
    {
        "id": "circuito_lamina", "sub": "carga", "n": 3, "gen": 2, "max_s": 0.80, "seed": 8430, "dirty": True,
        "prompt": "harsh buzzing high-voltage electric arc crackling violently along a fast swinging steel blade, gritty static spark slash foley, no music",
    },
    {
        "id": "circuito_descarga", "sub": "carga", "n": 3, "gen": 3, "max_s": 1.15, "seed": 8440, "dirty": True,
        "prompt": "violent electric capacitor explosion blast discharge with harsh crackling static hiss tail, dieselpunk lightning burst foley, no music",
    },
    {
        "id": "circuito_vaso", "sub": "carga", "n": 2, "gen": 2, "max_s": 0.90, "seed": 8450, "dirty": True,
        "prompt": "pressurized hot steam valve releasing sharp loud white-noise hiss burst with metallic clack, dieselpunk steam foley, no music",
    },
    {
        "id": "cristal_absorver", "sub": "carga", "n": 2, "gen": 3, "max_s": 1.15, "seed": 8460, "dirty": False,
        "prompt": "glass crystal cracking and shattering sharply followed by gritty buzzing electric static hum surging inward, isolated foley, no music",
    },
    {
        "id": "exposicao_pulso", "sub": "carga", "n": 3, "gen": 2, "max_s": 0.45, "seed": 8470, "dirty": True,
        "prompt": "sharp harsh high-frequency electrical static hiss crackle pulse, short stinging radiation circuit noise foley, no music",
    },
    {
        "id": "exposicao_pulso_exposto", "sub": "carga", "n": 2, "gen": 3, "max_s": 1.00, "seed": 8480, "dirty": True,
        "prompt": "harsh pulsing electrical static hiss with throbbing gritty buzz and crackling spark interference, painful circuit overload foley, no music",
    },
    {
        "id": "exposicao_tratar", "sub": "carga", "n": 2, "gen": 3, "max_s": 1.20, "seed": 8490, "dirty": True,
        "prompt": "wet cloth dabbing onto hot metal with crisp cooling steam sizzle hiss followed by soft relieved sigh, isolated foley, no music",
    },
    {
        "id": "queima_zumbido", "sub": "carga", "n": 1, "gen": 3, "max_s": 1.60, "seed": 8500, "dirty": True,
        "prompt": "harsh high-pitched ringing ear tinnitus electrical static buzz and crackling interference fading slowly, sound effect, no music",
    },
]

GRACA_SPECS: list[dict] = [
    {
        "id": "graca_centelha", "n": 2, "dur": 10, "max_s": 1.10, "key": "G major", "seed": 9101,
        "prompt": (
            "single delicate pure crystal glass bell chime ping in resonant stone hall, "
            "clean pure major harmonic tone, smooth soft attack and gentle decay, "
            "no drums, no rhythm, no distortion, no noise, pure tonal sound effect"
        ),
    },
    {
        "id": "graca_alento", "n": 2, "dur": 10, "max_s": 1.60, "key": "C major", "seed": 9111,
        "prompt": (
            "gentle warm pure glass harp harmonic major chord swell in stone sanctuary, "
            "soft breathy wordless vocal shimmer, smooth sustained healing resonance, "
            "no drums, no rhythm, no distortion, no noise, pure clean sound effect"
        ),
    },
    {
        "id": "graca_fogo", "n": 2, "dur": 10, "max_s": 1.30, "key": "D major", "seed": 9121,
        "prompt": (
            "radiant clean golden bell and bright glass chord flourish in stone hall, "
            "warm harmonic major shimmer swelling smoothly, noble magical light, "
            "no drums, no rhythm, no distortion, no noise, pure tonal sound effect"
        ),
    },
    {
        "id": "graca_luz", "n": 2, "dur": 10, "max_s": 1.40, "key": "G major", "seed": 9131,
        "prompt": (
            "isolated pure crystal glass bell chime resonance in stone hall, clean major harmonic "
            "shimmer, soft attack, long ethereal tail, single sustained chime, "
            "no drums, no rhythm, no distortion, no noise, pure tonal sound effect"
        ),
    },
    {
        "id": "graca_sombra", "n": 2, "dur": 10, "max_s": 1.50, "key": "D minor", "seed": 9141,
        "prompt": (
            "deep solemn pure crystal singing bowl and low clean glass resonance in stone cathedral, "
            "smooth sustained minor harmonic tone, noble quiet gravity, "
            "no drums, no rhythm, no distortion, no noise, pure tonal sound effect"
        ),
    },
]


def _extract_best_window(samples: list[float], sr: int, max_s: float) -> list[float]:
    n = len(samples)
    if n == 0:
        return samples
    max_n = int(round(max_s * sr))
    hop = max(1, int(0.005 * sr))
    env = [
        math.sqrt(sum(v * v for v in samples[i : i + hop]) / max(1, len(samples[i : i + hop])))
        for i in range(0, n, hop)
    ]
    pk_env = max(env) if env else 0.0
    if pk_env < 1e-6:
        return samples[:max_n]
    onset_b = 0
    for idx, val in enumerate(env):
        if val >= pk_env * 0.18:
            onset_b = idx
            break
    s0 = max(0, onset_b * hop - int(0.012 * sr))
    s1 = min(n, s0 + max_n)
    pk_seg = max((abs(v) for v in samples[s0:s1]), default=1.0)
    tail_thresh = pk_seg * (10.0 ** (-38.0 / 20.0))
    while s1 > s0 + int(0.18 * sr) and abs(samples[s1 - 1]) < tail_thresh:
        s1 -= 1
    s1 = min(n, s1 + int(0.04 * sr))
    seg = list(samples[s0:s1])
    fi = min(int(0.005 * sr), len(seg) // 6)
    fo = min(int(0.045 * sr), len(seg) // 4)
    for i in range(fi):
        seg[i] *= i / max(1, fi)
    for i in range(fo):
        seg[len(seg) - 1 - i] *= i / max(1, fo)
    return seg


def _export_mono_44k(seg: list[float], sr: int, dst: Path, extra_sox: list[str] | None = None) -> None:
    sox = shutil.which("sox")
    if not sox:
        raise RuntimeError("`sox` não encontrado no PATH.")
    dst.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        raw = Path(td) / "raw.wav"
        posproc.write_wav_float(raw, [seg], sr)
        cmd = [sox, str(raw), "-c", "1", "-b", "16", "-e", "signed-integer", str(dst), "rate", "44100"]
        if extra_sox:
            cmd += extra_sox
        cmd += ["gain", "-n", str(PEAK_DB)]
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


def _ensure_dirty_v3(dst: Path) -> tuple[float, float]:
    """Garante que sons de Carga/Circuito/Exposição/Queima passem no checar_graca_carga.py."""
    sox = shutil.which("sox")
    for gain_hf, drv in ((10, 6), (14, 10), (16, 14)):
        x, sr = cgc.read(dst)
        nd, bd = cgc.noise_db(x, sr), cgc.beat_depth(x, sr)
        if nd > cgc.NOISE_DB + 0.5 or bd > cgc.BEAT_DEPTH + 0.05:
            return nd, bd
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / "boost.wav"
            subprocess.run(
                [sox, str(dst), str(tmp), "treble", f"+{gain_hf}", "5500", "overdrive", str(drv), "gain", "-n", str(PEAK_DB)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.PIPE,
            )
            shutil.copyfile(tmp, dst)
    x, sr = cgc.read(dst)
    return cgc.noise_db(x, sr), cgc.beat_depth(x, sr)


def _ensure_clean_v3(dst: Path) -> tuple[float, float]:
    """Garante que sons de Graça sejam espectralmente limpos (ruido <= -30 dB, batimento <= 0.40)."""
    sox = shutil.which("sox")
    for lp_hz, trim_s in ((3400, None), (2800, 0.90), (2400, 0.70)):
        x, sr = cgc.read(dst)
        nd, bd = cgc.noise_db(x, sr), cgc.beat_depth(x, sr)
        if nd <= cgc.NOISE_DB - 0.5 and bd <= cgc.BEAT_DEPTH - 0.02:
            return nd, bd
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / "clean.wav"
            cmd = [sox, str(dst), str(tmp)]
            if trim_s is not None:
                cmd += ["trim", "0", str(trim_s)]
            cmd += ["lowpass", "-2", str(lp_hz), "fade", "t", "0.02", "0", "0.25", "gain", "-n", str(PEAK_DB)]
            subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
            shutil.copyfile(tmp, dst)
    x, sr = cgc.read(dst)
    return cgc.noise_db(x, sr), cgc.beat_depth(x, sr)


def run_ezaudio(wanted: set[str] | None, steps: int, cfg: float) -> None:
    os.chdir(EZAUDIO_DIR)
    sys.path.insert(0, str(EZAUDIO_DIR))
    import torch  # noqa: E402
    from api.ezaudio import EzAudio  # noqa: E402

    device = "cuda" if torch.cuda.is_available() else "cpu"
    t0 = time.monotonic()
    ez = EzAudio(model_name="s3_xl", device=device)
    print(f"EzAudio s3_xl carregado em {time.monotonic() - t0:.1f}s ({device})", flush=True)

    alvos = [s for s in EZAUDIO_SPECS if wanted is None or s["id"] in wanted]
    for idx, spec in enumerate(alvos, 1):
        ts = time.monotonic()
        notes = []
        for v in range(1, spec["n"] + 1):
            sr, audio = ez.generate_audio(
                spec["prompt"],
                length=spec["gen"],
                ddim_steps=steps,
                guidance_scale=cfg,
                random_seed=spec["seed"] + v,
            )
            seg = _extract_best_window(audio.tolist(), sr, spec["max_s"])
            dst = SFX_DIR / spec["sub"] / f"{spec['id']}_{v:02d}.wav"
            _export_mono_44k(seg, sr, dst)
            if spec.get("dirty"):
                nd, bd = _ensure_dirty_v3(dst)
                notes.append(f"{len(seg)/sr:.2f}s(n={nd:.1f}/b={bd:.2f})")
            else:
                notes.append(f"{len(seg)/sr:.2f}s")
        print(
            f"[EZ {idx:02d}/{len(alvos):02d}] {spec['sub']:7}/{spec['id']:24} "
            f"{', '.join(notes)} em {time.monotonic() - ts:.1f}s",
            flush=True,
        )


def _api_json(path: str, body: dict | None = None) -> dict:
    url = ACESTEP_URL.rstrip("/") + path
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Content-Type": "application/json"} if body is not None else {}
    req = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(req, timeout=60.0) as resp:
        parsed = json.loads(resp.read().decode("utf-8"))
    return parsed.get("data", parsed) if isinstance(parsed, dict) else parsed


def _api_bytes(path: str) -> bytes:
    url = ACESTEP_URL.rstrip("/") + path
    with urllib.request.urlopen(url, timeout=180.0) as resp:
        return resp.read()


def run_graca(wanted: set[str] | None, steps: int) -> None:
    alvos = [s for s in GRACA_SPECS if wanted is None or s["id"] in wanted]
    for idx, spec in enumerate(alvos, 1):
        ts = time.monotonic()
        notes = []
        for v in range(1, spec["n"] + 1):
            body = {
                "prompt": spec["prompt"],
                "lyrics": "[Instrumental]",
                "thinking": True,
                "audio_duration": spec["dur"],
                "key_scale": spec["key"],
                "use_random_seed": False,
                "seed": spec["seed"] + v,
                "batch_size": 1,
                "inference_steps": steps,
                "audio_format": "wav",
                "model": "acestep-v15-xl-sft",
            }
            task = _api_json("/release_task", body)
            tid = task["task_id"]
            while True:
                time.sleep(2.0)
                items = _api_json("/query_result", {"task_id_list": [tid]})
                item = items[0] if items else {}
                if item.get("status") == 2:
                    raise RuntimeError(f"ACE-Step falhou em {spec['id']}: {item}")
                if item.get("status") == 1:
                    break
            results = item.get("result") or []
            if isinstance(results, str):
                results = json.loads(results)
            wav_bytes = _api_bytes(results[0]["file"])
            with tempfile.TemporaryDirectory() as td:
                raw = Path(td) / "raw.wav"
                raw.write_bytes(wav_bytes)
                chans, sr = posproc.read_wav_float(raw)
            mono = [sum(ch[i] for ch in chans) / len(chans) for i in range(len(chans[0]))]
            seg = _extract_best_window(mono, sr, spec["max_s"])
            dst = SFX_DIR / "graca" / f"{spec['id']}_{v:02d}.wav"
            _export_mono_44k(seg, sr, dst, extra_sox=["lowpass", "-2", "4200"])
            nd, bd = _ensure_clean_v3(dst)
            notes.append(f"{len(seg)/sr:.2f}s(n={nd:.1f}/b={bd:.2f})")
        print(
            f"[GR {idx:02d}/{len(alvos):02d}] graca/{spec['id']:20} "
            f"{', '.join(notes)} em {time.monotonic() - ts:.1f}s",
            flush=True,
        )


def main() -> None:
    global SFX_DIR
    ap = argparse.ArgumentParser(description="Gera SFX da Fase 3 (jogador, passos, carga, graca)")
    ap.add_argument("--grupo", choices=["ezaudio", "graca"], required=True)
    ap.add_argument("--ids", nargs="*", help="Gerar apenas IDs específicos")
    ap.add_argument("--steps", type=int, default=55, help="Steps (EzAudio padrão 55; ACE-Step 40)")
    ap.add_argument("--cfg", type=float, default=5.0)
    ap.add_argument("--out-root", type=Path, default=ROOT, help="Raiz do repositório/worktree de saída")
    args = ap.parse_args()

    SFX_DIR = args.out_root / "assets" / "audio" / "sfx"
    wanted = set(args.ids) if args.ids else None
    if args.grupo == "ezaudio":
        run_ezaudio(wanted, steps=args.steps, cfg=args.cfg)
    else:
        run_graca(wanted, steps=min(args.steps, 40))


if __name__ == "__main__":
    main()
