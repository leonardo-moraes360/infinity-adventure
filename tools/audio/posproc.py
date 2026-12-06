#!/usr/bin/env python3
"""Pós-processamento e QA de áudio do Infinity Adventure (só stdlib Python + sox).

Cobre os alvos técnicos de design/gdd/som.md (§3.6, §3.8, §8):
  - Medição de loudness integrada ITU-R BS.1770-4 (LUFS-I) e pico (dBFS/dBTP aprox.)
  - Loop sem emenda com crossfade de potência igual (sin/cos)
  - Normalização de música (-18 LUFS-I, OGG estéreo), camas (-26 LUFS-I, OGG)
    e SFX (pico -1 dBFS, WAV mono 44,1 kHz 16 bits)
  - Fatiamento automático de takes de SFX a partir de clipes longos gerados no ACE-Step
  - Checagem espectral V3 (Graça limpa vs Carga suja)

Uso CLI:
  python3 tools/audio/posproc.py medir arquivo.wav
  python3 tools/audio/posproc.py musica in.wav out.ogg --loop --crossfade 2.5
  python3 tools/audio/posproc.py cama in.wav out.ogg --crossfade 3.0
  python3 tools/audio/posproc.py fatiar in.wav pasta_saida/ prefixo --max-takes 4
  python3 tools/audio/posproc.py checar-v3 arquivo.wav --tipo graca|carga
"""

from __future__ import annotations

import argparse
import array
import json
import math
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path
from typing import Iterable


# ---------------------------------------------------------------------------
# Leitura/escrita WAV PCM 16-bit (via sox quando entrada não é PCM16 44.1/48k)


def _ensure_sox() -> str:
    sox = shutil.which("sox")
    if not sox:
        raise RuntimeError("`sox` não encontrado no PATH.")
    return sox


def _to_pcm16_wav(src: Path, dst: Path, rate: int | None = None, channels: int | None = None) -> None:
    cmd = [_ensure_sox(), str(src), "-b", "16", "-e", "signed-integer"]
    if rate is not None:
        cmd += ["-r", str(rate)]
    if channels is not None:
        cmd += ["-c", str(channels)]
    cmd.append(str(dst))
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


def read_wav_float(path: Path) -> tuple[list[list[float]], int]:
    """Lê qualquer áudio suportado pelo sox como lista de canais float em [-1, 1]."""
    tmp_path: Path | None = None
    target = path
    try:
        try:
            with wave.open(str(path), "rb") as wf:
                if wf.getsampwidth() != 2 or wf.getcomptype() != "NONE":
                    raise wave.Error("precisa converter")
                sr = wf.getframerate()
                nch = wf.getnchannels()
                raw = wf.readframes(wf.getnframes())
        except (wave.Error, EOFError):
            fd, name = tempfile.mkstemp(suffix=".wav")
            tmp_path = Path(name)
            import os
            os.close(fd)
            _to_pcm16_wav(path, tmp_path)
            target = tmp_path
            with wave.open(str(target), "rb") as wf:
                sr = wf.getframerate()
                nch = wf.getnchannels()
                raw = wf.readframes(wf.getnframes())
    finally:
        if tmp_path is not None:
            tmp_path.unlink(missing_ok=True)

    samples = array.array("h")
    samples.frombytes(raw)
    if sys.byteorder == "big":
        samples.byteswap()
    scale = 1.0 / 32768.0
    chans: list[list[float]] = [
        [samples[i] * scale for i in range(c, len(samples), nch)] for c in range(nch)
    ]
    return chans, sr


