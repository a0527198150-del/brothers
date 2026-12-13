#!/usr/bin/env python3
"""Original instrumental music, radio sounds and ambience beds for "Trumdor Police" (Python stdlib only).

Everything is synthesized from oscillators and noise: no samples, no recordings, no voices, no choir
(CLAUDE.md §2: instrumental only). Deterministic (fixed seeds): re-running gives byte-identical files.

Usage (from the repo root):
    python3 audio/synth/synth_audio.py [--root PATH] [--only name1,name2] [--jobs N] [--list]

Writes 16-bit mono WAV files at 22050 Hz:
    audio/music/      patrol layers (one tempo, one key, same length, played in sync and mixed by state),
                      station loop, menu theme, mission success sting
    audio/radio/      radio_open (click), radio_close ("kshhh" squelch), radio_beep (wordless roger beep)
    audio/ambience/   city day, distant traffic, wind, station interior (rain and city night come from
                      tools/audio_synth/synth_vehicle_audio.py)
Every loop is seamless (notes, tails and reverb wrap around the loop end) and carries a RIFF 'smpl'
chunk with its loop points, so Godot's WAV importer (loop mode "Detect From WAV") imports it as a loop.
"""
import argparse
import array
import math
import os
import random
import struct
import sys
import wave
from multiprocessing import Pool

SR = 22050
TWO_PI = 2.0 * math.pi
TABLE_N = 2048
TABLE_MASK = TABLE_N - 1

# ------------------------------------------------------------------------------------------------ tables
_SIN = [math.sin(TWO_PI * i / TABLE_N) for i in range(TABLE_N + 1)]
_TABLE_CACHE = {}


def midi_hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def _harmonic_amp(timbre, k):
    if timbre == "sine":
        return 1.0 if k == 1 else 0.0
    if timbre == "saw":
        return 1.0 / k
    if timbre == "warm":
        return 1.0 / (k ** 1.6)
    if timbre == "soft":
        return 1.0 / (k ** 2.6)
    if timbre == "square":
        return (1.0 / k) if k % 2 == 1 else 0.0
    if timbre == "hollow":
        return (1.0 / k) if k % 2 == 1 else 0.12 / k
    if timbre == "brass_bright":
        return (1.0 / (k ** 0.85)) * (1.25 if 2 <= k <= 6 else 1.0)
    if timbre == "brass_dull":
        return 1.0 / (k ** 2.4)
    if timbre == "muted":
        return (1.0 / (k ** 0.6)) * math.exp(-((k - 5.0) / 2.6) ** 2) + 0.18 / k
    if timbre == "reed":
        return (1.0 / k) * (1.0 if k % 2 == 1 else 0.35) * math.exp(-((k - 3.0) / 6.0) ** 2) + 0.05 / k
    raise ValueError(timbre)


def wavetable(timbre, freq):
    """One cycle (TABLE_N + 1 guard sample) with only the harmonics below ~9.5 kHz for this pitch."""
    k_max = max(1, min(48, int(9500.0 / max(freq, 20.0))))
    key = (timbre, k_max)
    if key in _TABLE_CACHE:
        return _TABLE_CACHE[key]
    t = [0.0] * (TABLE_N + 1)
    for k in range(1, k_max + 1):
        a = _harmonic_amp(timbre, k)
        if a == 0.0:
            continue
        for i in range(TABLE_N):
            t[i] += a * _SIN[(i * k) & TABLE_MASK]
    peak = max(abs(v) for v in t) or 1.0
    t = [v / peak for v in t]
    t[TABLE_N] = t[0]
    _TABLE_CACHE[key] = t
    return t


# ------------------------------------------------------------------------------------------------ voices
def add_tone(buf, start_s, dur_s, midi, timbre="warm", gain=0.2, attack=0.02, decay=0.1, sustain=0.8,
             release=0.2, vib_rate=0.0, vib_depth=0.0, lp=1.0, detune_cents=0.0, bright=None,
             bend_semis=0.0, bend_s=0.0, wrap=True, phase=None):
    """Adds one wavetable voice into buf (wraps around the end when wrap is True).

    bright: optional (timbre, attack_s) - crossfades from this timbre to `timbre` (brass swell).
    lp: one-pole low-pass coefficient (1 = off, smaller = darker).
    """
    n_buf = len(buf)
    freq = midi_hz(midi) * 2.0 ** (detune_cents / 1200.0)
    tab = wavetable(timbre, freq)
    tab_b = wavetable(bright[0], freq) if bright else None
    bright_n = max(1, int(bright[1] * SR)) if bright else 1
    start = int(round(start_s * SR))
    hold = max(1, int(dur_s * SR))
    a = max(1, int(attack * SR))
    d = max(1, int(decay * SR))
    r = max(1, int(release * SR))
    total = hold + r
    base_inc = freq * TABLE_N / SR
    bend_n = max(1, int(bend_s * SR))
    bend_ratio = 2.0 ** (bend_semis / 12.0) if bend_semis else 1.0
    vib_inc = vib_rate * TABLE_N / SR
    vib_p = 0.0
    p = (random.random() * TABLE_N) if phase is None else phase
    y = 0.0
    rel_level = sustain
    for i in range(total):
        if i < a:
            e = i / a
        elif i < a + d:
            e = 1.0 - (1.0 - sustain) * (i - a) / d
        elif i < hold:
            e = sustain
        else:
            e = rel_level * (1.0 - (i - hold) / r)
        if i == hold - 1:
            rel_level = e if e > 0.0 else sustain
        inc = base_inc
        if vib_depth:
            vib_p += vib_inc
            if vib_p >= TABLE_N:
                vib_p -= TABLE_N
            inc *= 1.0 + vib_depth * _SIN[int(vib_p)] * min(1.0, i / (0.35 * SR))
        if bend_semis and i < bend_n:
            inc *= bend_ratio ** (1.0 - i / bend_n)
        p += inc
        while p >= TABLE_N:
            p -= TABLE_N
        j = int(p)
        f = p - j
        v = tab[j] + (tab[j + 1] - tab[j]) * f
        if tab_b is not None and i < bright_n:
            w = 1.0 - i / bright_n
            vb = tab_b[j] + (tab_b[j + 1] - tab_b[j]) * f
            v = v + (vb - v) * w
        y += lp * (v - y)
        idx = start + i
        if wrap:
            idx %= n_buf
        elif idx >= n_buf:
            break
        buf[idx] += y * e * gain


