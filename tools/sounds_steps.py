"""Footsteps, synthesised from what happens under a boot (numpy and scipy only, no samples).
python3 tools/sounds_steps.py assets/sounds [kind ...]

A step is not one hiss: the heel goes down into the ground, the weight rolls over the sole and the toe
pushes off. Under each of these the ground breaks into very many tiny events - blades that bend and
let go, grit, leaves, bubbles in the mud - each with a pitch and a length of its own (after Cook's
stochastic event models of walking). What the ear hears as grass or gravel is how these are spread.
"""
import os
import sys
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = sys.argv[1]
ONLY = sys.argv[2:]
rng = np.random.default_rng(2027)


def T(n):
    return np.arange(n) / SR


def noise(n):
    return rng.normal(0, 1, n)


def band(x, lo, hi, order=2):
    """Between two frequencies, with soft shoulders."""
    if lo > 0:
        x = signal.sosfilt(signal.butter(order, lo, "high", fs=SR, output="sos"), x)
    if hi < SR / 2:
        x = signal.sosfilt(signal.butter(order, hi, "low", fs=SR, output="sos"), x)
    return x


def press(n, heel=0.0, roll=0.10, toe=0.20, k=(1.0, 0.55, 0.45), w=(0.018, 0.055, 0.045)):
    """How hard the sole works against the ground: heel, roll, toe."""
    t = T(n)
    e = np.zeros(n)
    for at, a, s in zip((heel + 0.012, roll, toe), k, w):
        r = t - at
        e += a * np.where(r < 0, np.exp(-(r / (s * 0.45)) ** 2), np.exp(-(r / s) ** 2))
    return e


def grains(n, rate, amp, f, spread, tau, sigma, lo=200, hi=9000, tone=0.0):
    """Tiny events: `rate` a second and `amp` along the step; pitches round f, `spread` octaves wide; each dies
    away in about tau seconds; sigma: how much some stand out; tone 0 noisy .. 1 ringing."""
    x = np.zeros(n + 2048)
    lam = np.clip(rate, 0, None) / SR
    at = np.nonzero(rng.random(n) < lam)[0]
    for i in at:
        fr = float(np.clip(f * 2 ** rng.normal(0, spread), lo, hi))
        ta = tau * (f / fr) ** 0.6 * 2 ** rng.normal(0, 0.45)
        m = int(min(2000, max(24, ta * 7 * SR)))
        t = np.arange(m) / SR
        y = np.exp(-t / ta) * np.sin(2 * np.pi * fr * t + rng.uniform(0, 2 * np.pi))
        if tone < 1.0:
            y = y * (tone + (1 - tone) * (0.4 + np.abs(rng.normal(0, 1, m))))
        y[:12] *= np.linspace(0, 1, 12)
        x[i:i + m] += y * float(amp[i]) * min(3.2, np.exp(rng.normal(0, sigma) - sigma * sigma / 2))
    return x[:n]


def brush(n, amp, lo, hi, rough=60.0, depth=0.8, tilt=0.5):
    """Something soft rubbing along the boot: noise whose loudness trembles, brighter than it is loud."""
    x = band(noise(n), lo, hi)
    x = signal.lfilter([1 - tilt], [1, -tilt], x)
    m = band(noise(n), 0, rough)
    m = m / (np.std(m) + 1e-9)
    return x / (np.std(x) + 1e-9) * amp * np.clip(1.0 + depth * m, 0.05, None)


def thud(n, at, f, tau, soft=0.008, body=0.5):
    """The weight arriving: a low, heavily damped give of the ground, never a drum."""
    t = T(n) - at
    e = np.where(t < 0, 0.0, (1 - np.exp(-np.clip(t, 0, None) / soft)) * np.exp(-np.clip(t, 0, None) / tau))
    y = np.zeros(n)
    for k, a in ((1.0, 1.0), (1.62, 0.55), (2.4, 0.28)):
        fr = f * k * 2 ** rng.normal(0, 0.05)
        y += a * np.sin(2 * np.pi * fr * np.clip(t, 0, None) * (1 - 0.6 * np.clip(t, 0, 0.12)) + 0.4 * k)
    lo = band(noise(n), 30, f * 3.2)
    return e * (y * (1 - body) + lo / (np.std(lo) + 1e-9) * body)


def bubbles(n, times, f, spread, tau, rise=0.5, sigma=0.6):
    """Air let go in water or mud: each a short tone that climbs as it closes (Minnaert)."""
    x = np.zeros(n + 8192)
    for at in times:
        fr = f * 2 ** rng.normal(0, spread)
        ta = tau * (f / fr) ** 0.5 * 2 ** rng.normal(0, 0.3)
        m = int(min(8000, ta * 6 * SR))
        t = np.arange(m) / SR
        ph = 2 * np.pi * np.cumsum(fr * (1 + rise * t / (ta * 6))) / SR
        y = np.exp(-t / ta) * np.sin(ph) * (1 - np.exp(-t / 0.0012))
        i = int(max(0.0, at) * SR)
        if i < n:
            x[i:i + m] += y * np.exp(rng.normal(0, sigma) - sigma * sigma / 2)
    return x[:n]


