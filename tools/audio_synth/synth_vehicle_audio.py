#!/usr/bin/env python3
"""Synthesizes the vehicle and ambience sounds of "Trumdor Police" (all original, Python stdlib only).

Usage (from the repo root):
    python3 tools/audio_synth/synth_vehicle_audio.py [--root PATH] [--only name1,name2]

Writes 16-bit mono WAV files at 22050 Hz into audio/sfx/ and audio/ambience/.
Every loop is built to be seamless (whole numbers of modulation cycles, phase-aligned carriers, circular
filters and circular event placement) and carries a RIFF 'smpl' chunk with its loop points, so Godot's
WAV importer ("Detect From WAV", the default) imports it as a forward loop.
Deterministic: fixed random seeds, so re-running gives byte-identical files.
"""
import argparse
import array
import math
import os
import random
import struct
import sys
import wave

SR = 22050
TWO_PI = 2.0 * math.pi


# ----------------------------------------------------------------------------------------------- helpers
def biquad_coeffs(kind, f0, q=0.707, gain_db=0.0):
    w0 = TWO_PI * f0 / SR
    cw = math.cos(w0)
    sw = math.sin(w0)
    alpha = sw / (2.0 * q)
    a_gain = 10.0 ** (gain_db / 40.0)
    if kind == "lp":
        b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
        a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    elif kind == "hp":
        b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
        a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    elif kind == "bp":
        b0, b1, b2 = alpha, 0.0, -alpha
        a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    elif kind == "peak":
        b0, b1, b2 = 1 + alpha * a_gain, -2 * cw, 1 - alpha * a_gain
        a0, a1, a2 = 1 + alpha / a_gain, -2 * cw, 1 - alpha / a_gain
    else:
        raise ValueError(kind)
    return b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0


def biquad(x, kind, f0, q=0.707, gain_db=0.0, circular=False):
    """RBJ biquad. circular=True treats x as one period of a loop (steady state, seamless)."""
    b0, b1, b2, a1, a2 = biquad_coeffs(kind, f0, q, gain_db)
    src = x + x if circular else x
    y = [0.0] * len(src)
    x1 = x2 = y1 = y2 = 0.0
    for i, xi in enumerate(src):
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, xi, y1, yi
        y[i] = yi
    return y[len(x):] if circular else y


def one_pole_lp(x, fc, circular=False):
    a = 1.0 - math.exp(-TWO_PI * fc / SR)
    src = x + x if circular else x
    y = [0.0] * len(src)
    s = 0.0
    for i, xi in enumerate(src):
        s += a * (xi - s)
        y[i] = s
    return y[len(x):] if circular else y


def phase_aligned_tone(freqs, harmonics):
    """Sum of harmonics following the frequency track; the track is scaled (by well under 1%) so the
    loop holds a whole number of cycles and the waveform joins without a click."""
    n = len(freqs)
    total = sum(freqs) / SR
    k = max(1, round(total)) / total
    out = [0.0] * n
    ph = 0.0
    for i in range(n):
        ph += freqs[i] * k / SR
        p = TWO_PI * ph
        s = 0.0
        for h, a in harmonics:
            s += a * math.sin(h * p)
        out[i] = s
    return out


def echo_circular(x, taps):
    n = len(x)
    y = list(x)
    for delay_s, gain in taps:
        d = int(delay_s * SR)
        for i in range(n):
            y[i] += gain * x[(i - d) % n]
    return y


def white(n, rnd):
    return [rnd.uniform(-1.0, 1.0) for _ in range(n)]


def brown(n, rnd, circular_fc=40.0):
    return one_pole_lp(white(n, rnd), circular_fc, circular=True)


def scale(x, g):
    return [v * g for v in x]


def mix(*parts):
    n = len(parts[0][0])
    out = [0.0] * n
    for sig, g in parts:
        for i in range(n):
            out[i] += sig[i] * g
    return out


def norm_peak(x, peak_db=-1.0):
    m = max(abs(v) for v in x) or 1.0
    return scale(x, (10.0 ** (peak_db / 20.0)) / m)


def rms(x):
    return math.sqrt(sum(v * v for v in x) / max(1, len(x)))