def add_ep(buf, start_s, dur_s, midi, gain=0.15, wrap=True):
    """Electric piano (two-operator FM, tine-like attack, decaying index)."""
    n_buf = len(buf)
    freq = midi_hz(midi)
    start = int(round(start_s * SR))
    total = int((dur_s + 0.6) * SR)
    inc_c = freq * TABLE_N / SR
    inc_m = freq * TABLE_N / SR
    inc_t = freq * 14.0 * TABLE_N / SR
    pc = pm = pt = 0.0
    hold = int(dur_s * SR)
    decay_k = math.exp(-1.0 / (1.1 * SR))
    index_k = math.exp(-1.0 / (0.25 * SR))
    tine_k = math.exp(-1.0 / (0.03 * SR))
    env = 1.0
    index = 2.2
    tine = 0.35
    rel_k = math.exp(-1.0 / (0.12 * SR))
    for i in range(total):
        pm += inc_m
        if pm >= TABLE_N:
            pm -= TABLE_N
        pt += inc_t
        if pt >= TABLE_N:
            pt -= TABLE_N
        mod = _SIN[int(pm)] * index + _SIN[int(pt)] * tine
        pc += inc_c
        if pc >= TABLE_N:
            pc -= TABLE_N
        q = pc + mod * TABLE_N / TWO_PI
        v = _SIN[int(q) & TABLE_MASK]
        env *= decay_k if i < hold else rel_k
        index *= index_k
        tine *= tine_k
        idx = start + i
        if wrap:
            idx %= n_buf
        elif idx >= n_buf:
            break
        buf[idx] += v * env * gain
        if env < 0.0005:
            break


# ------------------------------------------------------------------------------------------------ noise
def biquad_coeffs(kind, f0, q=0.707):
    w0 = TWO_PI * f0 / SR
    cw = math.cos(w0)
    sw = math.sin(w0)
    alpha = sw / (2.0 * q)
    if kind == "lp":
        b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
    elif kind == "hp":
        b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
    elif kind == "bp":
        b0, b1, b2 = alpha, 0.0, -alpha
    else:
        raise ValueError(kind)
    a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    return b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0


def biquad(x, kind, f0, q=0.707, circular=False):
    b0, b1, b2, a1, a2 = biquad_coeffs(kind, f0, q)
    src = x + x if circular else x
    y = [0.0] * len(src)
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(src):
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y[len(x):] if circular else y


def onepole_lp(x, cutoff, circular=False):
    a = 1.0 - math.exp(-TWO_PI * cutoff / SR)
    src = x + x if circular else x
    y = [0.0] * len(src)
    s = 0.0
    for i, v in enumerate(src):
        s += a * (v - s)
        y[i] = s
    return y[len(x):] if circular else y


def noise(n, rng):
    return [rng.random() * 2.0 - 1.0 for _ in range(n)]


def mix_in(buf, sample, start_s, gain=1.0, wrap=True):
    n_buf = len(buf)
    start = int(round(start_s * SR))
    for i, v in enumerate(sample):
        idx = start + i
        if wrap:
            idx %= n_buf
        elif idx >= n_buf:
            break
        buf[idx] += v * gain


# ------------------------------------------------------------------------------------------------ drums
def make_kick(rng, f_hi=110.0, f_lo=44.0, sweep=0.11, decay=0.32, click=0.6):
    n = int((decay * 4.0) * SR)
    out = [0.0] * n
    p = 0.0
    for i in range(n):
        t = i / SR
        f = f_lo + (f_hi - f_lo) * math.exp(-t / sweep * 3.0)
        p += f / SR
        out[i] = math.sin(TWO_PI * p) * math.exp(-t / decay)
    clk = biquad(noise(int(0.004 * SR), rng), "bp", 3000.0, 0.8)
    for i, v in enumerate(clk):
        out[i] += v * click * (1.0 - i / len(clk))
    return out


def make_snare(rng, tone=190.0, decay=0.16, brush=False):
    n = int(0.45 * SR)
    nz = biquad(noise(n, rng), "bp", 2600.0 if brush else 2000.0, 0.6 if brush else 0.9)
    out = [0.0] * n
    att = int((0.012 if brush else 0.001) * SR) or 1
    for i in range(n):
        t = i / SR
        a = min(1.0, i / att)
        body = 0.0 if brush else math.sin(TWO_PI * tone * t) * math.exp(-t / 0.05) * 0.9
        out[i] = (nz[i] * 1.6 * math.exp(-t / decay) * a) + body
    return out


def make_hat(rng, decay=0.045, cutoff=7000.0):
    n = int((decay * 6.0) * SR)
    nz = biquad(biquad(noise(n, rng), "hp", cutoff, 0.7), "hp", cutoff, 0.7)
    return [v * math.exp(-(i / SR) / decay) for i, v in enumerate(nz)]


def make_shaker(rng):
    n = int(0.12 * SR)
    nz = biquad(noise(n, rng), "bp", 5200.0, 1.2)
    att = int(0.018 * SR)
    return [v * min(1.0, i / att) * math.exp(-(i / SR) / 0.04) * 1.5 for i, v in enumerate(nz)]


def make_tom(rng, f0=150.0):
    n = int(0.6 * SR)
    out = [0.0] * n
    p = 0.0
    for i in range(n):
        t = i / SR
        f = f0 * (0.72 + 0.28 * math.exp(-t / 0.08))
        p += f / SR
        out[i] = math.sin(TWO_PI * p) * math.exp(-t / 0.22)
    thump = biquad(noise(int(0.03 * SR), rng), "lp", 900.0)
    for i, v in enumerate(thump):
        out[i] += v * 0.5 * (1.0 - i / len(thump))
    return out