def write_wav_float(path: Path, chans: list[list[float]], sr: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    nch = len(chans)
    nframes = len(chans[0]) if nch else 0
    interleaved = array.array("h", [0] * (nframes * nch))
    for i in range(nframes):
        base = i * nch
        for c in range(nch):
            v = chans[c][i]
            if v > 1.0:
                v = 1.0
            elif v < -1.0:
                v = -1.0
            interleaved[base + c] = int(round(v * 32767.0))
    if sys.byteorder == "big":
        interleaved.byteswap()
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(nch)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(interleaved.tobytes())


# ---------------------------------------------------------------------------
# Loudness ITU-R BS.1770-4 (K-weighted LUFS-I) + Pico


def _biquad(xs: list[float], b0: float, b1: float, b2: float, a1: float, a2: float) -> list[float]:
    out = [0.0] * len(xs)
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(xs):
        y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def _k_weight_coeffs(sr: int) -> tuple[tuple[float, ...], tuple[float, ...]]:
    """Coeficientes BS.1770-4 via transformada bilinear para qualquer sample rate."""
    # Estágio 1: high-shelf +4 dB em ~1681.97 Hz, Q = 0.707175
    f0 = 1681.974450955533
    g_db = 3.999843853973347
    q = 0.7071752369554196
    k = math.tan(math.pi * f0 / sr)
    vh = 10.0 ** (g_db / 20.0)
    vb = vh ** 0.4996667741545416
    a0 = 1.0 + k / q + k * k
    s1 = (
        (vh + vb * k / q + k * k) / a0,
        2.0 * (k * k - vh) / a0,
        (vh - vb * k / q + k * k) / a0,
        2.0 * (k * k - 1.0) / a0,
        (1.0 - k / q + k * k) / a0,
    )
    # Estágio 2: high-pass RLB em ~38.14 Hz, Q = 0.500327
    f0_hp = 38.13547087602444
    q_hp = 0.5003270373238773
    k_hp = math.tan(math.pi * f0_hp / sr)
    a0_hp = 1.0 + k_hp / q_hp + k_hp * k_hp
    s2 = (
        1.0 / a0_hp,
        -2.0 / a0_hp,
        1.0 / a0_hp,
        2.0 * (k_hp * k_hp - 1.0) / a0_hp,
        (1.0 - k_hp / q_hp + k_hp * k_hp) / a0_hp,
    )
    return s1, s2


def measure_audio(path: Path) -> dict:
    """Mede duração, sample rate, canais, pico (dBFS), RMS (dBFS) e LUFS-I."""
    chans, sr = read_wav_float(path)
    nch = len(chans)
    nframes = len(chans[0]) if nch else 0
    if nframes == 0:
        return {"duration_s": 0.0, "sr": sr, "channels": nch, "peak_dbfs": -120.0, "lufs_i": -120.0}

    peak = max((max(abs(v) for v in ch) for ch in chans), default=0.0)
    peak_dbfs = 20.0 * math.log10(peak) if peak > 1e-12 else -120.0

    # K-weighting por canal
    s1, s2 = _k_weight_coeffs(sr)
    kw = [_biquad(_biquad(ch, *s1), *s2) for ch in chans]

    # Blocos de 400 ms com passo de 100 ms (sobreposição 75%)
    win = max(1, int(round(0.4 * sr)))
    hop = max(1, int(round(0.1 * sr)))
    weights = [1.0] * nch  # L, R (ou mono) têm peso 1.0

    if nframes < win:
        z_sum = sum(w * (sum(v * v for v in ch) / nframes) for w, ch in zip(weights, kw))
        lufs_i = (-0.691 + 10.0 * math.log10(z_sum)) if z_sum > 1e-15 else -120.0
    else:
        # Prefixo acumulado de x^2 para medição O(N)
        block_energies: list[float] = []
        prefixes = []
        for ch in kw:
            p = [0.0] * (nframes + 1)
            acc = 0.0
            for idx, v in enumerate(ch, 1):
                acc += v * v
                p[idx] = acc
            prefixes.append(p)
        inv_win = 1.0 / win
        for start in range(0, nframes - win + 1, hop):
            end = start + win
            e = 0.0
            for w, p in zip(weights, prefixes):
                e += w * (p[end] - p[start]) * inv_win
            block_energies.append(e)

        # Gate absoluto: -70 LUFS
        abs_thresh = 10.0 ** ((-70.0 + 0.691) / 10.0)
        ungated = [e for e in block_energies if e > abs_thresh]
        if not ungated:
            lufs_i = -120.0
        else:
            mean_abs = sum(ungated) / len(ungated)
            gamma_a = -0.691 + 10.0 * math.log10(mean_abs)
            # Gate relativo: gamma_a - 10 LU
            rel_thresh = 10.0 ** ((gamma_a - 10.0 + 0.691) / 10.0)
            rel_blocks = [e for e in ungated if e > rel_thresh]
            mean_rel = sum(rel_blocks) / len(rel_blocks) if rel_blocks else mean_abs
            lufs_i = -0.691 + 10.0 * math.log10(mean_rel)

    return {
        "duration_s": round(nframes / sr, 3),
        "sr": sr,
        "channels": nch,
        "peak_dbfs": round(peak_dbfs, 2),
        "lufs_i": round(lufs_i, 2),
    }


# ---------------------------------------------------------------------------
# Loop sem emenda + normalização


def make_seamless_loop(
    chans: list[list[float]], sr: int, crossfade_s: float = 2.5, trim_silence_db: float = -55.0
) -> list[list[float]]:
    """Dobra a cauda final sobre o início com crossfade de potência igual (sin/cos)."""
    nch = len(chans)
    nframes = len(chans[0]) if nch else 0
    if nframes == 0:
        return chans

    # Remove silêncio morto nas pontas antes do loop
    thresh = 10.0 ** (trim_silence_db / 20.0)
    start_idx = 0
    while start_idx < nframes - 1 and max(abs(chans[c][start_idx]) for c in range(nch)) < thresh:
        start_idx += 1
    end_idx = nframes
    while end_idx > start_idx + 1 and max(abs(chans[c][end_idx - 1]) for c in range(nch)) < thresh:
        end_idx -= 1
    trimmed = [ch[start_idx:end_idx] for ch in chans]
    n = len(trimmed[0])

    xf = min(int(round(crossfade_s * sr)), n // 4)
    if xf < 64:
        return trimmed

    out_len = n - xf
    out: list[list[float]] = []
    half_pi = 0.5 * math.pi
    for c in range(nch):
        src = trimmed[c]
        dst = src[:out_len]
        for i in range(xf):
            t = i / xf
            fade_in = math.sin(t * half_pi)
            fade_out = math.cos(t * half_pi)
            dst[i] = src[i] * fade_in + src[out_len + i] * fade_out
        out.append(dst)
    return out


def apply_gain_and_limit(
    chans: list[list[float]], gain_db: float, peak_ceiling_db: float = -1.0
) -> tuple[list[list[float]], float]:
    """Aplica ganho em dB, limitando suavemente para nunca exceder peak_ceiling_db."""
    peak = max((max(abs(v) for v in ch) for ch in chans), default=0.0)
    if peak < 1e-12:
        return chans, 0.0
    ceiling = 10.0 ** (peak_ceiling_db / 20.0)
    max_gain_db = 20.0 * math.log10(ceiling / peak)
    actual_gain_db = min(gain_db, max_gain_db)
    mult = 10.0 ** (actual_gain_db / 20.0)
    return [[v * mult for v in ch] for ch in chans], actual_gain_db


def process_track(
    src: Path,
    dst: Path,
    target_lufs: float = -18.0,
    peak_ceiling_db: float = -1.0,
    loop: bool = True,
    crossfade_s: float = 2.5,
    ogg_quality: int = 6,
    mono: bool = False,
) -> dict:
    """Processa música ou cama de ambiência: loop opcional, normalização LUFS e exportação OGG/WAV."""
    chans, sr = read_wav_float(src)
    if mono and len(chans) > 1:
        inv = 1.0 / len(chans)
        chans = [[sum(ch[i] for ch in chans) * inv for i in range(len(chans[0]))]]
    if loop:
        chans = make_seamless_loop(chans, sr, crossfade_s=crossfade_s)

    with tempfile.TemporaryDirectory() as td:
        tmp_wav = Path(td) / "looped.wav"
        write_wav_float(tmp_wav, chans, sr)
        before = measure_audio(tmp_wav)
        gain_db = target_lufs - before["lufs_i"] if before["lufs_i"] > -100.0 else 0.0
        chans_norm, applied_db = apply_gain_and_limit(chans, gain_db, peak_ceiling_db=peak_ceiling_db)
        norm_wav = Path(td) / "norm.wav"
        write_wav_float(norm_wav, chans_norm, sr)
        after = measure_audio(norm_wav)

        dst.parent.mkdir(parents=True, exist_ok=True)
        if dst.suffix.lower() == ".ogg":
            subprocess.run(
                [_ensure_sox(), str(norm_wav), "-C", str(ogg_quality), str(dst)],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.PIPE,
            )
        else:
            shutil.copyfile(norm_wav, dst)

    return {
        "output": str(dst),
        "loop": loop,
        "gain_applied_db": round(applied_db, 2),
        "before": before,
        "after": after,
    }


# ---------------------------------------------------------------------------
# Fatiamento de takes de SFX a partir de clipe longo do ACE-Step


def slice_sfx_takes(
    src: Path,
    out_dir: Path,
    prefix: str,
    max_takes: int = 4,
    min_len_s: float = 0.08,
    max_len_s: float = 2.5,
    threshold_db: float = -28.0,
    gap_s: float = 0.18,
    fade_in_ms: float = 4.0,
    fade_out_ms: float = 35.0,
    peak_db: float = -1.0,
) -> list[dict]:
    """Detecta eventos de energia no áudio, fatia takes limpos e exporta WAV mono 44.1 kHz 16-bit."""
    with tempfile.TemporaryDirectory() as td:
        mono_wav = Path(td) / "mono44k.wav"
        _to_pcm16_wav(src, mono_wav, rate=44100, channels=1)
        chans, sr = read_wav_float(mono_wav)

    xs = chans[0]
    n = len(xs)
    if n == 0:
        return []

    # Envelope RMS em janelas de 10 ms
    win = int(round(0.01 * sr))
    rms_blocks: list[float] = []
    for i in range(0, n, win):
        seg = xs[i : i + win]
        rms_blocks.append(math.sqrt(sum(v * v for v in seg) / max(1, len(seg))))
    max_rms = max(rms_blocks) if rms_blocks else 0.0
    if max_rms < 1e-6:
        return []

    thresh = max_rms * (10.0 ** (threshold_db / 20.0))
    gap_blocks = max(1, int(round(gap_s / 0.01)))

    # Agrupa regiões acima do limiar
    regions: list[tuple[int, int]] = []
    in_reg = False
    reg_start = 0
    silent_run = 0
    for idx, val in enumerate(rms_blocks):
        if val >= thresh:
            if not in_reg:
                in_reg = True
                reg_start = idx
            silent_run = 0
        elif in_reg:
            silent_run += 1
            if silent_run >= gap_blocks:
                regions.append((reg_start, idx - silent_run + 1))
                in_reg = False
                silent_run = 0
    if in_reg:
        regions.append((reg_start, len(rms_blocks)))

    # Se veio um bloco contínuo único sem pausas, divide em fatias igualmente espaçadas
    valid: list[tuple[int, int, float]] = []
    for b0, b1 in regions:
        s0 = max(0, b0 * win - int(0.005 * sr))
        s1 = min(n, b1 * win + int(0.04 * sr))
        dur = (s1 - s0) / sr
        if dur < min_len_s:
            continue
        if dur > max_len_s:
            s1 = s0 + int(max_len_s * sr)
        seg = xs[s0:s1]
        energy = math.sqrt(sum(v * v for v in seg) / len(seg))
        valid.append((s0, s1, energy))

    if not valid:
        # Fallback: pega o trecho de maior energia de até max_len_s
        take_len = min(n, int(max_len_s * sr))
        valid = [(0, take_len, max_rms)]

    # Ordena pelos takes mais limpos/fortes (mantendo ordem cronológica no final)
    valid.sort(key=lambda t: t[2], reverse=True)
    chosen = sorted(valid[:max_takes], key=lambda t: t[0])

    out_dir.mkdir(parents=True, exist_ok=True)
    fi_n = max(1, int(round(fade_in_ms * 0.001 * sr)))
    fo_n = max(1, int(round(fade_out_ms * 0.001 * sr)))
    ceiling = 10.0 ** (peak_db / 20.0)

    results: list[dict] = []
    for idx, (s0, s1, _e) in enumerate(chosen, 1):
        seg = list(xs[s0:s1])
        # Fade in / out suave para evitar clique
        for k in range(min(fi_n, len(seg))):
            seg[k] *= k / fi_n
        for k in range(min(fo_n, len(seg))):
            seg[len(seg) - 1 - k] *= k / fo_n
        pk = max(abs(v) for v in seg) or 1.0
        mult = ceiling / pk
        seg = [v * mult for v in seg]

        out_path = out_dir / f"{prefix}_{idx:02d}.wav"
        write_wav_float(out_path, [seg], sr)
        m = measure_audio(out_path)
        m["path"] = str(out_path)
        m["source_range_s"] = [round(s0 / sr, 3), round(s1 / sr, 3)]
        results.append(m)
    return results


# ---------------------------------------------------------------------------
# Checagem espectral V3 (som.md §3.6 & §8 #13): Graça limpa vs Carga suja


def _hann(n: int) -> list[float]:
    return [0.5 * (1.0 - math.cos(2.0 * math.pi * i / (n - 1))) for i in range(n)]


def _fft_mag_sq(frame: list[float]) -> list[float]:
    """Radix-2 Cooley-Tukey FFT em Python puro (potência de 2)."""
    n = len(frame)
    a = [complex(v, 0.0) for v in frame]
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            a[i], a[j] = a[j], a[i]
    length = 2
    while length <= n:
        ang = -2.0 * math.pi / length
        wlen = complex(math.cos(ang), math.sin(ang))
        half = length >> 1
        for i in range(0, n, length):
            w = 1.0 + 0.0j
            for k in range(half):
                u = a[i + k]
                v = a[i + k + half] * w
                a[i + k] = u + v
                a[i + k + half] = u - v
                w *= wlen
        length <<= 1
    half_n = n // 2 + 1
    return [a[i].real * a[i].real + a[i].imag * a[i].imag for i in range(half_n)]


def check_v3_spectrum(path: Path) -> dict:
    """Analisa distorção, ruído de banda larga relativo ao pico e batimento (som.md §3.6)."""
    chans, sr = read_wav_float(path)
    if not chans or not chans[0]:
        return {"error": "arquivo vazio"}
    n = len(chans[0])
    xs = [sum(ch[i] for ch in chans) / len(chans) for i in range(n)]

    # 1. Distorção / hard clipping: amostras encostando no teto (>= 0.995) em sequência
    clip_samples = sum(1 for v in xs if abs(v) >= 0.995)
    clip_ratio = clip_samples / n
    has_distortion = clip_ratio > 0.002

    # 2. Ruído de banda larga relativo ao pico espectral (mediana vs pico nas janelas ativas)
    fft_n = 2048
    hop = 1024
    win = _hann(fft_n)
    noise_rel_dbs: list[float] = []
    flatnesses: list[float] = []
    if n < fft_n:
        xs_pad = xs + [0.0] * (fft_n - n)
        starts: Iterable[int] = [0]
    else:
        xs_pad = xs
        starts = range(0, n - fft_n + 1, hop)

    # Considera apenas janelas com energia relevante (> -25 dB do pico RMS)
    frame_energies = []
    for st in starts:
        seg = xs_pad[st : st + fft_n]
        e = sum(v * v for v in seg) / fft_n
        frame_energies.append((st, e))
    max_e = max((e for _, e in frame_energies), default=0.0)

    for st, e in frame_energies:
        if e < max_e * 0.01:
            continue
        frame = [xs_pad[st + i] * win[i] for i in range(fft_n)]
        mag2 = _fft_mag_sq(frame)
        # Faixa 150 Hz .. 16 kHz
        b_lo = max(1, int(150 * fft_n / sr))
        b_hi = min(len(mag2) - 1, int(16000 * fft_n / sr))
        band = mag2[b_lo:b_hi]
        if not band:
            continue
        pk = max(band)
        if pk <= 1e-18:
            continue
        sorted_b = sorted(band)
        med = sorted_b[len(sorted_b) // 2]
        noise_rel_dbs.append(10.0 * math.log10(max(med, 1e-18) / pk))
        log_mean = sum(math.log(max(v, 1e-18)) for v in band) / len(band)
        arith_mean = sum(band) / len(band)
        flatnesses.append(math.exp(log_mean) / max(arith_mean, 1e-18))

    noise_floor_rel_db = round(sum(noise_rel_dbs) / len(noise_rel_dbs), 2) if noise_rel_dbs else -90.0
    spectral_flatness = round(sum(flatnesses) / len(flatnesses), 4) if flatnesses else 0.0
    has_broadband_noise = noise_floor_rel_db > -30.0 or spectral_flatness > 0.15

    # 3. Batimento / modulação de amplitude (oscilação 4–60 Hz no envelope RMS)
    env_hop = max(1, int(sr * 0.005))  # 200 Hz
    env = [
        math.sqrt(sum(v * v for v in xs[i : i + env_hop]) / max(1, len(xs[i : i + env_hop])))
        for i in range(0, n, env_hop)
    ]
    env_mean = sum(env) / max(1, len(env))
    # Remove média e mede profundidade de modulação em 4–55 Hz
    has_beating = False
    beating_depth = 0.0
    if len(env) >= 32 and env_mean > 1e-5:
        env_pow = 1
        while env_pow * 2 <= len(env) and env_pow < 256:
            env_pow *= 2
        e_win = _hann(env_pow)
        centered = [(env[i] - env_mean) * e_win[i] for i in range(env_pow)]
        emag = _fft_mag_sq(centered)
        env_sr = sr / env_hop
        e_lo = max(1, int(4.0 * env_pow / env_sr))
        e_hi = min(len(emag) - 1, int(55.0 * env_pow / env_sr))
        if e_hi > e_lo:
            peak_mod = math.sqrt(max(emag[e_lo:e_hi])) / (env_pow * 0.25)
            beating_depth = round(peak_mod / env_mean, 3)
            has_beating = beating_depth > 0.28

    dirty_flags = [
        name
        for name, flag in (
            ("distorcao", has_distortion),
            ("ruido_banda_larga", has_broadband_noise),
            ("batimento", has_beating),
        )
        if flag
    ]
    return {
        "file": str(path),
        "clip_ratio": round(clip_ratio, 5),
        "noise_floor_rel_db": noise_floor_rel_db,
        "spectral_flatness": spectral_flatness,
        "beating_depth": beating_depth,
        "dirty_flags": dirty_flags,
        "passes_graca": len(dirty_flags) == 0,
        "passes_carga": len(dirty_flags) >= 1,
    }


# ---------------------------------------------------------------------------
# CLI


def main() -> None:
    ap = argparse.ArgumentParser(description="Pós-processamento e QA de áudio (Infinity Adventure)")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_m = sub.add_parser("medir", help="Mede duração, pico dBFS e LUFS-I")
    p_m.add_argument("arquivo", type=Path)

    p_mu = sub.add_parser("musica", help="Processa música (-18 LUFS-I, OGG estéreo)")
    p_mu.add_argument("entrada", type=Path)
    p_mu.add_argument("saida", type=Path)
    p_mu.add_argument("--loop", action="store_true")
    p_mu.add_argument("--crossfade", type=float, default=2.5)
    p_mu.add_argument("--lufs", type=float, default=-18.0)

    p_ca = sub.add_parser("cama", help="Processa cama de ambiência (-26 LUFS-I, OGG loop)")
    p_ca.add_argument("entrada", type=Path)
    p_ca.add_argument("saida", type=Path)
    p_ca.add_argument("--crossfade", type=float, default=3.0)
    p_ca.add_argument("--lufs", type=float, default=-26.0)

    p_fa = sub.add_parser("fatiar", help="Fatia takes de SFX de um clipe longo")
    p_fa.add_argument("entrada", type=Path)
    p_fa.add_argument("saida_dir", type=Path)
    p_fa.add_argument("prefixo")
    p_fa.add_argument("--max-takes", type=int, default=4)
    p_fa.add_argument("--max-len", type=float, default=2.5)
    p_fa.add_argument("--threshold-db", type=float, default=-28.0)

    p_v3 = sub.add_parser("checar-v3", help="Checa regra espectral V3 (Graça limpa vs Carga suja)")
    p_v3.add_argument("arquivo", type=Path)
    p_v3.add_argument("--tipo", choices=["graca", "carga"], default=None)

    args = ap.parse_args()
    if args.cmd == "medir":
        print(json.dumps(measure_audio(args.arquivo), ensure_ascii=False, indent=2))
    elif args.cmd == "musica":
        res = process_track(args.entrada, args.saida, target_lufs=args.lufs, loop=args.loop, crossfade_s=args.crossfade)
        print(json.dumps(res, ensure_ascii=False, indent=2))
    elif args.cmd == "cama":
        res = process_track(args.entrada, args.saida, target_lufs=args.lufs, loop=True, crossfade_s=args.crossfade)
        print(json.dumps(res, ensure_ascii=False, indent=2))
    elif args.cmd == "fatiar":
        res = slice_sfx_takes(
            args.entrada,
            args.saida_dir,
            args.prefixo,
            max_takes=args.max_takes,
            max_len_s=args.max_len,
            threshold_db=args.threshold_db,
        )
        print(json.dumps(res, ensure_ascii=False, indent=2))
    elif args.cmd == "checar-v3":
        res = check_v3_spectrum(args.arquivo)
        print(json.dumps(res, ensure_ascii=False, indent=2))
        if args.tipo == "graca" and not res.get("passes_graca"):
            sys.exit(1)
        if args.tipo == "carga" and not res.get("passes_carga"):
            sys.exit(1)


if __name__ == "__main__":
    main()
