#!/usr/bin/env python3
"""Gera as 20 camas de ambiência/clima (OGG loop, -26 LUFS-I) e os 21 eventos soltos/avisos
(42 WAVs mono 44.1 kHz 16-bit, pico <= -1.0 dBTP) do Infinity Adventure usando EzAudio s3_xl
(licença MIT) na GPU local.

Direção estética: dieselpunk pós-guerra degradado (sucata, zinco, vento seco, oficina/ferro,
sem excesso de fantasia pastoral).

Uso (rodar com o Python do EzAudio):
    /home/leonardo/workspace/pessoal/EzAudio/.venv/bin/python tools/audio/gerar_ambiencia.py --grupo amb
    /home/leonardo/workspace/pessoal/EzAudio/.venv/bin/python tools/audio/gerar_ambiencia.py --grupo eventos
    /home/leonardo/workspace/pessoal/EzAudio/.venv/bin/python tools/audio/gerar_ambiencia.py --ids amb_vila evt_chapa
"""

from __future__ import annotations

import argparse
import math
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AMB_DIR = ROOT / "assets" / "audio" / "amb"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
EZAUDIO_DIR = Path(os.environ.get("EZAUDIO_DIR", "/home/leonardo/workspace/pessoal/EzAudio"))

sys.path.insert(0, str(Path(__file__).resolve().parent))
import posproc  # noqa: E402

ALVO_CAMA_LUFS = -26.0
ALVO_SFX_PICO_DB = -1.2  # margem de segurança para true peak 4x <= -1.0 dBTP no niveis.py

# ---------------------------------------------------------------------------
# 20 camas de ambiência & clima (assets/audio/amb/<id>.ogg)
# Cada cama gera 4 takes de 10 s costurados com crossfade de 2.5 s + loop crossfade de 2.5 s
# resultando em ~30 s de loop orgânico sem emenda.