def make_timpani(rng, midi=38, decay=1.3):
    f = midi_hz(midi)
    n = int(decay * 3.0 * SR)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        bend = 1.0 + 0.04 * math.exp(-t / 0.05)
        out[i] = (math.sin(TWO_PI * f * bend * t) + 0.5 * math.sin(TWO_PI * f * 1.5 * bend * t + 0.3)
                  * math.exp(-t / 0.4) + 0.25 * math.sin(TWO_PI * f * 1.98 * t)) * math.exp(-t / decay)
    thump = biquad(noise(int(0.05 * SR), rng), "lp", 600.0)
    for i, v in enumerate(thump):
        out[i] += v * 0.8 * (1.0 - i / len(thump))
    return out


def make_crash(rng, decay=1.6, swell=False):
    n = int(decay * 3.0 * SR)
    nz = biquad(biquad(noise(n, rng), "hp", 3500.0, 0.6), "bp", 7000.0, 0.5)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        out[i] = nz[i] * 2.0 * (min(1.0, t / decay) ** 2 if swell else math.exp(-t / decay))
    if swell:
        cut = int(decay * SR)
        out = out[:cut]
    return out


class Kit:
    def __init__(self, seed):
        rng = random.Random(seed)
        self.kick = [make_kick(rng) for _ in range(3)]
        self.soft_kick = [make_kick(rng, 90.0, 42.0, 0.13, 0.4, 0.15) for _ in range(2)]
        self.snare = [make_snare(rng) for _ in range(3)]
        self.brush = [make_snare(rng, decay=0.22, brush=True) for _ in range(3)]
        self.hat = [make_hat(rng) for _ in range(4)]
        self.open_hat = [make_hat(rng, 0.22, 6500.0) for _ in range(2)]
        self.shaker = [make_shaker(rng) for _ in range(4)]
        self.tom_hi = make_tom(rng, 190.0)
        self.tom_mid = make_tom(rng, 145.0)
        self.tom_lo = make_tom(rng, 105.0)
        self.crash = make_crash(rng)
        self.swell = make_crash(rng, 1.9, swell=True)
        self.rng = random.Random(seed + 1)

    def pick(self, items):
        return items[self.rng.randrange(len(items))]

    def vel(self, base, spread=0.12):
        return base * (1.0 - spread + 2.0 * spread * self.rng.random())


# ------------------------------------------------------------------------------------------------ fx
def reverb(x, wet=0.25, room=0.82, damp=0.3, circular=True):
    """Small mono Freeverb (4 combs + 2 all-pass). circular: steady state over one loop."""
    combs = [558, 594, 638, 678]
    aps = [278, 220]
    src = x + x if circular else x + [0.0] * int(2.0 * SR)
    out = [0.0] * len(src)
    for d in combs:
        line = [0.0] * d
        pos = 0
        store = 0.0
        for i, v in enumerate(src):
            o = line[pos]
            store = o * (1.0 - damp) + store * damp
            line[pos] = v * 0.015 + store * room
            pos += 1
            if pos == d:
                pos = 0
            out[i] += o
    for d in aps:
        line = [0.0] * d
        pos = 0
        for i, v in enumerate(out):
            b = line[pos]
            y = -v + b
            line[pos] = v + b * 0.5
            pos += 1
            if pos == d:
                pos = 0
            out[i] = y
    res = out[len(x):] if circular else out
    if circular:
        return [x[i] + res[i] * wet * 4.0 for i in range(len(x))]
    tail = [0.0] * len(res)
    for i in range(len(res)):
        tail[i] = (x[i] if i < len(x) else 0.0) + res[i] * wet * 4.0
    return tail


def soft_limit(x, drive=1.2):
    k = math.tanh(drive)
    return [math.tanh(v * drive) / k for v in x]


def normalize(x, peak):
    m = max(abs(v) for v in x) or 1.0
    g = peak / m
    return [v * g for v in x]


def level(x, rms_db, peak_max=0.8):
    """Scales x to an RMS of rms_db dBFS (so every piece sits at the same loudness); peaks above peak_max
    are rounded off with a soft limiter."""
    rms = math.sqrt(sum(v * v for v in x) / max(len(x), 1)) or 1.0
    g = (10.0 ** (rms_db / 20.0)) / rms
    y = [v * g for v in x]
    m = max(abs(v) for v in y)
    if m > peak_max:
        y = [peak_max * math.tanh(v / peak_max) for v in y]
    return y


def fade_edges(x, fade_in=0.0, fade_out=0.0):
    n = len(x)
    fi = int(fade_in * SR)
    fo = int(fade_out * SR)
    for i in range(fi):
        x[i] *= i / fi
    for i in range(fo):
        x[n - 1 - i] *= i / fo
    return x


def add_parts(length, parts):
    out = [0.0] * length
    for part, gain in parts:
        for i in range(length):
            out[i] += part[i] * gain
    return out


def write_wav(path, x, loop=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = array.array("h", (int(round(max(-1.0, min(1.0, v)) * 32767.0)) for v in x))
    if sys.byteorder != "little":
        data.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    if loop:
        n = len(x)
        body = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        body += struct.pack("<6I", 0, 0, 0, n, 0, 0)
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(body)) + body)
            size = f.tell()
            f.seek(4)
            f.write(struct.pack("<I", size - 8))
    return "  %-40s %6.2f s %s" % (path, len(x) / SR, "loop" if loop else "")


# ------------------------------------------------------------------------------------------------ harmony
# Patrol family: 120 BPM, D minor, 16 bars of 2 s = 32 s. Every patrol layer uses this progression, so the
# layers can be mixed in any proportion.
PATROL_BPM = 120.0
PATROL_BARS = 16
PATROL_CHORDS = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A"] * 2
VOICING = {
    "Dm": [50, 57, 62, 65], "Bb": [46, 53, 62, 65], "F": [53, 57, 60, 65], "C": [48, 55, 60, 64],
    "Gm": [43, 50, 58, 62], "A": [45, 52, 61, 64], "Am": [45, 52, 60, 64], "D": [50, 57, 62, 66],
}
ROOT = {"Dm": 38, "Bb": 34, "F": 41, "C": 36, "Gm": 43, "A": 33, "Am": 33, "D": 38}
TONES = {  # chord tones for melodies / arpeggios (pitch classes as midi in octave 4-5)
    "Dm": [62, 65, 69, 74], "Bb": [62, 65, 70, 74], "F": [60, 65, 69, 72], "C": [60, 64, 67, 72],
    "Gm": [62, 67, 70, 74], "A": [61, 64, 69, 73], "Am": [60, 64, 69, 72], "D": [62, 66, 69, 74],
}