def envelope(n, attack_s, release_s, hold_to_end=False):
    a = max(1, int(attack_s * SR))
    r = max(1, int(release_s * SR))
    env = [1.0] * n
    for i in range(min(a, n)):
        env[i] = i / a
    if not hold_to_end:
        for i in range(min(r, n)):
            env[n - 1 - i] = min(env[n - 1 - i], i / r)
    return env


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
        body += struct.pack("<6I", 0, 0, 0, n, 0, 0)  # cue id, forward loop, start, end, fraction, infinite
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(body)) + body)
            size = f.tell()
            f.seek(4)
            f.write(struct.pack("<I", size - 8))
    print("  %-34s %6.2f s %s" % (os.path.relpath(path), len(x) / SR, "loop" if loop else ""))


# ----------------------------------------------------------------------------------------------- sirens
SIREN_HARMONICS = [(1, 1.0), (2, 0.12), (3, 0.42), (4, 0.05), (5, 0.22), (7, 0.12), (9, 0.07), (11, 0.04)]


def sweep_track(cycles, cycle_s, fmin, fmax, rise_frac):
    cs = int(round(cycle_s * SR))
    out = []
    for i in range(cycles * cs):
        t = (i % cs) / cs
        if t < rise_frac:
            s = 0.5 - 0.5 * math.cos(math.pi * t / rise_frac)
        else:
            s = 0.5 + 0.5 * math.cos(math.pi * (t - rise_frac) / (1.0 - rise_frac))
        out.append(fmin + (fmax - fmin) * s)
    return out


def horn_speaker(tone, drive=1.7):
    """Siren driver + horn loudspeaker: soft clip, horn band, short street slap-back (all circular)."""
    y = [math.tanh(drive * v) for v in tone]
    y = biquad(y, "hp", 380.0, 0.75, circular=True)
    y = biquad(y, "peak", 1250.0, 1.1, 4.5, circular=True)
    y = biquad(y, "lp", 5200.0, 0.7, circular=True)
    y = echo_circular(y, [(0.043, 0.20), (0.117, 0.11), (0.231, 0.06)])
    return y


def siren_wail():
    return norm_peak(horn_speaker(phase_aligned_tone(sweep_track(1, 4.0, 620.0, 1380.0, 0.55), SIREN_HARMONICS)))


def siren_yelp():
    return norm_peak(horn_speaker(phase_aligned_tone(sweep_track(5, 0.26, 680.0, 1420.0, 0.62), SIREN_HARMONICS)))


def siren_hilo():
    cs = int(0.55 * SR)
    glide = int(0.012 * SR)
    hi, lo = 965.0, 745.0
    track = []
    for i in range(2 * cs):
        j = i % cs
        first = i < cs
        f_target = hi if first else lo
        f_prev = lo if first else hi
        if j < glide:
            u = j / glide
            track.append(f_prev + (f_target - f_prev) * (0.5 - 0.5 * math.cos(math.pi * u)))
        else:
            track.append(f_target)
    return norm_peak(horn_speaker(phase_aligned_tone(track, SIREN_HARMONICS)))


def siren_rumbler():
    track = sweep_track(4, 0.6, 128.0, 262.0, 0.6)
    tone = phase_aligned_tone(track, [(1, 1.0), (2, 0.35), (3, 0.22), (4, 0.08), (5, 0.05)])
    y = [math.tanh(2.2 * v) for v in tone]
    y = biquad(y, "hp", 70.0, 0.7, circular=True)
    y = biquad(y, "peak", 180.0, 0.9, 5.0, circular=True)
    y = biquad(y, "lp", 1400.0, 0.7, circular=True)
    cs = int(0.6 * SR)
    y = [v * (0.82 + 0.18 * math.sin(TWO_PI * (i % cs) / cs)) for i, v in enumerate(y)]
    y = echo_circular(y, [(0.061, 0.18), (0.173, 0.09)])
    return norm_peak(y)


# ------------------------------------------------------------------------------------------------- horns
def car_horn():
    seconds = 0.5  # 410 Hz and 520 Hz both fit whole cycles into 0.5 s
    n = int(seconds * SR)
    saw = [(h, 1.0 / h) for h in range(1, 13)]
    a = phase_aligned_tone([410.0] * n, saw)
    b = phase_aligned_tone([520.0] * n, saw)
    y = [math.tanh(1.4 * (a[i] + 0.85 * b[i])) for i in range(n)]
    y = biquad(y, "hp", 300.0, 0.7, circular=True)
    y = biquad(y, "peak", 1800.0, 1.4, 6.0, circular=True)
    y = biquad(y, "lp", 4200.0, 0.7, circular=True)
    return norm_peak(y, -1.5)


