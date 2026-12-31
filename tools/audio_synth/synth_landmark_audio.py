#!/usr/bin/env python3
"""Synthesizes the sounds of doors, lifts, ladders and rooms of the landmarks (all original, Python stdlib only).

Usage (from the repo root):  python3 tools/audio_synth/synth_landmark_audio.py [--only name1,name2]
Writes 16-bit mono WAV files at 22050 Hz into audio/sfx/. Deterministic (fixed seeds).
"""
import argparse
import math
import os
import random
import struct
import sys
import wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth_vehicle_audio import SR, TWO_PI, biquad  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "sfx")


def silence(seconds):
    return [0.0] * int(seconds * SR)


def add(dst, src, at, gain=1.0):
    i0 = int(at * SR)
    for i, v in enumerate(src):
        if 0 <= i0 + i < len(dst):
            dst[i0 + i] += v * gain


def noise(seconds, seed):
    r = random.Random(seed)
    return [r.uniform(-1.0, 1.0) for _ in range(int(seconds * SR))]


def decay(x, tau, attack=0.002):
    out = []
    for i, v in enumerate(x):
        t = i / SR
        out.append(v * min(1.0, t / attack) * math.exp(-t / tau))
    return out


def tones(seconds, partials, tau):
    """Struck body: partials = [(Hz, gain, tau factor)]."""
    out = silence(seconds)
    for f, g, k in partials:
        for i in range(len(out)):
            t = i / SR
            out[i] += g * math.sin(TWO_PI * f * t) * math.exp(-t / (tau * k))
    return out


def thud(seed, f=70.0, seconds=0.35, bright=500.0):
    x = tones(seconds, [(f, 1.0, 1.0), (f * 1.62, 0.5, 0.7), (f * 2.7, 0.25, 0.4)], 0.07)
    add(x, decay(biquad(noise(seconds, seed), "lp", bright), 0.035), 0.0, 1.3)
    return x


def click(seed, f=2300.0, seconds=0.06):
    x = decay(biquad(noise(seconds, seed), "bp", f, 2.0), 0.008, 0.0005)
    add(x, tones(seconds, [(f * 0.7, 0.3, 1.0), (f * 1.9, 0.15, 0.6)], 0.01), 0.0)
    return x


def clank(seed, base=310.0, seconds=0.6, tau=0.12):
    x = tones(seconds, [(base, 0.6, 1.0), (base * 2.76, 0.45, 0.8), (base * 5.4, 0.3, 0.5), (base * 8.9, 0.18, 0.35)], tau)
    add(x, decay(biquad(noise(seconds, seed), "hp", 1200.0), 0.012, 0.0005), 0.0, 0.8)
    return x


def creak(seed, seconds, f0, f1, rough=0.6):
    """Stick-slip of a hinge or a board: irregular pulses through two resonances."""
    r = random.Random(seed)
    x = silence(seconds)
    t = 0.0
    while t < seconds:
        u = t / seconds
        f = f0 + (f1 - f0) * u
        i = int(t * SR)
        if i < len(x):
            x[i] += (0.5 + 0.5 * r.random()) * math.sin(math.pi * u)
        t += (1.0 / f) * (1.0 + rough * (r.random() - 0.5))
    y = biquad(x, "bp", 620.0, 6.0)
    z = biquad(x, "bp", 1450.0, 7.0)
    return [a * 3.0 + b * 1.8 for a, b in zip(y, z)]


def door_wood():
    x = silence(0.62)
    add(x, click(1), 0.0, 0.7)
    add(x, click(2, 1500.0), 0.05, 0.5)
    add(x, creak(3, 0.42, 34.0, 60.0), 0.08, 0.5)
    add(x, thud(4, 88.0, 0.2, 700.0), 0.44, 0.45)
    return x


def door_metal():
    x = silence(0.95)
    add(x, clank(11, 420.0, 0.4, 0.05), 0.0, 0.6)
    add(x, creak(12, 0.5, 40.0, 75.0, 0.4), 0.08, 0.3)
    add(x, clank(13, 180.0, 0.5, 0.11), 0.5, 0.8)
    add(x, thud(14, 62.0, 0.35, 400.0), 0.5, 0.7)
    return x


def door_slide():
    x = silence(0.9)
    n = biquad(noise(0.8, 21), "bp", 900.0, 0.9)
    for i in range(len(n)):
        n[i] *= math.sin(math.pi * i / len(n)) * (0.75 + 0.25 * math.sin(TWO_PI * 23.0 * i / SR))
    add(x, n, 0.03, 0.8)
    add(x, thud(22, 105.0, 0.2, 900.0), 0.72, 0.6)
    return x


def door_roller():
    x = silence(2.0)
    r = random.Random(31)
    t = 0.02
    while t < 1.75:
        add(x, clank(int(t * 1000), 520.0 + 260.0 * r.random(), 0.12, 0.018), t, 0.3 + 0.25 * r.random())
        t += 0.045 + 0.02 * r.random()
    low = biquad(noise(1.85, 32), "lp", 260.0)
    for i in range(len(low)):
        low[i] *= math.sin(math.pi * i / len(low)) ** 0.5
    add(x, low, 0.0, 1.2)
    add(x, thud(33, 58.0, 0.4, 500.0), 1.72, 1.0)
    return x