def beat_s(bpm):
    return 60.0 / bpm


def strings_chord(buf, t, dur, chord, gain, octave=0, attack=0.6, release=1.2, timbre="warm", lp=0.35,
                  voices=2):
    for m in VOICING[chord]:
        for v in range(voices):
            det = (-7.0 if v == 0 else 6.0) if voices > 1 else 0.0
            add_tone(buf, t, dur, m + 12 * octave, timbre, gain, attack, 0.3, 0.85, release,
                     vib_rate=4.6 + v * 0.7, vib_depth=0.0025, lp=lp, detune_cents=det)


# ------------------------------------------------------------------------------------------------ tracks
def track_patrol_day():
    random.seed(101)
    b = beat_s(PATROL_BPM)
    bar = 4 * b
    n = int(PATROL_BARS * bar * SR)
    pads = [0.0] * n
    keys = [0.0] * n
    bass = [0.0] * n
    perc = [0.0] * n
    kit = Kit(11)
    for i, ch in enumerate(PATROL_CHORDS):
        t = i * bar
        strings_chord(pads, t, bar * 0.98, ch, 0.05, attack=0.8, release=1.4, lp=0.3)
        tones = TONES[ch]
        pattern = [0, 2, 1, 3] if i % 2 == 0 else [1, 3, 2, 0]
        for k, idx in enumerate(pattern):
            if (i % 4 == 3) and k == 3:
                continue
            add_ep(keys, t + k * b + (0.0 if k % 2 == 0 else 0.02), b * 0.9, tones[idx] + 12, kit.vel(0.07))
        add_tone(bass, t, bar * 0.55, ROOT[ch], "soft", 0.32, 0.01, 0.3, 0.6, 0.25, lp=0.25)
        add_tone(bass, t + 3.5 * b, b * 0.4, ROOT[ch] + 7, "soft", 0.22, 0.01, 0.1, 0.6, 0.15, lp=0.25)
        mix_in(perc, kit.pick(kit.soft_kick), t, kit.vel(0.45))
        for e in range(8):
            g = 0.12 if e % 2 == 1 else 0.07
            mix_in(perc, kit.pick(kit.shaker), t + e * b / 2.0 + 0.01 * (e % 2), kit.vel(g))
        if i % 2 == 1:
            mix_in(perc, kit.pick(kit.brush), t + 2 * b, kit.vel(0.18))
    mix = add_parts(n, [(pads, 1.0), (keys, 1.0), (bass, 1.0), (perc, 0.9)])
    mix = reverb(mix, 0.22, 0.8)
    return level(soft_limit(mix, 1.1), -18.0)


def track_patrol_night():
    random.seed(202)
    b = beat_s(PATROL_BPM)
    bar = 4 * b
    n = int(PATROL_BARS * bar * SR)
    pads = [0.0] * n
    lead = [0.0] * n
    bass = [0.0] * n
    perc = [0.0] * n
    kit = Kit(22)
    for i, ch in enumerate(PATROL_CHORDS):
        t = i * bar
        strings_chord(pads, t, bar * 0.99, ch, 0.05, octave=-1, attack=1.2, release=1.8, timbre="warm",
                      lp=0.16)
        add_tone(bass, t, bar * 0.95, ROOT[ch] if ROOT[ch] >= 36 else ROOT[ch] + 12, "sine", 0.22, 0.3,
                 0.5, 0.8, 0.8)
        if i % 2 == 1:
            mix_in(perc, kit.pick(kit.hat), t + 1 * b, kit.vel(0.08))
            mix_in(perc, kit.pick(kit.hat), t + 3 * b, kit.vel(0.1))
        mix_in(perc, kit.pick(kit.brush), t + 2 * b + 0.25 * b, kit.vel(0.06))
    # The police motif on a muted trumpet, slow and far away (bars 1-2, 5-6, 9-10, 13-14).
    motif = [(0.0, 1.5, 69), (1.5, 0.5, 74), (2.0, 1.0, 72), (3.0, 1.0, 69), (4.0, 1.0, 65), (5.0, 1.0, 67),
             (6.0, 2.0, 69)]
    answer = [(0.0, 1.0, 74), (1.0, 1.0, 72), (2.0, 1.5, 70), (3.5, 0.5, 69), (4.0, 2.0, 67), (6.0, 1.0, 64),
              (7.0, 1.0, 69)]
    for start_bar, phrase in ((0, motif), (4, answer), (8, motif), (12, answer)):
        for (bt, dur, m) in phrase:
            add_tone(lead, start_bar * bar + bt * b, dur * b * 0.95, m, "muted", 0.11, 0.06, 0.2, 0.75, 0.35,
                     vib_rate=5.2, vib_depth=0.004, lp=0.5)
    mix = add_parts(n, [(pads, 1.0), (lead, 1.0), (bass, 1.0), (perc, 0.8)])
    mix = reverb(mix, 0.36, 0.86, 0.35)
    return level(soft_limit(mix, 1.1), -18.0)