def air_horn():
    rnd = random.Random(31)
    seconds = 1.35
    n = int(seconds * SR)
    out = [0.0] * n
    for base, gain in ((186.0, 1.0), (234.0, 0.85), (279.0, 0.5)):
        track = []
        for i in range(n):
            t = i / SR
            bend = 0.9 + 0.1 * min(1.0, t / 0.09)
            track.append(base * bend * (1.0 + 0.003 * math.sin(TWO_PI * 5.3 * t)))
        tone = phase_aligned_tone(track, [(h, 1.0 / (h ** 0.8)) for h in range(1, 16)])
        for i in range(n):
            out[i] += gain * tone[i]
    breath = biquad(white(n, rnd), "bp", 1600.0, 0.6)
    y = [math.tanh(0.9 * out[i]) + 0.05 * breath[i] for i in range(n)]
    y = biquad(y, "hp", 120.0, 0.7)
    y = biquad(y, "peak", 900.0, 1.0, 4.0)
    y = biquad(y, "lp", 5000.0, 0.7)
    env = envelope(n, 0.035, 0.22)
    return norm_peak([y[i] * env[i] for i in range(n)], -0.8)


# ------------------------------------------------------------------------------------------------ engine
V8_AMP = [1.0, 0.74, 0.93, 0.68, 1.06, 0.71, 0.9, 0.79]
V8_OFFSET = [0.0, 0.07, -0.05, 0.1, 0.02, -0.08, 0.05, -0.03]
V8_BANK = [0, 1, 0, 1, 1, 0, 1, 0]


def engine_band(rpm_target, seconds, brightness_hz, lope, seed):
    """Crossplane-V8-like exhaust: 8 uneven pulses per 2 revolutions, two banks with their own pipe
    resonance, combustion grit and a muffler; whole engine cycles so it loops seamlessly."""
    rnd = random.Random(seed)
    cycle = int(round(SR * 120.0 / rpm_target))
    rpm = SR * 120.0 / cycle
    cycles = max(2, int(round(seconds * SR / cycle)))
    n = cycles * cycle
    x = [0.0] * n
    interval = cycle / 8.0
    fire_hz = rpm / 60.0 * 4.0
    res = (95.0 + fire_hz * 0.55, 118.0 + fire_hz * 0.62)
    tau = max(0.0035, min(0.014, 1.6 / fire_hz))
    plen = int(tau * 6.0 * SR)
    for c in range(cycles):
        cyc_gain = 1.0 + lope * rnd.uniform(-1.0, 1.0)
        for k in range(8):
            start = c * cycle + (k + V8_OFFSET[k] * 0.6) * interval
            amp = V8_AMP[k] * cyc_gain * (1.0 + 0.06 * rnd.uniform(-1.0, 1.0))
            fr = res[V8_BANK[k]]
            s0 = int(start)
            frac = start - s0
            for j in range(plen):
                t = (j - frac) / SR
                if t < 0.0:
                    continue
                e = math.exp(-t / tau)
                v = amp * e * (math.sin(TWO_PI * fr * t) + 0.55 * math.sin(TWO_PI * fr * 2.03 * t + 0.6))
                v += amp * 0.9 * (t / (tau * 0.35)) * math.exp(1.0 - t / (tau * 0.35))
                v += amp * 0.22 * e * e * rnd.uniform(-1.0, 1.0)
                x[(s0 + j) % n] += v
    y = biquad(x, "hp", 28.0, 0.7, circular=True)
    y = biquad(y, "peak", 85.0 + fire_hz * 0.25, 0.8, 4.0, circular=True)
    y = biquad(y, "lp", brightness_hz, 0.6, circular=True)
    y = one_pole_lp(y, brightness_hz * 1.6, circular=True)
    mech = biquad(white(n, rnd), "bp", 2600.0, 1.2, circular=True)
    y = [math.tanh(1.3 * y[i] / (max(abs(v) for v in y[:cycle]) or 1.0)) + 0.012 * mech[i] for i in range(n)]
    return y, rpm


