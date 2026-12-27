"""Trims the generated effects and brings them to one loudness (macOS, numpy).

    /usr/bin/python3 docs/battle/sound/level_sfx.py [name ...]

Reads raw/*.wav, writes apps/battle_proto/assets/audio/<name>.m4a. Each effect
starts on its hit, and its loudest 50 ms sits at TARGET dBFS, so a volume in
the game means the same for all of them.
"""
import glob
import os
import struct
import subprocess
import sys
import tempfile
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../apps/battle_proto/assets/audio")
RATE = 44100
TARGET = -9.0
# Sounds that should sit lower than a hit, and how much of each to keep (s).
OFFSET = {"click": -6, "tide": -3, "heal": -2, "morale": -4, "defeat": -1}
KEEP = {"slash": 0.6, "clash": 0.7, "spear": 0.7, "shield": 0.6, "click": 0.2,
        "bind": 0.8, "defeat": 0.9, "stakes": 1.2, "hooves": 1.0}


def read(path):
    with open(path, "rb") as f:
        b = f.read()
    i = 12
    while i < len(b):
        size = struct.unpack("<I", b[i + 4:i + 8])[0]
        if b[i:i + 4] == b"data":
            return np.frombuffer(b[i + 8:i + 8 + size], "<i2") / 32768
        i += 8 + size + (size & 1)


def loudness(x, win=RATE // 20):
    p = np.convolve(x ** 2, np.ones(win) / win, "valid")
    return 10 * np.log10(p.max() + 1e-9)


with tempfile.TemporaryDirectory() as tmp:
    for src in sorted(glob.glob(f"{HERE}/raw/*.wav")):
        name = os.path.basename(src)[:-4]
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        flat = f"{tmp}/{name}.wav"
        subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", "-c", "1", src, flat], check=True)
        x = read(flat).copy()
        w = RATE // 100
        env = np.array([np.sqrt((x[i:i + w] ** 2).mean()) for i in range(0, len(x) - w, w)])
        on = np.nonzero(env > env.max() * 0.08)[0]
        ring = np.nonzero(env > env.max() * 0.015)[0]
        start = max(0, on[0] * w - w // 2)
        end = min(len(x), (ring[-1] + 4) * w, start + int(KEEP.get(name, 9) * RATE))
        x = x[start:end]
        fade = min(len(x) // 3, RATE // 8)
        x[-fade:] *= np.linspace(1, 0, fade) ** 2
        goal = TARGET + OFFSET.get(name, 0)
        for _ in range(4):                       # gain, then a soft ceiling
            x = x * 10 ** ((goal - loudness(x)) / 20)
            x = np.where(abs(x) > 0.7, np.sign(x) * (0.7 + 0.25 * np.tanh((abs(x) - 0.7) / 0.25)), x)
        with wave.open(flat, "wb") as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "96000", flat, f"{OUT}/{name}.m4a"], check=True)
        print(f"{name:9} {len(x) / RATE:4.2f}s from {start / RATE:4.2f}s  loudest {loudness(x):6.1f} dB  peak {abs(x).max():.2f}")