def track_patrol_tension():
    random.seed(303)
    b = beat_s(PATROL_BPM)
    bar = 4 * b
    n = int(PATROL_BARS * bar * SR)
    pulse = [0.0] * n
    ost = [0.0] * n
    perc = [0.0] * n
    low = [0.0] * n
    kit = Kit(33)
    for i, ch in enumerate(PATROL_CHORDS):
        t = i * bar
        root = ROOT[ch] + (12 if ROOT[ch] < 36 else 0)
        for e in range(8):
            acc = 1.0 if e % 4 == 0 else 0.7
            add_tone(pulse, t + e * b / 2.0, b * 0.32, root, "saw", 0.12 * acc, 0.005, 0.08, 0.5, 0.06,
                     lp=0.12)
        tones = TONES[ch]
        figure = [tones[3], tones[0], tones[2], tones[0], tones[3], tones[1], tones[2], tones[0]]
        for e, m in enumerate(figure):
            add_tone(ost, t + e * b / 2.0, b * 0.22, m, "hollow", 0.05, 0.004, 0.1, 0.3, 0.12, lp=0.45)
        mix_in(perc, kit.pick(kit.soft_kick), t, kit.vel(0.55))
        mix_in(perc, kit.pick(kit.soft_kick), t + 0.3 * b, kit.vel(0.35))
        if i % 4 == 0:
            add_tone(low, t, bar * 3.6, root - 12, "warm", 0.07, 2.5, 0.5, 0.9, 1.0, lp=0.08)
        if i % 8 == 7:
            mix_in(perc, kit.swell, t + bar - len(kit.swell) / SR, 0.12)
    mix = add_parts(n, [(pulse, 1.0), (ost, 1.0), (perc, 1.0), (low, 1.0)])
    mix = reverb(mix, 0.18, 0.78)
    return level(soft_limit(mix, 1.2), -18.5)


def track_patrol_chase():
    random.seed(404)
    b = beat_s(PATROL_BPM)
    bar = 4 * b
    n = int(PATROL_BARS * bar * SR)
    drums = [0.0] * n
    strings = [0.0] * n
    brass = [0.0] * n
    bass = [0.0] * n
    kit = Kit(44)
    for i, ch in enumerate(PATROL_CHORDS):
        t = i * bar
        for kb in (0.0, 1.5, 2.0, 3.5 if i % 2 else 2.75):
            mix_in(drums, kit.pick(kit.kick), t + kb * b, kit.vel(0.8))
        for sb in (1.0, 3.0):
            mix_in(drums, kit.pick(kit.snare), t + sb * b, kit.vel(0.55))
        for e in range(8):
            mix_in(drums, kit.pick(kit.hat if e % 2 == 0 else kit.open_hat if e == 7 else kit.hat),
                   t + e * b / 2.0, kit.vel(0.22 if e % 2 == 0 else 0.15))
        if i % 8 == 0:
            mix_in(drums, kit.crash, t, 0.28)
        if i % 8 == 7:
            for k, tom in enumerate([kit.tom_hi, kit.tom_hi, kit.tom_mid, kit.tom_mid, kit.tom_lo, kit.tom_lo]):
                mix_in(drums, tom, t + 2.5 * b + k * b / 4.0, kit.vel(0.45))
        tones = TONES[ch]
        figure = [tones[0], tones[2], tones[3], tones[2]] * 4
        for e, m in enumerate(figure):
            add_tone(strings, t + e * b / 4.0, b * 0.2, m, "saw", 0.04 * (1.15 if e % 4 == 0 else 1.0), 0.004,
                     0.05, 0.6, 0.05, lp=0.4, detune_cents=(-5 if e % 2 else 5))
        for m in VOICING[ch][1:]:
            add_tone(brass, t, b * 0.45, m + 12, "brass_dull", 0.06, 0.02, 0.12, 0.6, 0.12, lp=0.6,
                     bright=("brass_bright", 0.12))
        if i % 2 == 1:
            nxt = PATROL_CHORDS[(i + 1) % len(PATROL_CHORDS)]
            for m in VOICING[nxt][1:]:
                add_tone(brass, t + 3.5 * b, b * 0.35, m + 12, "brass_dull", 0.045, 0.02, 0.1, 0.6, 0.1,
                         lp=0.6, bright=("brass_bright", 0.1))
        root = ROOT[ch] + (12 if ROOT[ch] < 36 else 0)
        for e in range(8):
            add_tone(bass, t + e * b / 2.0, b * 0.4, root + (12 if e % 2 else 0), "saw", 0.13, 0.004, 0.08,
                     0.6, 0.05, lp=0.1)
    mix = add_parts(n, [(drums, 1.0), (strings, 1.0), (brass, 1.0), (bass, 1.0)])
    mix = reverb(mix, 0.14, 0.75)
    return level(soft_limit(mix, 1.4), -17.5)


STATION_BPM = 90.0
STATION_CHORDS = ["F", "Dm", "Bb", "C", "F", "Am", "Bb", "C", "Dm", "Bb", "C", "F"]


