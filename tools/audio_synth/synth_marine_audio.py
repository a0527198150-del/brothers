#!/usr/bin/env python3
"""Synthesizes the boat, train, helicopter, drone and small-plane sounds of "Trumdor Police" (all original,
Python stdlib only, no samples). Uses the helpers of synth_vehicle_audio.py.

Usage (from the repo root):
    python3 tools/audio_synth/synth_marine_audio.py [--root PATH] [--only name1,name2]

Writes 16-bit mono WAV files at 22050 Hz into audio/special/. Loops are seamless and carry a RIFF 'smpl' chunk.
Deterministic (fixed seeds).
"""
import argparse
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth_vehicle_audio import (SR, TWO_PI, biquad, echo_circular, envelope, mix, norm_peak, one_pole_lp,  # noqa: E402
                                 phase_aligned_tone, rms, scale, white, write_wav)


def level(x, target_rms):
    r = rms(x) or 1.0
    y = scale(x, target_rms / r)
    m = max(abs(v) for v in y)
    return scale(y, 0.97 / m) if m > 0.97 else y


# ------------------------------------------------------------------------------------------------ engines
def pulse_engine(fire_hz, seconds, res_hz, bright_hz, cylinders, uneven, seed, grit=0.2, bubble=0.0):
    """Combustion pulses with pipe resonance; whole engine cycles, so it loops. bubble = wet exhaust burble."""
    rnd = random.Random(seed)
    interval = SR / fire_hz
    cycle = int(round(interval * cylinders))
    cycles = max(2, int(round(seconds * SR / cycle)))
    n = cycles * cycle
    interval = cycle / cylinders
    amps = [1.0 + uneven * rnd.uniform(-1.0, 1.0) for _ in range(cylinders)]
    offs = [uneven * 0.12 * rnd.uniform(-1.0, 1.0) for _ in range(cylinders)]
    tau = max(0.003, min(0.02, 1.4 / fire_hz))
    plen = int(tau * 6.0 * SR)
    x = [0.0] * n
    for c in range(cycles):
        for k in range(cylinders):
            start = c * cycle + (k + offs[k]) * interval
            amp = amps[k] * (1.0 + 0.08 * rnd.uniform(-1.0, 1.0))
            s0 = int(start)
            for j in range(plen):
                t = j / SR
                e = math.exp(-t / tau)
                v = amp * e * (math.sin(TWO_PI * res_hz * t) + 0.5 * math.sin(TWO_PI * res_hz * 2.02 * t + 0.5))
                v += amp * grit * e * e * rnd.uniform(-1.0, 1.0)
                x[(s0 + j) % n] += v
    y = biquad(x, "hp", 30.0, 0.7, circular=True)
    y = biquad(y, "peak", res_hz, 0.9, 4.0, circular=True)
    y = biquad(y, "lp", bright_hz, 0.6, circular=True)
    if bubble > 0.0:
        # Wet exhaust: slow random gain and short water "blops".
        b = [0.0] * n
        for _ in range(int(n / SR * 26)):
            at = rnd.randrange(n)
            f = rnd.uniform(180.0, 520.0)
            g = rnd.uniform(0.3, 1.0)
            ln = int(0.05 * SR)
            for j in range(ln):
                t = j / SR
                b[(at + j) % n] += g * math.exp(-t / 0.014) * math.sin(TWO_PI * (f + 2600.0 * t) * t)
        b = biquad(b, "lp", 1400.0, 0.7, circular=True)
        y = mix((norm_peak(y), 1.0), (norm_peak(b), bubble))
    y = [math.tanh(1.2 * v) for v in norm_peak(y)]
    return y


def boat_diesel_idle():
    return level(pulse_engine(23.0, 2.4, 78.0, 700.0, 6, 0.22, 101, 0.3, 0.5), 0.2)


def boat_diesel_high():
    return level(pulse_engine(108.0, 1.6, 128.0, 1900.0, 6, 0.1, 102, 0.35, 0.12), 0.24)


def boat_outboard():
    return level(pulse_engine(150.0, 1.4, 260.0, 3600.0, 4, 0.12, 103, 0.5, 0.06), 0.22)