ENGINE_BANDS = [
    ("engine_idle", 800.0, 1.8, 900.0, 0.16, 11),
    ("engine_low", 1800.0, 1.4, 1500.0, 0.08, 12),
    ("engine_mid", 3200.0, 1.2, 2300.0, 0.05, 13),
    ("engine_high", 5200.0, 1.0, 3200.0, 0.04, 14),
]


def engine_all():
    rendered = []
    for name, rpm, sec, bright, lope, seed in ENGINE_BANDS:
        y, real_rpm = engine_band(rpm, sec, bright, lope, seed)
        rendered.append((name, y, real_rpm))
    target_rms = 0.2
    scaled = []
    worst = 0.0
    for name, y, real_rpm in rendered:
        g = target_rms / (rms(y) or 1.0)
        y = scale(y, g)
        worst = max(worst, max(abs(v) for v in y))
        scaled.append((name, y, real_rpm))
    limit = 10.0 ** (-1.0 / 20.0)
    fix = min(1.0, limit / worst)
    return [(name, scale(y, fix), real_rpm) for name, y, real_rpm in scaled]


# --------------------------------------------------------------------------------------------- tire skid
def tire_skid():
    seconds = 2.0
    n = int(seconds * SR)
    out = [0.0] * n
    for base, amp, m1, m2 in ((1020.0, 0.9, 3, 7), (1490.0, 0.45, 5, 11), (2170.0, 0.25, 4, 9)):
        track = [base * (1.0 + 0.04 * math.sin(TWO_PI * m1 * i / n) + 0.017 * math.sin(TWO_PI * m2 * i / n + 1.3))
                 for i in range(n)]
        tone = phase_aligned_tone(track, [(1, 1.0), (2, 0.18), (3, 0.06)])
        for i in range(n):
            out[i] += amp * tone[i]
    rnd = random.Random(5)
    noise = biquad(white(n, rnd), "bp", 1900.0, 0.9, circular=True)
    chatter_cycles = 62
    y = []
    for i in range(n):
        am = 0.72 + 0.28 * math.sin(TWO_PI * chatter_cycles * i / n)
        swell = 0.85 + 0.15 * math.sin(TWO_PI * 2 * i / n)
        y.append((out[i] * am * 0.55 + noise[i] * 0.9) * swell)
    y = biquad(y, "hp", 450.0, 0.7, circular=True)
    y = biquad(y, "lp", 6000.0, 0.7, circular=True)
    return norm_peak(y, -2.0)


# --------------------------------------------------------------------------------------- weather / city
def add_event_circular(buf, start, sig, gain):
    n = len(buf)
    for j, v in enumerate(sig):
        buf[(start + j) % n] += v * gain


def rain_loop():
    seconds = 6.0
    n = int(seconds * SR)
    rnd = random.Random(77)
    hiss = biquad(white(n, rnd), "hp", 350.0, 0.6, circular=True)
    hiss = biquad(hiss, "lp", 6500.0, 0.6, circular=True)
    body = biquad(white(n, rnd), "lp", 700.0, 0.6, circular=True)
    drops = [0.0] * n
    for _ in range(int(320 * seconds)):  # far patter
        length = rnd.randint(40, 140)
        f = rnd.uniform(1800.0, 5200.0)
        d = rnd.uniform(0.0006, 0.002)
        sig = [math.exp(-(j / SR) / d) * math.sin(TWO_PI * f * j / SR) for j in range(length)]
        add_event_circular(drops, rnd.randrange(n), sig, rnd.uniform(0.05, 0.25))
    for _ in range(int(9 * seconds)):  # close, fat drops
        length = rnd.randint(200, 420)
        f = rnd.uniform(700.0, 1800.0)
        d = rnd.uniform(0.002, 0.006)
        sig = [math.exp(-(j / SR) / d) * (math.sin(TWO_PI * f * j / SR) + 0.4 * rnd.uniform(-1, 1)) for j in range(length)]
        add_event_circular(drops, rnd.randrange(n), sig, rnd.uniform(0.25, 0.6))
    gust = [0.85 + 0.15 * math.sin(TWO_PI * 2 * i / n + 0.4) for i in range(n)]
    y = [(0.55 * hiss[i] + 0.5 * body[i] + 0.7 * drops[i]) * gust[i] for i in range(n)]
    y = biquad(y, "lp", 8000.0, 0.7, circular=True)
    return norm_peak(y, -3.0)