CAMAS: list[dict] = [
    {
        "id": "amb_vila",
        "prompt": (
            "post-war dieselpunk frontier village daytime outdoor ambience, dry dusty wind blowing "
            "across weathered corrugated tin roofs, faint creaking timber, subtle distant muffled "
            "iron workshop clanks, quiet tired town air, field recording, no music"
        ),
        "seed": 6100,
    },
    {
        "id": "amb_vila_noite",
        "prompt": (
            "quiet post-war frontier village at night, cold dry breeze rattling loose sheet metal roof, "
            "sparse soft crickets, very faint distant low iron boiler hum, dark quiet weathered wooden town, "
            "field recording, no music"
        ),
        "seed": 6120,
    },
    {
        "id": "amb_campos_dia",
        "prompt": (
            "windswept dry frontier grasslands and wheat fields daytime ambience, steady dry wind rustling "
            "tall grass, faint distant river water flow, occasional subtle metallic fence wire hum in wind, "
            "field recording, no music"
        ),
        "seed": 6140,
    },
    {
        "id": "amb_campos_noite",
        "prompt": (
            "quiet open frontier fields at night, cool gentle wind through dry grass, soft distant frogs "
            "and night insects near a dark river, sparse rural night air, field recording, no music"
        ),
        "seed": 6160,
    },
    {
        "id": "amb_orla_dia",
        "prompt": (
            "weathered forest edge daytime ambience, dry wind rustling dense tree leaves and creaking "
            "branches, sparse distant woodland birds, faint hollow wood resonance, natural outdoor "
            "field recording, no music"
        ),
        "seed": 6180,
    },
    {
        "id": "amb_orla_noite",
        "prompt": (
            "dark forest edge at night, cool eerie breeze moving through rustling leaves and dry branches, "
            "soft night crickets, quiet tense woodland atmosphere, field recording, no music"
        ),
        "seed": 6200,
    },
    {
        "id": "amb_floresta",
        "prompt": (
            "dense dark ominous forest daytime ambience, heavy wind blowing high through thick tree canopy, "
            "creaking old gnarled tree trunks, muffled quiet undergrowth, eerie stillness, field recording, no music"
        ),
        "seed": 6220,
    },
    {
        "id": "amb_floresta_noite",
        "prompt": (
            "eerie deep dark woods at night, cold hollow wind through dense trees, subtle creaking bark, "
            "sparse low night insects, tense shadowed wilderness atmosphere, field recording, no music"
        ),
        "seed": 6240,
    },
    {
        "id": "amb_pinheiral_dia",
        "prompt": (
            "desolate burned pine forest after war, dry hollow wind blowing over scorched dead trunks, "
            "faint loose barbed wire rattling and shifting dry ash, dead silent lifeless air, no birds, "
            "field recording, no music"
        ),
        "seed": 6260,
    },
    {
        "id": "amb_pinheiral_noite",
        "prompt": (
            "silent scorched war trench pine forest at night, eerie thin freezing wind whistling softly "
            "across rusted barbed wire and hollow empty craters, desolate bleak silence, field recording, no music"
        ),
        "seed": 6280,
    },
    {
        "id": "amb_colinas_dia",
        "prompt": (
            "high exposed rocky highland hills and war lookout daytime ambience, strong dry gusting wind "
            "sweeping over barren gravel ridges and weathered stone, faint flapping canvas, field recording, no music"
        ),
        "seed": 6300,
    },
    {
        "id": "amb_colinas_noite",
        "prompt": (
            "freezing night wind howling softly across high barren rocky hills and rusted iron lookout posts, "
            "bleak cold open mountain air, field recording, no music"
        ),
        "seed": 6320,
    },
    {
        "id": "amb_guerra",
        "prompt": (
            "distant dieselpunk war trench industrial ambience, very low muffled generator drone, faint "
            "creaking stressed iron beams, distant cold wind over rusted metal scrap, ominous post-war "
            "battlefield air, no music"
        ),
        "seed": 6340,
    },
    {
        "id": "amb_clima_garoa",
        "prompt": (
            "steady light cold drizzle rain pattering softly on weathered canvas tarp, tin roof, and "
            "damp leaves, continuous gentle rain ambience, field recording, no music"
        ),
        "seed": 6360,
    },
    {
        "id": "amb_clima_chuva",
        "prompt": (
            "heavy steady rainstorm pouring onto corrugated iron roofs, wet muddy ground, and draining "
            "metal gutters, dense continuous rain ambience, field recording, no music"
        ),
        "seed": 6380,
    },
    {
        "id": "amb_clima_vento",
        "prompt": (
            "strong gusting windstorm sweeping and whistling through rusted barbed wire fences, tin roofs, "
            "and weathered wooden walls, continuous windy ambience, field recording, no music"
        ),
        "seed": 6400,
    },
    {
        "id": "amb_clima_neblina",
        "prompt": (
            "quiet damp heavy fog ambience, hushed muffled cold air stillness with slow occasional soft "
            "water droplets dripping from wet metal and leaves, eerie calm, field recording, no music"
        ),
        "seed": 6420,
    },
    {
        "id": "amb_clima_cinza",
        "prompt": (
            "bleak falling dry volcanic ash and soot ambience, soft sandy gritty hiss on weathered cloth "
            "and tin surfaces, low desolate dry wind, eerie wasteland air, field recording, no music"
        ),
        "seed": 6440,
    },
    {
        "id": "lanterna_crepitar",
        "prompt": (
            "close-up small oil lantern and wood fire burning steadily, gentle warm crackling sparks and "
            "soft flame hiss, continuous cozy fire loop, dry foley recording, no music"
        ),
        "seed": 6460,
    },
    {
        "id": "poco_agua",
        "prompt": (
            "close-up stone water well interior ambience, gentle echoing water drops and soft rippling "
            "subterranean water inside damp stone shaft, continuous loop, field recording, no music"
        ),
        "seed": 6480,
    },
]

# ---------------------------------------------------------------------------
# 21 eventos soltos 3D (ambiente) & avisos de clima (clima) — 2 variantes cada = 42 WAVs

