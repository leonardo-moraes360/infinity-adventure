#!/usr/bin/env python3
"""Gerador procedural dos efeitos sonoros do Infinity Adventure.

Só usa a biblioteca padrão do Python (e o `sox`, opcional, para converter os
ambientes em OGG). Cada som nasce de uma seed fixa, então rodar de novo gera
os mesmos arquivos byte a byte. Nenhum áudio de terceiros entra no projeto.

Uso:
    python3 tools/audio/sfx.py            # gera tudo em assets/audio/
    python3 tools/audio/sfx.py lobo_uivo  # gera só os ids pedidos

Saída:
    assets/audio/sfx/<categoria>/<id>_NN.wav   efeitos curtos (mono, 44,1 kHz, 16 bits)
    assets/audio/amb/<id>.ogg                  ambientes em loop (WAV se não houver sox)
    assets/audio/sfx_manifest.json             catálogo lido pelo jogo
"""

from __future__ import annotations

import json
import math
import random
import shutil
import struct
import subprocess
import sys
import wave
from pathlib import Path

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio"
TAU = 2.0 * math.pi
PEAK = 10 ** (-1.0 / 20.0)  # -1 dBFS

# ---------------------------------------------------------------------------
# Blocos básicos


def n_of(sec: float) -> int:
    return max(1, int(sec * SR))


def silence(sec: float) -> list[float]:
    return [0.0] * n_of(sec)


def noise(rng: random.Random, sec: float) -> list[float]:
    return [rng.uniform(-1.0, 1.0) for _ in range(n_of(sec))]


def brown(rng: random.Random, sec: float) -> list[float]:
    out, v = [], 0.0
    for _ in range(n_of(sec)):
        v = (v + rng.uniform(-1.0, 1.0) * 0.06) * 0.995
        out.append(v)
    return out


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def curve(points: list[tuple[float, float]], n: int) -> list[float]:
    """Envelope por pontos (t de 0 a 1, valor), interpolação linear."""
    out = []
    j = 0
    for i in range(n):
        t = i / max(1, n - 1)
        while j < len(points) - 2 and t > points[j + 1][0]:
            j += 1
        (t0, v0), (t1, v1) = points[j], points[j + 1]
        u = 0.0 if t1 == t0 else min(1.0, max(0.0, (t - t0) / (t1 - t0)))
        out.append(lerp(v0, v1, u))
    return out


def env_perc(n: int, attack: float, decay: float) -> list[float]:
    """Ataque linear (s) e queda exponencial (constante de tempo em s)."""
    a = n_of(attack)
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        else:
            out.append(math.exp(-(i - a) / (decay * SR)))
    return out


def osc(freq, sec: float, shape: str = "sine", phase: float = 0.0) -> list[float]:
    """Oscilador; `freq` pode ser número ou lista (um valor por amostra)."""
    n = n_of(sec)
    fl = freq if isinstance(freq, list) else None
    out, ph = [], phase
    for i in range(n):
        f = fl[min(i, len(fl) - 1)] if fl else freq
        ph = (ph + f / SR) % 1.0
        if shape == "sine":
            v = math.sin(TAU * ph)
        elif shape == "saw":
            v = 2.0 * ph - 1.0
        elif shape == "square":
            v = 1.0 if ph < 0.5 else -1.0
        elif shape == "tri":
            v = 4.0 * abs(ph - 0.5) - 1.0
        else:
            raise ValueError(shape)
        out.append(v)
    return out


def sweep(f0: float, f1: float, sec: float, exp: bool = True) -> list[float]:
    n = n_of(sec)
    if exp:
        return [f0 * (f1 / f0) ** (i / max(1, n - 1)) for i in range(n)]
    return [lerp(f0, f1, i / max(1, n - 1)) for i in range(n)]


def mul(a: list[float], b) -> list[float]:
    if isinstance(b, list):
        return [x * (b[i] if i < len(b) else 0.0) for i, x in enumerate(a)]
    return [x * b for x in a]


def mix(*layers: list[float], at: list[float] | None = None) -> list[float]:
    """Soma camadas; `at` dá o início de cada uma em segundos."""
    at = at or [0.0] * len(layers)
    n = max(n_of(t) + len(l) for t, l in zip(at, layers))
    out = [0.0] * n
    for t, l in zip(at, layers):
        o = int(t * SR)
        for i, x in enumerate(l):
            out[o + i] += x
    return out


def place(dst: list[float], src: list[float], t: float, gain: float = 1.0) -> None:
    o = int(t * SR)
    for i, x in enumerate(src):
        if 0 <= o + i < len(dst):
            dst[o + i] += x * gain


# --- Filtros ---------------------------------------------------------------


def lowpass1(x: list[float], cutoff) -> list[float]:
    out, y = [], 0.0
    cl = cutoff if isinstance(cutoff, list) else None
    for i, v in enumerate(x):
        c = cl[min(i, len(cl) - 1)] if cl else cutoff
        a = 1.0 - math.exp(-TAU * c / SR)
        y += a * (v - y)
        out.append(y)
    return out


def highpass1(x: list[float], cutoff: float) -> list[float]:
    lp = lowpass1(x, cutoff)
    return [a - b for a, b in zip(x, lp)]