def track_station():
    random.seed(505)
    b = beat_s(STATION_BPM)
    bar = 4 * b
    n = int(len(STATION_CHORDS) * bar * SR)
    keys = [0.0] * n
    bass = [0.0] * n
    drums = [0.0] * n
    lead = [0.0] * n
    pads = [0.0] * n
    kit = Kit(55)
    swing = 0.06 * b
    for i, ch in enumerate(STATION_CHORDS):
        t = i * bar
        for hit, dur in ((0.0, 1.2), (1.5 + 0.06, 0.8), (3.0, 0.6)):
            for m in VOICING[ch][1:]:
                add_ep(keys, t + hit * b, dur * b, m + 12, kit.vel(0.045))
        r = ROOT[ch] + (12 if ROOT[ch] < 36 else 0)
        for (bt, dur, off) in ((0.0, 0.6, 0), (0.75, 0.2, 0), (1.5, 0.4, 7), (2.5, 0.3, 12), (3.0, 0.5, 7),
                               (3.75, 0.2, 10 if ch in ("Dm", "Am") else 9)):
            add_tone(bass, t + bt * b, dur * b, r + off, "warm", 0.16, 0.006, 0.12, 0.55, 0.08, lp=0.18)
        for kb in (0.0, 2.5):
            mix_in(drums, kit.pick(kit.soft_kick), t + kb * b, kit.vel(0.5))
        for sb in (1.0, 3.0):
            mix_in(drums, kit.pick(kit.brush), t + sb * b, kit.vel(0.3))
        for e in range(8):
            mix_in(drums, kit.pick(kit.hat), t + e * b / 2.0 + (swing if e % 2 else 0.0), kit.vel(0.1 if e % 2 else 0.14))
        strings_chord(pads, t, bar * 0.98, ch, 0.022, attack=1.0, release=1.5, lp=0.25)
    melody = [  # (bar, beat, dur beats, midi) - laid back, F major pentatonic, muted trumpet
        (4, 0.0, 1.0, 72), (4, 1.0, 0.5, 69), (4, 1.5, 1.5, 67), (4, 3.0, 1.0, 65),
        (5, 0.5, 1.0, 69), (5, 1.5, 1.0, 72), (5, 2.5, 1.5, 76),
        (6, 0.0, 2.0, 74), (6, 2.0, 1.0, 72), (6, 3.0, 1.0, 70),
        (7, 0.0, 3.0, 72),
        (8, 0.0, 1.0, 69), (8, 1.0, 1.0, 72), (8, 2.0, 2.0, 74),
        (9, 0.0, 1.5, 77), (9, 1.5, 0.5, 74), (9, 2.0, 2.0, 70),
        (10, 0.0, 1.0, 72), (10, 1.0, 1.0, 76), (10, 2.0, 2.0, 79),
        (11, 0.0, 3.5, 77),
    ]
    for (br, bt, dur, m) in melody:
        add_tone(lead, br * bar + bt * b, dur * b * 0.92, m, "muted", 0.1, 0.05, 0.2, 0.75, 0.3,
                 vib_rate=5.4, vib_depth=0.004, lp=0.55, bend_semis=-0.6, bend_s=0.06)
    mix = add_parts(n, [(keys, 1.0), (bass, 1.0), (drums, 0.85), (lead, 1.0), (pads, 1.0)])
    mix = reverb(mix, 0.2, 0.78)
    return level(soft_limit(mix, 1.15), -19.0)


MENU_BPM = 100.0
MENU_CHORDS = ["Dm", "Bb", "C", "Dm", "Dm", "Bb", "C", "A", "F", "C", "Dm", "Bb", "Gm", "C", "A", "A"]


def track_menu():
    random.seed(606)
    b = beat_s(MENU_BPM)
    bar = 4 * b
    n = int(len(MENU_CHORDS) * bar * SR)
    strings = [0.0] * n
    brass = [0.0] * n
    horns = [0.0] * n
    drums = [0.0] * n
    bass = [0.0] * n
    kit = Kit(66)
    timp = {m: make_timpani(random.Random(m), m) for m in (38, 33, 41, 36, 43, 34)}
    for i, ch in enumerate(MENU_CHORDS):
        t = i * bar
        strings_chord(strings, t, bar * 0.98, ch, 0.04, attack=0.4, release=1.0, lp=0.4)
        r = ROOT[ch] + (12 if ROOT[ch] < 36 else 0)
        add_tone(bass, t, bar * 0.48, r - 12 if r >= 41 else r, "warm", 0.2, 0.01, 0.2, 0.7, 0.2, lp=0.2)
        add_tone(bass, t + 2 * b, bar * 0.45, r - 12 if r >= 41 else r, "warm", 0.17, 0.01, 0.2, 0.7, 0.2, lp=0.2)
        tm = ROOT[ch]
        mix_in(drums, timp[tm], t, kit.vel(0.32))
        for sb, g in ((0.0, 0.18), (1.0, 0.3), (2.0, 0.18), (2.75, 0.16), (3.0, 0.32), (3.5, 0.22)):
            mix_in(drums, kit.pick(kit.snare), t + sb * b, kit.vel(g))
        if i in (7, 15):
            for k in range(8):
                mix_in(drums, timp[tm], t + 2.0 * b + k * b / 4.0, 0.12 + 0.03 * k)
        if i == 8:
            mix_in(drums, kit.crash, t, 0.3)
        if i == 7:
            mix_in(drums, kit.swell, t + bar - len(kit.swell) / SR, 0.2)
        if i >= 8:
            for m in VOICING[ch][1:]:
                add_tone(horns, t, bar * 0.95, m, "brass_dull", 0.028, 0.25, 0.3, 0.8, 0.5, lp=0.35,
                         vib_rate=4.8, vib_depth=0.002)
    melody = [
        [(0, 1, 69), (1, 1.5, 74), (2.5, 0.5, 76), (3, 1, 77)],
        [(0, 2, 74), (2, 1, 77), (3, 1, 74)],
        [(0, 1.5, 76), (1.5, 0.5, 72), (2, 1, 67), (3, 1, 72)],
        [(0, 3, 74), (3, 1, 69)],
        [(0, 1, 69), (1, 1.5, 74), (2.5, 0.5, 76), (3, 1, 77)],
        [(0, 1.5, 79), (1.5, 0.5, 77), (2, 2, 74)],
        [(0, 1, 76), (1, 1, 79), (2, 1, 77), (3, 1, 76)],
        [(0, 2, 76), (2, 1, 73), (3, 1, 69)],
        [(0, 2, 77), (2, 1, 81), (3, 1, 79)],
        [(0, 2, 76), (2, 1, 79), (3, 1, 72)],
        [(0, 1.5, 74), (1.5, 0.5, 76), (2, 1, 77), (3, 1, 81)],
        [(0, 3, 77), (3, 1, 74)],
        [(0, 2, 79), (2, 1, 74), (3, 1, 79)],
        [(0, 1.5, 76), (1.5, 0.5, 77), (2, 2, 79)],
        [(0, 3, 81), (3, 0.5, 79), (3.5, 0.5, 77)],
        [(0, 2, 76), (2, 2, 73)],
    ]
    for i, phrase in enumerate(melody):
        for (bt, dur, m) in phrase:
            add_tone(brass, i * bar + bt * b, dur * b * 0.93, m - 12, "brass_dull", 0.085, 0.03, 0.2, 0.8, 0.25,
                     vib_rate=5.0, vib_depth=0.003, lp=0.55, bright=("brass_bright", 0.18))
            add_tone(brass, i * bar + bt * b, dur * b * 0.93, m - 24, "brass_dull", 0.04, 0.04, 0.2, 0.8, 0.25,
                     lp=0.4)
    mix = add_parts(n, [(strings, 1.0), (brass, 1.0), (horns, 1.0), (drums, 0.9), (bass, 1.0)])
    mix = reverb(mix, 0.24, 0.82)
    return level(soft_limit(mix, 1.2), -17.0)


