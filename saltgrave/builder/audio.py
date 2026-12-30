"""Synthesised sound effects and music for Saltgrave. Nothing is sampled.

Loops and music are written onto a circle: noise is shaped in Fourier space, notes
wrap round the end and the reverb is a circular convolution. So the last sample
runs into the first one and there is no seam to hide.
"""
from __future__ import annotations

import subprocess
import tempfile
import wave
import zlib
from pathlib import Path

import numpy as np

SR = 44100
TAU = 2 * np.pi


# ---------------------------------------------------------------- toolkit
def T(sec):
    return np.arange(int(round(sec * SR))) / SR


def rng(name):
    return np.random.Generator(np.random.PCG64(zlib.crc32(name.encode())))


def shaped(x, curve):
    """Circular filter. curve(freqs) -> gain."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), len(x))


def band(lo, hi, order=4):
    return lambda f: 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order)) / np.sqrt(1 + (f / hi) ** (2 * order))


def peaks(*fbg, floor=0.0):
    """Sum of resonances (freq, bandwidth, gain)."""
    return lambda f: floor + sum(g / np.sqrt(1 + ((f - c) / (b / 2)) ** 2) for c, b, g in fbg)


def noise(g, sec, lo, hi, order=4):
    n = shaped(g.standard_normal(int(round(sec * SR))), band(lo, hi, order))
    return n / (n.std() + 1e-12)


def env(t, attack, decay, hold=0.0):
    a = np.clip(t / attack, 0, 1)
    a = a * a * (3 - 2 * a)
    return a * np.exp(-np.maximum(t - attack - hold, 0) / decay)


def bump(t, centre, width):
    return np.exp(-(((t - centre) / width) ** 2))


def moving(x, fc, q):
    """Band-pass whose centre fc (array, Hz) moves. State variable filter."""
    out = np.empty_like(x)
    a = b = 0.0
    gs = np.tan(np.pi * np.minimum(fc, SR * 0.45) / SR)
    k = 1 / q
    for i, (v, w) in enumerate(zip(x.tolist(), gs.tolist())):
        h = 1 / (1 + w * (w + k))
        bp = h * (a + w * (v - b))
        lp = b + w * bp
        a, b = 2 * bp - a, 2 * lp - b
        out[i] = bp * k
    return out


def modes(t, table, detune=0.0, g=None):
    """Struck body: (freq, decay s, gain)."""
    y = np.zeros_like(t)
    for f, d, a in table:
        if g is not None:
            f *= 1 + g.normal(0, detune)
        y += a * np.sin(TAU * f * t + (g.uniform(0, TAU) if g is not None else 0) * 0.15) * np.exp(-t / d)
    return y


def thump(t, f0, f1, drop, decay):
    f = f1 + (f0 - f1) * np.exp(-t / drop)
    return np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / decay)


def crackle(g, sec, rate, lo, hi, dmin=0.0004, dmax=0.004, weight=None):
    """Random clicks with random colour: embers, snow grains, splinters. Wraps."""
    n = int(round(sec * SR))
    y = np.zeros(n)
    count = int(rate * sec)
    for _ in range(count):
        at = g.uniform(0, sec)
        w = 1.0 if weight is None else weight(at)
        if w <= 0.001:
            continue
        d = np.exp(g.uniform(np.log(dmin), np.log(dmax)))
        m = int(d * 7 * SR) + 2
        tt = np.arange(m) / SR
        f = np.exp(g.uniform(np.log(lo), np.log(hi)))
        s = np.sin(TAU * f * tt + g.uniform(0, TAU)) * np.exp(-tt / d) * g.exponential(1.0) * w
        s[: min(8, m)] *= np.linspace(0, 1, min(8, m))
        np.add.at(y, (int(at * SR) + np.arange(m)) % n, s)
    return y


def room(x, sec, wet, seed, lo=150, hi=4200, circular=False, pre=0.018):
    g = rng("room" + seed)
    t = T(sec * 1.6)
    ir = shaped(g.standard_normal(len(t)), band(lo, hi, 1)) * np.exp(-t * 6.9 / sec)
    ir *= np.clip(t / 0.012, 0, 1)
    ir = np.concatenate([np.zeros(int(pre * SR)), ir])
    ir /= np.sqrt((ir ** 2).sum())
    n = len(x) if circular else len(x) + len(ir)
    if len(ir) > n:
        ir = ir[:n]
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    dry = np.pad(x, (0, n - len(x)))
    return dry + wet * y


def put(buf, at, x, gain=1.0):
    """Add x at time `at`, wrapping round the end."""
    i = int(round(at * SR))
    n = len(buf)
    while len(x):
        i %= n
        m = min(n - i, len(x))
        buf[i:i + m] += gain * x[:m]
        x, i = x[m:], i + m


def fade(x, a=0.003, b=0.02):
    x = x.copy()
    na, nb = int(a * SR), int(b * SR)
    if na:
        x[:na] *= np.linspace(0, 1, na)
    x[-nb:] *= np.linspace(1, 0, nb) ** 2
    return x


# ------------------------------------------------------------ instruments
def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


LYRE_BODY = peaks((210, 90, 0.9), (290, 80, 1.0), (470, 140, 0.9), (780, 240, 0.7), (1350, 500, 0.55), (2400, 1100, 0.35), floor=0.16)


def bowed(midi, sec, g, bright=1.0, slide=0.0, vib=1.0):
    """Horsehair lyre. Helmholtz-like string (1/n partials with the bow-point
    notches), body resonances, uneven bow pressure and rosin noise."""
    t = T(sec + 0.35)
    f0 = hz(midi)
    wob = np.interp(t, np.arange(0, sec + 1.4, 0.13), g.normal(0, 1, len(np.arange(0, sec + 1.4, 0.13))))
    vibd = vib * 0.0042 * np.clip((t - 0.45) / 0.9, 0, 1) * np.sin(TAU * (4.7 * t) + g.uniform(0, 6))
    f = f0 * (1 + vibd + 0.0013 * wob - slide * 0.056 * np.exp(-t / 0.07))
    ph = TAU * np.cumsum(f) / SR + g.uniform(0, TAU)
    atk = np.clip(t / 0.16, 0, 1) ** 1.3
    rel = np.clip((sec + 0.30 - t) / 0.36, 0, 1) ** 1.6
    press = atk * rel * (1 + 0.10 * wob) * (0.80 + 0.20 * np.sin(np.pi * np.clip(t / sec, 0, 1)))
    y = np.zeros_like(t)
    nmax = int(min(34, 9000 / f0))
    for n in range(1, nmax + 1):
        a = abs(np.sin(np.pi * n * 0.117)) / n ** 1.15 * float(LYRE_BODY(np.array([n * f0]))[0])
        soft = press ** (1 + 0.09 * n / bright)  # more bow, more high partials
        y += a * np.sin(n * ph) * soft
    rosin = shaped(g.standard_normal(len(t)), lambda q: band(700, 5200, 2)(q) * LYRE_BODY(q))
    rosin *= 0.055 * press * (0.6 + 0.4 * np.sin(ph) ** 2) / (rosin.std() + 1e-9)
    y = y / 0.45 + rosin
    return y


def plucked(midi, sec, g, bright=0.5, pos=0.21):
    """Gut-string lyre: a digital waveguide solved in the frequency domain, so
    the delay needs no whole number of samples and the tuning is exact."""
    n = int(sec * SR)
    size = 2 * n
    f = np.fft.rfftfreq(size, 1 / SR)
    w = TAU * f
    f0 = hz(midi)
    loss = 10 ** (-3 / (f0 * sec * 1.1))  # -60 dB just past the end
    lp = 1 / np.sqrt(1 + (f / (1500 + 5200 * bright)) ** 2) ** (0.10 + 220 / f0 * 0.05)
    exc = np.zeros(size)
    m = int(0.004 * SR)
    exc[:m] = np.hanning(m) + 0.12 * g.standard_normal(m) * np.hanning(m)
    e = np.fft.rfft(exc) * (1 - np.exp(-1j * w * pos / f0)) * (f / (f + 120))
    y = np.fft.irfft(e / (1 - loss * lp * np.exp(-1j * w / f0)) * (0.35 + LYRE_BODY(f)), size)[:n]
    y /= np.abs(y).max()
    return y * np.clip((sec - np.arange(n) / SR) / 0.15, 0, 1)


VOWELS = {
    "o": peaks((390, 90, 1.0), (760, 110, 0.55), (2350, 180, 0.10), (2900, 220, 0.07), floor=0.008),
    "u": peaks((310, 80, 1.0), (640, 100, 0.28), (2200, 180, 0.05), floor=0.006),
    "a": peaks((610, 110, 1.0), (1040, 130, 0.65), (2450, 200, 0.16), (3100, 260, 0.08), floor=0.010),
}


def voices(midi, sec, g, vowel="o", count=6, rough=0.0):
    """A few low men singing one note, each with his own drift."""
    t = T(sec + 0.5)
    y = np.zeros_like(t)
    knots = np.arange(0, sec + 2, 0.21)
    for _ in range(count):
        drift = np.interp(t, knots, g.normal(0, 1, len(knots)))
        f0 = hz(midi) * 2 ** (g.normal(0, 7) / 1200)
        f = f0 * (1 + 0.0035 * drift + 0.004 * np.sin(TAU * g.uniform(4.2, 5.4) * t + g.uniform(0, 6)))
        ph = TAU * np.cumsum(f) / SR + g.uniform(0, TAU)
        late = g.uniform(0, 0.09)
        e = np.clip((t - late) / 0.28, 0, 1) ** 1.5 * np.clip((sec + 0.35 - t) / 0.45, 0, 1) ** 1.5
        s = np.zeros_like(t)
        for n in range(1, int(min(48, 4200 / f0)) + 1):
            s += np.sin(n * ph) / n ** 0.9
        if rough:
            s += rough * np.sin(0.5 * ph) * 2 + rough * 0.6 * np.sin(1.5 * ph)
        y += s * e * (1 + 0.08 * drift)
    y = shaped(y, VOWELS[vowel])
    breath = shaped(g.standard_normal(len(t)), lambda q: VOWELS[vowel](q) * band(500, 5000, 1)(q))
    e = np.clip(t / 0.3, 0, 1) * np.clip((sec + 0.35 - t) / 0.45, 0, 1)
    y += 0.05 * y.std() * breath / breath.std() * e
    return y / (y.std() * 3.2)


def drum(g, size=1.0, hard=0.6):
    """Big skin over a wooden hoop. Circular-membrane mode ratios."""
    t = T(1.7)
    f = 58 / size
    ratios = ((1.0, 0.42, 1.0), (1.594, 0.24, 0.50), (2.136, 0.17, 0.33), (2.296, 0.14, 0.25), (2.653, 0.11, 0.18), (2.918, 0.09, 0.14), (3.6, 0.06, 0.10))
    y = np.zeros_like(t)
    glide = np.cumsum(1 + 0.30 * np.exp(-t / 0.035)) / SR
    for r, d, a in ratios:
        y += a * (hard ** (r - 1)) * np.sin(TAU * f * r * glide + 0.1) * np.exp(-t / (d * size))
    slap = noise(g, 1.7, 300, 2600, 2) * np.exp(-t / 0.013) * 0.25 * hard
    hoop = modes(t, ((420, 0.03, 0.10), (910, 0.02, 0.06)), 0.02, g) * hard
    return fade(y + slap + hoop, 0.001, 0.2)


# ---------------------------------------------------------------- effects
def axe_swing():
    g, t = rng("axe_swing"), T(0.52)
    fc = 380 + 1500 * bump(t, 0.23, 0.10)
    y = moving(noise(g, 0.52, 80, 9000, 2), fc, 1.5) * bump(t, 0.23, 0.085)
    y += 0.30 * moving(noise(g, 0.52, 500, 9000, 2), fc * 2.3, 3) * bump(t, 0.25, 0.06)
    y += 0.5 * noise(g, 0.52, 60, 220) * bump(t, 0.20, 0.10) * 0.3
    return fade(y)


def axe_hit():
    g, t = rng("axe_hit"), T(0.62)
    y = 1.0 * thump(t, 170, 58, 0.022, 0.085)
    y += 0.55 * noise(g, 0.62, 250, 2300, 2) * env(t, 0.001, 0.020)
    y += 0.26 * crackle(g, 0.62, 260, 500, 3200, weight=lambda s: np.exp(-s / 0.05) * (s > 0.006))
    y += 0.10 * modes(t, ((1240, 0.10, 1), (2110, 0.07, 0.7), (3380, 0.05, 0.5)), 0.01, g)
    y += 0.12 * noise(g, 0.62, 120, 700) * env(t, 0.02, 0.09)
    return fade(np.tanh(1.5 * y), 0.0005, 0.1)


def block():
    g, t = rng("block"), T(0.7)
    y = modes(t, ((118, 0.10, 1.0), (196, 0.085, 0.8), (327, 0.06, 0.6), (512, 0.045, 0.45), (845, 0.028, 0.3), (1390, 0.018, 0.2)), 0.01, g)
    y += 0.45 * noise(g, 0.7, 400, 4500, 2) * env(t, 0.0007, 0.008)
    y += 0.10 * modes(t, ((2280, 0.11, 1), (3170, 0.08, 0.6)), 0.01, g)  # iron boss
    y += 0.08 * crackle(g, 0.7, 60, 500, 2500, weight=lambda s: np.exp(-s / 0.09))
    return fade(np.tanh(1.2 * y), 0.0005, 0.1)


def parry():
    g, t = rng("parry"), T(1.7)
    ring = ((1046, 0.42, 0.5), (1689, 0.52, 0.9), (2573, 0.40, 1.0), (2581, 0.38, 0.6), (3942, 0.26, 0.7), (5310, 0.17, 0.45), (6870, 0.10, 0.3), (8420, 0.06, 0.2))
    y = 0.45 * modes(t, ring, 0.003, g)
    y += 0.9 * noise(g, 1.7, 1500, 9000, 2) * env(t, 0.0005, 0.005)
    y += 0.6 * thump(t, 260, 120, 0.02, 0.05)
    y = room(y, 1.1, 0.25, "parry", 600, 6000)[: len(t)]
    return fade(y, 0.0003, 0.4)


def guard_break():
    g, t = rng("guard_break"), T(1.1)
    y = 1.1 * thump(t, 140, 46, 0.035, 0.16)
    for at, a in ((0.0, 1.0), (0.034, 0.7), (0.081, 0.55), (0.15, 0.3)):
        d = np.maximum(t - at, 0)
        on = t >= at
        y += on * a * 0.55 * noise(g, 1.1, 500, 5200, 2) * np.exp(-d / 0.009)
        y += on * a * 0.5 * modes(d, ((233 * (1 + at), 0.05, 1), (610, 0.03, 0.7), (1180, 0.02, 0.5)), 0.05, g)
    y += 0.28 * crackle(g, 1.1, 260, 400, 4200, weight=lambda s: np.exp(-s / 0.16) * (s > 0.02))
    return fade(np.tanh(1.4 * y), 0.0005, 0.2)


def stagger():
    g, t = rng("stagger"), T(0.75)
    y = 0.9 * thump(t, 105, 50, 0.04, 0.11)
    y += 0.30 * noise(g, 0.75, 200, 1500, 2) * (bump(t, 0.06, 0.05) + 0.6 * bump(t, 0.27, 0.07))  # wool and mail
    y += 0.10 * crackle(g, 0.75, 160, 1800, 5200, weight=lambda s: bump(s, 0.10, 0.06) + 0.7 * bump(s, 0.30, 0.07))
    y += 0.45 * (t > 0.24) * thump(np.maximum(t - 0.24, 0), 90, 52, 0.03, 0.07)
    return fade(y, 0.001, 0.15)


def _snow(i):
    g, t = rng(f"step_snow{i}"), T(0.42)
    heel, toe = 0.055 + 0.01 * i, 0.185 + 0.015 * (i % 2)
    e = lambda s: bump(s, heel, 0.028) + 0.75 * bump(s, toe, 0.040)
    y = 0.55 * crackle(g, 0.42, 3400, 900, 5200, 0.0003, 0.0016, e)
    y += 0.30 * noise(g, 0.42, 350, 1900, 2) * e(t)
    # the squeak of cold, packed snow
    y += 0.10 * moving(noise(g, 0.42, 300, 4000), 780 + 90 * i + 500 * t, 14) * e(t) * 2
    y += 0.35 * thump(np.maximum(t - heel + 0.02, 0), 95, 62, 0.02, 0.04) * (t > heel - 0.02)
    return fade(y, 0.004, 0.06)


def step_wood():
    g, t = rng("step_wood"), T(0.5)
    y = modes(t, ((92, 0.07, 1.0), (171, 0.055, 0.7), (288, 0.035, 0.45), (460, 0.022, 0.25)), 0.02, g)
    y += 0.16 * noise(g, 0.5, 400, 2600, 2) * env(t, 0.001, 0.010)
    creak = np.sign(np.sin(TAU * np.cumsum(46 + 60 * t) / SR)) * bump(t, 0.24, 0.07)
    y += 0.05 * shaped(creak, peaks((620, 90, 1), (1150, 140, 0.6)))
    return fade(y, 0.001, 0.1)


def dodge():
    g, t = rng("dodge"), T(0.5)
    fc = 300 + 620 * bump(t, 0.15, 0.10)
    y = moving(noise(g, 0.5, 80, 6000, 2), fc, 1.1) * bump(t, 0.16, 0.09)
    y += 0.16 * crackle(g, 0.5, 1800, 900, 4200, 0.0003, 0.0015, lambda s: bump(s, 0.33, 0.05))
    y += 0.30 * thump(np.maximum(t - 0.30, 0), 100, 60, 0.03, 0.05) * (t > 0.30)
    return fade(y)


def drink():
    g = rng("drink")
    y, t = np.zeros(int(1.35 * SR)), T(0.22)
    for i, at in enumerate((0.16, 0.50, 0.86)):
        f = 210 + 40 * i + 330 * np.clip(t / 0.10, 0, 1) ** 2
        gulp = np.sin(TAU * np.cumsum(f) / SR) * bump(t, 0.06, 0.032)
        gulp += 0.35 * thump(t, 150, 90, 0.03, 0.04)
        put(y, at, fade(gulp, 0.002, 0.03))
        for _ in range(7):
            b = T(0.05)
            f0 = g.uniform(500, 1300)
            put(y, at + g.uniform(-0.03, 0.17), np.sin(TAU * f0 * b * (1 + 5 * b)) * np.exp(-b / 0.009) * np.clip(b / 0.001, 0, 1), 0.12)
    tt = T(1.35)
    y += 0.10 * noise(g, 1.35, 500, 2600, 2) * bump(tt, 1.19, 0.07)  # a breath after
    return fade(shaped(y, band(90, 5000, 2)))


def fire_light():
    g, t = rng("fire_light"), T(2.2)
    e = np.clip(t / 0.28, 0, 1) ** 2 * np.exp(-np.maximum(t - 0.28, 0) / 0.55)
    y = 0.9 * noise(g, 2.2, 45, 420, 2) * e + 0.35 * moving(noise(g, 2.2, 100, 7000, 2), 500 + 1500 * bump(t, 0.3, 0.2), 1) * e
    y += 0.5 * crackle(g, 2.2, 75, 700, 5200, 0.0004, 0.004, lambda s: min(1, s / 0.25) * np.exp(-s / 1.5))
    return fade(y, 0.003, 0.6)


def fire_loop():
    g, sec = rng("fire_loop"), 9.0
    t = T(sec)
    flutter = 1 + 0.30 * noise(g, sec, 0.4, 7, 2)
    y = 0.16 * noise(g, sec, 40, 330, 2) * flutter + 0.035 * noise(g, sec, 500, 3500, 1) * flutter
    y += 0.55 * crackle(g, sec, 16, 600, 4800, 0.0005, 0.005)
    y += 0.10 * crackle(g, sec, 110, 1500, 7000, 0.0002, 0.001)
    for _ in range(5):  # a log settles
        d = T(0.3)
        put(y, g.uniform(0, sec), (modes(d, ((170, 0.03, 0.5), (420, 0.02, 0.4), (980, 0.012, 0.4)), 0.1, g) + 0.5 * noise(g, 0.3, 600, 4000) * np.exp(-d / 0.006)) * np.clip(d / 0.0008, 0, 1), g.uniform(0.3, 0.8))
    return np.tanh(y * 1.3)


def wind_loop():
    g, sec = rng("wind_loop"), 20.0
    t = T(sec)
    cyc = lambda k, p: np.sin(TAU * k * t / sec + p)
    gust = np.clip(0.62 + 0.26 * cyc(1, 0.4) + 0.18 * cyc(3, 2.0) + 0.10 * cyc(7, 5.1), 0.15, 1.2)
    y = 0.75 * noise(g, sec, 60, 380, 1.5) * gust + 0.22 * noise(g, sec, 500, 2400, 1) * gust ** 2.2
    # howl round the cliffs: narrow noise swept by amplitude, all periodic
    for f, k, p, a in ((312, 2, 0.0, 0.20), (418, 1, 2.4, 0.22), (547, 3, 4.0, 0.14), (705, 2, 5.2, 0.09)):
        y += a * shaped(g.standard_normal(len(t)), peaks((f, 22, 1))) * 26 * np.clip(0.4 + 0.6 * cyc(k, p), 0, 1) ** 2 * gust
    return y


def wind_high_loop():
    """Thin air over the ridge; a bed to lay on top of wind_loop."""
    g, sec = rng("wind_high_loop"), 14.0
    t = T(sec)
    cyc = lambda k, p: np.sin(TAU * k * t / sec + p)
    gust = np.clip(0.55 + 0.30 * cyc(1, 1.0) + 0.20 * cyc(2, 4.0) + 0.10 * cyc(5, 0.3), 0.08, 1.2)
    y = 0.55 * noise(g, sec, 900, 5200, 1.5) * gust ** 1.6
    for f, k, p, a in ((1180, 1, 0.2, 0.30), (1530, 2, 2.6, 0.22), (2120, 3, 4.4, 0.12)):
        n = shaped(g.standard_normal(len(t)), peaks((f, 90, 1)))
        y += a * n / n.std() * np.clip(0.3 + 0.7 * cyc(k, p), 0, 1) ** 2 * gust
    return y


def _wave(g, sec, big=1.0):
    """One swell: draws up, breaks, hisses back over the pebbles."""
    t = T(sec)
    up = np.clip(t / (0.34 * sec), 0, 1) ** 2.4
    fall = np.exp(-np.maximum(t - 0.34 * sec, 0) / (0.17 * sec))
    y = 0.95 * noise(g, sec, 45, 300, 1.5) * up * fall
    y += 0.60 * noise(g, sec, 300, 1800, 1) * up ** 2 * fall
    y += 0.24 * noise(g, sec, 1800, 7000, 1) * np.clip((t - 0.24 * sec) / (0.12 * sec), 0, 1) * np.exp(-np.maximum(t - 0.4 * sec, 0) / (0.20 * sec))
    back = bump(t, 0.68 * sec, 0.13 * sec)
    y += 0.20 * crackle(g, sec, 380, 700, 3000, 0.0004, 0.002, lambda s: float(bump(s, 0.68 * sec, 0.12 * sec)))
    y += 0.10 * noise(g, sec, 900, 4000, 1) * back
    return fade(y * big, 0.05, 0.25 * sec)


def sea_loop():
    g, sec = rng("sea_loop"), 24.0
    y = 0.16 * noise(g, sec, 40, 420, 1) + 0.03 * noise(g, sec, 500, 3000, 1)
    for at, ln, a in ((0.5, 8.0, 0.75), (6.3, 7.0, 0.55), (11.8, 9.0, 0.85), (18.9, 7.6, 0.62)):
        put(y, at, _wave(g, ln), a)
    return y


def _coin(g, f, d=0.5):
    t = T(1.0)
    y = modes(t, ((f, 0.28 * d, 1.0), (f * 1.006, 0.25 * d, 0.6), (f * 2.41, 0.16 * d, 0.55), (f * 3.93, 0.08 * d, 0.3)), 0.002, g)
    y += 0.25 * noise(g, 1.0, 3000, 9000) * np.exp(-t / 0.002)
    return y * np.clip(t / 0.0006, 0, 1)


def toll_gain():
    g = rng("toll_gain")
    y = np.zeros(int(1.3 * SR))
    for at, m, a in ((0.0, 86, 0.55), (0.075, 81, 0.45), (0.17, 93, 0.6)):
        put(y, at, _coin(g, hz(m), 0.9)[: int((1.25 - at) * SR)], a)
    return fade(room(y, 1.0, 0.25, "toll", 500, 6000)[: int(1.3 * SR)], 0.0005, 0.4)


def toll_lost():
    g, sec = rng("toll_lost"), 2.4
    y = np.zeros(int(sec * SR))
    at = 0.0
    for i, m in enumerate((86, 84, 81, 77, 74, 69)):
        put(y, at, _coin(g, hz(m), 0.6)[: int((sec - at - 0.01) * SR)], 0.55 * 0.86 ** i)
        at += 0.10 + 0.035 * i
    t = T(sec)
    y = shaped(y, band(100, 3200, 1)) + 0.5 * noise(g, sec, 60, 240, 2) * bump(t, 1.0, 0.45) * 0.5
    y += 0.35 * np.sin(TAU * 73.4 * t) * bump(t, 1.05, 0.5)
    return fade(room(y, 1.8, 0.45, "lost", 150, 2600)[: len(t)], 0.0005, 0.8)


def death():
    g, sec = rng("death"), 6.0
    t = T(sec)
    y = 0.9 * thump(t, 74, 36.7, 0.10, 0.9)
    bell = ((146.8, 2.6, 0.5), (147.3, 2.4, 0.4), (293, 1.8, 0.45), (349.2, 1.5, 0.5), (440.6, 1.2, 0.35), (588, 0.9, 0.25), (881, 0.5, 0.15))
    y += 0.45 * modes(t, bell, 0.001, g) * np.clip(t / 0.004, 0, 1)
    low = np.zeros_like(t)
    put(low, 0.5, bowed(38, 3.8, g, 0.5, vib=0.4), 0.42)
    put(low, 0.9, bowed(41, 3.2, g, 0.5, vib=0.6), 0.24)
    y += low + 0.10 * noise(g, sec, 80, 600, 1) * bump(t, 1.8, 1.4)
    return fade(room(y, 3.2, 0.5, "death", 60, 1900)[: len(t)], 0.001, 2.0)


def boss_roar():
    g, sec = rng("boss_roar"), 3.0
    t = T(sec)
    knots = np.arange(0, sec + 0.2, 0.03)
    jit = np.interp(t, knots, g.normal(0, 1, len(knots)))
    out = np.zeros_like(t)
    shape = np.clip(t / 0.28, 0, 1) ** 1.4 * np.clip((2.5 - t) / 0.9, 0, 1) ** 1.1
    for det, a in ((1.0, 1.0), (0.505, 0.8), (1.49, 0.28)):
        f = det * (64 + 44 * bump(t, 0.75, 0.6)) * (1 + 0.035 * jit)
        ph = np.cumsum(f) / SR
        out += a * (2 * (ph % 1) - 1) * (1 + 0.35 * jit)
    out = out * (0.65 + 0.35 * np.sin(TAU * np.cumsum(27 + 5 * jit) / SR)) + 0.7 * noise(g, sec, 150, 3000, 1)
    closed = shaped(out, peaks((330, 110, 1), (720, 150, 0.5), (2300, 300, 0.09), floor=0.01))
    opened = shaped(out, peaks((560, 150, 1), (980, 200, 0.8), (2500, 400, 0.2), (3400, 600, 0.08), floor=0.012))
    m = bump(t, 0.95, 0.65)
    y = (closed * (1 - m) + opened * m) * shape
    y = np.tanh(2.2 * y / np.abs(y).max())
    y += 0.25 * noise(g, sec, 200, 2500, 1) * bump(t, 2.35, 0.30) * 0.35  # sea water in the lungs
    y += 0.25 * crackle(g, sec, 70, 250, 900, 0.004, 0.012, lambda s: float(bump(s, 2.3, 0.35)))
    return fade(room(y, 2.2, 0.45, "roar", 90, 2600)[: int(3.9 * SR)], 0.005, 0.9)


def ui_hover():
    g, t = rng("ui_hover"), T(0.12)
    y = modes(t, ((640, 0.012, 1), (1130, 0.008, 0.5)), 0.01, g) + 0.2 * noise(g, 0.12, 900, 3500) * np.exp(-t / 0.004)
    return fade(y * np.clip(t / 0.0015, 0, 1), 0.001, 0.03)


def _knock(g, sec, f, iron):
    t = T(sec)
    y = modes(t, ((f, 0.045, 1), (f * 1.83, 0.03, 0.6), (f * 3.1, 0.016, 0.35)), 0.01, g)
    y += 0.35 * noise(g, sec, 500, 3800, 2) * np.exp(-t / 0.004)
    y += iron * modes(t, ((1760, 0.10, 1), (2790, 0.07, 0.6), (4150, 0.04, 0.35)), 0.004, g)
    return fade(y * np.clip(t / 0.0008, 0, 1), 0.0005, 0.08)


def ui_press():
    return _knock(rng("ui_press"), 0.34, 214, 0.16)


def ui_back():
    return _knock(rng("ui_back"), 0.30, 148, 0.05)


def level_up():
    g, sec = rng("level_up"), 4.2
    y = np.zeros(int(sec * SR))
    for i, m in enumerate((50, 57, 62, 65, 69, 71, 74)):
        put(y, 0.05 + 0.13 * i, plucked(m, 2.8, g, 0.55), 0.42 + 0.03 * i)
    put(y, 0.55, bowed(62, 2.2, g, 0.8), 0.20)
    put(y, 0.55, bowed(69, 2.2, g, 0.8), 0.16)
    put(y, 0.0, drum(g, 1.0, 0.4), 0.35)
    return fade(room(y, 2.4, 0.4, "level", 150, 4500)[: len(y)], 0.001, 1.3)


def scene_wave():
    return fade(room(_wave(rng("scene_wave"), 7.5), 1.6, 0.15, "scene", 100, 3000)[: int(7.5 * SR)], 0.05, 1.5)


# ------------------------------------------------------------------ music
def menu_theme():
    """The Ferrywoman. D dorian, 56 bpm, 14 bars, 60 s. Loops."""
    g, beat = rng("menu_theme"), 60 / 56
    sec = 56 * beat
    n = int(round(sec * SR))
    lead, low, lyre = np.zeros(n), np.zeros(n), np.zeros(n)
    tune = [  # beat, length, note, gain
        (8, 3, 62, .9), (11, 1, 64, .7), (12, 2, 65, .95), (14, 1, 64, .75), (15, 1, 60, .7), (16, 3.6, 62, .85),
        (20, 3, 69, 1.), (23, 1, 67, .75), (24, 2, 71, 1.), (26, 1, 69, .8), (27, 1, 67, .75), (28, 3.6, 69, .9),
        (32, 2, 72, 1.), (34, 1, 71, .8), (35, 1, 67, .75), (36, 2, 69, .9), (38, 1, 65, .75), (39, 1, 64, .7),
        (40, 2, 67, .85), (42, 1, 64, .7), (43, 1, 60, .65), (44, 4.5, 62, .8)]
    for b, ln, m, a in tune:
        put(lead, b * beat + g.normal(0, 0.018), bowed(m, ln * beat * 1.02, g, 1.0, slide=0.6 if ln >= 2 else 0.0), 0.30 * a)
        if ln >= 3:  # open string sounding under long notes
            put(lead, (b + 0.5) * beat, bowed(57 if m < 65 else 62, (ln - 0.7) * beat, g, 0.6, vib=0.3), 0.13 * a)
    roots = [38, 38, 38, 38, 38, 33, 31, 38, 36, 33, 31, 38, 38, 38]
    for bar, r in enumerate(roots):
        put(low, bar * 4 * beat - 0.15, bowed(r, 4 * beat + 0.35, g, 0.45, vib=0.15), 0.30)
        put(low, bar * 4 * beat - 0.10, bowed(r + 7, 4 * beat + 0.30, g, 0.4, vib=0.15), 0.17)
        put(low, bar * 4 * beat - 0.05, bowed(50, 4 * beat + 0.25, g, 0.4, vib=0.2), 0.10)
    picks = {38: (50, 57, 62, 57), 33: (45, 52, 57, 60), 31: (43, 50, 55, 59), 36: (48, 55, 60, 64)}
    for bar, r in enumerate(roots):
        quiet = 0.75 if 2 <= bar <= 11 else 1.0
        for i, m in enumerate(picks[r]):
            if (bar * 4 + i) % 7 == 5:
                continue  # leave holes; a tired hand
            put(lyre, (bar * 4 + i) * beat + g.normal(0, 0.022), plucked(m, 3.4, g, 0.35), quiet * (0.34 if i == 0 else 0.24) * g.uniform(0.85, 1.1))
    for b in (3, 7, 51.5, 53, 55):
        put(lyre, b * beat, plucked({3: 69, 7: 65, 51.5: 72, 53: 71, 55: 69}[b], 3.4, g, 0.45), 0.22)
    sea = noise(g, sec, 50, 700, 1) * np.clip(0.5 + 0.5 * np.sin(TAU * 7 * T(sec) / sec), 0, 1) ** 1.5
    mixd = room(lead, 3.4, 0.55, "hall", 150, 3600, True) + room(low, 2.6, 0.3, "hall", 60, 1500, True) + room(lyre, 2.8, 0.4, "hall", 150, 4200, True)
    return shaped(mixd + 0.022 * sea[:n], band(32, 13000, 2))


def boss_theme():
    """First at the Oar. Rowing pulse, 96 bpm, 24 bars, 60 s. Loops."""
    g, beat = rng("boss_theme"), 60 / 96
    sec = 96 * beat
    n = int(round(sec * SR))
    dr, vo, st = np.zeros(n), np.zeros(n), np.zeros(n)
    hits = [drum(g, 1.0 + 0.03 * i, 0.75) for i in range(3)]
    small = [drum(g, 0.55, 0.9) for _ in range(3)]
    for bar in range(24):
        thin = 16 <= bar < 20
        pat = [(0, 1.0), (1.5, 0.62), (2, 0.9)] if not thin else [(0, 0.9), (2.0, 0.5)]
        if bar % 4 == 3:
            pat += [(3, 0.7), (3.5, 0.85)]
        for b, a in pat:
            put(dr, (bar * 4 + b) * beat + abs(g.normal(0, 0.005)), hits[g.integers(3)], a * 0.95)
        if not thin and bar >= 4:
            for k, a in ((0.5, .22), (1, .34), (2.5, .26), (3, .36), (3.5, .2), (3.75, .24)):
                put(dr, (bar * 4 + k) * beat + g.normal(0, 0.004), small[g.integers(3)], a * g.uniform(0.8, 1.1))
        if bar >= 20:
            for k in range(8):
                put(dr, (bar * 4 + k * 0.5) * beat, small[k % 3], 0.14 + 0.05 * (bar - 20))
    # rowing call: heave on the bar, low answer
    call = [(38, "o"), (38, "o"), (41, "a"), (40, "o"), (38, "o"), (36, "u"), (33, "o"), (38, "o")]
    for bar in range(24):
        m, v = call[bar % 8]
        if 16 <= bar < 20:
            put(vo, bar * 4 * beat, voices(m, 3.7 * beat, g, "u", 5), 0.34)
            continue
        put(vo, bar * 4 * beat, voices(m, 1.7 * beat, g, v, 6, 0.12), 0.50)
        put(vo, (bar * 4 + 2) * beat, voices(m - (2 if bar % 4 == 3 else 0), 1.5 * beat, g, "o", 6, 0.12), 0.40)
        if bar >= 8:
            put(vo, bar * 4 * beat, voices(m + 7, 1.7 * beat, g, v, 3), 0.20)
    ost = (50, 50, 53, 50, 52, 50, 48, 50)
    for bar in list(range(4, 16)) + list(range(20, 24)):
        for i, m in enumerate(ost):
            put(st, (bar * 4 + i * 0.5) * beat, bowed(m, 0.36 * beat, g, 1.2, vib=0)[: int(0.6 * beat * SR) + 6000], 0.22 if i % 4 else 0.30)
    air = [(32, 3, 69), (35, 1, 67), (36, 2, 71), (38, 2, 69), (40, 3, 72), (43, 1, 71), (44, 4, 69), (48, 3, 74), (51, 1, 72), (52, 2, 71), (54, 2, 67), (56, 3, 69), (59, 1, 65), (60, 4, 62),
           (68, 4, 65), (72, 4, 64), (76, 4, 62), (80, 4, 69), (84, 4, 71), (88, 4, 72), (92, 3.6, 69)]
    for b, ln, m in air:
        put(st, b * beat, bowed(m, ln * beat, g, 1.2, slide=0.8), 0.27)
    for bar in range(0, 24, 2):
        put(st, bar * 4 * beat, bowed(26, 8 * beat, g, 0.5, vib=0.1), 0.26)
    mixd = room(dr, 1.9, 0.30, "ship", 50, 2600, True) + room(vo, 2.6, 0.45, "ship", 80, 2600, True) + room(st, 2.2, 0.35, "ship", 120, 3600, True)
    return np.tanh(shaped(mixd, band(30, 13000, 2)) * 0.75)


def ending_theme():
    """Nobody Told His Son. Plucked lyre, then one bow. 40 s, does not loop."""
    g, sec, beat = rng("ending_theme"), 40.0, 60 / 60
    n = int(sec * SR)
    lyre, bow = np.zeros(n + SR * 6), np.zeros(n + SR * 6)
    chords = [(50, 57, 62, 65), (43, 55, 59, 62), (48, 55, 60, 64), (45, 57, 60, 64), (50, 57, 62, 65), (43, 55, 59, 67), (45, 57, 62, 64), (50, 57, 62, 69), (50, 57, 62)]
    for i, ch in enumerate(chords):
        slow = 1 + 0.12 * max(0, i - 6)
        for k, m in enumerate(ch):
            put(lyre, 0.4 + i * 4 * beat + k * beat * slow + g.normal(0, 0.02), plucked(m, 4.6, g, 0.4), 0.42 if k == 0 else 0.32)
    for b, ln, m, a in ((8, 3, 67, .7), (11, 1, 69, .6), (12, 3.8, 64, .7), (16, 2, 65, .8), (18, 2, 69, .85), (20, 3, 71, .9), (23, 1, 67, .7), (24, 2, 69, .8), (26, 2, 64, .7), (28, 6.5, 62, .75)):
        put(bow, 0.4 + b * beat, bowed(m, ln * beat, g, 0.8, slide=0.5 if ln > 2 else 0), 0.24 * a)
    for b, m in ((8, 36), (12, 33), (16, 38), (20, 31), (24, 33), (28, 38)):
        put(bow, 0.3 + b * beat, bowed(m, 4.2 * beat if b < 28 else 7.0, g, 0.4, vib=0.1), 0.18)
    y = room(lyre, 3.0, 0.45, "end", 150, 4200) [:n] + room(bow, 3.4, 0.55, "end", 80, 3400)[:n]
    return fade(shaped(y, band(32, 13000, 2)), 0.005, 5.0)


# ----------------------------------------------------------------- output
# name -> (function, loops, loudness ceiling as RMS dB of the loudest 300 ms)
SFX = {
    "axe_swing": (axe_swing, False, -18), "axe_hit": (axe_hit, False, -11), "block": (block, False, -12),
    "parry": (parry, False, -13), "guard_break": (guard_break, False, -10), "stagger": (stagger, False, -14),
    "step_snow1": (lambda: _snow(0), False, -22), "step_snow2": (lambda: _snow(1), False, -22), "step_snow3": (lambda: _snow(2), False, -22),
    "step_wood": (step_wood, False, -20), "dodge": (dodge, False, -20), "drink": (drink, False, -19),
    "fire_light": (fire_light, False, -15), "fire_loop": (fire_loop, True, -22), "wind_loop": (wind_loop, True, -20),
    "wind_high_loop": (wind_high_loop, True, -24), "sea_loop": (sea_loop, True, -18), "toll_gain": (toll_gain, False, -19), "toll_lost": (toll_lost, False, -17),
    "death": (death, False, -13), "boss_roar": (boss_roar, False, -10), "ui_hover": (ui_hover, False, -28),
    "ui_press": (ui_press, False, -20), "ui_back": (ui_back, False, -21), "level_up": (level_up, False, -15),
    "scene_wave": (scene_wave, False, -14),
}
MUSIC = {"menu_theme": (menu_theme, True, -16), "boss_theme": (boss_theme, True, -12), "ending_theme": (ending_theme, False, -16)}
LOOPS = {f"sfx/{k}" for k, v in SFX.items() if v[1]} | {f"music/{k}" for k, v in MUSIC.items() if v[1]}
PEAK_DB = -1.0


def loudest(x, sec=0.3):
    """RMS dB of the loudest window; short sounds are padded with silence."""
    m = int(sec * SR)
    p = np.concatenate([[0.0], np.cumsum(np.pad(x, (0, max(0, m - len(x)))) ** 2)])
    return 10 * np.log10((p[m:] - p[:-m]).max() / m + 1e-12)


def _wav(path, x):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).round().astype("<i2").tobytes())


def decode(path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(np.float64)


def _encode(x, path, quality):
    with tempfile.TemporaryDirectory() as d:
        _wav(Path(d) / "a.wav", x)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{d}/a.wav", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", str(quality), str(path)], check=True)


def master(x, target, loop):
    x = x - (x.mean() if loop else 0)
    ceiling = 10 ** ((PEAK_DB - 0.3) / 20)
    x = x * 10 ** ((target - loudest(x)) / 20)
    top = np.abs(x).max()
    return x * min(1.0, ceiling / top)


def write_all(folder: Path, names=None) -> list[Path]:
    done = []
    for kind, table, quality in (("sfx", SFX, 5), ("music", MUSIC, 5)):
        (folder / kind).mkdir(parents=True, exist_ok=True)
        for name, (make, loop, target) in table.items():
            if names and name not in names:
                continue
            x = master(make(), target, loop)
            p = folder / kind / f"{name}.ogg"
            for _ in range(4):  # Vorbis can overshoot, so measure the decoded file
                _encode(x, p, quality)
                top = np.abs(decode(p)).max()
                limit = 10 ** (PEAK_DB / 20)
                if top <= limit:
                    break
                x = x * limit / top * 0.985
            done.append(p)
    return done