def loco_diesel():
    y = pulse_engine(38.0, 2.6, 66.0, 900.0, 12, 0.1, 104, 0.35)
    rnd = random.Random(105)
    n = len(y)
    turbo = biquad(white(n, rnd), "bp", 1850.0, 9.0, circular=True)
    return level(mix((y, 1.0), (norm_peak(turbo), 0.16)), 0.22)


def plane_engine():
    y = pulse_engine(92.0, 1.6, 150.0, 2600.0, 4, 0.14, 106, 0.4)
    n = len(y)
    # Propeller blade slap on every second firing.
    blade = 46.0
    k = round(blade * n / SR)
    slap = [max(0.0, math.sin(TWO_PI * k * i / n)) ** 6 for i in range(n)]
    rnd = random.Random(107)
    air = biquad(white(n, rnd), "bp", 480.0, 0.7, circular=True)
    y2 = [y[i] * (0.7 + 0.5 * slap[i]) + 0.35 * air[i] * slap[i] for i in range(n)]
    return level(y2, 0.24)


# ----------------------------------------------------------------------------------------------- rotors
def heli_rotor():
    """Main-rotor chop at full rpm: 4 blades at 6.6 rev/s = 26.4 slaps/s, thump + air tear per blade."""
    rnd = random.Random(111)
    slap = int(round(SR / 26.4))
    count = 52
    n = slap * count
    x = [0.0] * n
    for c in range(count):
        g = 1.0 + 0.1 * math.sin(TWO_PI * c / 4.0) + rnd.uniform(-0.05, 0.05)
        at = c * slap
        for j in range(int(0.045 * SR)):
            t = j / SR
            thump = math.exp(-t / 0.013) * math.sin(TWO_PI * (74.0 - 420.0 * t) * t)
            tear = math.exp(-((t - 0.006) / 0.006) ** 2) * rnd.uniform(-1.0, 1.0)
            x[(at + j) % n] += g * (thump + 0.55 * tear)
    y = biquad(x, "hp", 32.0, 0.7, circular=True)
    y = biquad(y, "lp", 2400.0, 0.6, circular=True)
    wash = biquad(white(n, rnd), "bp", 300.0, 0.5, circular=True)
    env = [0.55 + 0.45 * math.cos(TWO_PI * (i % slap) / slap) for i in range(n)]
    y = [math.tanh(1.5 * y[i]) + 0.5 * wash[i] * env[i] for i in range(n)]
    return level(y, 0.26)


def heli_turbine():
    seconds = 2.0
    n = int(seconds * SR)
    rnd = random.Random(112)
    tone = [0.0] * n
    for f, g in ((610.0, 0.35), (1220.0, 0.22), (2870.0, 0.3), (4305.0, 0.16), (5740.0, 0.08)):
        k = round(f * seconds)
        for i in range(n):
            tone[i] += g * math.sin(TWO_PI * k * i / n + 0.6 * math.sin(TWO_PI * 3 * i / n))
    hiss = biquad(white(n, rnd), "bp", 3200.0, 0.5, circular=True)
    return level(mix((tone, 1.0), (norm_peak(hiss), 0.55)), 0.15)


def drone_rotors():
    seconds = 2.0
    n = int(seconds * SR)
    out = [0.0] * n
    for idx, f in enumerate((182.0, 187.5, 191.0, 196.5)):
        k = round(f * seconds)
        for h, a in ((1, 1.0), (2, 0.8), (3, 0.45), (4, 0.4), (6, 0.22), (8, 0.14)):
            for i in range(n):
                out[i] += a * math.sin(TWO_PI * k * h * i / n + idx + 0.25 * h * math.sin(TWO_PI * (5 + idx) * i / n))
    rnd = random.Random(113)
    air = biquad(white(n, rnd), "bp", 2400.0, 0.5, circular=True)
    y = biquad(out, "hp", 160.0, 0.7, circular=True)
    return level(mix((norm_peak(y), 1.0), (norm_peak(air), 0.4)), 0.17)