def city_night_loop():
    seconds = 10.0
    n = int(seconds * SR)
    rnd = random.Random(2026)
    rumble = brown(n, rnd, 35.0)
    rumble = biquad(rumble, "lp", 180.0, 0.7, circular=True)
    r_peak = max(abs(v) for v in rumble) or 1.0
    rumble = [v / r_peak for v in rumble]
    traffic = biquad(white(n, rnd), "bp", 420.0, 0.5, circular=True)
    traffic = one_pole_lp(traffic, 900.0, circular=True)
    t_peak = max(abs(v) for v in traffic) or 1.0
    traffic = [v / t_peak for v in traffic]
    swell = [0.55 + 0.3 * math.sin(TWO_PI * i / n) + 0.15 * math.sin(TWO_PI * 3 * i / n + 2.0) for i in range(n)]
    passes = [0.0] * n
    for k in range(3):  # distant cars passing by
        length = int(rnd.uniform(2.6, 3.8) * SR)
        f0 = rnd.uniform(350.0, 600.0)
        src = biquad(white(length, rnd), "bp", f0, 0.7)
        sig = []
        for j in range(length):
            u = j / length
            sig.append(src[j] * math.sin(math.pi * u) ** 2)
        add_event_circular(passes, int((k + rnd.uniform(0.1, 0.6)) * n / 3), sig, rnd.uniform(0.25, 0.45))
    hum = [0.04 * math.sin(TWO_PI * 50.0 * i / SR) + 0.02 * math.sin(TWO_PI * 100.0 * i / SR) for i in range(n)]
    air = biquad(white(n, rnd), "hp", 2500.0, 0.6, circular=True)
    y = [0.55 * rumble[i] + 0.35 * traffic[i] * swell[i] + passes[i] + hum[i] + 0.03 * air[i] for i in range(n)]
    return norm_peak(y, -6.0)


# -------------------------------------------------------------------------------------------- radio, door
def click(length_s, f, decay_s, rnd):
    n = int(length_s * SR)
    return [math.exp(-(j / SR) / decay_s) * (math.sin(TWO_PI * f * j / SR) * 0.7 + 0.3 * rnd.uniform(-1, 1)) for j in range(n)]


def radio_static_burst(length_s, rnd, decay_tail_s):
    n = int(length_s * SR)
    hiss = biquad(white(n, rnd), "hp", 500.0, 0.7)
    hiss = biquad(hiss, "lp", 3200.0, 0.8)
    crackle = [0.0] * n
    for _ in range(int(length_s * 90)):
        pos = rnd.randrange(n)
        crackle[pos] += rnd.uniform(-1.0, 1.0)
    crackle = biquad(crackle, "bp", 2200.0, 1.5)
    out = []
    for j in range(n):
        t = j / SR
        env = min(1.0, t / 0.006) * math.exp(-max(0.0, t - (length_s - decay_tail_s)) / (decay_tail_s * 0.35))
        flutter = 0.8 + 0.2 * math.sin(TWO_PI * 23.0 * t)
        out.append((hiss[j] * 0.8 * flutter + crackle[j] * 1.5) * env)
    return out


def radio_click_on():
    rnd = random.Random(41)
    c = click(0.03, 2100.0, 0.0025, rnd)
    s = radio_static_burst(0.07, rnd, 0.04)
    y = [0.0] * int(0.12 * SR)
    add_event_circular(y, 0, c, 1.0)
    add_event_circular(y, int(0.008 * SR), s, 0.35)
    y = biquad(y, "hp", 300.0, 0.7)
    return norm_peak(y, -3.0)


def radio_click_off():
    rnd = random.Random(42)
    c = click(0.03, 1700.0, 0.003, rnd)
    s = radio_static_burst(0.5, rnd, 0.2)
    y = [0.0] * int(0.56 * SR)
    add_event_circular(y, 0, c, 0.8)
    add_event_circular(y, int(0.012 * SR), s, 0.6)
    y = biquad(y, "hp", 300.0, 0.7)
    return norm_peak(y, -3.0)