def track_success():
    random.seed(707)
    n = int(6.5 * SR)
    brass = [0.0] * n
    strings = [0.0] * n
    drums = [0.0] * n
    kit = Kit(77)
    rng = random.Random(7)
    timp_d = make_timpani(rng, 38, 1.6)
    for k in range(10):
        mix_in(drums, timp_d, k * 0.1, 0.05 + 0.025 * k, wrap=False)
    for (t, chord) in ((0.0, [58, 62, 65, 70]), (0.5, [60, 64, 67, 72])):
        for m in chord:
            add_tone(brass, t, 0.3, m, "brass_dull", 0.06, 0.02, 0.1, 0.7, 0.1, lp=0.6,
                     bright=("brass_bright", 0.1), wrap=False)
    for m in [62, 66, 69, 74]:
        add_tone(brass, 1.0, 3.6, m, "brass_dull", 0.055, 0.05, 0.4, 0.8, 1.4, vib_rate=5.0, vib_depth=0.003,
                 lp=0.55, bright=("brass_bright", 0.25), wrap=False)
    for (t, dur, m) in ((1.0, 0.45, 74), (1.5, 0.45, 78), (2.0, 2.6, 81)):
        add_tone(brass, t, dur, m, "brass_dull", 0.07, 0.03, 0.2, 0.85, 1.2, vib_rate=5.2, vib_depth=0.004,
                 lp=0.6, bright=("brass_bright", 0.15), wrap=False)
    for m in [50, 57, 62, 66, 69]:
        for e in range(int(3.8 / 0.0625)):
            add_tone(strings, 1.0 + e * 0.0625, 0.05, m + 12, "saw", 0.012 * (1.0 - e / 70.0), 0.004, 0.02, 0.7,
                     0.03, lp=0.35, wrap=False)
    mix_in(drums, timp_d, 1.0, 0.35, wrap=False)
    mix_in(drums, kit.crash, 1.0, 0.1, wrap=False)
    mix = add_parts(n, [(brass, 1.0), (strings, 1.0), (drums, 1.0)])
    mix = reverb(mix, 0.25, 0.8, circular=False)[:n]
    mix = fade_edges(mix, 0.0, 1.2)
    return normalize(soft_limit(mix, 1.2), 0.7)


# ------------------------------------------------------------------------------------------------ radio
def sound_radio_open():
    rng = random.Random(81)
    n = int(0.16 * SR)
    out = [0.0] * n
    clk = biquad(noise(int(0.003 * SR), rng), "hp", 1500.0)
    for i, v in enumerate(clk):
        out[i] += v * 0.9 * (1.0 - i / len(clk))
    out[1] += 0.8
    out[2] -= 0.6
    burst = biquad(biquad(noise(n, rng), "bp", 1800.0, 0.7), "lp", 3200.0)
    s0 = int(0.012 * SR)
    for i in range(s0, n):
        t = (i - s0) / SR
        out[i] += burst[i] * 0.35 * math.exp(-t / 0.05) * min(1.0, t / 0.004)
    return normalize(fade_edges(out, 0.0, 0.01), 0.7)