# ------------------------------------------------------------------------------------------------- water
def hull_rush():
    seconds = 3.0
    n = int(seconds * SR)
    rnd = random.Random(121)
    body = biquad(white(n, rnd), "bp", 520.0, 0.4, circular=True)
    hiss = biquad(white(n, rnd), "hp", 2200.0, 0.6, circular=True)
    slow = one_pole_lp(white(n, rnd), 3.0, circular=True)
    m = max(abs(v) for v in slow)
    y = [(norm_v * (1.0 + 0.5 * slow[i] / m)) for i, norm_v in enumerate(mix((norm_peak(body), 1.0), (norm_peak(hiss), 0.45)))]
    return level(y, 0.17)


def water_lap():
    """Small waves against a hull or a quay at rest."""
    seconds = 4.0
    n = int(seconds * SR)
    rnd = random.Random(122)
    out = [0.0] * n
    for _ in range(13):
        at = rnd.randrange(n)
        ln = int(rnd.uniform(0.25, 0.6) * SR)
        g = rnd.uniform(0.3, 1.0)
        noise = biquad(white(ln, rnd), "bp", rnd.uniform(350.0, 900.0), 0.8)
        for j in range(ln):
            e = math.sin(math.pi * j / ln) ** 2
            out[(at + j) % n] += g * e * noise[j]
    for _ in range(30):
        at = rnd.randrange(n)
        f = rnd.uniform(380.0, 900.0)
        for j in range(int(0.05 * SR)):
            t = j / SR
            out[(at + j) % n] += 0.12 * math.exp(-t / 0.012) * math.sin(TWO_PI * (f + 4000.0 * t) * t)
    return level(out, 0.11)


def splash(seconds, low, seed, gain_noise):
    n = int(seconds * SR)
    rnd = random.Random(seed)
    nz = white(n, rnd)
    a = biquad(nz, "bp", low, 0.5)
    b = biquad(nz, "hp", 1800.0, 0.6)
    out = []
    for i in range(n):
        t = i / SR
        e1 = min(1.0, t / 0.012) * math.exp(-t / (seconds * 0.16))
        e2 = min(1.0, t / 0.06) * math.exp(-t / (seconds * 0.3))
        out.append(a[i] * e1 * 1.6 + b[i] * e2 * gain_noise)
    for _ in range(18):
        at = int(rnd.uniform(0.08, 0.7) * n)
        f = rnd.uniform(420.0, 1300.0)
        for j in range(min(int(0.05 * SR), n - at)):
            t = j / SR
            out[at + j] += 0.14 * math.exp(-t / 0.011) * math.sin(TWO_PI * (f + 5200.0 * t) * t)
    env = envelope(n, 0.002, 0.15)
    return norm_peak([out[i] * env[i] for i in range(n)], -1.5)


def rope_creak():
    seconds = 1.1
    n = int(seconds * SR)
    rnd = random.Random(125)
    out = [0.0] * n
    t_at = 0.03
    while t_at < 0.95:
        at = int(t_at * SR)
        f = 240.0 + 260.0 * t_at + rnd.uniform(-20.0, 20.0)
        for j in range(min(int(0.02 * SR), n - at)):
            t = j / SR
            out[at + j] += math.exp(-t / 0.004) * (math.sin(TWO_PI * f * t) + 0.5 * math.sin(TWO_PI * f * 2.7 * t))
        t_at += rnd.uniform(0.012, 0.03)
    y = biquad(out, "bp", 620.0, 0.7)
    env = envelope(n, 0.05, 0.3)
    return norm_peak([y[i] * env[i] for i in range(n)], -6.0)


# ------------------------------------------------------------------------------------------------- horns
def tone_horn(freqs, seconds, attack, release, drive, lp, seed, loop=False):
    n = int(seconds * SR)
    out = [0.0] * n
    for f, g in freqs:
        k = round(f * seconds) if loop else f * seconds
        for h in range(1, 14):
            a = g / (h ** 0.9)
            for i in range(n):
                out[i] += a * math.sin(TWO_PI * k * h * i / n)
    rnd = random.Random(seed)
    air = biquad(white(n, rnd), "bp", 900.0, 0.5, circular=loop)
    y = [math.tanh(drive * v / len(freqs)) + 0.04 * air[i] for i, v in enumerate(out)]
    y = biquad(y, "lp", lp, 0.7, circular=loop)
    if not loop:
        env = envelope(n, attack, release)
        y = [y[i] * env[i] for i in range(n)]
    return norm_peak(y, -1.5)


