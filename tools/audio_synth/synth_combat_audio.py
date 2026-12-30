#!/usr/bin/env python3
"""Synthesizes the combat and gear sounds of "Trumdor Police" (all original, Python stdlib only).

    python3 tools/audio_synth/synth_combat_audio.py [--root PATH] [--only pistol_out,cuffs]

Writes 16-bit mono WAV files, 22050 Hz, into audio/combat/. Deterministic (fixed seeds). No voices: a man who is
hit makes no sound of pain (plan part F, sound section).
"""
import argparse
import array
import math
import os
import random
import wave

SR = 22050
TAU = 2.0 * math.pi


def n(seconds):
    return int(seconds * SR)


def noise(length, seed):
    rnd = random.Random(seed)
    return [rnd.uniform(-1.0, 1.0) for _ in range(length)]


def lp(x, fc, passes=1):
    a = 1.0 - math.exp(-TAU * fc / SR)
    for _ in range(passes):
        s, y = 0.0, []
        for v in x:
            s += a * (v - s)
            y.append(s)
        x = y
    return x


def hp(x, fc, passes=1):
    for _ in range(passes):
        low = lp(x, fc)
        x = [v - w for v, w in zip(x, low)]
    return x


def bp(x, f, q):
    w0 = TAU * f / SR
    alpha = math.sin(w0) / (2.0 * q)
    b0, a0, a1, a2 = alpha, 1 + alpha, -2 * math.cos(w0), 1 - alpha
    x1 = x2 = y1 = y2 = 0.0
    out = []
    for v in x:
        y = (b0 * v - b0 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, v, y1, y
        out.append(y)
    return out


def env(x, attack, decay, power=1.0):
    a = max(1, n(attack))
    return [v * (min(1.0, i / a) * math.exp(-power * max(0, i - a) / SR / max(decay, 1e-4))) for i, v in enumerate(x)]


def tone(freqs, seconds, decay, start_phase=0.0):
    out = [0.0] * n(seconds)
    for f, amp in freqs:
        for i in range(len(out)):
            out[i] += amp * math.sin(TAU * f * i / SR + start_phase) * math.exp(-i / SR / decay)
    return out


def sweep(f0, f1, seconds, decay):
    out, ph = [], 0.0
    length = n(seconds)
    for i in range(length):
        f = f1 + (f0 - f1) * math.exp(-5.0 * i / length)
        ph += TAU * f / SR
        out.append(math.sin(ph) * math.exp(-i / SR / decay))
    return out


def mix(length_s, *parts):
    """parts = (signal, gain, offset seconds)."""
    out = [0.0] * n(length_s)
    for sig, gain, at in parts:
        o = n(at)
        for i, v in enumerate(sig):
            if o + i >= len(out):
                break
            out[o + i] += v * gain
    return out


def drive(x, k):
    return [math.tanh(v * k) for v in x]


def echoes(x, taps, tail_s):
    out = x + [0.0] * n(tail_s)
    src = list(out)
    for delay, gain, fc in taps:
        d = n(delay)
        soft = lp(src, fc)
        for i in range(d, len(out)):
            out[i] += soft[i - d] * gain
    return out


def reverb(x, seconds, gain, fc, seed):
    """Cheap dense tail: decaying filtered noise convolved sparsely (random taps)."""
    rnd = random.Random(seed)
    out = x + [0.0] * n(seconds)
    soft = lp(x, fc)
    for _ in range(90):
        t = rnd.random() ** 1.6 * seconds
        g = gain * math.exp(-3.2 * t / seconds) * (1 if rnd.random() < 0.5 else -1)
        d = n(t + 0.006)
        for i in range(0, len(soft)):
            if d + i >= len(out):
                break
            out[d + i] += soft[i] * g
    return out


def fade(x, seconds=0.01):
    k = n(seconds)
    for i in range(min(k, len(x))):
        x[-1 - i] *= i / k
    return x


# ------------------------------------------------------------------------------------------------- weapons
def gunshot(crack_hz, body_hz, body_s, length, seed, weight):
    crack = env(hp(noise(n(length), seed), crack_hz), 0.0004, 0.012)
    blast = env(lp(noise(n(length), seed + 1), 2600.0), 0.0006, body_s)
    low = sweep(body_hz * 2.4, body_hz * 0.55, length, body_s * 1.5)
    mech = env(bp(noise(n(length), seed + 2), 3400.0, 6.0), 0.001, 0.02)
    return drive(mix(length, (crack, 1.5, 0.0), (blast, 1.25, 0.0), (low, weight, 0.0), (mech, 0.35, 0.045)), 1.7)


def outdoor(x):
    return echoes(x, [(0.11, 0.2, 1500.0), (0.19, 0.16, 1100.0), (0.33, 0.12, 800.0), (0.52, 0.07, 600.0)], 0.65)


def indoor(x, seed):
    return reverb(x, 0.7, 0.16, 1900.0, seed)


def click(f, seconds, seed, decay=0.008):
    return mix(seconds, (env(bp(noise(n(seconds), seed), f, 3.0), 0.0004, decay), 1.6, 0.0),
               (tone([(f * 0.52, 0.5), (f * 1.31, 0.25)], seconds, decay), 0.6, 0.0))


def metal(freqs, seconds, decay, seed):
    hit = env(noise(n(seconds), seed), 0.0003, 0.004)
    return mix(seconds, (tone([(f, 1.0 / (1 + i * 0.4)) for i, f in enumerate(freqs)], seconds, decay), 0.4, 0.0), (hit, 0.5, 0.0))


def whoosh(f0, f1, seconds, seed, gain=1.0):
    src = noise(n(seconds), seed)
    out = []
    s1 = s2 = 0.0
    for i, v in enumerate(src):
        t = i / len(src)
        f = f0 + (f1 - f0) * math.sin(math.pi * t)
        a = 1.0 - math.exp(-TAU * f / SR)
        s1 += a * (v - s1)
        s2 += a * 0.45 * (s1 - s2)
        out.append((s1 - s2) * math.sin(math.pi * t) ** 1.5 * gain)
    return out


def reload_mag(seed, heavy=1.0):
    return mix(1.35, (click(1900 / heavy, 0.12, seed), 0.8, 0.03), (whoosh(500, 1600, 0.16, seed + 1), 0.7, 0.12),
               (click(1200 / heavy, 0.14, seed + 2, 0.016), 1.1, 0.62), (click(2300 / heavy, 0.1, seed + 3), 0.6, 0.68),
               (click(1700 / heavy, 0.12, seed + 4, 0.012), 1.0, 1.02), (click(1050 / heavy, 0.16, seed + 5, 0.02), 1.0, 1.12))


def crackle(seconds, rate, seed):
    rnd = random.Random(seed)
    out = [0.0] * n(seconds)
    t = 0.0
    while t < seconds - 0.01:
        c = click(rnd.uniform(2600, 5200), 0.012, rnd.randrange(1 << 30), 0.002)
        g = rnd.uniform(0.5, 1.0)
        o = n(t)
        for i, v in enumerate(c):
            if o + i < len(out):
                out[o + i] += v * g
        t += rnd.uniform(0.7, 1.3) / rate
    return out


SOUNDS = {
    "pistol_out": lambda: outdoor(gunshot(1500, 150, 0.05, 0.32, 11, 0.9)),
    "pistol_in": lambda: indoor(gunshot(1300, 150, 0.055, 0.32, 12, 0.95), 91),
    "shotgun_out": lambda: outdoor(gunshot(900, 88, 0.1, 0.5, 21, 1.35)),
    "shotgun_in": lambda: indoor(gunshot(850, 88, 0.11, 0.5, 22, 1.35), 92),
    "rifle_out": lambda: outdoor(gunshot(1900, 125, 0.045, 0.3, 31, 1.0)),
    "rifle_in": lambda: indoor(gunshot(1700, 125, 0.05, 0.3, 32, 1.0), 93),
    "rubber": lambda: echoes(drive(mix(0.4, (env(lp(noise(n(0.4), 41), 900), 0.001, 0.06), 2.2, 0.0),
                                       (sweep(210, 70, 0.4, 0.09), 1.1, 0.0)), 1.5), [(0.14, 0.12, 900)], 0.3),
    "far_shot": lambda: lp(outdoor(gunshot(700, 100, 0.09, 0.4, 51, 1.0)), 700, 2),
    "taser": lambda: mix(1.3, (click(1500, 0.05, 61, 0.012), 1.4, 0.0), (crackle(1.2, 21.0, 62), 0.8, 0.05),
                         (bp(crackle(1.2, 21.0, 63), 5200, 1.2), 0.7, 0.05)),
    "taser_reload": lambda: mix(0.9, (click(1500, 0.1, 64), 0.8, 0.05), (click(900, 0.14, 65, 0.02), 1.0, 0.55)),
    "spray": lambda: env(hp(noise(n(0.75), 71), 2600), 0.03, 0.32),
    "baton_swing": lambda: whoosh(500, 2600, 0.26, 81),
    "baton_hit": lambda: mix(0.25, (env(lp(noise(n(0.25), 82), 700), 0.0008, 0.03), 2.4, 0.0), (sweep(190, 90, 0.25, 0.05), 0.9, 0.0)),
    "dry_click": lambda: click(2400, 0.08, 83),
    "reload_pistol": lambda: reload_mag(101),
    "reload_rifle": lambda: reload_mag(111, 1.25),
    "shell_in": lambda: mix(0.3, (click(1500, 0.08, 121), 0.7, 0.0), (click(950, 0.14, 122, 0.02), 1.0, 0.09)),
    "pump": lambda: mix(0.42, (whoosh(400, 1500, 0.1, 123), 0.8, 0.0), (click(1000, 0.12, 124, 0.02), 1.0, 0.08),
                        (whoosh(400, 1500, 0.1, 125), 0.8, 0.18), (click(1250, 0.14, 126, 0.02), 1.1, 0.27)),
    "casing_1": lambda: mix(0.5, (metal([4200, 6100, 7700], 0.2, 0.05, 131), 0.8, 0.0), (metal([4300, 6250], 0.15, 0.035, 132), 0.5, 0.13),
                            (metal([4150, 6000], 0.12, 0.025, 133), 0.35, 0.22), (metal([4250], 0.1, 0.02, 134), 0.25, 0.29)),
    "casing_2": lambda: mix(0.5, (metal([3800, 5600, 7300], 0.2, 0.055, 135), 0.8, 0.0), (metal([3900, 5700], 0.15, 0.04, 136), 0.5, 0.16),
                            (metal([3850], 0.1, 0.02, 137), 0.3, 0.27)),
    "shell_drop": lambda: mix(0.4, (click(700, 0.14, 138, 0.022), 0.9, 0.0), (click(760, 0.12, 139, 0.018), 0.55, 0.14), (click(720, 0.1, 140, 0.012), 0.35, 0.24)),
    "impact_concrete": lambda: mix(0.3, (env(bp(noise(n(0.3), 141), 1800, 0.8), 0.0004, 0.03), 2.2, 0.0), (env(hp(noise(n(0.3), 142), 3000), 0.004, 0.07), 0.35, 0.01)),
    "impact_metal": lambda: mix(0.6, (metal([830, 1460, 2210, 3350], 0.6, 0.13, 143), 1.2, 0.0)),
    "impact_wood": lambda: mix(0.25, (env(bp(noise(n(0.25), 144), 620, 1.6), 0.0005, 0.035), 3.0, 0.0), (tone([(310, 0.7), (520, 0.4)], 0.2, 0.03), 0.8, 0.0)),
    "impact_glass": lambda: mix(0.7, *[(metal([2600 + 390 * k, 4700 + 310 * k], 0.25, 0.05, 145 + k), 0.5, 0.03 * k * (1 + k * 0.1)) for k in range(9)],
                                (env(hp(noise(n(0.3), 155), 3500), 0.001, 0.06), 0.9, 0.0)),
    "impact_dirt": lambda: mix(0.25, (env(lp(noise(n(0.25), 156), 500), 0.001, 0.04), 2.6, 0.0)),
    "impact_soft": lambda: mix(0.2, (env(lp(noise(n(0.2), 157), 380), 0.001, 0.035), 3.0, 0.0)),
    "whiz_1": lambda: whoosh(900, 4200, 0.22, 161, 1.4),
    "whiz_2": lambda: mix(0.35, (whoosh(1300, 5200, 0.16, 162, 1.3), 1.0, 0.0), (sweep(3100, 1700, 0.3, 0.09), 0.16, 0.03)),
    "bounce": lambda: mix(0.35, (metal([1250, 2350, 3700], 0.25, 0.04, 171), 0.8, 0.0), (click(900, 0.1, 172, 0.015), 0.8, 0.0)),
    "can_drop": lambda: mix(0.7, (metal([1900, 2900, 4300], 0.25, 0.05, 173), 0.8, 0.0), (metal([2000, 3000], 0.2, 0.04, 174), 0.6, 0.16),
                            (metal([1950, 2950], 0.2, 0.03, 175), 0.45, 0.29), (metal([2050], 0.15, 0.025, 176), 0.3, 0.38)),
    "stun_bang": lambda: outdoor(drive(gunshot(1100, 95, 0.12, 0.6, 181, 1.5), 1.6)),
    "smoke_hiss": lambda: mix(3.2, (env(hp(lp(noise(n(3.2), 182), 5200), 900), 0.08, 1.3), 0.9, 0.05), (click(1100, 0.1, 183, 0.02), 1.0, 0.0)),
    "cuffs": lambda: mix(0.95, *[(metal([2900, 4400, 6100], 0.09, 0.012, 191 + k), 0.8, 0.05 + 0.055 * k) for k in range(6)],
                         *[(metal([2700, 4150, 5900], 0.09, 0.012, 201 + k), 0.8, 0.52 + 0.05 * k) for k in range(6)]),
    "zip_tie": lambda: mix(0.6, *[(click(3000 + 60 * k, 0.03, 211 + k, 0.004), 0.7, 0.03 + 0.02 * k) for k in range(20)]),
    "shutter": lambda: mix(0.22, (click(2100, 0.06, 221), 1.0, 0.0), (click(1500, 0.08, 222, 0.012), 0.9, 0.075)),
    "click": lambda: click(1900, 0.06, 223),
    "ear_ring": lambda: fade([0.5 * math.sin(TAU * 4300 * i / SR) * math.exp(-i / SR / 0.7) * min(1, i / 900) for i in range(n(2.2))], 0.2),
    "throw": lambda: whoosh(300, 1300, 0.3, 231),
    "shield_hit": lambda: mix(0.35, (env(bp(noise(n(0.35), 232), 900, 1.0), 0.0004, 0.04), 2.2, 0.0), (tone([(410, 0.8), (690, 0.5), (1130, 0.3)], 0.3, 0.05), 0.7, 0.0)),
    "ram_hit": lambda: reverb(drive(mix(0.5, (env(lp(noise(n(0.5), 233), 420), 0.001, 0.09), 3.0, 0.0), (sweep(120, 48, 0.5, 0.13), 1.6, 0.0),
                                        (metal([260, 510, 930], 0.4, 0.07, 234), 0.7, 0.0)), 1.4), 0.35, 0.1, 900, 94),
    "door_break": lambda: reverb(drive(mix(0.8, (env(lp(noise(n(0.8), 235), 600), 0.001, 0.12), 3.0, 0.0), (sweep(110, 42, 0.6, 0.16), 1.6, 0.0),
                                           *[(env(bp(noise(n(0.2), 236 + k), 700 + 230 * k, 2.0), 0.001, 0.025), 2.2, 0.03 + 0.05 * k) for k in range(6)]), 1.3), 0.4, 0.1, 1100, 95),
    "lock_open": lambda: mix(0.45, (click(1300, 0.1, 241, 0.014), 0.9, 0.0), (click(820, 0.16, 242, 0.03), 1.1, 0.16)),
    "breath_in": lambda: env([v * min(1.0, i / n(0.35)) for i, v in enumerate(bp(noise(n(0.5), 251), 1500, 0.7))], 0.001, 0.8),
    "breath_out": lambda: env(bp(noise(n(0.8), 252), 900, 0.7), 0.05, 0.3),
    "heartbeat": lambda: mix(0.9, (sweep(88, 42, 0.2, 0.055), 1.4, 0.0), (sweep(74, 40, 0.2, 0.05), 1.0, 0.24)),
    "spikes": lambda: mix(0.9, *[(metal([1700 + 90 * k, 3100 + 70 * k], 0.12, 0.02, 261 + k), 0.6, 0.06 * k) for k in range(11)], (whoosh(300, 900, 0.5, 279), 0.6, 0.1)),
    "bandage": lambda: mix(0.8, (whoosh(1500, 4200, 0.4, 281), 0.8, 0.0), (whoosh(1200, 3600, 0.35, 282), 0.7, 0.4)),
    "brush": lambda: mix(0.7, *[(whoosh(1800, 4600, 0.16, 283 + k), 0.7, 0.16 * k) for k in range(4)]),
    "ping": lambda: tone([(1320, 0.7), (1980, 0.35)], 0.5, 0.11),
    "body_drop": lambda: mix(0.4, (env(lp(noise(n(0.4), 291), 300), 0.002, 0.07), 3.0, 0.0), (env(lp(noise(n(0.3), 292), 450), 0.002, 0.05), 1.6, 0.11)),
    "weapon_drop": lambda: mix(0.6, (metal([780, 1430, 2600], 0.2, 0.03, 293), 0.9, 0.0), (click(900, 0.12, 294, 0.02), 1.0, 0.0), (metal([820, 1500], 0.15, 0.02, 295), 0.6, 0.17)),
}
PEAKS = {"far_shot": 0.5, "ear_ring": 0.18, "breath_in": 0.3, "breath_out": 0.3, "heartbeat": 0.7, "click": 0.4, "casing_1": 0.4, "casing_2": 0.4,
         "shell_drop": 0.45, "whiz_1": 0.6, "whiz_2": 0.6, "spray": 0.5, "brush": 0.3, "bandage": 0.4, "ping": 0.35, "throw": 0.4, "baton_swing": 0.5,
         "smoke_hiss": 0.55, "dry_click": 0.5}


def write(path, x):
    peak = max(abs(v) for v in x) or 1.0
    name = os.path.splitext(os.path.basename(path))[0]
    gain = PEAKS.get(name, 0.9) / peak
    x = fade([v * gain for v in x], 0.012)
    data = array.array("h", [int(max(-1.0, min(1.0, v)) * 32767) for v in x])
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(data.tobytes())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=".")
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    out = os.path.join(args.root, "audio", "combat")
    os.makedirs(out, exist_ok=True)
    only = [s for s in args.only.split(",") if s]
    total = 0
    for name, make in SOUNDS.items():
        if only and name not in only:
            continue
        path = os.path.join(out, name + ".wav")
        write(path, make())
        total += os.path.getsize(path)
    print("%d bytes in %s" % (total, out))


if __name__ == "__main__":
    main()
