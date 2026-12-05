#!/usr/bin/env python3
"""Níveis do áudio (som §3.8, §8 critério 9): efeitos com pico ≤ -1 dBTP e músicas em
-18 ± 1 LUFS-I. Observa e falha fora da faixa; não mexe em nenhum arquivo.

- Efeitos: lê os WAV do manifesto; pico verdadeiro aproximado por sobreamostragem ×4
  (interpolação linear de 4 pontos entre amostras: é uma estimativa por baixo do true peak).
- Músicas: `assets/audio/musica/*.ogg`, decodificadas pelo `sox` para PCM; LUFS-I pelo
  BS.1770 (filtro K de dois estágios, blocos de 400 ms, porta absoluta -70 e relativa -10).
  Sem música no projeto, só avisa.

Uso: python3 tools/audio/niveis.py   (sai com 1 se algo estiver fora)
"""

from __future__ import annotations

import json
import math
import shutil
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets" / "audio" / "sfx_manifest.json"
MUSIC = ROOT / "assets" / "audio" / "musica"
PEAK_MAX_DB = -1.0
LUFS_TARGET = -18.0
LUFS_TOL = 1.0


def read_wav(path: Path) -> list[float]:
    with wave.open(str(path), "rb") as w:
        raw = w.readframes(w.getnframes())
    return [int.from_bytes(raw[2 * i:2 * i + 2], "little", signed=True) / 32768.0 for i in range(len(raw) // 2)]


def true_peak_db(x: list[float]) -> float:
    peak = 0.0
    for i in range(len(x) - 1):
        a, b = x[i], x[i + 1]
        for k in range(4):
            peak = max(peak, abs(a + (b - a) * k / 4.0))
    return 20 * math.log10(max(peak, 1e-9))


def biquad(x: list[float], b: tuple, a: tuple) -> list[float]:
    y, x1, x2, y1, y2 = [], 0.0, 0.0, 0.0, 0.0
    for v in x:
        o = b[0] * v + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2
        y.append(o)
        x2, x1, y2, y1 = x1, v, y1, o
    return y


def lufs(channels: list[list[float]], sr: int) -> float:
    # Coeficientes K do BS.1770-4 para 48 kHz (o sox reamostra para 48 kHz antes).
    pre = ((1.53512485958697, -2.69169618940638, 1.19839281085285), (1.0, -1.69065929318241, 0.73248077421585))
    rlb = ((1.0, -2.0, 1.0), (1.0, -1.99004745483398, 0.99007225036621))
    filt = [biquad(biquad(c, *pre), *rlb) for c in channels]
    block, hop = int(0.4 * sr), int(0.1 * sr)
    loud = []
    for s in range(0, len(filt[0]) - block, hop):
        z = sum(sum(v * v for v in ch[s:s + block]) / block for ch in filt)
        loud.append(-0.691 + 10 * math.log10(max(z, 1e-12)))
    gated = [l for l in loud if l > -70.0]
    if not gated:
        return -70.0
    def mean_l(ls: list[float]) -> float:
        return -0.691 + 10 * math.log10(sum(10 ** ((l + 0.691) / 10) for l in ls) / len(ls))
    rel = mean_l(gated) - 10.0
    return mean_l([l for l in gated if l > rel])


def decode(path: Path) -> list[list[float]]:
    sox = shutil.which("sox")
    raw = subprocess.run([sox, str(path), "-t", "raw", "-r", "48000", "-e", "signed", "-b", "16", "-c", "2", "-"],
                         check=True, capture_output=True).stdout
    n = len(raw) // 4
    left = [int.from_bytes(raw[4 * i:4 * i + 2], "little", signed=True) / 32768.0 for i in range(n)]
    right = [int.from_bytes(raw[4 * i + 2:4 * i + 4], "little", signed=True) / 32768.0 for i in range(n)]
    return [left, right]


def main() -> int:
    fails = 0
    sfx = json.loads(MANIFEST.read_text(encoding="utf-8"))["sfx"]
    worst = (-99.0, "")
    for sid, d in sorted(sfx.items()):
        for res in d["arquivos"]:
            pk = true_peak_db(read_wav(ROOT / res.replace("res://", "")))
            worst = max(worst, (pk, Path(res).name))
            if pk > PEAK_MAX_DB + 0.05:
                fails += 1
                print(f"FALHA pico {pk:5.2f} dBTP  {Path(res).name}")
    print(f"efeitos: pior pico {worst[0]:.2f} dBTP ({worst[1]})")
    tracks = sorted(MUSIC.glob("*.ogg")) if MUSIC.exists() else []
    if not tracks:
        print("músicas: nenhuma em assets/audio/musica (nada a medir)")
    elif not shutil.which("sox"):
        print("músicas: sem sox para decodificar")
        fails += 1
    for t in tracks:
        lv = lufs(decode(t), 48000)
        ok = abs(lv - LUFS_TARGET) <= LUFS_TOL
        fails += 0 if ok else 1
        print(f"{'ok   ' if ok else 'FALHA'} {lv:6.1f} LUFS-I  {t.name}")
    print(f"{fails} falha(s)")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
