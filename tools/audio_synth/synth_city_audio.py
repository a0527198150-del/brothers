#!/usr/bin/env python3
"""Synthesizes the sounds of the city frame of "Trumdor Police" (all original, Python stdlib only): the bell of the
opening bridge and the level crossings, the bridge's machinery, and thunder near and far.

Usage (from the repo root):
    python3 tools/audio_synth/synth_city_audio.py

Writes 16-bit mono WAV files at 22050 Hz into audio/sfx/. Loops carry a RIFF 'smpl' chunk, as in
synth_vehicle_audio.py. Deterministic (fixed seeds).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth_vehicle_audio as base  # noqa: E402

SR = base.SR


def lowpass(x, cutoff):
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / SR)
    y = 0.0
    out = []
    for v in x:
        y += a * (v - y)
        out.append(y)
    return out


def bell():
    """Two strokes per loop of 1.2 s: an electro-mechanical crossing bell."""
    n = int(SR * 1.2)
    out = [0.0] * n
    partials = [(1.0, 1.0, 5.0), (2.76, 0.6, 8.0), (4.1, 0.35, 12.0), (5.4, 0.25, 17.0), (8.93, 0.12, 26.0)]
    for stroke in (0.0, 0.6):
        s = int(stroke * SR)
        for ratio, amp, decay in partials:
            f = 930.0 * ratio
            for i in range(n):
                t = i / SR
                v = amp * math.exp(-decay * t) * math.sin(2 * math.pi * f * t)
                out[(s + i) % n] += v
    return out


def machine():
    """A 2 s loop of slow gears and a motor hum."""
    n = SR * 2
    rng = random.Random(5)
    noise = lowpass([rng.uniform(-1, 1) for _ in range(n)], 420.0)
    out = []
    for i in range(n):
        t = i / SR
        gear = 0.5 + 0.5 * math.sin(2 * math.pi * 6.0 * t)
        v = 0.4 * math.sin(2 * math.pi * 55 * t) + 0.25 * math.sin(2 * math.pi * 110 * t) + 0.12 * math.sin(2 * math.pi * 165 * t)
        fade = min(1.0, i / 800.0, (n - i) / 800.0)
        out.append(v * (0.75 + 0.25 * gear) + noise[i] * 3.0 * gear * fade)
    return out


def thunder(seconds, cutoff, crack, seed):
    n = int(SR * seconds)
    rng = random.Random(seed)
    env = [0.0] * n
    # A handful of rolling bursts that get weaker.
    for k in range(9):
        at = int(n * (0.0 if k == 0 else rng.uniform(0.02, 0.62)))
        amp = (1.0 if k == 0 else rng.uniform(0.25, 0.8)) * (1.0 - at / n)
        rise = int(SR * (0.01 if k == 0 and crack else rng.uniform(0.08, 0.3)))
        decay = rng.uniform(1.2, 2.6)
        for i in range(at, n):
            d = i - at
            v = amp * (d / rise if d < rise else math.exp(-decay * (d - rise) / SR))
            env[i] = max(env[i], v)
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    low = lowpass(lowpass(noise, cutoff), cutoff * 1.6)
    out = [low[i] * env[i] * 6.0 for i in range(n)]
    if crack:
        for i in range(int(SR * 0.35)):
            out[i] += noise[i] * math.exp(-i / SR * 14.0) * 0.5
    end = int(SR * 0.4)
    for i in range(end):
        out[n - 1 - i] *= i / end
    return out


def save(name, data, loop):
    peak = max(abs(v) for v in data) or 1.0
    base.write_wav(os.path.join("audio", "sfx", name + ".wav"), [v / peak * 0.85 for v in data], loop)


if __name__ == "__main__":
    save("bridge_bell", bell(), True)
    save("bridge_machine", machine(), True)
    save("thunder_near", thunder(5.0, 260.0, True, 11), False)
    save("thunder_far", thunder(6.5, 95.0, False, 12), False)