def biquad(x: list[float], kind: str, freq, q: float = 0.707) -> list[float]:
    """Biquad RBJ (lowpass, highpass, bandpass). `freq` pode variar no tempo."""
    fl = freq if isinstance(freq, list) else None
    x1 = x2 = y1 = y2 = 0.0
    out = []
    coefs = None
    last_f = None
    for i, v in enumerate(x):
        f = fl[min(i, len(fl) - 1)] if fl else freq
        if coefs is None or (fl and (i & 31) == 0 and f != last_f):
            last_f = f
            f = min(max(f, 10.0), SR * 0.45)
            w = TAU * f / SR
            cw, sw = math.cos(w), math.sin(w)
            alpha = sw / (2.0 * q)
            if kind == "lowpass":
                b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
            elif kind == "highpass":
                b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
            elif kind == "bandpass":
                b0, b1, b2 = alpha, 0.0, -alpha
            else:
                raise ValueError(kind)
            a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
            coefs = (b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
        b0, b1, b2, a1, a2 = coefs
        y = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, v, y1, y
        out.append(y)
    return out


def formant(x: list[float], freqs: list[tuple[float, float, float]]) -> list[float]:
    """Banco de bandpass em paralelo: (freq, q, ganho)."""
    layers = [mul(biquad(x, "bandpass", f, q), g) for f, q, g in freqs]
    return mix(*layers)


def pluck(rng: random.Random, freq: float, sec: float, damp: float = 0.996, bright: float = 0.5) -> list[float]:
    """Karplus-Strong: corda dedilhada, timbre de alaúde."""
    period = max(2, int(SR / freq))
    buf = lowpass1([rng.uniform(-1, 1) for _ in range(period)], 2000 + 8000 * bright)
    out = []
    for i in range(n_of(sec)):
        j = i % period
        v = buf[j]
        nxt = buf[(j + 1) % period]
        buf[j] = damp * 0.5 * (v + nxt)
        out.append(v)
    return out


def bell(freq: float, sec: float, decay: float = 0.6) -> list[float]:
    """Sino simples por parciais inarmônicas."""
    n = n_of(sec)
    parts = [(1.0, 1.0, 1.0), (2.76, 0.45, 0.55), (5.4, 0.25, 0.35), (8.93, 0.12, 0.2)]
    out = [0.0] * n
    for ratio, amp, dk in parts:
        e = env_perc(n, 0.002, decay * dk)
        s = osc(freq * ratio, sec)
        for i in range(n):
            out[i] += s[i] * e[i] * amp
    return out


def tremolo(x: list[float], rate: float, depth: float) -> list[float]:
    return [v * (1.0 - depth * 0.5 * (1 + math.sin(TAU * rate * i / SR))) for i, v in enumerate(x)]


def jitter_am(rng: random.Random, x: list[float], rate: float, depth: float) -> list[float]:
    """Modulação de amplitude aleatória (aspereza de rosnado)."""
    step = max(1, int(SR / rate))
    out, cur, tgt = [], 1.0, 1.0
    for i, v in enumerate(x):
        if i % step == 0:
            tgt = 1.0 - depth * rng.random()
        cur += (tgt - cur) * 0.02
        out.append(v * cur)
    return out


def fade(x: list[float], fin: float = 0.002, fout: float = 0.01) -> list[float]:
    a, b = n_of(fin), n_of(fout)
    n = len(x)
    out = list(x)
    for i in range(min(a, n)):
        out[i] *= i / a
    for i in range(min(b, n)):
        out[n - 1 - i] *= i / b
    return out


def normalize(x: list[float], peak: float = PEAK) -> list[float]:
    m = max((abs(v) for v in x), default=0.0)
    if m < 1e-9:
        return x
    return [v * peak / m for v in x]


def softclip(x: list[float], drive: float = 1.5) -> list[float]:
    k = math.tanh(drive)
    return [math.tanh(v * drive) / k for v in x]


def trim_tail(x: list[float], thresh: float = 0.0015) -> list[float]:
    end = len(x)
    while end > 1 and abs(x[end - 1]) < thresh:
        end -= 1
    return x[: min(len(x), end + n_of(0.01))]


def seamless(x: list[float], cross: float) -> list[float]:
    """Fecha o loop: a cauda (cross s) faz crossfade com o começo."""
    c = n_of(cross)
    body = x[: len(x) - c]
    tail = x[len(x) - c :]
    for i in range(c):
        t = i / c
        body[i] = body[i] * math.sqrt(t) + tail[i] * math.sqrt(1 - t)
    return body


# ---------------------------------------------------------------------------
# Sons
#
# Cada receita recebe um rng (já com a seed da variação) e devolve amostras.


def passo_grama(rng):
    out = silence(0.16)
    for k in range(rng.randint(4, 7)):
        t = 0.004 + k * rng.uniform(0.006, 0.016)
        g = noise(rng, rng.uniform(0.012, 0.03))
        g = biquad(g, "bandpass", rng.uniform(2200, 4200), 1.2)
        g = mul(g, env_perc(len(g), 0.001, 0.008))
        place(out, g, t, rng.uniform(0.5, 1.0))
    body = biquad(noise(rng, 0.07), "lowpass", 700)
    place(out, mul(body, env_perc(len(body), 0.003, 0.02)), 0.0, 0.8)
    return fade(trim_tail(out))


def passo_trilha(rng):
    out = silence(0.16)
    thud = biquad(noise(rng, 0.09), "lowpass", rng.uniform(380, 520), 1.0)
    place(out, mul(thud, env_perc(len(thud), 0.002, 0.025)), 0.0, 1.4)
    for _ in range(rng.randint(3, 6)):
        c = biquad(noise(rng, 0.006), "bandpass", rng.uniform(1500, 3200), 2.0)
        place(out, mul(c, env_perc(len(c), 0.0005, 0.002)), rng.uniform(0.005, 0.06), rng.uniform(0.3, 0.6))
    return fade(trim_tail(out))


# --- Foley de passos (som.md §3.7): 5 superfícies e a camada de armadura por corpo.


def passo_folhas(rng):
    out = passo_grama(rng)
    crunch = silence(0.18)
    for _ in range(rng.randint(6, 10)):
        c = biquad(noise(rng, rng.uniform(0.006, 0.02)), "bandpass", rng.uniform(1800, 5000), 1.0)
        place(crunch, mul(c, env_perc(len(c), 0.0008, 0.006)), rng.uniform(0.0, 0.1), rng.uniform(0.4, 0.9))
    return fade(trim_tail(mix(mul(out, 0.6), crunch)))


def passo_pedra(rng):
    out = silence(0.14)
    tap = biquad(noise(rng, 0.03), "bandpass", rng.uniform(900, 1400), 2.5)
    place(out, mul(tap, env_perc(len(tap), 0.0005, 0.008)), 0.0, 1.2)
    heel = biquad(noise(rng, 0.05), "lowpass", 500)
    place(out, mul(heel, env_perc(len(heel), 0.002, 0.015)), 0.0, 0.7)
    grit_s = biquad(noise(rng, 0.04), "highpass", 4000)
    place(out, mul(grit_s, env_perc(len(grit_s), 0.001, 0.01)), rng.uniform(0.01, 0.03), 0.2)
    return fade(trim_tail(out))


def passo_agua(rng):
    out = silence(0.3)
    splash = biquad(noise(rng, 0.2), "bandpass", sweep(rng.uniform(600, 900), rng.uniform(1800, 2600), 0.2), 0.9)
    place(out, mul(splash, curve([(0, 0), (0.1, 1), (1, 0)], len(splash))), 0.0, 1.0)
    for _ in range(rng.randint(3, 6)):
        d = rng.uniform(0.03, 0.07)
        f0 = rng.uniform(500, 1000)
        b = mul(osc(sweep(f0, f0 * 1.8, d), d), curve([(0, 0), (0.2, 1), (1, 0)], n_of(d)))
        place(out, b, rng.uniform(0.04, 0.22), rng.uniform(0.15, 0.35))
    return fade(trim_tail(out))


def foley_placa(rng):
    out = silence(0.2)
    for _ in range(rng.randint(3, 5)):
        c = biquad(noise(rng, 0.02), "bandpass", rng.uniform(2500, 4500), 4.0)
        place(out, mul(c, env_perc(len(c), 0.0004, 0.01)), rng.uniform(0.0, 0.08), rng.uniform(0.4, 1.0))
    ring = mul(osc(rng.uniform(1800, 2400), 0.12), env_perc(n_of(0.12), 0.001, 0.03))
    place(out, ring, 0.01, 0.15)
    return fade(trim_tail(out))


def foley_tecido(rng):
    rustle = biquad(noise(rng, 0.16), "bandpass", rng.uniform(1500, 2500), 0.7)
    return fade(mul(rustle, curve([(0, 0), (0.3, 1), (1, 0)], len(rustle))))


def whoosh(rng, sec, f0, f1, q=1.4):
    n = noise(rng, sec)
    n = biquad(n, "bandpass", sweep(f0, f1, sec), q)
    return mul(n, curve([(0, 0), (0.35, 1), (1, 0)], len(n)))


def golpe_espada(rng):
    w = whoosh(rng, 0.24, rng.uniform(600, 800), rng.uniform(2800, 3600), 1.6)
    ring = mul(osc(rng.uniform(2400, 2700), 0.12), env_perc(n_of(0.12), 0.002, 0.03))
    return fade(mix(w, mul(ring, 0.06), at=[0, 0.08]))


def ataque_acerto(rng):
    thump = mul(osc(sweep(150, 55, 0.14), 0.14), env_perc(n_of(0.14), 0.001, 0.05))
    crack = biquad(noise(rng, 0.05), "lowpass", 2600)
    crack = mul(crack, env_perc(len(crack), 0.0005, 0.012))
    slap = biquad(noise(rng, 0.03), "bandpass", rng.uniform(900, 1300), 1.5)
    slap = mul(slap, env_perc(len(slap), 0.0005, 0.01))
    return fade(softclip(mix(mul(thump, 1.0), mul(crack, 0.8), mul(slap, 0.6)), 1.6))


def ataque_erro(rng):
    return fade(mul(whoosh(rng, 0.2, 1800, 500, 1.2), 0.7))


def disparo_flecha(rng):
    twang = pluck(rng, rng.uniform(150, 175), 0.35, 0.985, 0.8)
    twang = mul(twang, env_perc(len(twang), 0.001, 0.08))
    swish = whoosh(rng, 0.18, 2500, 5500, 2.0)
    return fade(mix(mul(twang, 1.0), mul(swish, 0.45), at=[0, 0.02]))


def magia_fogo(rng):
    sec = 0.55
    roar = biquad(noise(rng, sec), "lowpass", sweep(300, 2200, sec), 0.9)
    roar = mul(roar, curve([(0, 0), (0.25, 1), (0.6, 0.7), (1, 0)], len(roar)))
    out = mix(roar)
    for _ in range(14):
        c = biquad(noise(rng, 0.004), "highpass", 2500)
        place(out, mul(c, env_perc(len(c), 0.0003, 0.001)), rng.uniform(0.05, 0.5), rng.uniform(0.3, 0.8))
    return fade(softclip(out, 1.4))


def magia_luz(rng):
    out = silence(0.9)
    notes = [880.0, 1108.7, 1318.5, 1760.0]
    for i, f in enumerate(notes):
        place(out, bell(f * rng.uniform(0.997, 1.003), 0.7, 0.35), i * 0.05, 0.5)
    sh = biquad(noise(rng, 0.6), "highpass", 6000)
    sh = mul(sh, curve([(0, 0), (0.2, 1), (1, 0)], len(sh)))
    place(out, sh, 0.0, 0.08)
    return fade(trim_tail(out), fout=0.05)


def magia_sombra(rng):
    sec = 0.7
    f = sweep(210, 70, sec)
    mod = osc([x * 1.5 for x in f], sec)
    car = []
    ph = 0.0
    for i in range(len(mod)):
        ph = (ph + (f[i] + mod[i] * f[i] * 1.8) / SR) % 1.0
        car.append(math.sin(TAU * ph))
    car = lowpass1(car, 1400)
    car = mul(car, curve([(0, 0), (0.15, 1), (0.7, 0.6), (1, 0)], len(car)))
    hiss = biquad(noise(rng, sec), "bandpass", sweep(1800, 400, sec), 2.0)
    hiss = mul(hiss, curve([(0, 0), (0.2, 1), (1, 0)], len(hiss)))
    return fade(tremolo(mix(car, mul(hiss, 0.35)), 11, 0.35))


def voz(rng, sec, f0, f1, vowel, breath=0.25, vib=(5.0, 0.0)):
    """Vogal sintética: serra + formantes. vowel = lista (freq, q, ganho)."""
    n = n_of(sec)
    fs = sweep(f0, f1, sec)
    fs = [f * (1 + vib[1] * math.sin(TAU * vib[0] * i / SR)) for i, f in enumerate(fs)]
    src = mix(osc(fs, sec, "saw"), mul(noise(rng, sec), breath))
    return formant(src, vowel)[:n]


def dano_jogador(rng):
    hit = ataque_acerto(rng)
    v = voz(rng, 0.22, rng.uniform(260, 300), rng.uniform(170, 190),
            [(700, 4, 1.0), (1150, 5, 0.6), (2600, 6, 0.25)], 0.4)
    v = mul(v, curve([(0, 0), (0.08, 1), (0.5, 0.6), (1, 0)], len(v)))
    return fade(mix(mul(hit, 0.6), mul(normalize(v), 0.7), at=[0, 0.02]))


def morte_jogador(rng):
    out = silence(1.8)
    # acorde menor descendo, tom de alaúde
    for i, f in enumerate([220.0, 261.6, 329.6]):
        p = pluck(rng, f, 1.6, 0.9975, 0.4)
        place(out, p, i * 0.09, 0.5)
    for i, f in enumerate([196.0, 233.1, 293.7]):
        p = pluck(rng, f, 1.2, 0.997, 0.3)
        place(out, p, 0.55 + i * 0.11, 0.45)
    thud = mul(osc(sweep(90, 40, 0.4), 0.4), env_perc(n_of(0.4), 0.002, 0.12))
    place(out, thud, 0.0, 0.9)
    return fade(trim_tail(out), fout=0.15)


def retorno_vila(rng):
    out = silence(1.2)
    for i, f in enumerate([392.0, 493.9, 587.3, 784.0]):
        place(out, bell(f, 0.9, 0.5), i * 0.11, 0.4)
    sh = biquad(noise(rng, 0.9), "bandpass", sweep(1500, 6000, 0.9), 1.5)
    place(out, mul(sh, curve([(0, 0), (0.5, 1), (1, 0)], len(sh))), 0.0, 0.12)
    return fade(trim_tail(out), fout=0.1)


VOGAL_UU = [(650, 5, 1.0), (1050, 6, 0.5), (2400, 8, 0.15)]


def lobo_uivo(rng):
    sec = 2.3
    n = n_of(sec)
    base = rng.uniform(0.95, 1.05)
    fs = curve([(0, 330), (0.18, 520), (0.7, 560), (1, 400)], n)
    fs = [f * base * (1 + 0.012 * math.sin(TAU * 5.5 * i / SR)) for i, f in enumerate(fs)]
    core = osc(fs, sec, "sine")
    harm = osc([f * 2 for f in fs], sec, "sine")
    src = mix(core, mul(harm, 0.35), mul(osc(fs, sec, "saw"), 0.12))
    breath = biquad(noise(rng, sec), "bandpass", [f * 2 for f in fs], 3.0)
    v = mix(formant(src, VOGAL_UU), mul(breath, 0.25))
    v = mul(v, curve([(0, 0), (0.12, 0.8), (0.5, 1), (0.85, 0.7), (1, 0)], len(v)))
    # eco curto de mata
    out = silence(sec + 0.6)
    place(out, v, 0)
    place(out, lowpass1(v, 1500), 0.23, 0.22)
    place(out, lowpass1(v, 1000), 0.47, 0.1)
    return fade(trim_tail(out), fout=0.2)


def lobo_rosnado(rng):
    sec = 1.0
    fs = [rng.uniform(80, 95) * (1 + 0.04 * math.sin(TAU * 3 * i / SR)) for i in range(n_of(sec))]
    src = mix(osc(fs, sec, "saw"), mul(noise(rng, sec), 0.6))
    v = formant(src, [(350, 3, 1.0), (800, 4, 0.6), (2000, 5, 0.2)])
    v = jitter_am(rng, v, 38, 0.85)
    v = mul(v, curve([(0, 0), (0.15, 1), (0.8, 0.9), (1, 0)], len(v)))
    return fade(softclip(normalize(v), 2.0))


def lobo_mordida(rng):
    snap = biquad(noise(rng, 0.03), "highpass", 1800)
    snap = mul(snap, env_perc(len(snap), 0.0003, 0.006))
    click = mul(osc(rng.uniform(1800, 2300), 0.02, "square"), env_perc(n_of(0.02), 0.0002, 0.003))
    thud = mul(osc(sweep(130, 60, 0.12), 0.12), env_perc(n_of(0.12), 0.001, 0.04))
    growl = lobo_rosnado(rng)[: n_of(0.25)]
    growl = mul(growl, curve([(0, 1), (1, 0)], len(growl)))
    return fade(mix(mul(snap, 0.9), mul(click, 0.25), thud, mul(growl, 0.4), at=[0.0, 0.002, 0.004, 0.0]))


def lobo_dano(rng):
    v = voz(rng, 0.2, rng.uniform(950, 1100), rng.uniform(560, 650),
            [(900, 4, 1.0), (1700, 5, 0.5), (3000, 6, 0.2)], 0.2)
    v = mul(v, curve([(0, 0), (0.05, 1), (0.4, 0.8), (1, 0)], len(v)))
    return fade(normalize(v))


def lobo_morte(rng):
    out = silence(1.3)
    w1 = voz(rng, 0.25, 1000, 700, [(900, 4, 1.0), (1600, 5, 0.4)], 0.25)
    w1 = mul(w1, curve([(0, 0), (0.1, 1), (1, 0)], len(w1)))
    w2 = voz(rng, 0.8, 720, 300, [(800, 4, 1.0), (1300, 5, 0.4)], 0.35, (6.0, 0.03))
    w2 = mul(w2, curve([(0, 0), (0.1, 0.8), (0.6, 0.4), (1, 0)], len(w2)))
    thud = mul(osc(sweep(100, 45, 0.3), 0.3), env_perc(n_of(0.3), 0.002, 0.08))
    place(out, normalize(w1), 0.0, 0.8)
    place(out, normalize(w2), 0.22, 0.6)
    place(out, thud, 0.75, 0.6)
    return fade(trim_tail(out), fout=0.1)


def gole(rng):
    sec = 0.09
    b = osc(sweep(rng.uniform(180, 230), rng.uniform(420, 520), sec), sec)
    b = mul(b, curve([(0, 0), (0.2, 1), (1, 0)], len(b)))
    w = biquad(noise(rng, sec), "bandpass", 600, 3.0)
    return mix(b, mul(w, 0.4))


def pocao_beber(rng):
    out = silence(0.9)
    cork = mix(mul(osc(sweep(900, 1400, 0.03), 0.03), env_perc(n_of(0.03), 0.0005, 0.008)),
               mul(biquad(noise(rng, 0.02), "bandpass", 2500, 2.0), env_perc(n_of(0.02), 0.0003, 0.004)))
    place(out, cork, 0.0, 0.8)
    for k in range(3):
        place(out, gole(rng), 0.14 + k * rng.uniform(0.16, 0.2), 0.8)
    place(out, bell(rng.uniform(2300, 2500), 0.4, 0.15), 0.72, 0.18)
    return fade(trim_tail(out), fout=0.05)


def pocao_vazia(rng):
    a = mul(osc(sweep(240, 230, 0.09), 0.09, "tri"), env_perc(n_of(0.09), 0.002, 0.03))
    b = mul(osc(sweep(170, 160, 0.14), 0.14, "tri"), env_perc(n_of(0.14), 0.002, 0.05))
    knock = biquad(noise(rng, 0.03), "bandpass", 700, 2.0)
    knock = mul(knock, env_perc(len(knock), 0.0005, 0.008))
    return fade(mix(a, b, knock, at=[0.0, 0.1, 0.0]))


def item_drop(rng):
    out = silence(0.6)
    t, g = 0.0, 1.0
    f = rng.uniform(1900, 2200)
    for _ in range(4):
        place(out, bell(f, 0.25, 0.08), t, g * 0.5)
        k = biquad(noise(rng, 0.01), "bandpass", 1200, 2.0)
        place(out, mul(k, env_perc(len(k), 0.0003, 0.003)), t, g * 0.4)
        t += 0.11 * g
        g *= 0.6
    return fade(trim_tail(out))


def xp_ganho(rng):
    s = osc(sweep(1400, 2100, 0.08), 0.14)
    s = mul(s, env_perc(len(s), 0.002, 0.04))
    s2 = mul(osc(2800, 0.1), env_perc(n_of(0.1), 0.002, 0.03))
    return fade(mix(mul(s, 0.6), mul(s2, 0.2), at=[0, 0.04]))


def level_up(rng):
    out = silence(2.0)
    notas = [261.6, 329.6, 392.0, 523.3]  # dó maior, alaúde
    for i, f in enumerate(notas):
        place(out, pluck(rng, f, 1.4, 0.998, 0.6), i * 0.09, 0.55)
    for i, f in enumerate([523.3, 659.3, 784.0, 1046.5]):
        place(out, bell(f, 1.2, 0.6), 0.36 + i * 0.07, 0.25)
    sh = biquad(noise(rng, 1.2), "highpass", 5000)
    place(out, mul(sh, curve([(0, 0), (0.3, 1), (1, 0)], len(sh))), 0.3, 0.06)
    return fade(trim_tail(out), fout=0.2)


def tambor(rng, f=70.0, sec=0.5):
    body = mul(osc(sweep(f * 1.8, f, 0.08) + [f] * n_of(sec), sec), env_perc(n_of(sec), 0.001, 0.15))
    skin = biquad(noise(rng, 0.05), "lowpass", 1500)
    skin = mul(skin, env_perc(len(skin), 0.0005, 0.01))
    return mix(body, mul(skin, 0.5))


def classe_escolhida(rng):
    out = silence(2.6)
    place(out, tambor(rng, 65, 0.6), 0.0, 0.9)
    place(out, tambor(rng, 65, 0.6), 0.2, 0.6)
    acorde = [196.0, 246.9, 293.7, 392.0, 493.9]  # sol maior
    for i, f in enumerate(acorde):
        place(out, pluck(rng, f, 2.0, 0.9985, 0.6), 0.42 + i * 0.025, 0.45)
    for i, f in enumerate([784.0, 987.8, 1174.7, 1568.0]):
        place(out, bell(f, 1.6, 0.8), 0.5 + i * 0.12, 0.2)
    return fade(trim_tail(out), fout=0.3)


def ui_clique(rng):
    k = biquad(noise(rng, 0.03), "bandpass", 1800, 3.0)
    k = mul(k, env_perc(len(k), 0.0003, 0.004))
    t = mul(osc(950, 0.04), env_perc(n_of(0.04), 0.0005, 0.008))
    return fade(mix(k, mul(t, 0.6)))


def ui_dois_tons(rng, f0, f1):
    a = mul(pluck(rng, f0, 0.25, 0.99, 0.7), env_perc(n_of(0.25), 0.001, 0.06))
    b = mul(pluck(rng, f1, 0.3, 0.99, 0.7), env_perc(n_of(0.3), 0.001, 0.08))
    return fade(mix(a, b, at=[0, 0.07]))


def ui_abrir(rng):
    return ui_dois_tons(rng, 440.0, 659.3)


def ui_fechar(rng):
    return ui_dois_tons(rng, 659.3, 440.0)


def ui_erro(rng):
    a = lowpass1(osc(155, 0.11, "square"), 900)
    b = lowpass1(osc(130, 0.16, "square"), 900)
    a = mul(a, env_perc(len(a), 0.002, 0.05))
    b = mul(b, env_perc(len(b), 0.002, 0.07))
    return fade(mix(a, b, at=[0, 0.12]))


def ui_notificacao(rng):
    out = silence(0.7)
    place(out, pluck(rng, 587.3, 0.6, 0.996, 0.6), 0.0, 0.6)
    place(out, pluck(rng, 880.0, 0.6, 0.996, 0.6), 0.09, 0.5)
    return fade(trim_tail(out), fout=0.05)


# --- Ambientes (loops) ------------------------------------------------------


def vento(rng, sec, cutoff=500, depth=0.6):
    w = brown(rng, sec)
    w = lowpass1(w, cutoff)
    n = len(w)
    lfo = curve([(i / 8, rng.uniform(1 - depth, 1.0)) for i in range(9)], n)
    return mul(highpass1(w, 60), lfo)


def passaro(rng):
    out = silence(0.8)
    t = 0.0
    base = rng.uniform(2600, 4200)
    for _ in range(rng.randint(2, 5)):
        d = rng.uniform(0.04, 0.09)
        c = osc(sweep(base * rng.uniform(0.8, 1.0), base * rng.uniform(1.1, 1.5), d), d)
        c = mul(c, curve([(0, 0), (0.2, 1), (1, 0)], len(c)))
        place(out, c, t, rng.uniform(0.5, 1.0))
        t += d + rng.uniform(0.02, 0.08)
    return trim_tail(out)


def grilos(rng, sec):
    out = silence(sec)
    f = rng.uniform(4300, 4800)
    t = rng.uniform(0, 0.5)
    while t < sec - 0.3:
        for p in range(rng.randint(2, 4)):
            c = mul(osc(f, 0.025), curve([(0, 0), (0.3, 1), (1, 0)], n_of(0.025)))
            place(out, c, t + p * 0.035, 1.0)
        t += rng.uniform(0.35, 0.9)
    return out


def corvo(rng):
    out = silence(1.0)
    for k in range(rng.randint(1, 3)):
        v = voz(rng, 0.22, 560, 470, [(1100, 5, 1.0), (1700, 6, 0.6), (2600, 6, 0.3)], 0.6)
        v = mul(softclip(normalize(v), 2.5), curve([(0, 0), (0.1, 1), (0.7, 0.8), (1, 0)], len(v)))
        place(out, v, k * 0.3, 1.0)
    return trim_tail(out)


def amb_vila(rng):
    sec, cross = 24.0, 2.0
    total = sec + cross
    out = mul(vento(rng, total, 450, 0.5), 1.0)
    out = normalize(out, 0.35)
    t = rng.uniform(0.5, 2.0)
    while t < total - 1.0:
        place(out, lowpass1(passaro(rng), 6000), t, rng.uniform(0.06, 0.14))
        t += rng.uniform(1.2, 4.5)
    return seamless(out, cross)


def amb_floresta(rng):
    sec, cross = 30.0, 2.0
    total = sec + cross
    ar = normalize(vento(rng, total, 350, 0.6), 0.3)
    folhas = biquad(noise(rng, total), "bandpass", 2200, 0.6)
    folhas = mul(folhas, curve([(i / 12, rng.uniform(0.05, 1.0)) for i in range(13)], len(folhas)))
    out = mix(ar, mul(normalize(folhas), 0.06), mul(grilos(rng, total), 0.025))
    for t in (rng.uniform(5, 9), rng.uniform(18, 25)):
        place(out, lowpass1(corvo(rng), 3500), t, 0.07)
    return seamless(out, cross)


def lanterna_crepitar(rng):
    sec, cross = 8.0, 1.0
    total = sec + cross
    out = mul(normalize(lowpass1(brown(rng, total), 250)), 0.25)
    t = 0.0
    while t < total:
        c = biquad(noise(rng, 0.005), "bandpass", rng.uniform(1500, 5000), 1.5)
        place(out, mul(c, env_perc(len(c), 0.0002, rng.uniform(0.0008, 0.003))), t, rng.uniform(0.2, 1.0))
        t += rng.expovariate(14.0)
    return seamless(out, cross)


def poco_agua(rng):
    sec, cross = 10.0, 1.0
    total = sec + cross
    out = mul(normalize(biquad(noise(rng, total), "lowpass", 400)), 0.1)
    t = rng.uniform(0.2, 0.8)
    while t < total - 0.3:
        d = rng.uniform(0.04, 0.09)
        f0 = rng.uniform(500, 1100)
        b = osc(sweep(f0, f0 * rng.uniform(1.6, 2.4), d), d)
        b = mul(b, curve([(0, 0), (0.15, 1), (1, 0)], len(b)))
        place(out, b, t, rng.uniform(0.15, 0.5))
        t += rng.uniform(0.3, 1.6)
    return seamless(out, cross)


# --- Ambiência em camadas (som.md §3.3): cama por zona × período e eventos soltos. ------


def agua(rng, sec, level=0.12):
    return mul(normalize(biquad(noise(rng, sec), "lowpass", 600)), level)


def sapos(rng, sec):
    out = silence(sec)
    t = rng.uniform(0.2, 1.0)
    while t < sec - 0.4:
        f = rng.uniform(280, 420)
        for k in range(rng.randint(2, 4)):
            c = mul(osc(f, 0.06, "saw"), curve([(0, 0), (0.2, 1), (1, 0)], n_of(0.06)))
            place(out, lowpass1(c, 1200), t + k * 0.09, rng.uniform(0.4, 0.8))
        t += rng.uniform(0.8, 2.5)
    return out


def coruja_pio(rng):
    out = silence(1.2)
    for k in range(2):
        f = rng.uniform(380, 440) * (0.9 if k else 1.0)
        o = mul(osc(f, 0.35), curve([(0, 0), (0.25, 1), (0.8, 0.7), (1, 0)], n_of(0.35)))
        place(out, lowpass1(o, 1200), k * 0.5, 0.8)
    return trim_tail(out)


def _cama(rng, sec, layers):
    total = sec + 2.0
    out = silence(total)
    for fn, gain in layers:
        out = mix(out, mul(fn(rng, total), gain))
    return seamless(out, 2.0)


def _pontuar(rng, out, ev, gain, every):
    t = rng.uniform(0.5, every)
    while t < len(out) / SR - 1.5:
        place(out, ev(rng), t, gain)
        t += rng.uniform(every * 0.5, every * 1.5)
    return out


def amb_vila_noite(rng):
    return _cama(rng, 24.0, [(lambda r, s: normalize(vento(r, s, 300, 0.4), 0.2), 1.0), (grilos, 0.03)])


def amb_campos_dia(rng):
    def trigo(r, s):
        t = biquad(noise(r, s), "bandpass", 1800, 0.5)
        return mul(normalize(t), curve([(i / 10, r.uniform(0.1, 1.0)) for i in range(11)], n_of(s)))
    return _cama(rng, 24.0, [(lambda r, s: normalize(vento(r, s, 600, 0.6), 0.25), 1.0), (trigo, 0.05), (agua, 0.5)])


def amb_campos_noite(rng):
    return _cama(rng, 24.0, [(agua, 0.7), (sapos, 0.06), (grilos, 0.015)])


def amb_orla_dia(rng):
    out = _cama(rng, 24.0, [(lambda r, s: normalize(vento(r, s, 400, 0.5), 0.28), 1.0)])
    return _pontuar(rng, out, lambda r: lowpass1(passaro(r), 6000), 0.1, 2.5)


def amb_orla_noite(rng):
    out = _cama(rng, 24.0, [(lambda r, s: normalize(vento(r, s, 300, 0.4), 0.2), 1.0), (grilos, 0.03)])
    return _pontuar(rng, out, coruja_pio, 0.08, 9.0)


def amb_floresta_noite(rng):
    def insetos(r, s):
        b = biquad(noise(r, s), "bandpass", 5200, 8.0)
        return mul(normalize(b), 1.0)
    out = _cama(rng, 28.0, [(lambda r, s: normalize(vento(r, s, 280, 0.5), 0.2), 1.0), (insetos, 0.02), (grilos, 0.02)])
    return _pontuar(rng, out, lambda r: lowpass1(lobo_uivo(r), 1500), 0.05, 12.0)


def amb_pinheiral_dia(rng):
    seco = lambda r, s: normalize(highpass1(vento(r, s, 900, 0.8), 200), 0.3)
    return _cama(rng, 24.0, [(seco, 1.0)])


def amb_pinheiral_noite(rng):
    return _cama(rng, 24.0, [(lambda r, s: normalize(vento(r, s, 250, 0.7), 0.12), 1.0)])


def amb_colinas_dia(rng):
    alto = lambda r, s: normalize(vento(r, s, 1100, 0.85), 0.35)
    return _cama(rng, 24.0, [(alto, 1.0)])


def amb_colinas_noite(rng):
    frio = lambda r, s: normalize(highpass1(vento(r, s, 1400, 0.9), 400), 0.25)
    return _cama(rng, 24.0, [(frio, 1.0)])


def amb_guerra(rng):
    """Camada de guerra distante (V2): metal batendo, caixa de marcha abafada, estrondos."""
    out = _cama(rng, 30.0, [(lambda r, s: normalize(lowpass1(brown(r, s), 120), 0.15), 1.0)])
    out = _pontuar(rng, out, lambda r: lowpass1(evt_metal_estaca(r), 2500), 0.25, 5.0)
    out = _pontuar(rng, out, lambda r: lowpass1(evt_caixa_marcha(r), 900), 0.3, 9.0)
    return _pontuar(rng, out, lambda r: lowpass1(evt_estrondo(r), 300), 0.4, 14.0)


def toc(rng, f, sec=0.05, q=4.0):
    t = biquad(noise(rng, sec), "bandpass", f, q)
    return mul(t, env_perc(len(t), 0.0005, sec / 4))


def evt_poco_manivela(rng):
    out = silence(1.2)
    for k in range(rng.randint(4, 7)):
        place(out, biquad(noise(rng, 0.09), "bandpass", rng.uniform(700, 900), 8.0), k * 0.16, 0.6)
    return fade(trim_tail(out))


def evt_martelo(rng):
    out = silence(1.6)
    for k in range(rng.randint(2, 4)):
        place(out, mix(toc(rng, 2600, 0.04, 6.0), mul(osc(rng.uniform(1700, 2000), 0.4), env_perc(n_of(0.4), 0.001, 0.12))), k * 0.45, 0.7)
    return fade(trim_tail(out))


def evt_sino(rng):
    return fade(trim_tail(lowpass1(bell(rng.uniform(300, 340) * 1.01, 2.5, 1.2), 3000)), fout=0.2)


def evt_carroca(rng):
    out = mul(normalize(lowpass1(brown(rng, 3.0), 300)), 0.5)
    return fade(_pontuar(rng, out, lambda r: toc(r, r.uniform(500, 900), 0.06, 3.0), 0.5, 0.35), fin=0.6, fout=0.8)


def evt_chapa(rng):
    out = silence(1.4)
    for k in range(rng.randint(2, 3)):
        hit = mix(toc(rng, 1400, 0.06, 2.0), mul(osc(rng.uniform(380, 460), 0.6), env_perc(n_of(0.6), 0.002, 0.2)))
        place(out, softclip(hit, 1.5), k * rng.uniform(0.2, 0.4), 0.6)
    return fade(trim_tail(out))


def evt_moinho(rng):
    out = silence(2.0)
    for k in range(3):
        c = biquad(noise(rng, 0.4), "bandpass", sweep(300, 520, 0.4), 9.0)
        place(out, mul(c, curve([(0, 0), (0.5, 1), (1, 0)], len(c))), k * 0.6, 0.6)
    return fade(trim_tail(out))


def evt_peixe(rng):
    s = biquad(noise(rng, 0.25), "bandpass", 1500, 1.0)
    return fade(mul(s, curve([(0, 0), (0.05, 1), (1, 0)], len(s))))


def evt_galho(rng):
    return fade(mix(toc(rng, 2200, 0.03, 3.0), mul(toc(rng, 900, 0.05, 2.0), 0.6), at=[0.0, 0.02]))


def evt_amuleto(rng):
    out = silence(0.8)
    for k in range(rng.randint(3, 5)):
        place(out, toc(rng, rng.uniform(600, 900), 0.08, 7.0), k * rng.uniform(0.08, 0.16), 0.7)
    return fade(trim_tail(out))


def evt_sussurro(rng):
    w = biquad(noise(rng, 1.6), "bandpass", sweep(800, 1400, 1.6), 3.0)
    return fade(tremolo(mul(w, curve([(0, 0), (0.3, 1), (0.7, 0.8), (1, 0)], len(w))), 3.0, 0.6))


def evt_metal_estaca(rng):
    return fade(trim_tail(mix(toc(rng, 2000, 0.03, 8.0), mul(osc(rng.uniform(900, 1300), 0.8), env_perc(n_of(0.8), 0.001, 0.25)))))


def evt_terra_cratera(rng):
    t = lowpass1(noise(rng, 1.2), 1500)
    return fade(mul(t, curve([(0, 0), (0.1, 1), (1, 0)], len(t))))


def evt_caixa_marcha(rng):
    out = silence(2.4)
    for k in range(8):
        place(out, biquad(noise(rng, 0.08), "bandpass", 300, 1.5), k * 0.28 + (0.07 if k % 2 else 0.0), 0.5 if k % 4 else 0.9)
    return fade(trim_tail(lowpass1(out, 1200)))


def evt_estrondo(rng):
    b = mul(osc(sweep(60, 30, 2.0), 2.0), env_perc(n_of(2.0), 0.05, 0.6))
    r = mul(normalize(lowpass1(brown(rng, 2.0), 150)), 0.6)
    return fade(mix(b, mul(r, curve([(0, 0), (0.1, 1), (1, 0)], len(r)))))


def evt_cascalho(rng):
    out = silence(1.0)
    for _ in range(rng.randint(8, 14)):
        place(out, toc(rng, rng.uniform(1500, 4000), 0.02, 2.0), rng.uniform(0, 0.8), rng.uniform(0.2, 0.7))
    return fade(trim_tail(out))


def evt_bandeira(rng):
    out = silence(1.2)
    for k in range(rng.randint(3, 6)):
        f = biquad(noise(rng, 0.07), "bandpass", rng.uniform(900, 1600), 1.5)
        place(out, mul(f, env_perc(len(f), 0.002, 0.03)), k * rng.uniform(0.12, 0.2), 0.7)
    return fade(trim_tail(out))


# --- Clima no som (som.md §3.11, V12): camadas por estado e avisos diegéticos. --------


def chuva_cama(rng, sec, forte=False):
    base = biquad(noise(rng, sec), "bandpass", 3200 if forte else 4500, 0.4)
    out = mul(normalize(base), 0.35 if forte else 0.18)
    gotas = silence(sec)
    t = 0.0
    while t < sec - 0.05:
        place(gotas, toc(rng, rng.uniform(2500, 6000), 0.01, 3.0), t, rng.uniform(0.1, 0.4))
        t += rng.expovariate(60.0 if forte else 25.0)
    if forte:
        calha = mul(normalize(biquad(noise(rng, sec), "lowpass", 700)), 0.12)
        out = mix(out, calha)
    return mix(out, mul(gotas, 0.5))


def amb_clima_garoa(rng):
    return seamless(chuva_cama(rng, 22.0), 2.0)


def amb_clima_chuva(rng):
    return seamless(chuva_cama(rng, 22.0, True), 2.0)


def amb_clima_vento(rng):
    out = normalize(vento(rng, 22.0, 900, 0.9), 0.35)
    assobio = mul(osc(sweep(900, 1300, 22.0), 22.0), curve([(i / 6, rng.uniform(0.0, 1.0)) for i in range(7)], n_of(22.0)))
    return seamless(mix(out, mul(lowpass1(assobio, 1500), 0.04)), 2.0)


def amb_clima_neblina(rng):
    abafado = normalize(lowpass1(brown(rng, 22.0), 300), 0.2)
    return seamless(_pontuar(rng, abafado, lambda r: toc(r, r.uniform(1500, 2500), 0.02, 4.0), 0.25, 1.5), 2.0)


def amb_clima_cinza(rng):
    chiado = mul(normalize(biquad(noise(rng, 22.0), "highpass", 5000)), 0.08)
    return seamless(mix(chiado, normalize(vento(rng, 22.0, 300, 0.5), 0.15)), 2.0)


def trovao(rng):
    sec = rng.uniform(2.5, 3.5)
    r = normalize(lowpass1(brown(rng, sec), rng.uniform(140, 220)))
    crack = mul(biquad(noise(rng, 0.3), "lowpass", 1500), env_perc(n_of(0.3), 0.005, 0.1))
    env = curve([(0, 0), (0.05, 1), (0.3, 0.6), (1, 0)], len(r))
    return fade(mix(mul(r, env), mul(crack, 0.4)))


def clima_aviso_chuva(rng):
    return fade(lowpass1(trovao(rng), 400), fin=0.3)


def clima_aviso_neblina(rng):
    v = normalize(vento(rng, 2.0, 500, 0.3), 0.6)
    v = mul(v, curve([(0, 1), (0.8, 0.2), (1, 0)], len(v)))  # o vento cessa
    gota = mul(osc(sweep(900, 1500, 0.05), 0.05), curve([(0, 0), (0.2, 1), (1, 0)], n_of(0.05)))
    return fade(mix(v, gota, at=[0.0, 1.8]))


def clima_aviso_vento(rng):
    raj = normalize(vento(rng, 2.2, 1400, 0.95), 0.8)
    ass = mul(osc(sweep(1100, 1600, 2.2), 2.2), curve([(0, 0), (0.4, 1), (1, 0)], n_of(2.2)))
    return fade(mix(raj, mul(ass, 0.15)), fin=0.3, fout=0.4)


def clima_aviso_cinza(rng):
    return fade(lowpass1(evt_estrondo(rng), 250), fin=0.2)


# ---------------------------------------------------------------------------
# Catálogo
#
# --- Slice 1 "o golpe que pesa" (som.md §3.4, §3.5): acerto por material, peso, abate,
# aviso do lobo e a família contundente do Vagante (porrete).


def acerto_pelo(rng):
    thump = mul(osc(sweep(rng.uniform(120, 150), 50, 0.16), 0.16), env_perc(n_of(0.16), 0.001, 0.05))
    fur = biquad(noise(rng, 0.09), "lowpass", rng.uniform(1300, 1800), 0.9)
    fur = mul(fur, env_perc(len(fur), 0.002, 0.03))
    squash = biquad(noise(rng, 0.04), "bandpass", rng.uniform(450, 650), 1.4)
    squash = mul(squash, env_perc(len(squash), 0.0005, 0.012))
    return fade(softclip(mix(thump, mul(fur, 0.7), mul(squash, 0.6)), 1.5))


def acerto_carne(rng):
    thump = mul(osc(sweep(rng.uniform(140, 170), 60, 0.12), 0.12), env_perc(n_of(0.12), 0.001, 0.04))
    slap = biquad(noise(rng, 0.05), "bandpass", rng.uniform(650, 950), 1.8)
    slap = mul(slap, env_perc(len(slap), 0.0004, 0.014))
    wet = biquad(noise(rng, 0.07), "bandpass", rng.uniform(1800, 2400), 3.0)
    wet = mul(wet, env_perc(len(wet), 0.003, 0.02))
    return fade(softclip(mix(thump, mul(slap, 0.9), mul(wet, 0.35)), 1.4))


def acerto_grave(rng):
    boom = mul(osc(sweep(rng.uniform(85, 100), 38, 0.24), 0.24), env_perc(n_of(0.24), 0.002, 0.09))
    dirt = biquad(noise(rng, 0.12), "lowpass", 300, 0.8)
    dirt = mul(dirt, env_perc(len(dirt), 0.002, 0.05))
    return fade(softclip(mix(boom, mul(dirt, 0.5)), 1.8))


def abate_confirma(rng):
    tick = mul(osc(rng.uniform(1500, 1700), 0.05, "square"), env_perc(n_of(0.05), 0.0005, 0.012))
    low = mul(osc(rng.uniform(210, 240), 0.16), env_perc(n_of(0.16), 0.002, 0.05))
    return fade(mix(mul(tick, 0.6), mul(low, 0.8), at=[0.0, 0.02]))


def lobo_aviso(rng):
    breath = biquad(noise(rng, 0.22), "bandpass", sweep(500, 1100, 0.22), 1.2)
    breath = mul(breath, curve([(0, 0), (0.6, 1), (1, 0.2)], len(breath)))
    growl = lobo_rosnado(rng)[: n_of(0.3)]
    growl = mul(growl, curve([(0, 0), (0.4, 0.6), (1, 1)], len(growl)))
    return fade(mix(mul(breath, 0.6), mul(growl, 0.7), at=[0.0, 0.05]))


def antecipa_contundente(rng):
    creak = biquad(noise(rng, 0.11), "bandpass", sweep(rng.uniform(300, 380), rng.uniform(700, 850), 0.11), 6.0)
    creak = mul(creak, curve([(0, 0), (0.5, 1), (1, 0)], len(creak)))
    cloth = biquad(noise(rng, 0.1), "highpass", 2500)
    cloth = mul(cloth, curve([(0, 0), (0.7, 0.5), (1, 0)], len(cloth)))
    return fade(mix(creak, mul(cloth, 0.35)))


def ataque_contundente(rng):
    w = whoosh(rng, rng.uniform(0.26, 0.32), rng.uniform(250, 330), rng.uniform(1100, 1400), 1.3)
    tail = whoosh(rng, 0.2, 900, 300, 1.0)
    return fade(mix(w, mul(tail, 0.4), at=[0.0, 0.14]))


# --- Graça × Carga (som.md §3.6, V3): a Graça soa limpa (sem distorção, ruído nem batimento,
# cauda longa de sala de pedra) e a Carga soa suja (estalo, chiado, batimento).


def sala_pedra(x: list[float], sec: float = 1.2, mix_k: float = 0.35) -> list[float]:
    """Cauda limpa de sala de pedra: o próprio som continua, mais escuro, e cai devagar.
    Sem ecos espaçados (dariam tremor) e sem ruído: a Graça não suja (som §3.6)."""
    n = len(x) + n_of(sec)
    dry = list(x) + [0.0] * n_of(sec)
    dark = lowpass1(lowpass1(dry, 2500), 2500)
    out = []
    hold = 0.0
    k = math.exp(-1.0 / (sec * SR / 4.0))
    for i in range(n):
        hold = hold * k + dark[i] * (1 - k) * 40.0  # acumula e solta devagar
        out.append(dry[i] + hold * mix_k * 0.05)
    return out


def tom_limpo(freqs: list[float], sec: float, attack: float = 0.04, decay: float = 0.4) -> list[float]:
    """Acorde de senos com ataque suave (escala maior), sem batimento: parciais afinadas."""
    n = n_of(sec)
    out = [0.0] * n
    e = env_perc(n, attack, decay)
    for k, f in enumerate(freqs):
        s = osc(f, sec)
        for i in range(n):
            out[i] += s[i] * e[i] / (1 + k * 0.6)
    return out


def graca_centelha(rng):
    base = rng.choice([523.25, 587.33])
    return fade(trim_tail(sala_pedra(tom_limpo([base, base * 1.25, base * 1.5], 0.35, 0.01, 0.12))), fout=0.05)


def graca_alento(rng):
    base = rng.choice([392.0, 440.0])
    return fade(trim_tail(sala_pedra(tom_limpo([base, base * 1.25, base * 1.5, base * 2], 0.9, 0.12, 0.5), 1.6)), fout=0.08)


def graca_fogo(rng):
    base = rng.choice([220.0, 246.94])
    swell = tom_limpo([base, base * 1.5, base * 2, base * 2.5], 0.7, 0.08, 0.35)
    return fade(trim_tail(sala_pedra(swell, 1.2)), fout=0.06)


def graca_luz(rng):
    out = silence(0.8)
    for i, f in enumerate([659.25, 830.61, 987.77, 1318.5]):
        place(out, tom_limpo([f * rng.uniform(0.999, 1.001)], 0.6, 0.01, 0.3), i * 0.06, 0.5)
    return fade(trim_tail(sala_pedra(out, 1.4)), fout=0.06)


def graca_sombra(rng):
    base = rng.choice([146.83, 164.81])
    low = tom_limpo([base, base * 1.5, base * 2], 0.9, 0.15, 0.45)
    return fade(trim_tail(sala_pedra(low, 1.6, 0.45)), fout=0.08)


def estalo(rng, sec=0.06, f=3000):
    c = biquad(noise(rng, sec), "bandpass", f, 1.2)
    return mul(c, env_perc(len(c), 0.0003, sec / 4))


def grit(rng, sec: float, gain: float = 0.35) -> list[float]:
    """Chiado de banda alta (a sujeira da Carga, som §3.6)."""
    h = biquad(noise(rng, sec), "highpass", 6000)
    return mul(mul(h, curve([(0, 0), (0.05, 1), (1, 0)], len(h))), gain)


def carga_ganho(rng):
    crack = mix(estalo(rng, 0.05, rng.uniform(2200, 3200)), mul(estalo(rng, 0.03, 7000), 0.8))
    buzz = mul(osc(rng.uniform(110, 130), 0.09, "square"), env_perc(n_of(0.09), 0.001, 0.03))
    return fade(softclip(mix(crack, mul(buzz, 0.4)), 2.4))


def carga_pronta(rng):
    clack = mix(estalo(rng, 0.04, 1800), mul(estalo(rng, 0.05, 900), 0.8), mul(estalo(rng, 0.03, 7000), 0.9), at=[0.0, 0.03, 0.01])
    hum = mix(osc(118.0, 0.25, "saw"), osc(123.0, 0.25, "saw"))  # batimento de 5 Hz
    hum = mul(lowpass1(hum, 900), env_perc(n_of(0.25), 0.005, 0.1))
    return fade(softclip(mix(clack, mul(hum, 0.5), grit(rng, 0.2), at=[0.0, 0.02, 0.0]), 2.0))


def circuito_encaixe(rng):
    latch = mix(estalo(rng, 0.03, 2600), mul(estalo(rng, 0.06, 1200), 0.9), mul(estalo(rng, 0.02, 7500), 0.8), at=[0.0, 0.04, 0.0])
    ring = mul(osc(rng.uniform(1900, 2100), 0.15), env_perc(n_of(0.15), 0.001, 0.04))
    return fade(softclip(mix(latch, mul(ring, 0.25), grit(rng, 0.12)), 1.8))


def arco_eletrico(rng, sec):
    out = silence(sec)
    t = 0.0
    while t < sec - 0.01:
        place(out, estalo(rng, rng.uniform(0.004, 0.012), rng.uniform(2000, 6000)), t, rng.uniform(0.4, 1.0))
        t += rng.expovariate(220.0)
    hum = mix(osc(98.0, sec, "saw"), osc(104.0, sec, "saw"))
    return mix(out, mul(lowpass1(hum, 1200), 0.3))


def circuito_lamina(rng):
    arc = mul(arco_eletrico(rng, 0.3), curve([(0, 0), (0.2, 1), (1, 0)], n_of(0.3)))
    swing = whoosh(rng, 0.26, 400, 2200, 1.2)
    return fade(softclip(mix(arc, mul(swing, 0.6)), 2.2))


def circuito_descarga(rng):
    bang = mix(mul(osc(sweep(140, 45, 0.25), 0.25), env_perc(n_of(0.25), 0.001, 0.08)), estalo(rng, 0.08, 1500))
    hiss = biquad(noise(rng, 0.6), "highpass", 3000)
    hiss = mul(hiss, curve([(0, 0), (0.05, 1), (1, 0)], len(hiss)))
    return fade(softclip(mix(bang, mul(hiss, 0.35), at=[0.0, 0.05]), 2.6))


def circuito_vaso(rng):
    steam = biquad(noise(rng, 0.5), "bandpass", sweep(1200, 3800, 0.5), 0.8)
    steam = mul(steam, curve([(0, 0), (0.15, 1), (1, 0)], len(steam)))
    breath = biquad(noise(rng, 0.35), "lowpass", 700)
    breath = mul(breath, curve([(0, 0), (0.5, 1), (1, 0)], len(breath)))
    return fade(softclip(mix(steam, mul(breath, 0.5), at=[0.0, 0.25]), 1.6))


def cristal_absorver(rng):
    crack = mix(*[estalo(rng, 0.02, rng.uniform(3000, 7000)) for _ in range(3)], at=[0.0, 0.03, 0.07])
    hum = mix(osc(sweep(400, 160, 0.6), 0.6), osc(sweep(406, 163, 0.6), 0.6))  # zumbido que entra no corpo
    hum = mul(hum, curve([(0, 0), (0.2, 1), (1, 0)], n_of(0.6)))
    return fade(softclip(mix(crack, mul(hum, 0.5), at=[0.0, 0.08]), 1.8))


def exposicao_pulso(rng):
    hiss = biquad(noise(rng, 0.3), "bandpass", rng.uniform(6500, 7500), 3.0)
    return fade(mul(hiss, curve([(0, 0), (0.1, 1), (1, 0)], len(hiss))))


def exposicao_pulso_exposto(rng):
    hiss = biquad(noise(rng, 0.6), "bandpass", rng.uniform(6500, 7500), 3.0)
    hiss = mul(hiss, curve([(0, 0), (0.08, 1), (1, 0)], len(hiss)))
    beat = mix(osc(2400.0, 0.6), osc(2407.0, 0.6))
    return fade(tremolo(mix(hiss, mul(beat, 0.3)), 7.0, 0.6))


def queima_zumbido(rng):
    tone = mix(osc(4000.0, 1.5), osc(4006.0, 1.5))  # zumbido de ouvido com batimento
    tone = mul(tone, curve([(0, 0), (0.05, 1), (0.6, 0.6), (1, 0)], n_of(1.5)))
    hiss = mul(biquad(noise(rng, 1.5), "highpass", 5000), 0.12)
    return fade(mix(tone, hiss))


def exposicao_tratar(rng):
    pano = biquad(noise(rng, 0.45), "bandpass", 900, 0.7)
    pano = mul(pano, curve([(0, 0), (0.3, 1), (1, 0)], len(pano)))
    drops = silence(0.5)
    for _ in range(6):
        place(drops, estalo(rng, 0.01, rng.uniform(1500, 2500)), rng.uniform(0.05, 0.45), 0.3)
    sigh = biquad(noise(rng, 0.5), "lowpass", 600)
    sigh = mul(sigh, curve([(0, 0), (0.4, 1), (1, 0)], len(sigh)))
    return fade(mix(pano, drops, mul(sigh, 0.6), grit(rng, 0.45, 0.25), at=[0.0, 0.0, 0.45, 0.0]))


def vida_baixa_pulso(rng):
    """Batimento de coração abafado (som §3.8): dois golpes graves, o segundo mais fraco."""
    def beat(f):
        return mul(osc(sweep(f, f * 0.6, 0.12), 0.12), env_perc(n_of(0.12), 0.003, 0.035))
    out = silence(0.4)
    place(out, beat(rng.uniform(58, 64)), 0.0, 1.0)
    place(out, beat(rng.uniform(52, 58)), 0.2, 0.7)
    return fade(lowpass1(out, 400))


# --- UI de madeira e latão (som.md §3.9): clique de trava e papel, nada de bipe.


def trava_latao(rng, f=2200.0):
    k = biquad(noise(rng, 0.02), "bandpass", f * rng.uniform(0.95, 1.05), 5.0)
    k = mul(k, env_perc(len(k), 0.0003, 0.004))
    ring = mul(osc(f * 1.9 * rng.uniform(0.98, 1.02), 0.12), env_perc(n_of(0.12), 0.001, 0.03))
    return mix(k, mul(ring, 0.3))


def madeira_toc(rng, f=700.0):
    t = biquad(noise(rng, 0.05), "bandpass", f * rng.uniform(0.95, 1.05), 4.0)
    return mul(t, env_perc(len(t), 0.0005, 0.012))


def papel(rng, sec=0.18):
    p = biquad(noise(rng, sec), "bandpass", rng.uniform(3000, 4500), 0.8)
    return mul(p, curve([(0, 0), (0.2, 1), (1, 0)], len(p)))


def ui_missao_concluida(rng):
    out = silence(0.7)
    place(out, papel(rng, 0.2), 0.0, 0.4)
    for i, f in enumerate([392.0, 493.88, 587.33]):  # alaúde subindo, cansado
        place(out, mul(pluck(rng, f, 0.45, 0.993, 0.6), env_perc(n_of(0.45), 0.001, 0.15)), 0.08 + i * 0.09, 0.8)
    place(out, trava_latao(rng, 1800), 0.36, 0.5)
    return fade(trim_tail(out), fout=0.05)


def ui_livro_lido(rng):
    out = silence(0.55)
    for i in range(3):
        place(out, papel(rng, 0.12), i * 0.08, 0.6)
    place(out, madeira_toc(rng, 500), 0.3, 0.9)  # o livro fecha
    return fade(trim_tail(out))


def ui_pet_domado(rng):
    out = silence(0.6)
    for i, f in enumerate([523.25, 659.25]):
        place(out, mul(pluck(rng, f, 0.4, 0.994, 0.5), env_perc(n_of(0.4), 0.001, 0.14)), i * 0.11, 0.8)
    place(out, madeira_toc(rng, 900), 0.0, 0.5)
    return fade(trim_tail(out))


def ui_moeda(rng):
    out = silence(0.3)
    for i in range(rng.randint(2, 3)):
        c = bell(rng.uniform(2600, 3400), 0.18, 0.15)
        place(out, c, i * rng.uniform(0.04, 0.07), rng.uniform(0.35, 0.6))
    return fade(trim_tail(out))


def ui_equipar_metal(rng):
    return fade(trim_tail(mix(trava_latao(rng, 2400), mul(trava_latao(rng, 1600), 0.7), at=[0.0, 0.05])))


def ui_equipar_couro(rng):
    creak = biquad(noise(rng, 0.14), "bandpass", sweep(380, 700, 0.14), 6.0)
    creak = mul(creak, curve([(0, 0), (0.5, 1), (1, 0)], len(creak)))
    return fade(trim_tail(mix(creak, mul(madeira_toc(rng, 600), 0.5), at=[0.0, 0.1])))


def ui_equipar_tecido(rng):
    return fade(trim_tail(mix(papel(rng, 0.2), mul(madeira_toc(rng, 450), 0.3), at=[0.0, 0.12])))


# --- Vozes da fauna e dos pets (som.md §3.4: ids novos; nada de fauna muda) -----------
# Cada espécie tem um "aparelho": tipo de fonte e altura. aviso = chamado de alerta, dano =
# grito curto mais agudo, morte = cai de altura e esmorece.

FAUNA_VOZ = {
    # espécie: (fonte, f0 base, duração base, formantes)
    "esquilo": ("chilro", 3200, 0.12, None),
    "coelho": ("chilro", 1900, 0.14, None),
    "passaro": ("chilro", 4200, 0.1, None),
    "veado": ("voz", 380, 0.32, [(700, 4, 1.0), (1200, 5, 0.5), (2500, 6, 0.2)]),
    "cobra": ("chiado", 6000, 0.45, None),
    "javali": ("grunhido", 110, 0.3, [(500, 3, 1.0), (900, 4, 0.6), (2000, 5, 0.25)]),
    "urso": ("rugido", 85, 0.6, [(400, 3, 1.0), (750, 3, 0.7), (1800, 4, 0.3)]),
    "corvo": ("voz", 620, 0.22, [(1100, 3, 1.0), (1900, 4, 0.7), (3200, 5, 0.3)]),
    "coruja": ("pio", 420, 0.5, None),
    "raposa": ("voz", 720, 0.26, [(1000, 4, 1.0), (1700, 5, 0.6), (3000, 6, 0.25)]),
    "lobo": ("voz", 300, 0.3, [(700, 4, 1.0), (1150, 5, 0.6), (2600, 6, 0.25)]),
}
FAUNA_MODO = {"aviso": (1.0, 1.0, 1.0), "dano": (1.35, 0.55, 1.0), "morte": (0.85, 1.6, 0.6),
              "alegre": (1.25, 0.7, 1.2), "alerta": (0.95, 0.8, 1.0), "dor": (1.45, 0.9, 0.8)}


def fauna_voz(rng, especie: str, modo: str) -> list[float]:
    fonte, f0, dur, forms = FAUNA_VOZ[especie]
    k_f, k_d, k_end = FAUNA_MODO[modo]
    f = f0 * k_f * rng.uniform(0.94, 1.06)
    sec = dur * k_d * rng.uniform(0.9, 1.1)
    f_end = f * (0.55 if modo in ("morte", "dor") else k_end)
    if fonte == "chilro":
        out = silence(sec + 0.05)
        reps = 1 if modo == "morte" else rng.randint(1, 3)
        for r in range(reps):
            d = sec / max(1, reps)
            c = mul(osc(sweep(f, f_end * rng.uniform(1.1, 1.4), d), d), env_perc(n_of(d), 0.002, d / 3))
            place(out, c, r * d * 1.1, 1.0)
        return fade(trim_tail(out))
    if fonte == "chiado":
        h = biquad(noise(rng, sec), "highpass", f * 0.6)
        return fade(mul(h, curve([(0, 0), (0.15, 1), (0.8, 0.7), (1, 0)], len(h))))
    if fonte == "pio":
        o = osc([x * (1 + 0.02 * math.sin(TAU * 6 * i / SR)) for i, x in enumerate(sweep(f, f_end, sec))], sec)
        return fade(mul(lowpass1(o, 1500), curve([(0, 0), (0.2, 1), (0.7, 0.8), (1, 0)], n_of(sec))))
    v = voz(rng, sec, f, f_end, forms, 0.35 if fonte == "voz" else 0.6)
    v = mul(normalize(v), curve([(0, 0), (0.1, 1), (0.7, 0.7), (1, 0)], len(v)))
    if fonte == "grunhido":
        v = jitter_am(rng, v, 30, 0.7)
    if fonte in ("grunhido", "rugido"):
        v = softclip(v, 2.2)
    return fade(trim_tail(v))


def _fauna_receita(especie: str, modo: str):
    return lambda rng: fauna_voz(rng, especie, modo)


# id: (categoria, receita, variações, volume_db, pitch_var, seed base[, extras])
# extras (manifesto v2, som.md §3.4): prioridade 0–4, max_instancias, min_gap (s, por fonte),
# vol_var (dB), sem_repetir. Sem extras: padrões do jogo (prioridade 2, 4 instâncias,
# 0,04 s, 1,5 dB, sem repetir).
# volume_db e pitch_var são sugestões para o jogo (AudioStreamPlayer.volume_db
# e pitch_scale aleatório em 1 ± pitch_var).

SFX = {
    "passo_grama": ("jogador", passo_grama, 4, -14.0, 0.08, 100, {"prioridade": 4}),
    "passo_terra": ("passos", passo_trilha, 4, -12.0, 0.08, 110, {"prioridade": 4}),
    "passo_folhas": ("passos", passo_folhas, 4, -13.0, 0.08, 111, {"prioridade": 4}),
    "passo_pedra": ("passos", passo_pedra, 4, -12.0, 0.07, 112, {"prioridade": 4}),
    "passo_agua": ("passos", passo_agua, 4, -11.0, 0.08, 113, {"prioridade": 4}),
    "foley_placa": ("passos", foley_placa, 4, -16.0, 0.08, 114, {"prioridade": 4}),
    "foley_tecido": ("passos", foley_tecido, 4, -18.0, 0.08, 115, {"prioridade": 4}),
    "golpe_espada": ("jogador", golpe_espada, 3, -6.0, 0.06, 120, {"prioridade": 1}),
    "ataque_acerto": ("jogador", ataque_acerto, 3, -4.0, 0.06, 130, {"prioridade": 1}),
    "acerto_pelo": ("jogador", acerto_pelo, 4, -3.0, 0.06, 131, {"prioridade": 1}),
    "acerto_carne": ("jogador", acerto_carne, 4, -3.0, 0.06, 132, {"prioridade": 1}),
    "acerto_grave": ("jogador", acerto_grave, 3, -5.0, 0.04, 133, {"prioridade": 1}),
    "abate_confirma": ("jogador", abate_confirma, 2, -9.0, 0.03, 134, {"prioridade": 1}),
    "antecipa_contundente": ("jogador", antecipa_contundente, 3, -10.0, 0.06, 135, {"prioridade": 1}),
    "ataque_contundente": ("jogador", ataque_contundente, 4, -5.0, 0.06, 136, {"prioridade": 1}),
    "ataque_erro": ("jogador", ataque_erro, 2, -10.0, 0.05, 140),
    "disparo_flecha": ("jogador", disparo_flecha, 2, -6.0, 0.05, 150),
    "magia_fogo": ("jogador", magia_fogo, 2, -6.0, 0.04, 160),
    "magia_luz": ("jogador", magia_luz, 1, -8.0, 0.03, 170, {"prioridade": 1}),
    "magia_sombra": ("jogador", magia_sombra, 1, -6.0, 0.04, 180),
    "dano_jogador": ("jogador", dano_jogador, 4, -4.0, 0.05, 190, {"prioridade": 0}),
    "morte_jogador": ("jogador", morte_jogador, 1, -3.0, 0.0, 200, {"prioridade": 0}),
    "retorno_vila": ("jogador", retorno_vila, 1, -6.0, 0.0, 210),
    "vida_baixa_pulso": ("jogador", vida_baixa_pulso, 2, -6.0, 0.02, 215, {"prioridade": 0, "min_gap": 0.5}),
    "lobo_uivo": ("lobo", lobo_uivo, 2, -6.0, 0.05, 300, {"prioridade": 4, "min_gap": 6.0}),
    "lobo_rosnado": ("lobo", lobo_rosnado, 2, -8.0, 0.06, 310, {"min_gap": 0.6}),
    "lobo_aviso": ("lobo", lobo_aviso, 3, -5.0, 0.05, 315, {"prioridade": 2}),
    "lobo_mordida": ("lobo", lobo_mordida, 3, -5.0, 0.06, 320),
    "lobo_dano": ("lobo", lobo_dano, 3, -6.0, 0.08, 330),
    "lobo_morte": ("lobo", lobo_morte, 2, -5.0, 0.05, 340),
    "pocao_beber": ("itens", pocao_beber, 2, -6.0, 0.04, 400),
    "pocao_vazia": ("itens", pocao_vazia, 1, -8.0, 0.04, 410),
    "item_drop": ("itens", item_drop, 2, -8.0, 0.05, 420),
    "xp_ganho": ("itens", xp_ganho, 1, -12.0, 0.05, 430, {"min_gap": 0.1}),
    "level_up": ("itens", level_up, 1, -3.0, 0.0, 440),
    "classe_escolhida": ("itens", classe_escolhida, 1, -2.0, 0.0, 450),
    "ui_clique": ("ui", ui_clique, 1, -12.0, 0.04, 500),
    "ui_abrir": ("ui", ui_abrir, 1, -10.0, 0.0, 510),
    "ui_fechar": ("ui", ui_fechar, 1, -10.0, 0.0, 520),
    "ui_erro": ("ui", ui_erro, 1, -10.0, 0.0, 530),
    "ui_notificacao": ("ui", ui_notificacao, 1, -10.0, 0.0, 540),
    "ui_missao_concluida": ("ui", ui_missao_concluida, 2, -6.0, 0.03, 550),
    "ui_livro_lido": ("ui", ui_livro_lido, 2, -8.0, 0.03, 560),
    "ui_pet_domado": ("ui", ui_pet_domado, 2, -6.0, 0.03, 570),
    "ui_moeda": ("ui", ui_moeda, 3, -10.0, 0.03, 580, {"min_gap": 0.08}),
    "ui_equipar_metal": ("ui", ui_equipar_metal, 2, -9.0, 0.03, 590),
    "ui_equipar_couro": ("ui", ui_equipar_couro, 2, -9.0, 0.03, 591),
    "ui_equipar_tecido": ("ui", ui_equipar_tecido, 2, -10.0, 0.03, 592),
    # Graça × Carga (som.md §3.6)
    "graca_centelha": ("graca", graca_centelha, 2, -8.0, 0.03, 700, {"prioridade": 1}),
    "graca_alento": ("graca", graca_alento, 2, -7.0, 0.02, 710, {"prioridade": 1}),
    "graca_fogo": ("graca", graca_fogo, 2, -6.0, 0.03, 720, {"prioridade": 1}),
    "graca_luz": ("graca", graca_luz, 2, -8.0, 0.02, 730, {"prioridade": 1}),
    "graca_sombra": ("graca", graca_sombra, 2, -6.0, 0.03, 740, {"prioridade": 1}),
    "carga_ganho": ("carga", carga_ganho, 4, -10.0, 0.02, 750, {"prioridade": 1, "min_gap": 0.05}),
    "carga_pronta": ("carga", carga_pronta, 2, -8.0, 0.02, 760, {"prioridade": 1}),
    "circuito_encaixe": ("carga", circuito_encaixe, 2, -8.0, 0.04, 770, {"prioridade": 1}),
    "circuito_lamina": ("carga", circuito_lamina, 3, -5.0, 0.05, 780, {"prioridade": 1}),
    "circuito_descarga": ("carga", circuito_descarga, 3, -4.0, 0.05, 790, {"prioridade": 1}),
    "circuito_vaso": ("carga", circuito_vaso, 2, -7.0, 0.04, 800, {"prioridade": 1}),
    "cristal_absorver": ("carga", cristal_absorver, 2, -7.0, 0.04, 810, {"prioridade": 1}),
    "exposicao_pulso": ("carga", exposicao_pulso, 3, -14.0, 0.04, 820, {"prioridade": 1}),
    "exposicao_pulso_exposto": ("carga", exposicao_pulso_exposto, 2, -12.0, 0.03, 830, {"prioridade": 1}),
    "queima_zumbido": ("carga", queima_zumbido, 1, -12.0, 0.02, 840, {"prioridade": 0, "min_gap": 1.5}),
    "exposicao_tratar": ("carga", exposicao_tratar, 2, -8.0, 0.03, 850, {"prioridade": 2}),
}

# Fauna (animal.gd) e pets: ids gerados por espécie e modo.
for _k, _esp in enumerate(e for e in FAUNA_VOZ if e != "lobo"):
    for _m, (_modo, _pri) in enumerate((("aviso", 2), ("dano", 3), ("morte", 3))):
        SFX[f"{_esp}_{_modo}"] = ("fauna", _fauna_receita(_esp, _modo), 2, -8.0, 0.06, 1000 + _k * 10 + _m,
                                  {"prioridade": _pri, "min_gap": 0.3})
for _k, _esp in enumerate(("lobo", "javali", "veado")):
    for _m, _modo in enumerate(("alegre", "alerta", "dor")):
        SFX[f"pet_{_esp}_{_modo}"] = ("pets", _fauna_receita(_esp, _modo), 2, -8.0, 0.05, 1200 + _k * 10 + _m,
                                      {"prioridade": 1, "min_gap": 0.4})
for _k, (_id, _vol) in enumerate((("evt_poco_manivela", -16.0), ("evt_martelo", -14.0), ("evt_sino", -12.0),
        ("evt_carroca", -16.0), ("evt_chapa", -15.0), ("evt_moinho", -15.0), ("evt_peixe", -16.0),
        ("evt_galho", -14.0), ("evt_amuleto", -15.0), ("evt_sussurro", -16.0), ("evt_metal_estaca", -15.0),
        ("evt_terra_cratera", -16.0), ("evt_caixa_marcha", -16.0), ("evt_estrondo", -10.0),
        ("evt_cascalho", -15.0), ("evt_bandeira", -15.0))):
    SFX[_id] = ("ambiente", globals()[_id], 2, _vol, 0.06, 1400 + _k, {"prioridade": 4, "max_instancias": 2})

for _k, (_id, _vol) in enumerate((("trovao", -10.0), ("clima_aviso_chuva", -8.0), ("clima_aviso_neblina", -10.0),
        ("clima_aviso_vento", -9.0), ("clima_aviso_cinza", -8.0))):
    SFX[_id] = ("clima", globals()[_id], 2, _vol, 0.04, 1500 + _k, {"prioridade": 4 if _id == "trovao" else 2, "max_instancias": 1})

AMB = {
    "amb_vila": (amb_vila, -14.0, 600),
    "amb_clima_garoa": (amb_clima_garoa, -18.0, 660),
    "amb_clima_chuva": (amb_clima_chuva, -14.0, 661),
    "amb_clima_vento": (amb_clima_vento, -16.0, 662),
    "amb_clima_neblina": (amb_clima_neblina, -18.0, 663),
    "amb_clima_cinza": (amb_clima_cinza, -18.0, 664),
    "amb_floresta": (amb_floresta, -12.0, 610),
    "amb_vila_noite": (amb_vila_noite, -15.0, 640),
    "amb_campos_dia": (amb_campos_dia, -14.0, 641),
    "amb_campos_noite": (amb_campos_noite, -15.0, 642),
    "amb_orla_dia": (amb_orla_dia, -13.0, 643),
    "amb_orla_noite": (amb_orla_noite, -14.0, 644),
    "amb_floresta_noite": (amb_floresta_noite, -13.0, 645),
    "amb_pinheiral_dia": (amb_pinheiral_dia, -14.0, 646),
    "amb_pinheiral_noite": (amb_pinheiral_noite, -16.0, 647),
    "amb_colinas_dia": (amb_colinas_dia, -12.0, 648),
    "amb_colinas_noite": (amb_colinas_noite, -13.0, 649),
    "amb_guerra": (amb_guerra, -24.0, 650),
    "lanterna_crepitar": (lanterna_crepitar, -16.0, 620),
    "poco_agua": (poco_agua, -18.0, 630),
}


def write_wav(path: Path, x: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in x)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def res(path: Path) -> str:
    return "res://" + path.relative_to(ROOT).as_posix()


def main(only: list[str]) -> None:
    manifest = {"versao": 2, "sample_rate": SR, "sfx": {}, "amb": {}}
    sox = shutil.which("sox")
    for sid, spec in SFX.items():
        cat, fn, nvar, vol, pvar, seed = spec[:6]
        extras = spec[6] if len(spec) > 6 else {}
        files = []
        for v in range(nvar):
            path = OUT / "sfx" / cat / f"{sid}_{v + 1:02d}.wav"
            if not only or sid in only:
                write_wav(path, normalize(fn(random.Random(seed * 1000 + v))))
                print("ok", path.relative_to(ROOT))
            files.append(res(path))
        entry = {"categoria": cat, "arquivos": files, "volume_db": vol, "pitch_var": pvar,
                 "vol_var": extras.get("vol_var", 1.5), "sem_repetir": extras.get("sem_repetir", True),
                 "prioridade": extras.get("prioridade", 2), "max_instancias": extras.get("max_instancias", 4),
                 "min_gap": extras.get("min_gap", 0.04)}
        manifest["sfx"][sid] = entry
    for sid, (fn, vol, seed) in AMB.items():
        wav = OUT / "amb" / f"{sid}.wav"
        final = wav.with_suffix(".ogg") if sox else wav
        if not only or sid in only:
            write_wav(wav, normalize(fn(random.Random(seed)), 0.8))
            if sox:
                subprocess.run([sox, str(wav), "-C", "4", str(final)], check=True)
                wav.unlink()
            print("ok", final.relative_to(ROOT))
        manifest["amb"][sid] = {"arquivo": res(final), "volume_db": vol, "loop": True}
    (OUT / "sfx_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(sys.argv[1:])