def ring(n, at, modes, hit=0.004):
    """Boards: a push of a few milliseconds sent through what the wood can answer with."""
    e = np.zeros(n)
    i, m = int(at * SR), int(hit * SR)
    if i + m >= n:
        return e
    e[i:i + m] = np.hanning(m) * (1 + 0.35 * rng.normal(0, 1, m))
    y = np.zeros(n)
    for f, tau, a in modes:
        r = np.exp(-1 / (tau * SR))
        w = 2 * np.pi * f / SR
        z = signal.lfilter([np.sin(w)], [1, -2 * r * np.cos(w), r * r], e)
        y += a * z / (np.max(np.abs(z)) + 1e-9)
    return y


def loud(x):
    """How loud it is to the ear in its loudest tenth of a second (roughly K-weighted), in dB."""
    y = signal.sosfilt(signal.butter(1, 90, "high", fs=SR, output="sos"), x)
    hi = signal.sosfilt(signal.butter(1, 1700, "high", fs=SR, output="sos"), y)
    y = y + 0.55 * hi
    w = int(0.1 * SR)
    p = np.convolve(y * y, np.ones(w) / w, "same")
    return 10 * np.log10(np.max(p) + 1e-12)


def save(name, x, level, top=7500):
    """Everything at the same loudness, softened as the air and the height of the ears soften it."""
    x = band(np.asarray(x, dtype=float), 45, top, 1)
    x = x * 10 ** ((level - loud(x)) / 20)
    p = np.max(np.abs(x))
    if p > 0.89:                                # (a peak that would clip is rounded, not cut)
        x = np.tanh(x / 0.89 * 0.9) * 0.89
    a, b = int(SR * 0.002), int(SR * 0.05)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("%-14s %.2f s  %5.1f dB  peak %.2f  centre %4d Hz" % (name, len(x) / SR, loud(x), np.max(np.abs(x)), centre(x)))


def centre(x):
    s = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return int(np.sum(s * f) / np.sum(s))


def jit(v, k=0.12):
    return v * (1 + rng.uniform(-k, k))


def grass(k):
    """Wet meadow grass: it gives, the blades fold under the sole with a soft tearing rustle, and spring back
    past the toe."""
    n = int(SR * 0.46)
    toe = jit(0.205)
    p = press(n, 0.0, jit(0.085), toe, (0.9, 0.75, 0.42), (0.030, 0.060, 0.055))
    x = thud(n, 0.002, jit(66), 0.030, 0.009, 0.45) * 0.42
    x += grains(n, 1500 * p, 0.17 * p ** 0.7, jit(1250), 0.75, 0.0011, 0.95, 260, 6500)          # stems folding
    x += grains(n, 420 * p, 0.20 * p ** 0.7, jit(620), 0.5, 0.0026, 0.8, 200, 1800)              # the wet mat under them
    x += brush(n, 0.055 * press(n, 0.02, jit(0.10), toe + 0.03, (0.5, 1.0, 0.75), (0.04, 0.06, 0.07)), 900, 4800, 55, 0.75, 0.35)
    x += bubbles(n, rng.uniform(0.02, 0.25, rng.integers(3, 7)), jit(980), 0.45, 0.0045, 0.4) * 0.030
    save("step_grass%d" % k, x, -25.0, 6000)


def mud(k):
    """A slap, the boot settling, then the mud holding on to it and letting go."""
    n = int(SR * 0.56)
    off = jit(0.235, 0.10)
    x = thud(n, 0.0, jit(74), 0.034, 0.006, 0.65) * 0.55
    slap = np.exp(-T(n) / 0.024) * (1 - np.exp(-T(n) / 0.0018))
    x += band(noise(n), 160, 1500) * slap * 0.55
    x += grains(n, 900 * np.exp(-T(n) / 0.05), 0.20 * np.exp(-T(n) / 0.05), 800, 0.6, 0.0020, 0.8, 240, 3200)
    # the pull: air drawn in round the boot, a run of small bubbles that climbs and closes with a pop
    m = 22 + int(rng.integers(0, 8))
    at = off - 0.10 + 0.13 * np.sort(rng.random(m)) ** 0.75
    for i, a in enumerate(at):
        u = i / m
        x += bubbles(n, [a], 330 + 520 * u, 0.22, 0.010 - 0.004 * u, 0.55, 0.5) * (0.05 + 0.075 * u)
    e = np.exp(-((T(n) - off + 0.045) / 0.045) ** 2)
    x += brush(n, 0.055 * e, 350, 2300, 85, 0.95, 0.6)
    x += bubbles(n, [off + 0.012], jit(640), 0.1, 0.013, 0.9, 0.1) * 0.20
    x += bubbles(n, off + 0.04 + rng.exponential(0.05, 4), 1300, 0.4, 0.004, 0.3) * 0.05
    save("step_mud%d" % k, x, -24.0, 5200)