EVENTOS: list[dict] = [
    # --- ambiente (16) ---
    {
        "id": "evt_poco_manivela",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "rusty iron well crank handle squeaking and turning slowly with metal chain rattling, isolated foley, no music",
        "seed": 7100,
    },
    {
        "id": "evt_martelo",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "blacksmith heavy iron hammer striking metal anvil twice with weathered metallic ring in distance, isolated foley, no music",
        "seed": 7110,
    },
    {
        "id": "evt_sino",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "old cracked bronze tower bell tolling once with dull weathered metallic decay, distant outdoor recording, no music",
        "seed": 7120,
    },
    {
        "id": "evt_carroca",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "heavy wooden supply wagon with iron-rimmed wheels creaking and rolling over gravel road, isolated outdoor foley, no music",
        "seed": 7130,
    },
    {
        "id": "evt_chapa",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "loose rusty corrugated sheet metal rattling and clanking in a gust of dry wind, isolated outdoor foley, no music",
        "seed": 7140,
    },
    {
        "id": "evt_moinho",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "old wooden and iron windmill shaft creaking and groaning slowly under wind strain, isolated outdoor foley, no music",
        "seed": 7150,
    },
    {
        "id": "evt_peixe",
        "sub": "ambiente",
        "dur": 3,
        "prompt": "fish leaping and splashing briefly in a quiet river, isolated water splash foley, no music",
        "seed": 7160,
    },
    {
        "id": "evt_galho",
        "sub": "ambiente",
        "dur": 3,
        "prompt": "dry thick wooden tree branch snapping sharply in quiet forest, isolated crisp foley, no music",
        "seed": 7170,
    },
    {
        "id": "evt_amuleto",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "hollow dried wooden charm sticks and bone knocking softly together in wind, isolated foley, no music",
        "seed": 7180,
    },
    {
        "id": "evt_sussurro",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "eerie faint cold breeze whispering through twisted hollow tree roots in dark woods, isolated soundscape, no music",
        "seed": 7190,
    },
    {
        "id": "evt_metal_estaca",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "loose rusty iron plate clanking against a wooden trench stake in dry wind, isolated metallic foley, no music",
        "seed": 7200,
    },
    {
        "id": "evt_terra_cratera",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "loose dry dirt and small stones crumbling and sliding down an earthen trench wall, isolated foley, no music",
        "seed": 7210,
    },
    {
        "id": "evt_caixa_marcha",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "very distant muffled military snare drum roll echoing faintly across foggy battlefield, dry field recording, no music",
        "seed": 7220,
    },
    {
        "id": "evt_estrondo",
        "sub": "ambiente",
        "dur": 5,
        "prompt": "deep distant muffled artillery cannon boom rumbling across a barren wasteland horizon, outdoor field recording, no music",
        "seed": 7230,
    },
    {
        "id": "evt_cascalho",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "loose gravel and small rocks tumbling and skittering down a dry stone slope, isolated foley, no music",
        "seed": 7240,
    },
    {
        "id": "evt_bandeira",
        "sub": "ambiente",
        "dur": 4,
        "prompt": "heavy torn canvas banner flapping and snapping sharply in strong highland wind, isolated outdoor foley, no music",
        "seed": 7250,
    },
    # --- clima (5) ---
    {
        "id": "trovao",
        "sub": "clima",
        "dur": 6,
        "prompt": "deep rolling thunderclap cracking and rumbling across dark stormy sky, outdoor storm recording, no music",
        "seed": 7300,
    },
    {
        "id": "clima_aviso_chuva",
        "sub": "clima",
        "dur": 6,
        "prompt": "low ominous distant thunder rumble echoing far away warning of approaching rainstorm, outdoor field recording, no music",
        "seed": 7310,
    },
    {
        "id": "clima_aviso_neblina",
        "sub": "clima",
        "dur": 5,
        "prompt": "eerie cold wind fading into hushed damp silence followed by clear echoing water drops, outdoor field recording, no music",
        "seed": 7320,
    },
    {
        "id": "clima_aviso_vento",
        "sub": "clima",
        "dur": 5,
        "prompt": "sudden sharp gust of cold wind rising and whistling across rusted barbed wire fence, outdoor field recording, no music",
        "seed": 7330,
    },
    {
        "id": "clima_aviso_cinza",
        "sub": "clima",
        "dur": 6,
        "prompt": "deep muffled industrial explosion rumble in far distance followed by dry gritty ash wind hiss, field recording, no music",
        "seed": 7340,
    },
]