def boat_horn():
    return tone_horn(((233.0, 1.0), (311.0, 0.8)), 1.2, 0.04, 0.25, 1.2, 2600.0, 131)


def ship_horn():
    return tone_horn(((73.0, 1.0), (110.0, 0.7)), 3.6, 0.25, 0.9, 1.6, 900.0, 132)


def train_horn():
    return tone_horn(((311.0, 1.0), (370.0, 0.9), (440.0, 0.7)), 1.6, 0.06, 0.3, 1.4, 3600.0, 133)


# ------------------------------------------------------------------------------------------------- rail
def rail_roll(seconds, body_hz, ring_hz, joint_gain, joints, seed):
    n = int(seconds * SR)
    rnd = random.Random(seed)
    rumble = biquad(white(n, rnd), "lp", body_hz, 0.7, circular=True)
    ring = biquad(white(n, rnd), "bp", ring_hz, 3.0, circular=True)
    y = mix((norm_peak(rumble), 1.0), (norm_peak(ring), 0.22))
    for j in range(joints):
        for axle, g in ((0.0, 1.0), (0.085, 0.85)):
            at = int((j / joints + axle / seconds) * n)
            for k in range(int(0.12 * SR)):
                t = k / SR
                y[(at + k) % n] += joint_gain * g * math.exp(-t / 0.022) * (
                    math.sin(TWO_PI * 96.0 * t) + 0.5 * math.sin(TWO_PI * 410.0 * t) + 0.3 * rnd.uniform(-1.0, 1.0))
    y = biquad(y, "hp", 34.0, 0.7, circular=True)
    return level([math.tanh(1.2 * v) for v in norm_peak(y)], 0.22)


def freight_roll():
    return rail_roll(3.0, 210.0, 1250.0, 0.9, 3, 141)


def metro_roll():
    return rail_roll(2.4, 320.0, 1900.0, 0.5, 4, 142)


def rail_squeal():
    seconds = 2.0
    n = int(seconds * SR)
    rnd = random.Random(143)
    out = [0.0] * n
    for f, g in ((2210.0, 1.0), (3140.0, 0.6), (4480.0, 0.35)):
        k = round(f * seconds)
        wob = rnd.uniform(0.0, TWO_PI)
        for i in range(n):
            am = 0.6 + 0.4 * math.sin(TWO_PI * 7 * i / n + wob)
            out[i] += g * am * math.sin(TWO_PI * k * i / n + 1.4 * math.sin(TWO_PI * 3 * i / n + wob))
    nz = biquad(white(n, rnd), "bp", 2600.0, 2.0, circular=True)
    return level(mix((norm_peak(out), 1.0), (norm_peak(nz), 0.4)), 0.1)


def crossing_bell():
    """Level-crossing bell: 2.5 strokes a second, bronze partials ringing into the next stroke."""
    strokes = 5
    n = int(2.0 * SR)
    out = [0.0] * n
    for s in range(strokes):
        at = int(s * n / strokes)
        for f, g, d in ((784.0, 1.0, 0.42), (1572.0, 0.6, 0.28), (2110.0, 0.5, 0.2), (3340.0, 0.3, 0.1), (5210.0, 0.15, 0.05)):
            for j in range(int(1.2 * SR)):
                t = j / SR
                out[(at + j) % n] += g * math.exp(-t / d) * math.sin(TWO_PI * f * t)
    return norm_peak(out, -3.0)


def metro_chime():
    n = int(1.25 * SR)
    out = [0.0] * n
    for at_s, f in ((0.0, 988.0), (0.42, 784.0)):
        at = int(at_s * SR)
        for j in range(n - at):
            t = j / SR
            out[at + j] += math.exp(-t / 0.33) * (math.sin(TWO_PI * f * t) + 0.25 * math.sin(TWO_PI * f * 2 * t) + 0.1 * math.sin(TWO_PI * f * 3 * t))
    env = envelope(n, 0.004, 0.12)
    return norm_peak([out[i] * env[i] for i in range(n)], -4.0)