def radio_static():
    rnd = random.Random(43)
    s = radio_static_burst(0.6, rnd, 0.15)
    return norm_peak(biquad(s, "hp", 300.0, 0.7), -4.0)


def door_thud(rnd, strength):
    n = int(0.55 * SR)
    y = [0.0] * n
    for j in range(n):
        t = j / SR
        y[j] = strength * (math.exp(-t / 0.05) * math.sin(TWO_PI * 78.0 * t) +
                           0.6 * math.exp(-t / 0.03) * math.sin(TWO_PI * 196.0 * t + 0.5) +
                           0.3 * math.exp(-t / 0.018) * math.sin(TWO_PI * 410.0 * t + 1.1))
    knock = biquad([rnd.uniform(-1, 1) * math.exp(-(j / SR) / 0.008) for j in range(n)], "lp", 1400.0, 0.7)
    return [y[j] + 0.5 * strength * knock[j] for j in range(n)]


def car_door_close():
    rnd = random.Random(51)
    n = int(0.6 * SR)
    y = [0.0] * n
    add_event_circular(y, 0, door_thud(rnd, 1.0), 1.0)
    add_event_circular(y, int(0.004 * SR), click(0.02, 3600.0, 0.0015, rnd), 0.35)
    add_event_circular(y, int(0.019 * SR), click(0.02, 4300.0, 0.0012, rnd), 0.22)
    for k in range(4):  # small rattle of the trim
        add_event_circular(y, int((0.05 + 0.021 * k) * SR), click(0.012, rnd.uniform(2500, 3800), 0.001, rnd), 0.07)
    y = biquad(y, "hp", 45.0, 0.7)
    env = envelope(n, 0.0005, 0.08)
    return norm_peak([y[i] * env[i] for i in range(n)], -1.5)


def car_door_open():
    rnd = random.Random(52)
    n = int(0.45 * SR)
    y = [0.0] * n
    add_event_circular(y, 0, click(0.03, 2900.0, 0.002, rnd), 0.6)
    add_event_circular(y, int(0.012 * SR), click(0.03, 2300.0, 0.0025, rnd), 0.45)
    add_event_circular(y, int(0.03 * SR), door_thud(rnd, 0.25), 1.0)
    creak = phase_aligned_tone([310.0 + 40.0 * math.sin(TWO_PI * 3.0 * j / SR) for j in range(int(0.3 * SR))],
                               [(1, 1.0), (2, 0.5), (3, 0.3), (5, 0.15)])
    cenv = envelope(len(creak), 0.05, 0.12)
    creak = biquad([creak[j] * cenv[j] for j in range(len(creak))], "bp", 900.0, 1.2)
    add_event_circular(y, int(0.08 * SR), creak, 0.12)
    y = biquad(y, "hp", 60.0, 0.7)
    env = envelope(n, 0.0005, 0.06)
    return norm_peak([y[i] * env[i] for i in range(n)], -3.0)


# ----------------------------------------------------------------------------------------------- driver
def car_crash():
    """Sheet-metal crunch: a low body hit, a dense burst of short metal rings, glass crumbs at the end."""
    rnd = random.Random(771)
    n = int(1.1 * SR)
    out = [0.0] * n
    thud = biquad([rnd.uniform(-1, 1) * math.exp(-i / (0.05 * SR)) for i in range(n)], "lp", 160, 0.9)
    crunch = [rnd.uniform(-1, 1) * math.exp(-i / (0.13 * SR)) * (0.55 + 0.45 * math.sin(TWO_PI * 31 * i / SR)) for i in range(n)]
    crunch = biquad(biquad(crunch, "bp", 900, 0.6), "peak", 2300, 1.4, 6)
    for i in range(n):
        out[i] = thud[i] * 5.0 + crunch[i] * 1.6
    for _ in range(26):
        at = int(rnd.expovariate(7.0) * SR)
        f = rnd.choice([310, 470, 640, 910, 1330, 1870]) * rnd.uniform(0.92, 1.08)
        d = rnd.uniform(0.02, 0.09) * SR
        g = rnd.uniform(0.08, 0.3)
        for i in range(at, min(n, at + int(d * 5))):
            out[i] += g * math.sin(TWO_PI * f * (i - at) / SR) * math.exp(-(i - at) / d)
    for _ in range(30):
        at = int((0.12 + rnd.expovariate(3.6)) * SR)
        f = rnd.uniform(3200, 7200)
        d = rnd.uniform(0.006, 0.025) * SR
        g = rnd.uniform(0.03, 0.11)
        for i in range(at, min(n, at + int(d * 5))):
            out[i] += g * math.sin(TWO_PI * f * (i - at) / SR) * math.exp(-(i - at) / d)
    fade = int(0.08 * SR)
    for i in range(fade):
        out[n - 1 - i] *= i / fade
    return norm_peak([math.tanh(v * 0.8) for v in out], -2.0)