def door_vault():
    x = silence(4.2)
    for q in range(5):
        add(x, clank(41 + q, 240.0, 0.3, 0.04), 0.12 * q, 0.5)
    hum = silence(2.8)
    for i in range(len(hum)):
        t = i / SR
        env = min(1.0, t / 0.4) * min(1.0, (2.8 - t) / 0.5)
        hum[i] = env * (0.5 * math.sin(TWO_PI * 49.0 * t) + 0.25 * math.sin(TWO_PI * 98.5 * t) + 0.12 * math.sin(TWO_PI * 197.0 * t))
    add(x, hum, 0.7, 0.9)
    add(x, biquad(noise(2.8, 47), "lp", 180.0), 0.7, 0.5)
    add(x, thud(48, 41.0, 0.7, 260.0), 3.45, 1.5)
    add(x, clank(49, 120.0, 0.7, 0.2), 3.45, 0.5)
    return x


def door_breach():
    x = silence(0.9)
    add(x, thud(51, 54.0, 0.5, 900.0), 0.0, 1.8)
    add(x, decay(biquad(noise(0.5, 52), "bp", 1100.0, 0.6), 0.09), 0.0, 1.4)
    r = random.Random(53)
    for q in range(9):
        add(x, click(60 + q, 900.0 + 1400.0 * r.random(), 0.05), 0.06 + 0.5 * r.random(), 0.6 * r.random())
    add(x, thud(54, 80.0, 0.3, 500.0), 0.42, 0.8)
    return x


def door_lock():
    x = silence(0.4)
    for q, t in enumerate((0.0, 0.075, 0.14, 0.235)):
        add(x, clank(71 + q, 700.0, 0.1, 0.014), t, 0.5)
    return x


def floor_creak():
    x = silence(0.8)
    add(x, creak(81, 0.7, 26.0, 48.0, 0.9), 0.0, 1.0)
    return x


def lift_ding():
    return tones(1.1, [(1318.5, 0.7, 1.0), (2637.0, 0.25, 0.7), (3951.0, 0.1, 0.4)], 0.28)


def ladder_step():
    x = silence(0.28)
    add(x, clank(91, 560.0, 0.26, 0.035), 0.0, 0.5)
    add(x, thud(92, 120.0, 0.12, 700.0), 0.0, 0.4)
    return x


def range_shots():
    """Training shots two walls away: dull knocks with a room's tail."""
    x = silence(3.6)
    for q, t in enumerate((0.1, 0.72, 1.3, 2.35, 2.9)):
        s = biquad(thud(101 + q, 66.0, 0.5, 420.0), "lp", 340.0)
        add(x, s, t, 1.0)
        add(x, s, t + 0.06, 0.4)
        add(x, s, t + 0.13, 0.2)
    return x


def glass_crack():
    x = silence(0.45)
    for q, at in enumerate([0.0, 0.05, 0.11, 0.24]):
        add(x, click(70 + q, 3100.0 + 500.0 * q, 0.08), at, 1.0 - 0.18 * q)
        add(x, tones(0.12, [(4200.0 + 610.0 * q, 0.5, 1.0), (6900.0 + 300.0 * q, 0.3, 0.6)], 0.02), at, 0.5)
    return x


def glass_break():
    r = random.Random(77)
    x = silence(1.5)
    add(x, decay(biquad(noise(0.4, 78), "hp", 2600.0), 0.07, 0.0005), 0.0, 1.2)
    for q in range(34):
        at = r.uniform(0.0, 1.0) ** 1.6 * 1.2
        f = r.uniform(2400.0, 8200.0)
        add(x, tones(0.25, [(f, 0.6, 1.0), (f * 1.47, 0.35, 0.6)], r.uniform(0.02, 0.06)), at, 0.5 * (1.1 - at * 0.7))
    return x


def dog_bark():
    x = silence(1.3)
    for q, t in enumerate((0.0, 0.36, 0.86)):
        n = int(0.17 * SR)
        phase = 0.0
        out = []
        rough = random.Random(110 + q)
        for i in range(n):
            u = i / n
            f = 330.0 + 210.0 * math.sin(math.pi * min(1.0, u * 1.35)) - 70.0 * u
            phase += f / SR
            s = 2.0 * (phase % 1.0) - 1.0
            out.append((s + 0.5 * rough.uniform(-1.0, 1.0)) * math.sin(math.pi * u) ** 0.6)
        a = biquad(out, "bp", 780.0, 1.6)
        b = biquad(out, "bp", 1650.0, 2.2)
        add(x, [p * 1.6 + r2 for p, r2 in zip(a, b)], t, 1.0 - 0.12 * q)
    return x


SOUNDS = {
    "door_wood": (door_wood, 0.6), "door_metal": (door_metal, 0.7), "door_slide": (door_slide, 0.55), "door_roller": (door_roller, 0.7),
    "door_vault": (door_vault, 0.8), "door_breach": (door_breach, 0.95), "door_lock": (door_lock, 0.5), "floor_creak": (floor_creak, 0.6),
    "lift_ding": (lift_ding, 0.5), "ladder_step": (ladder_step, 0.45), "range_shots": (range_shots, 0.6), "dog_bark": (dog_bark, 0.7),
    "glass_crack": (glass_crack, 0.5), "glass_break": (glass_break, 0.75),
}


def write(name, x, peak):
    top = max(1e-6, max(abs(v) for v in x))
    fade = int(0.01 * SR)
    n = len(x)
    data = bytearray()
    for i, v in enumerate(x):
        k = min(1.0, (n - 1 - i) / fade)
        data += struct.pack("<h", int(max(-1.0, min(1.0, v / top * peak * k)) * 32767))
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(data))
    print("%-12s %5.2f s" % (name, n / SR))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--only", default="")
    only = [s for s in p.parse_args().only.split(",") if s]
    for name, (make, peak) in SOUNDS.items():
        if not only or name in only:
            write(name, make(), peak)


if __name__ == "__main__":
    main()