def sound_radio_close():
    rng = random.Random(82)
    n = int(0.58 * SR)
    nz = biquad(biquad(noise(n, rng), "bp", 2200.0, 0.5), "lp", 4200.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        crackle = 1.0 + (1.6 if rng.random() < 0.004 else 0.0)
        out[i] = nz[i] * min(1.0, t / 0.008) * math.exp(-t / 0.22) * crackle
    end = int(0.5 * SR)
    clk = biquad(noise(int(0.003 * SR), rng), "hp", 1500.0)
    for i, v in enumerate(clk):
        out[end + i] += v * 0.5 * (1.0 - i / len(clk))
    return normalize(fade_edges(out, 0.0, 0.03), 0.62)


def sound_radio_beep():
    """Wordless roger beep (spies without an approved voice, CLAUDE.md §7.10): two short tones."""
    n = int(0.34 * SR)
    out = [0.0] * n
    for (t0, dur, f) in ((0.02, 0.07, 1400.0), (0.13, 0.09, 1800.0)):
        s = int(t0 * SR)
        m = int(dur * SR)
        for i in range(m):
            e = min(1.0, i / (0.004 * SR)) * min(1.0, (m - i) / (0.006 * SR))
            out[s + i] += math.sin(TWO_PI * f * i / SR) * e * 0.5
    return normalize(out, 0.5)


# ------------------------------------------------------------------------------------------------ ambience
def _rumble(n, rng, cutoff, circular=True):
    brown = [0.0] * n
    s = 0.0
    for i in range(n):
        s = s * 0.995 + (rng.random() * 2.0 - 1.0) * 0.06
        brown[i] = s
    return onepole_lp(biquad(brown, "hp", 25.0, 0.7, circular=circular), cutoff, circular=circular)


def _swells(n, rng, count, length_s, depth):
    env = [1.0 - depth] * n
    for _ in range(count):
        c = rng.randrange(n)
        half = int(length_s * SR / 2)
        for k in range(-half, half):
            w = 0.5 + 0.5 * math.cos(math.pi * k / half)
            idx = (c + k) % n
            env[idx] += depth * w
    m = max(env)
    return [v / m for v in env]


def _car_pass(buf, rng, center, length_s, gain, cutoff_lo=300.0, cutoff_hi=1400.0):
    n_buf = len(buf)
    m = int(length_s * SR)
    nz = noise(m, rng)
    y = 0.0
    start = center - m // 2
    for i in range(m):
        u = i / m
        w = math.sin(math.pi * u) ** 2
        cutoff = cutoff_lo + (cutoff_hi - cutoff_lo) * w
        a = 1.0 - math.exp(-TWO_PI * cutoff / SR)
        y += a * (nz[i] - y)
        buf[(start + i) % n_buf] += y * w * gain


def amb_city_day():
    rng = random.Random(91)
    n = int(12.0 * SR)
    base = _rumble(n, rng, 260.0)
    env = _swells(n, rng, 5, 3.0, 0.4)
    out = [base[i] * env[i] * 1.6 for i in range(n)]
    for k in range(5):
        _car_pass(out, rng, int((k + 0.3 + rng.random() * 0.4) * n / 5), 3.0 + rng.random() * 2.0, 0.05)
    for k in range(7):  # far birds: short chirps (no voices)
        c = rng.randrange(n)
        f0 = 2600.0 + rng.random() * 1400.0
        for rep in range(2 + rng.randrange(3)):
            s = c + int(rep * 0.11 * SR)
            m = int(0.06 * SR)
            for i in range(m):
                f = f0 * (1.0 + 0.25 * i / m)
                e = math.sin(math.pi * i / m) ** 2
                out[(s + i) % n] += math.sin(TWO_PI * f * i / SR) * e * 0.018
    hiss = biquad(noise(n, rng), "bp", 1200.0, 0.5, circular=True)
    out = [out[i] + hiss[i] * 0.012 for i in range(n)]
    return normalize(out, 0.42)


def amb_traffic():
    rng = random.Random(92)
    n = int(12.0 * SR)
    base = _rumble(n, rng, 180.0)
    env = _swells(n, rng, 6, 2.5, 0.5)
    out = [base[i] * env[i] * 1.8 for i in range(n)]
    for k in range(7):
        _car_pass(out, rng, int((k + rng.random()) * n / 7), 2.5 + rng.random() * 2.5, 0.07, 200.0, 1100.0)
    return normalize(out, 0.45)


def amb_wind():
    rng = random.Random(93)
    n = int(12.0 * SR)
    nz = noise(n, rng)
    env = _swells(n, rng, 4, 4.0, 0.6)
    out = [0.0] * n
    y1 = y2 = 0.0
    for rep in range(2):  # two passes = circular steady state for the swept filter
        for i in range(n):
            u = i / n
            fc = max(90.0, 480.0 + 260.0 * math.sin(TWO_PI * u * 2.0) + 140.0 * math.sin(TWO_PI * u * 3.0 + 1.0))
            a = 1.0 - math.exp(-TWO_PI * fc / SR)
            y1 += a * (nz[i] - y1)
            y2 += a * (y1 - y2)
            if rep == 1:
                out[i] = (y1 - y2 * 0.6) * env[i]
    return normalize(out, 0.4)


def amb_station():
    rng = random.Random(94)
    n = int(10.0 * SR)
    room = onepole_lp(noise(n, rng), 500.0, circular=True)
    hvac = biquad(noise(n, rng), "bp", 180.0, 1.2, circular=True)
    out = [room[i] * 0.25 + hvac[i] * 0.5 for i in range(n)]
    for (f, a) in ((120.0, 0.012), (240.0, 0.006), (360.0, 0.004), (480.0, 0.002)):  # fluorescent hum
        for i in range(n):
            out[i] += math.sin(TWO_PI * f * i / SR) * a
    for k in range(3):  # far keyboard / desk clicks, no voices
        s = rng.randrange(n)
        for c in range(4 + rng.randrange(6)):
            t = s + int(c * (0.09 + rng.random() * 0.08) * SR)
            clk = biquad(noise(int(0.01 * SR), rng), "bp", 2500.0, 1.5)
            for i, v in enumerate(clk):
                out[(t + i) % n] += v * 0.05 * (1.0 - i / len(clk))
    return normalize(out, 0.3)


# ------------------------------------------------------------------------------------------------ targets
TARGETS = {
    # name: (relative path, function, loop)
    "music_patrol_day": ("audio/music/patrol_day.wav", track_patrol_day, True),
    "music_patrol_night": ("audio/music/patrol_night.wav", track_patrol_night, True),
    "music_patrol_tension": ("audio/music/patrol_tension.wav", track_patrol_tension, True),
    "music_patrol_chase": ("audio/music/patrol_chase.wav", track_patrol_chase, True),
    "music_station": ("audio/music/station.wav", track_station, True),
    "music_menu": ("audio/music/menu_theme.wav", track_menu, True),
    "music_success": ("audio/music/success_sting.wav", track_success, False),
    "radio_open": ("audio/radio/radio_open.wav", sound_radio_open, False),
    "radio_close": ("audio/radio/radio_close.wav", sound_radio_close, False),
    "radio_beep": ("audio/radio/radio_beep.wav", sound_radio_beep, False),
    "amb_city_day": ("audio/ambience/city_day_loop.wav", amb_city_day, True),
    "amb_traffic": ("audio/ambience/traffic_far_loop.wav", amb_traffic, True),
    "amb_wind": ("audio/ambience/wind_loop.wav", amb_wind, True),
    "amb_station": ("audio/ambience/station_room_loop.wav", amb_station, True),
}


def _render(args):
    name, root = args
    rel, fn, loop = TARGETS[name]
    random.seed(sum(ord(c) for c in name))
    x = fn()
    return write_wav(os.path.join(root, rel), x, loop)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--root", default=os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")))
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=max(1, min(4, os.cpu_count() or 1)))
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    names = list(TARGETS.keys())
    if args.list:
        for name in names:
            print(name, TARGETS[name][0])
        return 0
    if args.only:
        wanted = [s.strip() for s in args.only.split(",") if s.strip()]
        unknown = [w for w in wanted if w not in TARGETS]
        if unknown:
            print("unknown target(s): %s" % ", ".join(unknown))
            return 2
        names = wanted
    names.sort(key=lambda k: 0 if k.startswith("music_patrol") or k == "music_menu" else 1)
    with Pool(args.jobs) as pool:
        for line in pool.imap_unordered(_render, [(n, args.root) for n in names]):
            print(line, flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