def tire_burst():
    """A bang and the air rushing out."""
    rnd = random.Random(772)
    n = int(0.9 * SR)
    bang = biquad([rnd.uniform(-1, 1) * math.exp(-i / (0.018 * SR)) for i in range(n)], "lp", 1400, 0.8)
    hiss = biquad([rnd.uniform(-1, 1) * min(i / 400.0, 1.0) * math.exp(-i / (0.22 * SR)) for i in range(n)], "hp", 2600, 0.8)
    flap = [0.35 + 0.65 * abs(math.sin(TWO_PI * 13 * i / SR)) for i in range(n)]
    return norm_peak([bang[i] * 3.0 + hiss[i] * 0.6 * flap[i] for i in range(n)], -3.0)


def computer_tone(notes):
    """Short soft tones of the police computer: [(frequency, start s, length s)]."""
    n = int((max(a + d for _, a, d in notes) + 0.06) * SR)
    out = [0.0] * n
    for f, start, length in notes:
        s0 = int(start * SR)
        m = int(length * SR)
        for i in range(m):
            env = min(i / 90.0, 1.0) * min((m - i) / 500.0, 1.0)
            t = i / SR
            if s0 + i < n:
                out[s0 + i] += env * (math.sin(TWO_PI * f * t) + 0.25 * math.sin(TWO_PI * 2 * f * t)) * 0.5
    return norm_peak(out, -9.0)


def computer_ok():
    return computer_tone([(740, 0.0, 0.09), (988, 0.1, 0.16)])


def computer_alert():
    return computer_tone([(880, 0.0, 0.11), (660, 0.13, 0.11), (880, 0.26, 0.11), (660, 0.39, 0.16)])


def build_all(root, only):
    sfx = os.path.join(root, "audio", "sfx")
    amb = os.path.join(root, "audio", "ambience")
    jobs = [
        ("siren_wail", sfx, siren_wail, True),
        ("siren_yelp", sfx, siren_yelp, True),
        ("siren_hilo", sfx, siren_hilo, True),
        ("siren_rumbler", sfx, siren_rumbler, True),
        ("horn", sfx, car_horn, True),
        ("air_horn", sfx, air_horn, False),
        ("tire_skid", sfx, tire_skid, True),
        ("radio_click_on", sfx, radio_click_on, False),
        ("radio_click_off", sfx, radio_click_off, False),
        ("radio_static", sfx, radio_static, False),
        ("car_door_open", sfx, car_door_open, False),
        ("car_door_close", sfx, car_door_close, False),
        ("car_crash", sfx, car_crash, False),
        ("tire_burst", sfx, tire_burst, False),
        ("computer_ok", sfx, computer_ok, False),
        ("computer_alert", sfx, computer_alert, False),
        ("rain_loop", amb, rain_loop, True),
        ("city_night_loop", amb, city_night_loop, True),
    ]
    for name, folder, fn, loop in jobs:
        if only and name not in only:
            continue
        write_wav(os.path.join(folder, name + ".wav"), fn(), loop)
    if not only or any(name.startswith("engine") for name in only):
        for name, y, real_rpm in engine_all():
            write_wav(os.path.join(sfx, name + ".wav"), y, True)
            print("      (%s actual rpm %.1f)" % (name, real_rpm))


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    here = os.path.dirname(os.path.abspath(__file__))
    parser.add_argument("--root", default=os.path.normpath(os.path.join(here, "..", "..")))
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    only = set(s for s in args.only.split(",") if s)
    build_all(args.root, only)


if __name__ == "__main__":
    main()
