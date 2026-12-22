"""Sounds of what the garden, the shop and the snails at home are good for at night, synthesised like
the others (numpy only, no samples).
python3 tools/sounds_night.py assets/sounds"""
import os
import sys
import wave

import numpy as np

SR = 44100
out = sys.argv[1]
rng = np.random.default_rng(1988)


def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1) * peak
    f = int(SR * 0.002)
    x[:f] *= np.linspace(0, 1, f)
    x[-f * 6:] *= np.linspace(1, 0, f * 6)
    with wave.open(os.path.join(out, name), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def band(n, lo, hi, tilt=0.0):
    """noise between lo and hi Hz"""
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(rng.normal(0, 1, n))
    k = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4) * np.maximum(f, 20.0) ** tilt
    x = np.fft.irfft(X * k, n)
    return x / np.max(np.abs(x))


def ring(f, decay, n, ph=0.0):
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t + ph) * np.exp(-t / decay)


def put(x, y, at, g=1.0):
    i = int(at * SR)
    m = min(len(y), len(x) - i)
    if m > 0:
        x[i:i + m] += y[:m] * g


# --- a cowbell of bent iron: a dull clank, hardly any note; two or three knocks of the clapper
for k in range(3):
    n = int(SR * 0.75)
    x = np.zeros(n)
    f0 = [612, 588, 640][k]
    hits = [[(0.0, 1.0), (0.13, 0.55)], [(0.0, 0.8), (0.09, 1.0), (0.27, 0.4)], [(0.0, 1.0), (0.21, 0.7)]][k]
    for at, g in hits:
        m = int(SR * 0.45)
        y = np.zeros(m)
        for r, a, d in [(1.0, 1.0, 0.085), (1.47, 0.85, 0.070), (2.09, 0.5, 0.045), (2.61, 0.55, 0.038), (3.42, 0.35, 0.026), (4.6, 0.3, 0.018), (6.3, 0.2, 0.010)]:
            y += a * ring(f0 * r * rng.uniform(0.995, 1.005), d, m, rng.uniform(0, 6))
        y += band(m, 1500, 7000) * np.exp(-np.arange(m) / SR / 0.004) * 1.3
        put(x, y, at, g)
    save(f"kolomp{k + 1}.wav", x, 0.7)

# --- a head of lettuce put down in the wet grass: leaves creaking on each other, a soft thump
n = int(SR * 0.6)
t = np.arange(n) / SR
x = band(n, 1400, 7000) * np.interp(t, [0, 0.03, 0.12, 0.3, 0.55], [0.1, 0.5, 0.25, 0.1, 0.0])
for _ in range(26):
    m = int(SR * rng.uniform(0.004, 0.02))
    y = band(max(m, 64), 1800, 8000) * np.hanning(max(m, 64))
    put(x, y, rng.uniform(0.0, 0.34), rng.uniform(0.2, 0.9))
put(x, ring(92, 0.05, n) + 0.5 * ring(160, 0.03, n), 0.10, 0.9)
save("salata.wav", x, 0.6)

# --- snails at the lettuce: tiny wet rasping, quiet
n = int(SR * 1.1)
x = np.zeros(n)
for i in range(9):
    m = int(SR * rng.uniform(0.05, 0.09))
    y = band(m, 2200, 6500) * np.hanning(m) * (0.6 + 0.4 * np.sign(np.sin(np.arange(m) / SR * 2 * np.pi * 95)))
    put(x, y, 0.05 + i * 0.11 + rng.uniform(-0.02, 0.02), rng.uniform(0.4, 1.0))
save("ragcsal.wav", x, 0.5)

# --- the ramshorn's warning: two soft toots of a little horn, breathy, the second one higher
n = int(SR * 1.25)
x = np.zeros(n)
for at, f0, L, g in [(0.0, 233.1, 0.34, 0.8), (0.42, 311.1, 0.62, 1.0)]:
    m = int(SR * L)
    tm = np.arange(m) / SR
    f = f0 * (1 - 0.06 * np.exp(-tm / 0.03)) * (1 + 0.006 * np.sin(2 * np.pi * 5.2 * tm) * np.minimum(1, tm / 0.25))
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.interp(tm, [0, 0.035, L * 0.6, L], [0, 1, 0.85, 0])
    y = sum(np.sin(h * ph + 0.3 * h) * a for h, a in [(1, 1.0), (2, 0.62), (3, 0.40), (4, 0.22), (5, 0.13), (6, 0.08), (8, 0.04)])
    y = np.tanh(y * 0.9) * env + band(m, 300, 2500) * 0.10 * env
    put(x, y, at, g)
save("kurt.wav", x, 0.65)

# --- the hedgehog has found something: three quick, pleased snuffles
n = int(SR * 0.95)
x = np.zeros(n)
for i, (at, L) in enumerate([(0.0, 0.10), (0.16, 0.09), (0.31, 0.22), (0.62, 0.12)]):
    m = int(SR * L)
    tm = np.arange(m) / SR
    y = band(m, 500, 3800) * np.sin(np.pi * tm / L) ** 0.7 * (0.55 + 0.45 * np.sin(2 * np.pi * (38 + 9 * i) * tm))
    put(x, y, at, [0.7, 0.8, 1.0, 0.6][i])
save("szuszog.wav", x, 0.6)
print("ok")
