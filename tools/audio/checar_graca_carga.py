#!/usr/bin/env python3
"""Checagem do contraste Graça × Carga (som.md §3.6, §8 critério 13).

A Graça soa limpa: nenhum id `graca_*`/`antecipa_graca` pode ter ruído de banda larga acima de
-30 dB do pico nem batimento. A Carga soa suja: todo id `carga_*`, `circuito_*`, `exposicao_*`
e `queima_*` precisa ter ao menos um dos dois (ou distorção, que aqui aparece como ruído de
banda alta). Só a biblioteca padrão; lê os WAV do manifesto.

Métricas (observação, não julgamento de gosto):
- ruido_db: RMS do sinal acima de ~5 kHz (passa-alta de 2 polos) relativo ao pico, em dB;
- batimento: periodicidade da envelope (autocorrelação) entre 50 e 500 ms, isto é, 2 a 20 Hz.

Uso: python3 tools/audio/checar_graca_carga.py   (sai com 1 se algo falhar)
"""

from __future__ import annotations

import json
import math
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets" / "audio" / "sfx_manifest.json"
NOISE_DB = -30.0
BEAT_DEPTH = 0.4
CLEAN = ("graca_", "antecipa_graca")
DIRTY = ("carga_", "circuito_", "exposicao_", "queima_")


def read(path: Path) -> tuple[list[float], int]:
    with wave.open(str(path), "rb") as w:
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    n = len(raw) // 2
    return [int.from_bytes(raw[2 * i:2 * i + 2], "little", signed=True) / 32768.0 for i in range(n)], sr


def highpass(x: list[float], sr: int, fc: float) -> list[float]:
    a = 1.0 / (1.0 + 2 * math.pi * fc / sr)
    out, prev_x, prev_y = [], 0.0, 0.0
    for v in x:
        y = a * (prev_y + v - prev_x)
        out.append(y)
        prev_x, prev_y = v, y
    return out


def noise_db(x: list[float], sr: int) -> float:
    hf = highpass(highpass(x, sr, 5000.0), sr, 5000.0)
    peak = max((abs(v) for v in x), default=1e-9)
    rms = math.sqrt(sum(v * v for v in hf) / max(1, len(hf)))
    return 20 * math.log10(max(rms, 1e-9) / max(peak, 1e-9))


def beat_depth(x: list[float], sr: int) -> float:
    """Periodicidade da envelope entre 50 e 500 ms (batimento de 2 a 20 Hz): autocorrelação
    normalizada da envelope RMS (janela de 25 ms, sem o alias dos parciais) sem a tendência."""
    hop, w = sr // 200, sr // 40
    pre = [0.0]
    for v in x:
        pre.append(pre[-1] + v * v)
    env = [math.sqrt((pre[min(len(x), i + w)] - pre[i]) / w) for i in range(0, len(x) - w, hop)]
    if len(env) < 30:
        return 0.0
    top = max(env)
    body = [e for e in env if e > top * 0.15]  # parte que soa
    def smooth(s: list[float], k: int) -> list[float]:
        return [sum(s[max(0, i - k):i + k + 1]) / len(s[max(0, i - k):i + k + 1]) for i in range(len(s))]
    resid = [f - t for f, t in zip(smooth(body, 1), smooth(body, 12))]
    e0 = sum(r * r for r in resid) or 1e-9
    best = 0.0
    for lag in range(10, min(100, len(resid) // 2)):
        best = max(best, sum(resid[i] * resid[i + lag] for i in range(len(resid) - lag)) / e0)
    return best


def main() -> int:
    sfx = json.loads(MANIFEST.read_text(encoding="utf-8"))["sfx"]
    fails = 0
    for sid in sorted(sfx):
        kind = "limpo" if sid.startswith(CLEAN) else ("sujo" if sid.startswith(DIRTY) else "")
        if not kind:
            continue
        for res in sfx[sid]["arquivos"]:
            x, sr = read(ROOT / res.replace("res://", ""))
            nd, bd = noise_db(x, sr), beat_depth(x, sr)
            noisy, beats = nd > NOISE_DB, bd > BEAT_DEPTH
            ok = (not noisy and not beats) if kind == "limpo" else (noisy or beats)
            fails += 0 if ok else 1
            print(f"{'ok  ' if ok else 'FALHA'} {kind:5} {Path(res).name:34} ruido {nd:6.1f} dB  batimento {bd:4.2f}")
    print(f"{fails} falha(s)")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