def road(k):
    """The trodden cart road: hard earth with a little grit on it."""
    n = int(SR * 0.36)
    toe = jit(0.155)
    p = press(n, 0.0, jit(0.065), toe, (1.0, 0.42, 0.38), (0.012, 0.045, 0.035))
    x = thud(n, 0.0, jit(98), 0.017, 0.0022, 0.55) * 0.62
    x += band(noise(n), 250, 1900) * np.exp(-T(n) / 0.0075) * (1 - np.exp(-T(n) / 0.0006)) * 0.34
    x += grains(n, 620 * p, 0.20 * p ** 0.8, jit(2300), 0.6, 0.0007, 1.05, 700, 8000, 0.35)
    x += brush(n, 0.040 * press(n, 0.01, 0.06, toe, (0.3, 1.0, 0.8), (0.03, 0.04, 0.04)), 700, 3600, 95, 0.95, 0.4)
    save("step_road%d" % k, x, -25.0, 7000)


def wood(k):
    """Planks on beams: a dry, short knock with the board's own low note under it; the toe follows."""
    n = int(SR * 0.42)
    f = [138, 156, 128, 167, 146, 160][k - 1] * 2 ** rng.normal(0, 0.03)
    modes = [(f, 0.022, 0.62), (f * 1.83, 0.020, 0.85), (f * 2.71, 0.015, 0.80), (f * 4.12, 0.011, 0.55), (f * 6.3, 0.007, 0.36), (f * 9.4, 0.0045, 0.24), (f * 13.7, 0.003, 0.13)]
    toe = jit(0.120)
    x = ring(n, 0.001, modes, 0.0011) + 0.34 * ring(n, toe, [(q * 1.05, t * 0.8, a) for q, t, a in modes], 0.0024)
    t = T(n)
    x += band(noise(n), 300, 2600) * np.exp(-t / 0.0045) * (1 - np.exp(-t / 0.0005)) * 0.62
    p = press(n, 0.0, 0.055, toe, (0.8, 0.5, 0.6), (0.012, 0.04, 0.03))
    x += grains(n, 260 * p, 0.10 * p, 1900, 0.55, 0.0008, 0.9, 600, 6000, 0.3)
    save("step_wood%d" % k, x, -25.5, 5200)


def leaf(k):
    """Last year's leaves, damp underneath and dry on top."""
    n = int(SR * 0.50)
    toe = jit(0.225)
    p = press(n, 0.0, jit(0.095), toe, (0.85, 0.8, 0.6), (0.035, 0.065, 0.060))
    x = thud(n, 0.003, jit(62), 0.026, 0.010, 0.5) * 0.34
    x += grains(n, 1500 * p, 0.15 * p ** 0.8, jit(2700), 0.8, 0.00055, 1.2, 600, 9000, 0.2)
    x += grains(n, 480 * p, 0.17 * p ** 0.8, jit(1050), 0.55, 0.0016, 0.9, 300, 3000)
    x += brush(n, 0.045 * press(n, 0.02, 0.11, toe + 0.02, (0.5, 1.0, 0.9), (0.04, 0.06, 0.06)), 1100, 5600, 48, 0.95, 0.3)
    if k in (3, 6):                              # a twig among them
        x += grains(n, np.where(np.abs(T(n) - 0.07) < 0.006, 900, 0), np.full(n, 0.5), 1700, 0.5, 0.0016, 0.5, 700, 5000, 0.6)
    save("step_leaf%d" % k, x, -25.0, 7500)


def wade(k):
    """Through shallow water: the boot goes in with a gulp, the water closes and runs off it."""
    n = int(SR * 0.72)
    t = T(n)
    x = thud(n, 0.0, 70, 0.03, 0.010, 0.7) * 0.25
    e = np.exp(-((t - 0.05) / 0.045) ** 2) + 0.55 * np.exp(-((t - 0.30) / 0.075) ** 2)
    x += brush(n, 0.075 * e, 320, 3800, 70, 0.7, 0.55)
    x += bubbles(n, np.abs(rng.normal(0.08, 0.05, 26)), 620, 0.55, 0.010, 0.5, 0.7) * 0.10
    x += bubbles(n, 0.24 + rng.exponential(0.10, 34), 1250, 0.5, 0.0055, 0.35, 0.8) * 0.055
    save("step_wade%d" % k, x, -24.0, 6000)


KINDS = {"grass": (grass, 6), "mud": (mud, 5), "road": (road, 6), "wood": (wood, 6), "leaf": (leaf, 6), "wade": (wade, 4)}
for name, (fn, many) in KINDS.items():
    if not ONLY or name in ONLY:
        for k in range(1, many + 1):
            fn(k)