# ---------------------------------------------------------------------------
# Costura e pós-processamento


def _stitch_crossfade(takes: list[list[float]], sr: int, xf_s: float = 2.5) -> list[float]:
    """Costura múltiplos takes mono com crossfade de potência igual (sin/cos)."""
    if not takes:
        return []
    out = list(takes[0])
    xf = int(round(xf_s * sr))
    half_pi = 0.5 * math.pi
    for nxt in takes[1:]:
        n_xf = min(xf, len(out) // 3, len(nxt) // 3)
        if n_xf < 32:
            out.extend(nxt)
            continue
        start = len(out) - n_xf
        for i in range(n_xf):
            t = i / n_xf
            out[start + i] = out[start + i] * math.cos(t * half_pi) + nxt[i] * math.sin(t * half_pi)
        out.extend(nxt[n_xf:])
    return out


def _trim_and_polish_sfx(
    samples: list[float],
    sr: int,
    dst_wav: Path,
    peak_db: float = ALVO_SFX_PICO_DB,
    trim_db: float = -42.0,
) -> dict:
    """Remove silêncio morto nas pontas, aplica fades suaves, reamostra p/ 44.1 kHz mono 16-bit e normaliza pico."""
    n = len(samples)
    if n == 0:
        raise RuntimeError(f"Áudio vazio para {dst_wav}")
    pk = max(abs(v) for v in samples) or 1.0
    thresh = pk * (10.0 ** (trim_db / 20.0))
    s0 = 0
    while s0 < n - 1 and abs(samples[s0]) < thresh:
        s0 += 1
    s1 = n
    while s1 > s0 + 1 and abs(samples[s1 - 1]) < thresh:
        s1 -= 1
    # Margem de ataque/cauda para não cortar transiente
    s0 = max(0, s0 - int(0.015 * sr))
    s1 = min(n, s1 + int(0.08 * sr))
    seg = list(samples[s0:s1])
    if len(seg) < int(0.12 * sr):
        seg = list(samples)

    fi = min(int(0.006 * sr), len(seg) // 6)
    fo = min(int(0.05 * sr), len(seg) // 4)
    for i in range(fi):
        seg[i] *= i / max(1, fi)
    for i in range(fo):
        seg[len(seg) - 1 - i] *= i / max(1, fo)

    # Normaliza para peak_db
    seg_pk = max(abs(v) for v in seg) or 1.0
    mult = (10.0 ** (peak_db / 20.0)) / seg_pk
    seg = [max(-1.0, min(1.0, v * mult)) for v in seg]

    sox = shutil.which("sox")
    if not sox:
        raise RuntimeError("`sox` não encontrado no PATH.")

    dst_wav.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        raw_wav = Path(td) / "raw.wav"
        posproc.write_wav_float(raw_wav, [seg], sr)
        # Reamostra para 44.1 kHz mono 16-bit e garante pico exato após resampler
        tmp44 = Path(td) / "tmp44.wav"
        subprocess.run(
            [sox, str(raw_wav), "-c", "1", "-b", "16", "-e", "signed-integer", str(tmp44), "rate", "44100", "gain", "-n", str(peak_db)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )
        shutil.copyfile(tmp44, dst_wav)

    return posproc.measure_audio(dst_wav)


def gerar_cama(ez, item: dict, takes_n: int, steps: int, cfg: float) -> dict:
    takes: list[list[float]] = []
    sr = 24000
    for k in range(takes_n):
        sr, audio = ez.generate_audio(
            item["prompt"],
            length=10,
            ddim_steps=steps,
            guidance_scale=cfg,
            random_seed=item["seed"] + k,
        )
        takes.append(audio.tolist())
    stitched = _stitch_crossfade(takes, sr, xf_s=2.5)

    sox = shutil.which("sox")
    if not sox:
        raise RuntimeError("`sox` não encontrado.")
    dst = AMB_DIR / f"{item['id']}.ogg"
    with tempfile.TemporaryDirectory() as td:
        raw24 = Path(td) / "stitched24.wav"
        raw44 = Path(td) / "stitched44.wav"
        posproc.write_wav_float(raw24, [stitched], sr)
        subprocess.run(
            [sox, str(raw24), "-r", "44100", "-c", "1", "-b", "16", "-e", "signed-integer", str(raw44)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )
        stats = posproc.process_track(
            raw44,
            dst,
            target_lufs=ALVO_CAMA_LUFS,
            peak_ceiling_db=-2.0,
            loop=True,
            crossfade_s=2.5,
            ogg_quality=6,
            mono=True,
        )
    return stats


def gerar_evento(ez, item: dict, variantes: int, steps: int, cfg: float) -> list[dict]:
    out_list: list[dict] = []
    for v in range(1, variantes + 1):
        sr, audio = ez.generate_audio(
            item["prompt"],
            length=item["dur"],
            ddim_steps=steps,
            guidance_scale=cfg,
            random_seed=item["seed"] + v,
        )
        dst = SFX_DIR / item["sub"] / f"{item['id']}_{v:02d}.wav"
        m = _trim_and_polish_sfx(audio.tolist(), sr, dst)
        m["file"] = str(dst.relative_to(ROOT))
        out_list.append(m)
    return out_list


def main() -> None:
    ap = argparse.ArgumentParser(description="Gera ambiências e eventos soltos da Fase 2 via EzAudio s3_xl")
    ap.add_argument("--grupo", choices=["amb", "eventos", "tudo"], default="tudo")
    ap.add_argument("--ids", nargs="*", help="Gerar apenas IDs específicos")
    ap.add_argument("--steps", type=int, default=60, help="DDIM steps (padrão 60)")
    ap.add_argument("--cfg", type=float, default=5.0, help="Guidance scale (padrão 5.0)")
    ap.add_argument("--takes-cama", type=int, default=4, help="Número de takes de 10 s costurados por cama (padrão 4 -> ~30 s)")
    ap.add_argument("--variantes-evento", type=int, default=2, help="Variantes por evento (padrão 2)")
    args = ap.parse_args()

    os.chdir(EZAUDIO_DIR)
    sys.path.insert(0, str(EZAUDIO_DIR))
    import torch  # noqa: E402
    from api.ezaudio import EzAudio  # noqa: E402

    device = "cuda" if torch.cuda.is_available() else "cpu"
    t0 = time.monotonic()
    ez = EzAudio(model_name="s3_xl", device=device)
    print(f"EzAudio s3_xl carregado em {time.monotonic() - t0:.1f}s ({device})", flush=True)

    wanted = set(args.ids) if args.ids else None

    if args.grupo in ("amb", "tudo"):
        alvos = [c for c in CAMAS if wanted is None or c["id"] in wanted]
        for idx, c in enumerate(alvos, 1):
            ts = time.monotonic()
            stats = gerar_cama(ez, c, takes_n=args.takes_cama, steps=args.steps, cfg=args.cfg)
            aft = stats["after"]
            print(
                f"[AMB {idx:02d}/{len(alvos):02d}] {c['id']:22} "
                f"{aft['duration_s']:5.1f}s  LUFS={aft['lufs_i']:6.2f}  pico={aft['peak_dbfs']:6.2f} dBFS  "
                f"em {time.monotonic() - ts:.1f}s",
                flush=True,
            )

    if args.grupo in ("eventos", "tudo"):
        alvos = [e for e in EVENTOS if wanted is None or e["id"] in wanted]
        for idx, e in enumerate(alvos, 1):
            ts = time.monotonic()
            res = gerar_evento(ez, e, variantes=args.variantes_evento, steps=args.steps, cfg=args.cfg)
            resumo = ", ".join(f"{r['duration_s']}s/{r['peak_dbfs']}dB" for r in res)
            print(
                f"[EVT {idx:02d}/{len(alvos):02d}] {e['id']:22} ({resumo}) em {time.monotonic() - ts:.1f}s",
                flush=True,
            )


if __name__ == "__main__":
    main()