def metro_doors():
    n = int(1.1 * SR)
    rnd = random.Random(145)
    hiss = biquad(white(n, rnd), "hp", 1600.0, 0.6)
    slide = biquad(white(n, rnd), "bp", 420.0, 0.8)
    out = []
    for i in range(n):
        t = i / SR
        h = math.exp(-t / 0.12) * min(1.0, t / 0.01) * 0.8
        s = (math.sin(math.pi * min(1.0, t / 0.85)) ** 2) * 0.35 if t < 0.85 else 0.0
        out.append(hiss[i] * h + slide[i] * s)
    at = int(0.86 * SR)
    for j in range(n - at):
        t = j / SR
        out[at + j] += 1.1 * math.exp(-t / 0.03) * math.sin(TWO_PI * 105.0 * t) + 0.4 * math.exp(-t / 0.008) * rnd.uniform(-1.0, 1.0)
    return norm_peak(out, -3.0)


def coupling_clank():
    n = int(0.9 * SR)
    rnd = random.Random(146)
    out = [0.0] * n
    for at_s, g in ((0.0, 1.0), (0.07, 0.6), (0.19, 0.4)):
        at = int(at_s * SR)
        for j in range(n - at):
            t = j / SR
            v = sum(a * math.exp(-t / d) * math.sin(TWO_PI * f * t) for f, a, d in
                    ((118.0, 1.0, 0.09), (386.0, 0.7, 0.12), (931.0, 0.5, 0.08), (2240.0, 0.3, 0.04)))
            out[at + j] += g * (v + 0.5 * math.exp(-t / 0.006) * rnd.uniform(-1.0, 1.0))
    env = envelope(n, 0.001, 0.2)
    return norm_peak([out[i] * env[i] for i in range(n)], -2.0)


def handbrake_wheel():
    n = int(0.55 * SR)
    rnd = random.Random(147)
    out = [0.0] * n
    for k in range(5):
        at = int((0.02 + 0.095 * k) * SR)
        for j in range(min(int(0.05 * SR), n - at)):
            t = j / SR
            out[at + j] += math.exp(-t / 0.007) * (math.sin(TWO_PI * 1320.0 * t) + 0.6 * math.sin(TWO_PI * 2870.0 * t) + 0.5 * rnd.uniform(-1.0, 1.0))
    return norm_peak(out, -5.0)


SOUNDS = {
    "boat_diesel_idle": (boat_diesel_idle, True), "boat_diesel_high": (boat_diesel_high, True),
    "boat_outboard": (boat_outboard, True), "loco_diesel": (loco_diesel, True), "plane_engine": (plane_engine, True),
    "heli_rotor": (heli_rotor, True), "heli_turbine": (heli_turbine, True), "drone_rotors": (drone_rotors, True),
    "hull_rush": (hull_rush, True), "water_lap": (water_lap, True),
    "splash_small": (lambda: splash(1.0, 700.0, 123, 0.5), False),
    "splash_big": (lambda: splash(1.9, 330.0, 124, 0.9), False),
    "rope_creak": (rope_creak, False), "boat_horn": (boat_horn, False), "ship_horn": (ship_horn, False),
    "train_horn": (train_horn, False), "freight_roll": (freight_roll, True), "metro_roll": (metro_roll, True),
    "rail_squeal": (rail_squeal, True), "crossing_bell": (crossing_bell, True), "metro_chime": (metro_chime, False),
    "metro_doors": (metro_doors, False), "coupling_clank": (coupling_clank, False),
    "handbrake_wheel": (handbrake_wheel, False),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=".")
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    only = [s for s in args.only.split(",") if s]
    for name, (func, loop) in SOUNDS.items():
        if only and name not in only:
            continue
        write_wav(os.path.join(args.root, "audio", "special", name + ".wav"), func(), loop)


if __name__ == "__main__":
    main()
